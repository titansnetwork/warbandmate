local addonName, ns = ...

local contentGroup = ns.T("Content", "内容")
local placementGroup = ns.T("Position & Fade", "位置与淡出")

local function IsSecretValue(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    if type(canaccessvalue) == "function" then
        local ok, accessible = pcall(canaccessvalue, value)
        if ok and accessible == false then
            return true
        end
    end
    return false
end

local function ReadNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    return value
end

local function ReadID(value)
    local number = ReadNumber(value)
    if not number or number <= 0 then
        return nil
    end
    return math.floor(number)
end

local function IsActiveCtx(ctx)
    if not ctx then
        return false
    end
    if type(ctx.IsActive) == "function" then
        local ok, active = pcall(ctx.IsActive, ctx)
        if ok then
            return active and true or false
        end
    end
    return true
end

local function IsForbiddenFrame(frame)
    if not frame or type(frame.IsForbidden) ~= "function" then
        return false
    end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    return ok and forbidden and true or false
end

local function AddTooltipLine(tooltip, text, r, g, b)
    if not tooltip or type(text) ~= "string" or text == "" then
        return false
    end
    r, g, b = r or 1, g or 1, b or 1
    if type(tooltip.AddLine) == "function" then
        local ok = pcall(tooltip.AddLine, tooltip, text, r, g, b)
        if ok then
            return true
        end
    end
    if type(GameTooltip_AddColoredLine) == "function" then
        local ok = pcall(GameTooltip_AddColoredLine, tooltip, text, r, g, b)
        if ok then
            return true
        end
    end
    if type(GameTooltip_AddLine) == "function" then
        local ok = pcall(GameTooltip_AddLine, tooltip, text, r, g, b)
        if ok then
            return true
        end
    end
    return false
end

local function RefreshTooltip(tooltip)
    if tooltip and type(tooltip.Show) == "function" then
        pcall(tooltip.Show, tooltip)
    end
end

local function ItemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local id = link:match("item:(%d+)") or link:match("|Hitem:(%d+)")
    if not id then
        return nil
    end
    return tonumber(id)
end

local function ResolveItemID(tooltip, data)
    if type(data) == "table" then
        local id = ReadID(data.id or data.itemID or data.itemId)
        if id then
            return id
        end
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, first, second = pcall(tooltip.GetItem, tooltip)
        if ok then
            local id = ItemIDFromLink(first) or ItemIDFromLink(second)
            if id then
                return id
            end
        end
    end
    return nil
end

local function ResolveSpellID(tooltip, data)
    if type(data) == "table" then
        local id = ReadID(data.id or data.spellID or data.spellId)
        if id then
            return id
        end
    end
    if tooltip and type(tooltip.GetSpell) == "function" then
        local ok, first, second = pcall(tooltip.GetSpell, tooltip)
        if ok then
            local id = ReadID(first) or ReadID(second)
            if id then
                return id
            end
        end
    end
    return nil
end

local function GetOption(ctx, key, default)
    if ctx and type(ctx.GetOption) == "function" then
        local ok, value = pcall(ctx.GetOption, ctx, key)
        if ok and value ~= nil then
            return value
        end
    end
    if ctx and ctx.module then
        local options = ctx.module.settings and ctx.module.settings.options
        local featureOptions = type(options) == "table" and options[ctx.feature and ctx.feature.id or ""]
        if type(featureOptions) == "table" and featureOptions[key] ~= nil then
            return featureOptions[key]
        end
    end
    return default
end

local function GetItemsService()
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "items")
    if ok and type(service) == "table" then
        return service
    end
    return nil
end

local function FindCurrentCharacterCount(row)
    if type(row) ~= "table" then
        return nil
    end
    local direct = ReadNumber(row.current or row.player)
    if direct then
        return direct
    end
    local chars = row.chars
    if type(chars) ~= "table" then
        return nil
    end
    local playerName = nil
    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "player")
        if ok and type(name) == "string" and not IsSecretValue(name) then
            playerName = name
        end
    end
    if not playerName then
        return nil
    end
    for index = 1, #chars do
        local char = chars[index]
        if type(char) == "table" and type(char.name) == "string" and char.name == playerName then
            local count = ReadNumber(char.count or char.quantity)
            if count then
                return count
            end
        end
    end
    return nil
end

local function GetItemCounts(service, itemID)
    local row, total = nil, nil
    if type(service.Find) == "function" then
        local ok, result = pcall(service.Find, service, itemID)
        if ok then
            if type(result) == "table" then
                row = result
                total = ReadNumber(result.total or result.count)
            else
                total = ReadNumber(result)
            end
        end
    end
    if total == nil and type(service.Count) == "function" then
        local ok, count = pcall(service.Count, service, itemID)
        if ok then
            total = ReadNumber(count)
        end
    end
    return row, total
end

local function ReadString(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    return value
end

local function ItemStringFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local payload = link:match("|Hitem:([^|]+)|h") or link:match("^item:([^:]+)")
    if not payload then
        return nil
    end
    local segments = {}
    for value in (payload .. ":"):gmatch("(.-):") do
        segments[#segments + 1] = value
    end
    local info = {
        itemID = tonumber(segments[1]),
    }
    if segments[2] and segments[2] ~= "" and segments[2] ~= "0" then
        info.enhancementID = segments[2]
    end
    local gems = {}
    for index = 3, 6 do
        local value = segments[index]
        if value and value ~= "" and value ~= "0" then
            gems[#gems + 1] = value
        end
    end
    if #gems > 0 then
        info.gemID = table.concat(gems, ", ")
    end
    local bonusCount = tonumber(segments[14] or "")
    if bonusCount and bonusCount > 0 then
        local bonuses = {}
        for index = 1, bonusCount do
            local value = segments[14 + index]
            if value and value ~= "" then
                bonuses[#bonuses + 1] = value
            end
        end
        if #bonuses > 0 then
            info.bonusID = table.concat(bonuses, ", ")
        end
    end
    return info
end

local function GetTooltipItemLink(tooltip, data)
    if type(data) == "table" then
        local link = ReadString(data.hyperlink or data.itemLink or data.link)
        if link then
            return link
        end
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok then
            local safe = ReadString(link)
            if safe then
                return safe
            end
        end
    end
    return nil
end

local function GetItemInfoSafe(linkOrID)
    if not linkOrID then
        return nil
    end
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        local ok, name, link, quality, _, _, _, _, maxStack, _, icon, _, _, _, _, expacID =
            pcall(C_Item.GetItemInfo, linkOrID)
        if ok then
            local safeName = ReadString(name)
            if safeName then
                return {
                    name = safeName,
                    link = ReadString(link),
                    quality = ReadNumber(quality),
                    maxStack = ReadNumber(maxStack),
                    icon = ReadNumber(icon),
                    expacID = ReadNumber(expacID),
                }
            end
        end
    end
    if type(GetItemInfo) == "function" then
        local ok, name, link, quality, _, _, _, _, maxStack, _, icon, _, _, _, _, expacID =
            pcall(GetItemInfo, linkOrID)
        if ok then
            local safeName = ReadString(name)
            if safeName then
                return {
                    name = safeName,
                    link = ReadString(link),
                    quality = ReadNumber(quality),
                    maxStack = ReadNumber(maxStack),
                    icon = ReadNumber(icon),
                    expacID = ReadNumber(expacID),
                }
            end
        end
    end
    return nil
end

local function GetItemIconIDSafe(linkOrID)
    if not linkOrID then
        return nil
    end
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local results = { pcall(C_Item.GetItemInfoInstant, linkOrID) }
        if results[1] then
            if type(results[2]) == "table" then
                local info = results[2]
                local icon = info.icon or info.iconID
                if type(icon) == "number" or type(icon) == "string" then
                    return icon
                end
            end
            local icon = results[6]
            if type(icon) == "number" or type(icon) == "string" then
                return icon
            end
        end
    end
    if type(GetItemInfoInstant) == "function" then
        local results = { pcall(GetItemInfoInstant, linkOrID) }
        if results[1] then
            local icon = results[6]
            if type(icon) == "number" or type(icon) == "string" then
                return icon
            end
        end
    end
    return nil
end

local function IsModifierDown(key)
    if key == "shift" then
        if type(IsShiftKeyDown) == "function" then
            local ok, value = pcall(IsShiftKeyDown)
            return ok and value == true and not IsSecretValue(value)
        end
    elseif key == "ctrl" then
        if type(IsControlKeyDown) == "function" then
            local ok, value = pcall(IsControlKeyDown)
            return ok and value == true and not IsSecretValue(value)
        end
    elseif key == "alt" then
        if type(IsAltKeyDown) == "function" then
            local ok, value = pcall(IsAltKeyDown)
            return ok and value == true and not IsSecretValue(value)
        end
    end
    return false
end

local function IsAnyModifierDown()
    return IsModifierDown("shift") or IsModifierDown("ctrl") or IsModifierDown("alt")
end

local function PrependTooltipTitleIcon(tooltip, icon)
    if not tooltip or not icon or IsSecretValue(icon) then
        return false
    end
    local name = tooltip.GetName and tooltip:GetName() or nil
    if not name then
        return false
    end
    local line = _G[name .. "TextLeft1"]
    if not line or type(line.GetText) ~= "function" or type(line.SetFormattedText) ~= "function" then
        return false
    end
    local ok, text = pcall(line.GetText, line)
    if not ok then
        return false
    end
    text = ReadString(text)
    if not text or text:find("^|T") then
        return false
    end
    local okSet = pcall(line.SetFormattedText, line,
        "|T" .. tostring(icon) .. ":16:16:0:0:32:32:2:30:2:30|t %s", text)
    return okSet
end

local function AddItemDetailLine(tooltip, label, value, added)
    if value == nil or value == "" then
        return
    end
    local separator = ns.isZh and "：" or ": "
    local text = tostring(label) .. separator .. tostring(value)
    if AddTooltipLine(tooltip, text, 0.68, 0.82, 0.96) then
        added[#added + 1] = text
    end
end

local function AddItemIDLine(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    local itemLink = GetTooltipItemLink(tooltip, data)
    local linkInfo = ItemStringFromLink(itemLink)
    if not itemID and linkInfo then
        itemID = ReadID(linkInfo.itemID)
    end
    local added = {}
    if itemID then
        local idText = string.format(ns.T("Item ID: %d", "物品 ID：%d"), itemID)
        if AddTooltipLine(tooltip, idText, 0.7, 0.7, 0.7) then
            added[#added + 1] = idText
        end
    end
    local forceAll = GetOption(ctx, "modifierShowAll", false) == true and IsAnyModifierDown()
    local info = GetItemInfoSafe(itemLink or itemID)
    local iconID = GetItemIconIDSafe(itemLink or itemID)
    if forceAll or GetOption(ctx, "itemIconInTitle", false) == true then
        if iconID and PrependTooltipTitleIcon(tooltip, iconID) then
            added[#added + 1] = "title"
        end
    end
    if forceAll or GetOption(ctx, "iconID", false) == true then
        if iconID then
            AddItemDetailLine(tooltip, ns.T("Icon ID", "图标 ID"), iconID, added)
        end
    end
    if forceAll or GetOption(ctx, "maxStack", false) == true then
        local maxStack = info and info.maxStack or nil
        if maxStack and maxStack > 0 then
            AddItemDetailLine(tooltip, ns.T("Max Stack", "最大堆叠"), maxStack, added)
        end
    end
    if forceAll or GetOption(ctx, "expansion", false) == true then
        local expacID = info and info.expacID or nil
        if expacID then
            local expacName = _G["EXPANSION_NAME" .. tostring(expacID)]
            if type(expacName) ~= "string" or expacName == "" then
                expacName = tostring(expacID)
            end
            AddItemDetailLine(tooltip, ns.T("Expansion", "资料片"), expacName, added)
        end
    end
    if linkInfo then
        if forceAll or GetOption(ctx, "bonusID", false) == true then
            if linkInfo.bonusID then
                AddItemDetailLine(tooltip, ns.T("Bonus ID", "加成 ID"), linkInfo.bonusID, added)
            end
        end
        if forceAll or GetOption(ctx, "gemID", false) == true then
            if linkInfo.gemID then
                AddItemDetailLine(tooltip, ns.T("Gem ID", "宝石 ID"), linkInfo.gemID, added)
            end
        end
        if forceAll or GetOption(ctx, "enhancementID", false) == true then
            if linkInfo.enhancementID then
                AddItemDetailLine(tooltip, ns.T("Enhancement ID", "强化 ID"), linkInfo.enhancementID, added)
            end
        end
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function AddSpellIDLine(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local id = ResolveSpellID(tooltip, data)
    if not id then
        return
    end
    local forceAll = GetOption(ctx, "modifierShowAll", false) == true and IsAnyModifierDown()
    local added = {}
    if forceAll or GetOption(ctx, "spellID", true) ~= false then
        local text = string.format(ns.T("Spell ID: %d", "法术 ID：%d"), id)
        if AddTooltipLine(tooltip, text, 0.7, 0.7, 0.7) then
            added[#added + 1] = text
        end
    end
    if forceAll or GetOption(ctx, "iconID", false) == true then
        local iconID = nil
        if C_Spell and type(C_Spell.GetSpellTexture) == "function" then
            local ok, value = pcall(C_Spell.GetSpellTexture, id)
            if ok then
                iconID = ReadNumber(value)
            end
        elseif type(GetSpellTexture) == "function" then
            local ok, value = pcall(GetSpellTexture, id)
            if ok then
                iconID = ReadNumber(value)
            end
        end
        if iconID then
            AddItemDetailLine(tooltip, ns.T("Icon ID", "图标 ID"), iconID, added)
        end
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function GetLedgerService()
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "ledger")
    if ok and type(service) == "table" then
        return service
    end
    return nil
end

local function FormatLedgerMoney(value)
    value = ReadNumber(value)
    if not value then
        return nil
    end
    if ns.UI and type(ns.UI.FormatMoney) == "function" then
        return ns.UI:FormatMoney(value, { mode = "plain" })
    end
    return tostring(math.floor(value))
end

local function AddLedgerItemLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local service = GetLedgerService()
    if not service or type(service.GetItemStats) ~= "function" then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    local itemLink = GetTooltipItemLink(tooltip, data)
    local info = GetItemInfoSafe(itemLink or itemID)
    local query = itemLink or itemID or (info and info.name)
    if not query then
        return
    end
    local ok, stats = pcall(service.GetItemStats, service, query)
    if not ok or type(stats) ~= "table" then
        return
    end
    local added = {}
    local successes = tonumber(stats.successes) or 0
    local failures = tonumber(stats.failures) or 0
    if GetOption(ctx, "saleRate", false) == true and (successes + failures) > 0 then
        local rate = successes / (successes + failures) * 100
        AddItemDetailLine(tooltip, ns.T("Sale Rate", "成交率"), string.format("%.1f%%", rate), added)
    end
    if GetOption(ctx, "successes", false) == true then
        AddItemDetailLine(tooltip, ns.T("Sold", "成交次数"), successes, added)
    end
    if GetOption(ctx, "failures", false) == true then
        AddItemDetailLine(tooltip, ns.T("Failed", "失败次数"), failures, added)
    end
    local function AddPriceLine(label, priceInfo)
        if type(priceInfo) == "table" then
            local value = ReadNumber(priceInfo.value)
            local money = FormatLedgerMoney(value)
            if money then
                AddItemDetailLine(tooltip, label, money, added)
            end
        end
    end
    if GetOption(ctx, "lastSold", true) ~= false then
        AddPriceLine(ns.T("Last Sold", "最近成交"), stats.lastSold)
    end
    if GetOption(ctx, "lastBought", true) ~= false then
        AddPriceLine(ns.T("Last Bought", "最近买入"), stats.lastBought)
    end
    local function AddStatsLine(label, bucket)
        if type(bucket) ~= "table" then
            return
        end
        local minPrice = ReadNumber(bucket.min)
        local maxPrice = ReadNumber(bucket.max)
        local count = ReadNumber(bucket.count) or 0
        local sum = ReadNumber(bucket.sum) or 0
        if minPrice and maxPrice and count > 0 then
            local mean = sum / count
            local text = string.format("%s / %s / %s",
                FormatLedgerMoney(minPrice) or "?",
                FormatLedgerMoney(maxPrice) or "?",
                FormatLedgerMoney(mean) or "?")
            AddItemDetailLine(tooltip, label, text, added)
        end
    end
    if GetOption(ctx, "soldStats", false) == true then
        AddStatsLine(ns.T("Sold Prices (min / max / mean)", "成交价（最低/最高/均价）"), stats.sold)
    end
    if GetOption(ctx, "boughtStats", false) == true then
        AddStatsLine(ns.T("Bought Prices (min / max / mean)", "买入价（最低/最高/均价）"), stats.bought)
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function AddInventoryItemLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local items = GetItemsService()
    if not items then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    if not itemID then
        return
    end
    local row, total = GetItemCounts(items, itemID)
    if total == nil then
        return
    end
    local current = FindCurrentCharacterCount(row)
    local added = {}
    local text
    if current ~= nil then
        text = string.format(ns.T("Inventory: %d total, %d on this character",
            "背包数量：总计 %d，本角色 %d"),
            math.floor(total + 0.5), math.floor(current + 0.5))
    else
        text = string.format(ns.T("Inventory: %d", "背包数量：%d"), math.floor(total + 0.5))
    end
    if AddTooltipLine(tooltip, text, 0.4, 0.9, 0.4) then
        added[#added + 1] = text
    end
    if GetOption(ctx, "showChars", false) == true and type(row) == "table" and type(row.chars) == "table" then
        local shown = 0
        for _, char in ipairs(row.chars) do
            if shown >= 4 then
                break
            end
            local count = ReadNumber(char.count)
            local name = ReadString(char.name or char.key)
            if count and count > 0 and name then
                if type(char.realm) == "string" and char.realm ~= "" then
                    name = name .. "-" .. char.realm
                end
                local line = string.format(ns.T("%s: %d", "%s：%d"), name, math.floor(count + 0.5))
                local classColor = char.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[char.classFile]
                if classColor and type(classColor.r) == "number" then
                    local r = math.floor(classColor.r * 255 + 0.5)
                    local g = math.floor(classColor.g * 255 + 0.5)
                    local b = math.floor(classColor.b * 255 + 0.5)
                    line = string.format("|cff%02x%02x%02x%s|r", r, g, b, line)
                end
                if AddTooltipLine(tooltip, line, 0.75, 0.82, 0.75) then
                    added[#added + 1] = line
                    shown = shown + 1
                end
            end
        end
    end
    if GetOption(ctx, "showGuilds", false) == true and type(row) == "table" and type(row.guilds) == "table" then
        local shown = 0
        for _, guild in ipairs(row.guilds) do
            if shown >= 4 then
                break
            end
            local count = ReadNumber(guild.count)
            local name = ReadString(guild.name or guild.key)
            if count and count > 0 and name then
                if type(guild.realm) == "string" and guild.realm ~= "" then
                    name = name .. "-" .. guild.realm
                end
                local line = string.format(ns.T("Guild bank %s: %d", "公会银行 %s：%d"),
                    name, math.floor(count + 0.5))
                if AddTooltipLine(tooltip, line, 0.75, 0.72, 0.55) then
                    added[#added + 1] = line
                    shown = shown + 1
                end
            end
        end
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function AddCurrencyLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    if GetOption(ctx, "showCurrency", true) == false then
        return
    end
    local currencyID = nil
    if type(data) == "table" then
        currencyID = ReadID(data.id or data.currencyID or data.currencyId)
    end
    if not currencyID then
        return
    end
    local items = GetItemsService()
    if not items then
        return
    end
    local total = nil
    if type(items.GetCurrencySummary) == "function" then
        local ok, summary = pcall(items.GetCurrencySummary, items, currencyID)
        if ok and type(summary) == "table" then
            total = ReadNumber(summary.total or summary.count)
        end
    end
    if total == nil and type(items.GetCurrencyTotal) == "function" then
        local ok, count = pcall(items.GetCurrencyTotal, items, currencyID)
        if ok then
            total = ReadNumber(count)
        end
    end
    if total == nil then
        return
    end
    local text = string.format(ns.T("Warband currency: %d", "战团货币：%d"), math.floor(total + 0.5))
    if AddTooltipLine(tooltip, text, 0.4, 0.9, 0.4) then
        RefreshTooltip(tooltip)
    end
end

-- Restored tooltip detail features (item info, collections, player info, IDs)
local itemInfoState = { ctx = nil }
local collectionsState = { ctx = nil }
local playerState = { ctx = nil }
local currencyIDState = { ctx = nil }
local questIDState = { ctx = nil }
local achievementIDState = { ctx = nil }

local function FormatMoneyText(copper)
    copper = ReadNumber(copper)
    if not copper or copper <= 0 then
        return nil
    end
    copper = math.floor(copper + 0.5)
    local UI = ns.UI
    if UI and type(UI.FormatMoney) == "function" then
        local ok, text = pcall(UI.FormatMoney, UI, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    if type(GetMoneyString) == "function" then
        local ok, text = pcall(GetMoneyString, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format(ns.T("%dG %dS %dC", "%d金 %d银 %d铜"), gold, silver, rest)
end

local function GetPricesService()
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "prices")
    if ok and type(service) == "table" then
        return service
    end
    return nil
end

local auctionPriceState = { ctx = nil }

local function AddAuctionPriceLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local prices = GetPricesService()
    if not prices or type(prices.Get) ~= "function" then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    if not itemID then
        return
    end
    local itemLink = GetTooltipItemLink(tooltip, data)
    local ok, entry = pcall(prices.Get, prices, itemID, itemLink)
    if not ok or type(entry) ~= "table" then
        return
    end
    local price = ReadNumber(entry.price)
    if not price or price <= 0 then
        return
    end
    local money = FormatMoneyText(price)
    if not money then
        return
    end
    local source = ReadString(entry.source) or ns.T("unknown", "未知")
    local added = {}
    AddItemDetailLine(tooltip, ns.T("Auction reference price", "拍卖行参考价"),
        string.format("%s (%s)", money, source), added)
    if GetOption(ctx, "showAge", true) ~= false and type(entry.ageDays) == "number" then
        AddItemDetailLine(tooltip, ns.T("Data age", "数据时效"),
            string.format(ns.T("%d days", "%d 天"), math.floor(entry.ageDays)), added)
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function GetItemExtraInfo(linkOrID)
    if not linkOrID then
        return nil, nil
    end
    local itemLevel, sellPrice
    if type(GetDetailedItemLevelInfo) == "function" then
        local ok, value = pcall(GetDetailedItemLevelInfo, linkOrID)
        if ok then
            itemLevel = ReadNumber(value)
        end
    end
    local getInfo = (C_Item and type(C_Item.GetItemInfo) == "function" and C_Item.GetItemInfo)
        or (type(GetItemInfo) == "function" and GetItemInfo) or nil
    if getInfo then
        local results = { pcall(getInfo, linkOrID) }
        if results[1] then
            if not itemLevel then
                itemLevel = ReadNumber(results[5])
            end
            sellPrice = ReadNumber(results[12])
        end
    end
    return itemLevel, sellPrice
end

local function AddItemInfoLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local link = GetTooltipItemLink(tooltip, data)
    if not link then
        return
    end
    local itemLevel, sellPrice = GetItemExtraInfo(link)
    local added = {}
    if GetOption(ctx, "showIlvl", true) ~= false and itemLevel then
        AddItemDetailLine(tooltip, ns.T("Item Level", "物品等级"), math.floor(itemLevel + 0.5), added)
    end
    if GetOption(ctx, "showPrice", true) ~= false and sellPrice and sellPrice > 0 then
        local text = FormatMoneyText(sellPrice)
        if text then
            AddItemDetailLine(tooltip, ns.T("Sell Price", "出售价格"), text, added)
        end
    end
    if #added > 0 then
        RefreshTooltip(tooltip)
    end
end

local function GetCollectionState(itemID)
    if not itemID then
        return nil
    end
    if C_MountJournal and type(C_MountJournal.GetMountFromItem) == "function" then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        if ok and mountID and type(C_MountJournal.GetMountInfoByID) == "function" then
            local okInfo, collected = pcall(function()
                local info = { C_MountJournal.GetMountInfoByID(mountID) }
                -- Retail order: name, spellID, icon, isActive, isUsable,
                -- sourceType, isFavorite, isFactionSpecific, faction,
                -- shouldHideOnChar, isCollected, mountID, isSteadyFlight.
                if type(info[1]) == "table" then
                    local data = info[1]
                    return data.isCollected == true or data.collected == true
                end
                if type(info[12]) == "boolean" then
                    return info[12]
                end
                if type(info[8]) == "boolean" then
                    return info[8]
                end
                local last
                for _, value in ipairs(info) do
                    if type(value) == "boolean" then
                        last = value
                    end
                end
                return last
            end)
            if okInfo and type(collected) == "boolean" then
                return ns.T("Mount", "坐骑"), collected
            end
        end
    end
    if C_PetJournal and type(C_PetJournal.GetPetInfoByItemID) == "function"
        and type(C_PetJournal.GetNumCollectedInfo) == "function" then
        local ok, speciesID = pcall(C_PetJournal.GetPetInfoByItemID, itemID)
        if ok and speciesID then
            local okNum, num = pcall(C_PetJournal.GetNumCollectedInfo, speciesID)
            if okNum and num ~= nil then
                return ns.T("Pet", "宠物"), (tonumber(num) or 0) > 0
            end
        end
    end
    if C_ToyBox and type(PlayerHasToy) == "function" then
        local isToy = false
        if type(C_ToyBox.GetToyFromItem) == "function" then
            local ok, toyID = pcall(C_ToyBox.GetToyFromItem, itemID)
            isToy = ok and toyID ~= nil
        elseif type(C_ToyBox.GetToyInfo) == "function" then
            local ok, name = pcall(C_ToyBox.GetToyInfo, itemID)
            isToy = ok and name ~= nil
        end
        if isToy then
            local okHas, hasToy = pcall(PlayerHasToy, itemID)
            if okHas and hasToy ~= nil then
                return ns.T("Toy", "玩具"), hasToy and true or false
            end
        end
    end
    return nil
end

local function AddCollectionLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    if not itemID then
        return
    end
    local kind, collected = GetCollectionState(itemID)
    if not kind then
        return
    end
    local text
    if collected then
        text = string.format(ns.T("Collected: %s", "已收集：%s"), kind)
    else
        text = string.format(ns.T("Not collected: %s", "未收集：%s"), kind)
    end
    if AddTooltipLine(tooltip, text, collected and 0.35 or 0.72, collected and 0.95 or 0.72,
            collected and 0.55 or 0.72) then
        RefreshTooltip(tooltip)
    end
end

local function NormalizeRealm(value)
    if type(value) ~= "string" then
        return ""
    end
    return (value:lower():gsub("[%s%-]", ""))
end

local function FindWarbandCharacter(unit)
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetCharacters) ~= "function" then
        return nil
    end
    local okFull, name, realm = pcall(UnitFullName, unit)
    if not okFull or type(name) ~= "string" or name == "" or IsSecretValue(name) then
        local okName, fallback = pcall(UnitName, unit)
        if not okName or type(fallback) ~= "string" or fallback == "" then
            return nil
        end
        name = fallback
    end
    local ok, characters = pcall(api.GetCharacters, api)
    if not ok or type(characters) ~= "table" then
        return nil
    end
    local list = {}
    if #characters > 0 then
        list = characters
    else
        for _, value in pairs(characters) do
            if type(value) == "table" and type(value.name) == "string" then
                list[#list + 1] = value
            end
        end
    end
    local wantRealm
    if type(realm) == "string" and realm ~= "" then
        wantRealm = NormalizeRealm(realm)
    else
        local getRealm = GetNormalizedRealmName or GetRealmName
        wantRealm = NormalizeRealm(type(getRealm) == "function" and getRealm() or "")
    end
    local fallback
    for _, char in ipairs(list) do
        if char.name == name then
            if NormalizeRealm(char.realm) == wantRealm then
                return char
            end
            fallback = fallback or char
        end
    end
    return fallback
end

local function AddPlayerLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local unit = type(data) == "table" and (data.unit or data.unitToken) or nil
    if not unit and type(tooltip.GetUnit) == "function" then
        local ok, _, token = pcall(tooltip.GetUnit, tooltip)
        if ok then
            unit = token
        end
    end
    if type(unit) ~= "string" then
        return
    end
    local char = FindWarbandCharacter(unit)
    if not char then
        return
    end
    local parts = {}
    if tonumber(char.level) and tonumber(char.level) > 0 then
        parts[#parts + 1] = string.format(ns.T("Lv %d", "等级 %d"), tonumber(char.level))
    end
    if tonumber(char.ilvl) and tonumber(char.ilvl) > 0 then
        parts[#parts + 1] = string.format(ns.T("iLvl %d", "物品等级 %d"), math.floor(tonumber(char.ilvl)))
    end
    if type(char.class) == "string" and char.class ~= "" then
        parts[#parts + 1] = char.class
    end
    if type(char.zone) == "string" and char.zone ~= "" then
        parts[#parts + 1] = char.zone
    end
    if #parts == 0 then
        return
    end
    local text = string.format(ns.T("Warband: %s", "战团成员：%s"), table.concat(parts, " · "))
    if AddTooltipLine(tooltip, text, 1, 0.85, 0.45) then
        RefreshTooltip(tooltip)
    end
end

local function AddCurrencyIDLine(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local id = type(data) == "table" and ReadID(data.id or data.currencyID or data.currencyId) or nil
    if not id then
        return
    end
    local text = string.format(ns.T("Currency ID: %d", "货币 ID：%d"), id)
    if AddTooltipLine(tooltip, text, 0.7, 0.7, 0.7) then
        RefreshTooltip(tooltip)
    end
end

local function ReadOwnerQuestID(tooltip)
    if not tooltip or type(tooltip.GetOwner) ~= "function" then
        return nil
    end
    local ok, owner = pcall(tooltip.GetOwner, tooltip)
    if not ok or not owner then
        return nil
    end
    for _, key in ipairs({ "questID", "questId" }) do
        local okVal, value = pcall(function()
            return owner[key]
        end)
        if okVal then
            local id = ReadID(value)
            if id then
                return id
            end
        end
    end
    return nil
end

local function AddQuestIDLine(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local id = type(data) == "table" and ReadID(data.id or data.questID) or nil
    if not id then
        id = ReadOwnerQuestID(tooltip)
    end
    if not id then
        return
    end
    local text = string.format(ns.T("Quest ID: %d", "任务 ID：%d"), id)
    if AddTooltipLine(tooltip, text, 0.7, 0.7, 0.7) then
        RefreshTooltip(tooltip)
    end
end

local function AddAchievementIDLine(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local id = type(data) == "table" and ReadID(data.id or data.achievementID) or nil
    if not id then
        return
    end
    local text = string.format(ns.T("Achievement ID: %d", "成就 ID：%d"), id)
    if AddTooltipLine(tooltip, text, 0.7, 0.7, 0.7) then
        RefreshTooltip(tooltip)
    end
end

-- Tooltip data processor callbacks (registered lazily when a feature is enabled) --
local itemIDState = { ctx = nil }
local inventoryState = { ctx = nil }
local ledgerState = { ctx = nil }
local registeredProcessorTypes = {}

local function GetTooltipDataType(key)
    if type(Enum) ~= "table" or type(Enum.TooltipDataType) ~= "table" then
        return nil
    end
    return Enum.TooltipDataType[key]
end

local function OnItemTooltipData(tooltip, data)
    local ctx = itemIDState.ctx
    if IsActiveCtx(ctx) then
        AddItemIDLine(ctx, tooltip, data)
    end
    local invCtx = inventoryState.ctx
    if IsActiveCtx(invCtx) then
        AddInventoryItemLines(invCtx, tooltip, data)
    end
    local marketCtx = ledgerState.ctx
    if IsActiveCtx(marketCtx) then
        AddLedgerItemLines(marketCtx, tooltip, data)
    end
    local auctionCtx = auctionPriceState.ctx
    if IsActiveCtx(auctionCtx) then
        AddAuctionPriceLines(auctionCtx, tooltip, data)
    end
    local infoCtx = itemInfoState.ctx
    if IsActiveCtx(infoCtx) then
        AddItemInfoLines(infoCtx, tooltip, data)
    end
    local colCtx = collectionsState.ctx
    if IsActiveCtx(colCtx) then
        AddCollectionLines(colCtx, tooltip, data)
    end
end

local function OnSpellTooltipData(tooltip, data)
    local ctx = itemIDState.ctx
    if IsActiveCtx(ctx) then
        AddSpellIDLine(ctx, tooltip, data)
    end
end

local function OnCurrencyTooltipData(tooltip, data)
    local ctx = inventoryState.ctx
    if IsActiveCtx(ctx) then
        AddCurrencyLines(ctx, tooltip, data)
    end
    local idCtx = currencyIDState.ctx
    if IsActiveCtx(idCtx) then
        AddCurrencyIDLine(idCtx, tooltip, data)
    end
end

local function OnUnitTooltipData(tooltip, data)
    local ctx = playerState.ctx
    if IsActiveCtx(ctx) then
        AddPlayerLines(ctx, tooltip, data)
    end
end

local function OnQuestTooltipData(tooltip, data)
    local ctx = questIDState.ctx
    if IsActiveCtx(ctx) then
        AddQuestIDLine(ctx, tooltip, data)
    end
end

local function OnAchievementTooltipData(tooltip, data)
    local ctx = achievementIDState.ctx
    if IsActiveCtx(ctx) then
        AddAchievementIDLine(ctx, tooltip, data)
    end
end

local function EnsureProcessorType(key, callback)
    if registeredProcessorTypes[key] then
        return true
    end
    local processor = TooltipDataProcessor
    if not processor or type(processor.AddTooltipPostCall) ~= "function" then
        return false
    end
    local dataType = GetTooltipDataType(key)
    if dataType == nil then
        return false
    end
    local ok = pcall(processor.AddTooltipPostCall, dataType, callback)
    if ok then
        registeredProcessorTypes[key] = true
        return true
    end
    return false
end

-- Tooltip at mouse ------------------------------------------------------------
local cursorState = { ctx = nil }

local function IsInCombatSafe(ctx)
    if ctx and type(ctx.IsCombat) == "function" then
        local ok, value = pcall(ctx.IsCombat, ctx)
        if ok then
            return value and true or false
        end
    end
    if type(InCombatLockdown) == "function" then
        local ok, value = pcall(InCombatLockdown)
        if ok then
            return value and true or false
        end
    end
    return false
end

local function IsUnitFrameOwner(owner)
    if not owner then
        return false
    end
    local okUnit, unit = pcall(function()
        return owner.unit
    end)
    if okUnit and unit ~= nil and not IsSecretValue(unit) then
        return true
    end
    if type(owner.GetAttribute) == "function" then
        local ok, value = pcall(owner.GetAttribute, owner, "unit")
        if ok and value ~= nil and not IsSecretValue(value) then
            return true
        end
    end
    return false
end

local function ApplyCursorAnchor(ctx, tooltip, owner)
    if not IsActiveCtx(ctx) then
        return
    end
    tooltip = tooltip or GameTooltip
    if not tooltip or tooltip == false or IsForbiddenFrame(tooltip) then
        return
    end
    if type(tooltip.ClearAllPoints) ~= "function" or type(tooltip.SetPoint) ~= "function" then
        return
    end

    local inCombat = IsInCombatSafe(ctx)
    local hideInCombat = GetOption(ctx, "hideInCombat", false) == true
    local modifierKey = GetOption(ctx, "modifierShowInCombat", "none") or "none"
    local modifierDown = modifierKey ~= "none" and IsModifierDown(modifierKey) or false
    if hideInCombat and inCombat and not modifierDown then
        if type(tooltip.Hide) == "function" then
            pcall(tooltip.Hide, tooltip)
        end
        return
    end
    if GetOption(ctx, "returnOnUnitFrame", false) == true and IsUnitFrameOwner(owner) then
        return
    end

    local noCombat = GetOption(ctx, "noCombat", true)
    if noCombat ~= false and inCombat then
        return
    end

    local anchor = GetOption(ctx, "anchor", "corner")
    local cursorX, cursorY = 0, 0
    if type(GetCursorPosition) == "function" then
        local ok, x, y = pcall(GetCursorPosition)
        if ok and type(x) == "number" and type(y) == "number"
            and not IsSecretValue(x) and not IsSecretValue(y) then
            cursorX, cursorY = x, y
        end
    end
    local scale = 1
    if UIParent and type(UIParent.GetEffectiveScale) == "function" then
        local ok, value = pcall(UIParent.GetEffectiveScale, UIParent)
        if ok and type(value) == "number" and value > 0 then
            scale = value
        end
    end
    local x, y = cursorX / scale, cursorY / scale
    local parent = UIParent or owner or tooltip
    pcall(function()
        tooltip:ClearAllPoints()
        if anchor == "cursor" then
            tooltip:SetPoint("CENTER", parent, "BOTTOMLEFT", x, y)
        elseif anchor == "cursorRight" then
            tooltip:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x + 18, y - 12)
        else
            tooltip:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x + 14, y + 14)
        end
    end)
end

-- Unit tooltip extras ----------------------------------------------------------
local unitInfoState = {
    ctx = nil,
    tooltips = setmetatable({}, { __mode = "k" }),
}
local unitInfoHooksInstalled = false

local function UnitExistsSafe(unit)
    if type(unit) ~= "string" or unit == "" or type(UnitExists) ~= "function" then
        return false
    end
    local ok, exists = pcall(UnitExists, unit)
    if not ok or exists ~= true or IsSecretValue(exists) then
        return false
    end
    return true
end

local function UnitIsUnitSafe(unit, other)
    if type(unit) ~= "string" or type(other) ~= "string" then
        return false
    end
    if type(UnitIsUnit) ~= "function" then
        return false
    end
    local ok, value = pcall(UnitIsUnit, unit, other)
    return ok and value == true and not IsSecretValue(value)
end

local function UnitNameSafe(unit)
    if type(unit) ~= "string" or unit == "" or type(UnitName) ~= "function" then
        return nil
    end
    local ok, name = pcall(UnitName, unit)
    if not ok then
        return nil
    end
    return ReadString(name)
end

local function UnitIsPlayerSafe(unit)
    if type(unit) ~= "string" or type(UnitIsPlayer) ~= "function" then
        return false
    end
    local ok, value = pcall(UnitIsPlayer, unit)
    return ok and value == true and not IsSecretValue(value)
end

local function UnitClassColorHex(unit)
    if type(UnitClass) ~= "function" then
        return nil
    end
    local results = { pcall(UnitClass, unit) }
    if not results[1] then
        return nil
    end
    local token = results[3]
    if type(token) ~= "string" or token == "" or IsSecretValue(token) then
        return nil
    end
    token = string.upper(token)
    local info = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
    if info then
        if type(info.colorStr) == "string" and #info.colorStr == 8 then
            return info.colorStr
        end
        local r = info.r or info[1]
        local g = info.g or info[2]
        local b = info.b or info[3]
        if type(r) == "number" and type(g) == "number" and type(b) == "number" then
            return string.format("ff%02x%02x%02x",
                math.floor(math.max(0, math.min(1, r)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, g)) * 255 + 0.5),
                math.floor(math.max(0, math.min(1, b)) * 255 + 0.5))
        end
    end
    if C_ClassColor and type(C_ClassColor.GetClassColor) == "function" then
        local ok, color = pcall(C_ClassColor.GetClassColor, token)
        if ok and type(color) == "table" then
            local r = color.r or color[1]
            local g = color.g or color[2]
            local b = color.b or color[3]
            if type(r) == "number" and type(g) == "number" and type(b) == "number" then
                return string.format("ff%02x%02x%02x",
                    math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
            end
        end
    end
    return nil
end

local function FormatUnitTargetText(unit)
    if not UnitExistsSafe(unit) then
        return nil
    end
    if UnitIsUnitSafe(unit, "player") then
        return "|cffff3333" .. ns.T("You", "你") .. "|r"
    end
    local name = UnitNameSafe(unit)
    if not name then
        return nil
    end
    if UnitIsPlayerSafe(unit) then
        local hex = UnitClassColorHex(unit)
        if hex then
            return "|c" .. hex .. name .. "|r"
        end
    end
    return name
end

local function GetTooltipUnitSafe(tooltip)
    if not tooltip or type(tooltip.GetUnit) ~= "function" then
        return nil
    end
    local ok, first, second = pcall(tooltip.GetUnit, tooltip)
    if not ok then
        return nil
    end
    local candidates = { second, first }
    for _, candidate in ipairs(candidates) do
        local unit = ReadString(candidate)
        if unit then
            if UnitExistsSafe(unit) then
                return unit
            end
        end
    end
    for _, candidate in ipairs(candidates) do
        local unit = ReadString(candidate)
        if unit then
            return unit
        end
    end
    return nil
end

local function GetTargetUnitToken(unit)
    if type(unit) ~= "string" or unit == "" then
        return nil
    end
    if unit == "player" then
        return "playertarget"
    elseif unit == "mouseover" then
        return "mouseovertarget"
    end
    return unit .. "target"
end

local function CountUnitsTargeting(unit)
    if type(unit) ~= "string" or unit == "" then
        return 0
    end
    local numMembers = 0
    if type(GetNumGroupMembers) == "function" then
        local ok, value = pcall(GetNumGroupMembers)
        if ok then
            numMembers = tonumber(value) or 0
        end
    end
    if numMembers <= 0 then
        return 0
    end
    local isRaid = false
    if type(IsInRaid) == "function" then
        local ok, value = pcall(IsInRaid)
        isRaid = ok and value == true and true or false
    end
    local prefix = isRaid and "raid" or "party"
    local count = 0
    for index = 1, math.min(numMembers, 40) do
        local token = prefix .. index
        if UnitExistsSafe(token) and not UnitIsUnitSafe(token, "player") then
            local targetToken = token .. "target"
            if UnitExistsSafe(targetToken) and UnitIsUnitSafe(targetToken, unit) then
                count = count + 1
            end
        end
    end
    return count
end

local function IsTooltipLinePresent(tooltip, line)
    if not line then
        return false
    end
    local name = tooltip.GetName and tooltip:GetName() or nil
    if not name or type(tooltip.NumLines) ~= "function" then
        return false
    end
    local ok, count = pcall(tooltip.NumLines, tooltip)
    if not ok then
        return false
    end
    for index = 1, tonumber(count) or 0 do
        if _G[name .. "TextLeft" .. index] == line then
            return true
        end
    end
    return false
end

local function GetLastTooltipLine(tooltip)
    local name = tooltip.GetName and tooltip:GetName() or nil
    if not name or type(tooltip.NumLines) ~= "function" then
        return nil
    end
    local ok, count = pcall(tooltip.NumLines, tooltip)
    if not ok then
        return nil
    end
    return _G[name .. "TextLeft" .. tostring(tonumber(count) or 0)]
end

local function SetOrAddTooltipLine(tooltip, line, text, r, g, b)
    if text == nil or text == "" then
        if line and IsTooltipLinePresent(tooltip, line) and line.SetText then
            pcall(line.SetText, line, nil)
        end
        return line
    end
    if line and IsTooltipLinePresent(tooltip, line) and line.SetText then
        pcall(line.SetText, line, text)
        return line
    end
    if type(tooltip.AddLine) == "function" then
        local ok = pcall(tooltip.AddLine, tooltip, text, r or 1, g or 1, b or 1)
        if ok then
            return GetLastTooltipLine(tooltip)
        end
    end
    return nil
end

local function RenderUnitInfo(ctx, tooltip)
    if not IsActiveCtx(ctx) then
        return
    end
    tooltip = tooltip or GameTooltip
    if not tooltip or tooltip ~= GameTooltip or IsForbiddenFrame(tooltip) then
        return
    end
    local state = unitInfoState.tooltips[tooltip]
    if not state then
        state = { lines = {}, sig = nil }
        unitInfoState.tooltips[tooltip] = state
    end
    local unit = GetTooltipUnitSafe(tooltip)
    if not unit then
        state.sig = nil
        state.lines.target = nil
        state.lines.targetedBy = nil
        return
    end

    local targetText = nil
    if GetOption(ctx, "target", true) ~= false then
        local targetUnit = GetTargetUnitToken(unit)
        if targetUnit and UnitExistsSafe(targetUnit) then
            local formatted = FormatUnitTargetText(targetUnit)
            if formatted then
                targetText = ns.T("Target: ", "目标：") .. formatted
            end
        end
    end
    local targetedByText = nil
    if GetOption(ctx, "targetedBy", true) ~= false then
        local count = CountUnitsTargeting(unit)
        if count > 0 then
            targetedByText = string.format(ns.T("Targeted by: %d", "被选中：%d 人"), count)
        end
    end
    local sig = tostring(unit) .. "|" .. tostring(targetText or "") .. "|" .. tostring(targetedByText or "")
    local linesPresent = true
    if targetText and not IsTooltipLinePresent(tooltip, state.lines.target) then
        linesPresent = false
    end
    if targetedByText and not IsTooltipLinePresent(tooltip, state.lines.targetedBy) then
        linesPresent = false
    end
    if state.sig == sig and linesPresent then
        return
    end

    state.lines.target = SetOrAddTooltipLine(tooltip, state.lines.target, targetText, 0.86, 0.86, 0.9)
    state.lines.targetedBy = SetOrAddTooltipLine(tooltip, state.lines.targetedBy, targetedByText, 0.86, 0.86, 0.9)
    state.sig = sig
    if targetText or targetedByText then
        RefreshTooltip(tooltip)
    end
end

local function EnsureUnitInfoHooks()
    if unitInfoHooksInstalled then
        return
    end
    if not GameTooltip or type(GameTooltip.HookScript) ~= "function" then
        return
    end
    unitInfoHooksInstalled = true
    GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
        local ctx = unitInfoState.ctx
        if ctx and IsActiveCtx(ctx) then
            RenderUnitInfo(ctx, tooltip)
        end
    end)
    GameTooltip:HookScript("OnTooltipCleared", function(tooltip)
        local state = unitInfoState.tooltips[tooltip]
        if state then
            state.sig = nil
            state.lines.target = nil
            state.lines.targetedBy = nil
        end
    end)
end

-- Hide instantly on fade ------------------------------------------------------
local noFadeState = { ctx = nil }
local fadeMethodHooked = false
local hidingTooltip = false

local function HideTooltipImmediately(tooltip)
    if hidingTooltip then
        return
    end
    tooltip = tooltip or GameTooltip
    if not tooltip or IsForbiddenFrame(tooltip) then
        return
    end
    if type(tooltip.Hide) ~= "function" then
        return
    end
    hidingTooltip = true
    pcall(tooltip.Hide, tooltip)
    hidingTooltip = false
end

local function EnsureFadeMethodHook()
    if fadeMethodHooked then
        return
    end
    if type(hooksecurefunc) ~= "function" then
        return
    end
    if not GameTooltip or type(GameTooltip.FadeOut) ~= "function" then
        return
    end
    fadeMethodHooked = true
    pcall(hooksecurefunc, GameTooltip, "FadeOut", function(tooltip)
        local ctx = noFadeState.ctx
        if ctx and IsActiveCtx(ctx) then
            HideTooltipImmediately(tooltip or GameTooltip)
        end
    end)
end

local function ClearItemIDState(ctx)
    if itemIDState.ctx == ctx then
        itemIDState.ctx = nil
    end
end

local function ClearInventoryState(ctx)
    if inventoryState.ctx == ctx then
        inventoryState.ctx = nil
    end
end

local function ClearLedgerState(ctx)
    if ledgerState.ctx == ctx then
        ledgerState.ctx = nil
    end
end

local function ClearAuctionPriceState(ctx)
    if auctionPriceState.ctx == ctx then
        auctionPriceState.ctx = nil
    end
end

local function ClearUnitInfoState(ctx)
    if unitInfoState.ctx == ctx then
        unitInfoState.ctx = nil
    end
end

if WarbandMateAPI and WarbandMateAPI.DefineModule then
    WarbandMateAPI:DefineModule({
        id = "tooltip",
        api = 1,
        title = ns.T("Tooltips", "提示信息"),
        description = ns.T("Adds item and spell details, market prices, warband inventory totals, unit targets, cursor anchoring and instant hiding to game tooltips.",
            "在游戏鼠标提示中显示物品与法术详情、市场行情、战团背包总数、单位目标，并提供光标定位与立即隐藏。"),
        category = "interface",
        group = "tooltip",
        order = 10,
        keywords = {
            "tooltip", "提示信息", "item", "spell", "id", "物品", "法术", "背包", "inventory",
            "cursor", "光标", "fade", "淡出", "unit", "目标", "market", "行情",
        },
        owns = { "GameTooltip" },
        features = {
            {
                id = "tooltip.itemid",
                name = ns.T("Item & Spell IDs", "物品与法术 ID"),
                description = ns.T("Append item and spell IDs plus optional icon, stack, expansion and link details to game tooltips.",
                    "在物品或法术的鼠标提示中追加 ID，以及可选的图标、堆叠、资料片与链接详情。"),
                default = false,
                order = 10,
                group = contentGroup,
                keywords = { "tooltip", "item", "spell", "id", "icon", "stack", "物品", "法术", "ID", "图标", "堆叠", "提示信息" },
                options = {
                    {
                        key = "spellID",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show spell ID", "显示法术 ID"),
                        description = ns.T("Append the spell ID to spell tooltips.", "在法术提示中追加法术 ID。"),
                    },
                    {
                        key = "iconID",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show icon ID", "显示图标 ID"),
                        description = ns.T("Append the item or spell icon ID.", "追加物品或法术的图标 ID。"),
                    },
                    {
                        key = "maxStack",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show max stack", "显示最大堆叠"),
                        description = ns.T("Append the maximum stack count of the item.", "追加物品的最大堆叠数量。"),
                    },
                    {
                        key = "expansion",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show expansion", "显示资料片"),
                        description = ns.T("Append the expansion that introduced the item.", "追加物品所属的资料片。"),
                    },
                    {
                        key = "bonusID",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show bonus ID", "显示加成 ID"),
                        description = ns.T("Append bonus IDs parsed from the item link.", "从物品链接中解析并追加加成 ID。"),
                    },
                    {
                        key = "gemID",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show gem ID", "显示宝石 ID"),
                        description = ns.T("Append gem IDs parsed from the item link.", "从物品链接中解析并追加宝石 ID。"),
                    },
                    {
                        key = "enhancementID",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show enhancement ID", "显示强化 ID"),
                        description = ns.T("Append the enhancement ID parsed from the item link.", "从物品链接中解析并追加强化 ID。"),
                    },
                    {
                        key = "itemIconInTitle",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show item icon in title", "在标题显示物品图标"),
                        description = ns.T("Prepend the item icon to the first tooltip line.", "在提示框第一行前显示物品图标。"),
                    },
                    {
                        key = "modifierShowAll",
                        type = "boolean",
                        default = false,
                        name = ns.T("Hold modifier to show all", "按住修饰键显示全部"),
                        description = ns.T("Hold Shift, Ctrl or Alt to temporarily show every detail option.", "按住 Shift、Ctrl 或 Alt 时临时显示全部详情选项。"),
                    },
                },
                activate = function(ctx)
                    itemIDState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            ClearItemIDState(ctx)
                        end)
                    end
                    local itemRegistered = EnsureProcessorType("Item", OnItemTooltipData)
                    local spellRegistered = EnsureProcessorType("Spell", OnSpellTooltipData)
                    if not itemRegistered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if itemIDState.ctx == ctx then
                                AddItemIDLine(ctx, tooltip, nil)
                            end
                        end)
                    end
                    if not spellRegistered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetSpell", function(tooltip)
                            if itemIDState.ctx == ctx then
                                AddSpellIDLine(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    ClearItemIDState(ctx)
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the tooltip callbacks.
                end,
            },
            {
                id = "tooltip.unitInfo",
                name = ns.T("Unit Target Info", "单位目标信息"),
                description = ns.T("Append the unit's target and how many group members are targeting it to unit tooltips.",
                    "在单位提示中追加该单位的目标以及正在选中它的队友人数。"),
                default = false,
                order = 15,
                group = contentGroup,
                keywords = { "tooltip", "unit", "target", "targeted by", "提示信息", "单位", "目标", "选中" },
                options = {
                    {
                        key = "target",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show target", "显示目标"),
                        description = ns.T("Append the unit's current target to the tooltip.", "在提示框中追加该单位当前的目标。"),
                    },
                    {
                        key = "targetedBy",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show targeted by", "显示被选中人数"),
                        description = ns.T("Append how many group members are targeting the unit.", "追加正在选中该单位的队友人数。"),
                    },
                },
                activate = function(ctx)
                    unitInfoState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            ClearUnitInfoState(ctx)
                        end)
                    end
                    EnsureUnitInfoHooks()
                    if type(ctx.NewTicker) == "function" then
                        ctx:NewTicker(0.2, function()
                            local current = unitInfoState.ctx
                            if current ~= ctx or not IsActiveCtx(ctx) then
                                return
                            end
                            if not GameTooltip or type(GameTooltip.IsShown) ~= "function" then
                                return
                            end
                            if GameTooltip:IsShown() then
                                RenderUnitInfo(ctx, GameTooltip)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    ClearUnitInfoState(ctx)
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the renderer.
                end,
            },
            {
                id = "tooltip.inventory",
                name = ns.T("Inventory Count", "背包数量"),
                description = ns.T("Show warband inventory totals in item tooltips when the items service is available.",
                    "在物品提示中显示战团背包总数（需要物品服务）。"),
                default = false,
                order = 20,
                group = contentGroup,
                keywords = { "tooltip", "inventory", "count", "bag", "背包", "数量", "货币", "currency", "提示信息" },
                requires = { { id = "items", min = 1, optional = true } },
                options = {
                    {
                        key = "showChars",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show per-character counts", "显示各角色数量"),
                        description = ns.T("List up to four characters holding the item under the warband total.",
                            "在战团总数下方列出最多四个持有该物品的角色。"),
                        keywords = { "character", "chars", "角色", "数量" },
                    },
                    {
                        key = "showGuilds",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show guild bank counts", "显示公会银行数量"),
                        description = ns.T("List up to four guild banks holding the item under the warband total.",
                            "在战团总数下方列出最多四个持有该物品的公会银行。"),
                        keywords = { "guild", "bank", "公会", "银行" },
                    },
                    {
                        key = "showCurrency",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show currency totals", "显示货币总数"),
                        description = ns.T("Include warband currency totals in currency tooltips when inventory counts are enabled.",
                            "启用背包数量后，在货币提示中同时显示战团货币总数。"),
                        keywords = { "currency", "货币", "total", "总数" },
                    },
                },
                activate = function(ctx)
                    inventoryState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            ClearInventoryState(ctx)
                        end)
                    end
                    local itemRegistered = EnsureProcessorType("Item", OnItemTooltipData)
                    EnsureProcessorType("Currency", OnCurrencyTooltipData)
                    if not itemRegistered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if inventoryState.ctx == ctx then
                                AddInventoryItemLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    ClearInventoryState(ctx)
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the tooltip callback.
                end,
            },
            {
                id = "tooltip.ledger",
                name = ns.T("Market Prices", "市场行情"),
                description = ns.T("Append recently recorded auction prices and sale rates from the Ledger to item tooltips.",
                    "在物品提示中追加收支账本记录到的最近拍卖价格与成交率。"),
                default = false,
                order = 25,
                group = contentGroup,
                requires = { { id = "ledger", min = 1, optional = true } },
                keywords = { "tooltip", "market", "price", "auction", "ledger", "提示信息", "行情", "价格", "拍卖行", "账本" },
                options = {
                    {
                        key = "lastSold",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show last sold price", "显示最近成交价"),
                        description = ns.T("Append the last recorded auction sale price per item.", "追加最近记录的拍卖成交单价。"),
                    },
                    {
                        key = "lastBought",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show last bought price", "显示最近买入价"),
                        description = ns.T("Append the last recorded auction purchase price per item.", "追加最近记录的拍卖买入单价。"),
                    },
                    {
                        key = "saleRate",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show sale rate", "显示成交率"),
                        description = ns.T("Append the recorded auction success rate.", "追加记录到的拍卖成交率。"),
                    },
                    {
                        key = "successes",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show sold count", "显示成交次数"),
                        description = ns.T("Append the recorded number of successful sales.", "追加记录到的成功成交次数。"),
                    },
                    {
                        key = "failures",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show failed count", "显示失败次数"),
                        description = ns.T("Append the recorded number of failed auctions.", "追加记录到的拍卖失败次数。"),
                    },
                    {
                        key = "soldStats",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show sold price range", "显示成交价区间"),
                        description = ns.T("Append minimum, maximum and mean recorded sale prices.", "追加记录到的最低、最高与平均成交价。"),
                    },
                    {
                        key = "boughtStats",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show bought price range", "显示买入价区间"),
                        description = ns.T("Append minimum, maximum and mean recorded purchase prices.", "追加记录到的最低、最高与平均买入价。"),
                    },
                },
                activate = function(ctx)
                    ledgerState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            ClearLedgerState(ctx)
                        end)
                    end
                    local itemRegistered = EnsureProcessorType("Item", OnItemTooltipData)
                    if not itemRegistered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if ledgerState.ctx == ctx then
                                AddLedgerItemLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    ClearLedgerState(ctx)
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the tooltip callback.
                end,
            },
            {
                id = "tooltip.market",
                name = ns.T("Auction Reference Price", "拍卖行参考价"),
                description = ns.T("Append cached Auction House reference prices from the shared prices service (Auctionator or manual scans) to item tooltips.",
                    "在物品提示中追加共享价格服务（Auctionator 或手动扫描）的拍卖行参考价。"),
                default = false,
                order = 27,
                group = contentGroup,
                requires = { { id = "prices", min = 1, optional = true } },
                keywords = { "tooltip", "market", "price", "auction", "auctionator", "提示信息", "拍卖行", "价格", "参考价" },
                options = {
                    {
                        key = "showAge",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show data age", "显示数据时效"),
                        description = ns.T("Append the age of the cached auction price when known.",
                            "在已知时追加缓存拍卖价格的数据时效。"),
                    },
                },
                activate = function(ctx)
                    auctionPriceState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            ClearAuctionPriceState(ctx)
                        end)
                    end
                    local itemRegistered = EnsureProcessorType("Item", OnItemTooltipData)
                    if not itemRegistered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if auctionPriceState.ctx == ctx then
                                AddAuctionPriceLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    ClearAuctionPriceState(ctx)
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the tooltip callback.
                end,
            },
            {
                id = "tooltip.cursor",
                name = ns.T("Mouse-Position Tooltips", "鼠标位置提示信息"),
                description = ns.T("Anchor game tooltips near the mouse pointer instead of the default corner.",
                    "将游戏鼠标提示锚定在指针附近，而不是默认位置。"),
                default = false,
                order = 30,
                group = placementGroup,
                keywords = { "tooltip", "cursor", "mouse", "anchor", "光标", "鼠标", "位置", "提示信息" },
                options = {
                    {
                        key = "anchor",
                        type = "select",
                        default = "corner",
                        name = ns.T("Anchor point", "锚点位置"),
                        description = ns.T("Choose where the tooltip sits relative to the mouse pointer.",
                            "选择提示框相对于鼠标指针的位置。"),
                        choices = {
                            { value = "corner", label = ns.T("Mouse corner", "鼠标角落") },
                            { value = "cursor", label = ns.T("Cursor center", "光标中心") },
                            { value = "cursorRight", label = ns.T("Right of cursor", "光标右侧") },
                        },
                    },
                    {
                        key = "noCombat",
                        type = "boolean",
                        default = true,
                        name = ns.T("Keep default anchor in combat", "战斗中保持默认位置"),
                        description = ns.T("Leave the Blizzard tooltip anchor unchanged during combat.",
                            "战斗状态下不修改暴雪默认的提示框位置。"),
                    },
                    {
                        key = "hideInCombat",
                        type = "boolean",
                        default = false,
                        name = ns.T("Hide tooltips in combat", "战斗中隐藏提示信息"),
                        description = ns.T("Hide mouse-position tooltips during combat unless the reveal modifier is held.",
                            "战斗期间隐藏鼠标位置提示，除非按住了允许显示的修饰键。"),
                    },
                    {
                        key = "modifierShowInCombat",
                        type = "select",
                        default = "none",
                        name = ns.T("Reveal modifier in combat", "战斗中显示修饰键"),
                        description = ns.T("Choose the modifier key that temporarily shows tooltips while hidden in combat.",
                            "选择在战斗中临时显示已隐藏提示框的修饰键。"),
                        choices = {
                            { value = "none", label = ns.T("None", "无") },
                            { value = "alt", label = ns.T("Alt", "Alt") },
                            { value = "ctrl", label = ns.T("Ctrl", "Ctrl") },
                            { value = "shift", label = ns.T("Shift", "Shift") },
                        },
                    },
                    {
                        key = "returnOnUnitFrame",
                        type = "boolean",
                        default = false,
                        name = ns.T("Default anchor on unit frames", "单位框架使用默认位置"),
                        description = ns.T("Keep the Blizzard default position for tooltips opened by unit frames.",
                            "由单位框架打开的提示框保持暴雪默认位置。"),
                    },
                },
                activate = function(ctx)
                    cursorState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if cursorState.ctx == ctx then
                                cursorState.ctx = nil
                            end
                        end)
                    end
                    if type(ctx.HookGlobal) == "function" then
                        ctx:HookGlobal("GameTooltip_SetDefaultAnchor", function(tooltip, owner)
                            if cursorState.ctx ~= ctx or not IsActiveCtx(ctx) then
                                return
                            end
                            ApplyCursorAnchor(ctx, tooltip, owner)
                        end)
                    end
                end,
                deactivate = function(ctx)
                    if cursorState.ctx == ctx then
                        cursorState.ctx = nil
                    end
                end,
                applyOption = function(ctx, key, value)
                    -- Options are read live in the anchor hook.
                end,
            },
            {
                id = "tooltip.nofade",
                name = ns.T("Hide Tooltips Instantly", "立即隐藏提示信息"),
                description = ns.T("Hide fading tooltips immediately instead of playing the fade-out animation.",
                    "在提示框淡出时立即隐藏，而不是播放淡出动画。"),
                default = false,
                order = 40,
                group = placementGroup,
                keywords = { "tooltip", "fade", "nofade", "hide", "淡出", "隐藏", "提示信息" },
                activate = function(ctx)
                    noFadeState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if noFadeState.ctx == ctx then
                                noFadeState.ctx = nil
                            end
                        end)
                    end
                    if type(GameTooltip_FadeOut) == "function" and type(ctx.HookGlobal) == "function" then
                        ctx:HookGlobal("GameTooltip_FadeOut", function(tooltip)
                            if noFadeState.ctx ~= ctx or not IsActiveCtx(ctx) then
                                return
                            end
                            HideTooltipImmediately(tooltip or GameTooltip)
                        end)
                    end
                    EnsureFadeMethodHook()
                end,
                deactivate = function(ctx)
                    if noFadeState.ctx == ctx then
                        noFadeState.ctx = nil
                    end
                end,
            },
            {
                id = "tooltip.itemInfo",
                name = ns.T("Item Level and Sell Price", "物品等级与售价"),
                description = ns.T("Show the item level and vendor sell price on item tooltips.", "在物品提示中显示物品等级与商人出售价格。"),
                default = false,
                order = 50,
                group = contentGroup,
                keywords = { "tooltip", "item level", "sell", "price", "提示信息", "物品等级", "售价" },
                options = {
                    {
                        key = "showIlvl",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show item level", "显示物品等级"),
                        description = ns.T("Display the item level line for equipment.", "为装备显示物品等级一行。"),
                    },
                    {
                        key = "showPrice",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show sell price", "显示出售价格"),
                        description = ns.T("Display how much a vendor pays for the item.", "显示商人收购该物品的价格。"),
                    },
                },
                activate = function(ctx)
                    itemInfoState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if itemInfoState.ctx == ctx then
                                itemInfoState.ctx = nil
                            end
                        end)
                    end
                    local registered = EnsureProcessorType("Item", OnItemTooltipData)
                    if not registered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if itemInfoState.ctx == ctx then
                                AddItemInfoLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    if itemInfoState.ctx == ctx then
                        itemInfoState.ctx = nil
                    end
                end,
                applyOption = function(ctx, key, value) end,
            },
            {
                id = "tooltip.collections",
                name = ns.T("Collection Status", "收藏状态"),
                description = ns.T("Mark mounts, pets and toys that are already collected on this account.", "标记已在本账号收集的坐骑、宠物与玩具。"),
                default = false,
                order = 55,
                group = contentGroup,
                keywords = { "tooltip", "collection", "mount", "pet", "toy", "提示信息", "收藏", "坐骑", "宠物", "玩具" },
                activate = function(ctx)
                    collectionsState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if collectionsState.ctx == ctx then
                                collectionsState.ctx = nil
                            end
                        end)
                    end
                    local registered = EnsureProcessorType("Item", OnItemTooltipData)
                    if not registered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetItem", function(tooltip)
                            if collectionsState.ctx == ctx then
                                AddCollectionLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    if collectionsState.ctx == ctx then
                        collectionsState.ctx = nil
                    end
                end,
            },
            {
                id = "tooltip.player",
                name = ns.T("Warband Member Info", "战团成员信息"),
                description = ns.T("Show stored level, item level, class and last zone for warband characters in unit tooltips.", "在单位提示中显示战团角色的等级、物品等级、职业与最近区域。"),
                default = false,
                order = 60,
                group = contentGroup,
                keywords = { "tooltip", "player", "warband", "roster", "提示信息", "玩家", "战团", "成员" },
                activate = function(ctx)
                    playerState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if playerState.ctx == ctx then
                                playerState.ctx = nil
                            end
                        end)
                    end
                    local registered = EnsureProcessorType("Unit", OnUnitTooltipData)
                    if not registered and GameTooltip and type(ctx.HookScript) == "function" then
                        ctx:HookScript(GameTooltip, "OnTooltipSetUnit", function(tooltip)
                            if playerState.ctx == ctx then
                                AddPlayerLines(ctx, tooltip, nil)
                            end
                        end)
                    end
                end,
                deactivate = function(ctx)
                    if playerState.ctx == ctx then
                        playerState.ctx = nil
                    end
                end,
            },
            {
                id = "tooltip.currencyID",
                name = ns.T("Currency ID", "货币 ID"),
                description = ns.T("Append the numeric currency ID to currency tooltips.", "在货币提示中追加数字货币 ID。"),
                default = false,
                order = 65,
                group = contentGroup,
                keywords = { "tooltip", "currency", "id", "提示信息", "货币", "ID" },
                activate = function(ctx)
                    currencyIDState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if currencyIDState.ctx == ctx then
                                currencyIDState.ctx = nil
                            end
                        end)
                    end
                    EnsureProcessorType("Currency", OnCurrencyTooltipData)
                end,
                deactivate = function(ctx)
                    if currencyIDState.ctx == ctx then
                        currencyIDState.ctx = nil
                    end
                end,
            },
            {
                id = "tooltip.questID",
                name = ns.T("Quest ID", "任务 ID"),
                description = ns.T("Append the numeric quest ID to quest tooltips.", "在任务提示中追加数字任务 ID。"),
                default = false,
                order = 70,
                group = contentGroup,
                keywords = { "tooltip", "quest", "id", "提示信息", "任务", "ID" },
                activate = function(ctx)
                    questIDState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if questIDState.ctx == ctx then
                                questIDState.ctx = nil
                            end
                        end)
                    end
                    EnsureProcessorType("Quest", OnQuestTooltipData)
                    EnsureProcessorType("QuestPartyProgress", OnQuestTooltipData)
                end,
                deactivate = function(ctx)
                    if questIDState.ctx == ctx then
                        questIDState.ctx = nil
                    end
                end,
            },
            {
                id = "tooltip.achievementID",
                name = ns.T("Achievement ID", "成就 ID"),
                description = ns.T("Append the numeric achievement ID to achievement tooltips.", "在成就提示中追加数字成就 ID。"),
                default = false,
                order = 75,
                group = contentGroup,
                keywords = { "tooltip", "achievement", "id", "提示信息", "成就", "ID" },
                activate = function(ctx)
                    achievementIDState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if achievementIDState.ctx == ctx then
                                achievementIDState.ctx = nil
                            end
                        end)
                    end
                    EnsureProcessorType("Achievement", OnAchievementTooltipData)
                end,
                deactivate = function(ctx)
                    if achievementIDState.ctx == ctx then
                        achievementIDState.ctx = nil
                    end
                end,
            },
        },
    })
end
