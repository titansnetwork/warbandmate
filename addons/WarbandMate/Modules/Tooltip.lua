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

local function GetRosterService()
    local service = ns.RosterService
    if type(service) == "table" then
        return service
    end
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, resolved = pcall(api.GetService, api, "roster")
    if ok and type(resolved) == "table" then
        return resolved
    end
    return nil
end

local function GetProfessionsService()
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "professions")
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
    local Data = ns.UI and ns.UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return nil
    end
    local profile = Data.ItemProfile(linkOrID, { detailedLevel = false })
    if not profile or not profile.resolved then
        return nil
    end
    return {
        name = profile.name,
        link = profile.link,
        quality = profile.quality,
        maxStack = profile.maxStack,
        icon = profile.icon,
        expacID = profile.expansionID,
    }
end

local function GetItemIconIDSafe(linkOrID)
    if not linkOrID then
        return nil
    end
    local Data = ns.UI and ns.UI.Data
    if Data and type(Data.ItemProfile) == "function" then
        local ok, profile = pcall(Data.ItemProfile, linkOrID, { detailedLevel = false })
        if ok and type(profile) == "table" then
            local icon = profile.icon
            if (profile.resolved == true or type(profile.name) == "string")
                and (type(icon) == "number" and icon > 0 or type(icon) == "string"
                    and icon ~= "" and icon ~= "Interface\\Icons\\INV_Misc_QuestionMark")
            then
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
            local Data = ns.UI and ns.UI.Data
            local expacName = Data and type(Data.ExpansionName) == "function"
                and Data.ExpansionName(expacID) or ns.T("Unknown expansion", "未知资料片")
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

local function GetRecipeClassID()
    local enum = rawget(_G, "Enum")
    local class = type(enum) == "table" and type(enum.ItemClass) == "table"
        and enum.ItemClass.Recipe or nil
    return tonumber(class) or 9
end

local function AddRecipeKnowledgeLine(ctx, tooltip, itemID, added)
    if GetOption(ctx, "showRecipeStatus", false) ~= true then
        return
    end
    local Data = ns.UI and ns.UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return
    end
    local okProfile, profile = pcall(Data.ItemProfile, itemID, {
        cachedOnly = true,
        detailedLevel = false,
    })
    if not okProfile or type(profile) ~= "table"
        or tonumber(profile.classID) ~= GetRecipeClassID()
    then
        return
    end
    local itemAPI = rawget(_G, "C_Item")
    if type(itemAPI) ~= "table" or type(itemAPI.GetItemSpell) ~= "function" then
        return
    end
    local okSpell, _, spellID = pcall(itemAPI.GetItemSpell, itemID)
    spellID = okSpell and tonumber(spellID) or nil
    if not spellID or spellID <= 0 then
        return
    end
    local professions = GetProfessionsService()
    if not professions or type(professions.GetRecipeKnowledge) ~= "function" then
        return
    end
    local okKnowledge, knowledge = pcall(professions.GetRecipeKnowledge,
        professions, spellID)
    if not okKnowledge or type(knowledge) ~= "table" then
        return
    end
    local names = {}
    for _, char in ipairs(knowledge.chars or {}) do
        if #names >= 3 then
            break
        end
        if type(char) == "table" then
            local name = ReadString(char.charName or char.charKey)
            if name then
                local realm = ReadString(char.charRealm)
                if realm and not name:find("-", 1, true) then
                    name = name .. "-" .. realm
                end
                names[#names + 1] = name
            end
        end
    end
    local text
    if knowledge.known == true then
        local suffix = #names > 0 and (" (" .. table.concat(names, ", ") .. ")") or ""
        text = string.format(ns.T("Recipe status: learned%s", "配方状态：已学%s"), suffix)
    else
        text = ns.T("Recipe status: not learned yet", "配方状态：尚未学习")
    end
    local r, g, b = 0.4, 0.9, 0.4
    if knowledge.known ~= true then
        r, g, b = 1, 0.74, 0.36
    end
    if AddTooltipLine(tooltip, text, r, g, b) then
        added[#added + 1] = text
    end
end

local function AddRecipeSourceLines(ctx, tooltip, itemID, added)
    if GetOption(ctx, "showRecipes", false) ~= true then
        return
    end
    local professions = GetProfessionsService()
    if not professions or type(professions.GetRecipeUses) ~= "function" then
        return
    end
    local ok, uses = pcall(professions.GetRecipeUses, professions, itemID)
    if not ok or type(uses) ~= "table" then
        return
    end
    local shown = 0
    for _, use in ipairs(uses) do
        if shown >= 3 then
            break
        end
        if type(use) == "table" then
            local professionName = ReadString(use.profession or use.profName or use.profId)
            local recipeName = ReadString(use.name or use.recipeName)
            if professionName and recipeName then
                local names = {}
                for _, char in ipairs(use.chars or {}) do
                    if #names >= 3 then
                        break
                    end
                    if type(char) == "table" then
                        local charName = ReadString(char.charName or char.name or char.charKey)
                        if charName then
                            local realm = ReadString(char.charRealm or char.realm)
                            if realm and not charName:find("-", 1, true) then
                                charName = charName .. "-" .. realm
                            end
                            names[#names + 1] = charName
                        end
                    end
                end
                local line = string.format(ns.T("Recipe: %s · %s", "配方：%s · %s"),
                    professionName, recipeName)
                if #names > 0 then
                    line = line .. " (" .. table.concat(names, ", ") .. ")"
                end
                if AddTooltipLine(tooltip, line, 0.82, 0.68, 0.48) then
                    added[#added + 1] = line
                    shown = shown + 1
                end
            end
        end
    end
end

local function ListLimit(ctx)
    local value = tonumber(GetOption(ctx, "listLimit", 4)) or 4
    value = math.floor(value)
    if value < 4 then
        return 4
    elseif value > 12 then
        return 12
    end
    return value
end

local function AddStorageItemLines(ctx, tooltip, itemID, limit, added)
    local items = GetItemsService()
    if not items then
        return
    end
    local row, total = GetItemCounts(items, itemID)
    if total == nil then
        return
    end
    local current = FindCurrentCharacterCount(row)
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
    if GetOption(ctx, "showBreakdown", false) == true and type(row) == "table" then
        local kinds = {
            { "bags", ns.T("Bags", "背包") },
            { "bank", ns.T("Bank", "角色银行") },
            { "warband", ns.T("Warband bank", "战团银行") },
            { "reagent", ns.T("Reagent bag", "材料包") },
            { "equipped", ns.T("Equipped", "已装备") },
            { "mail", ns.T("Mail", "邮件") },
            { "auctions", ns.T("Auctions", "拍卖行") },
            { "guild", ns.T("Guild bank", "公会银行") },
            { "void", ns.T("Void storage", "虚空仓库") },
        }
        local parts = {}
        for _, kind in ipairs(kinds) do
            local count = ReadNumber(row[kind[1]])
            if count and count > 0 then
                parts[#parts + 1] = string.format("%s %d", kind[2], math.floor(count + 0.5))
            end
        end
        if #parts > 0 then
            local breakdown = string.format("%s: %s",
                ns.T("Storage breakdown", "存储拆分"), table.concat(parts, " · "))
            if AddTooltipLine(tooltip, breakdown, 0.62, 0.82, 0.88) then
                added[#added + 1] = breakdown
            end
        end
    end
    if GetOption(ctx, "showChars", false) == true and type(row) == "table" and type(row.chars) == "table" then
        local shown = 0
        for _, char in ipairs(row.chars) do
            if shown >= limit then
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
            if shown >= limit then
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
                if GetOption(ctx, "showGuildTabs", false) == true
                    and type(guild.tabs) == "table" and #guild.tabs > 0
                then
                    local tabParts = {}
                    for index, tab in ipairs(guild.tabs) do
                        if index > 3 then
                            tabParts[#tabParts + 1] = string.format(
                                ns.T("+%d tabs", "另有 %d 个页签"), #guild.tabs - 3)
                            break
                        end
                        local tabCount = type(tab) == "table" and ReadNumber(tab.count) or nil
                        if tabCount and tabCount > 0 then
                            local tabIndex = type(tab) == "table" and tonumber(tab.index) or index
                            local tabName = type(tab) == "table" and ReadString(tab.name) or nil
                            if not tabName then
                                tabName = string.format(ns.T("Tab %d", "页签 %d"),
                                    tabIndex or index)
                            end
                            tabParts[#tabParts + 1] = string.format("%s %d", tabName,
                                math.floor(tabCount + 0.5))
                        end
                    end
                    if #tabParts > 0 then
                        line = line .. " (" .. table.concat(tabParts, ", ") .. ")"
                    end
                end
                if AddTooltipLine(tooltip, line, 0.75, 0.72, 0.55) then
                    added[#added + 1] = line
                    shown = shown + 1
                end
            end
        end
    end
end

local function AddInventoryItemLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local itemID = ResolveItemID(tooltip, data)
    if not itemID then
        return
    end
    local limit = ListLimit(ctx)
    local added = {}
    AddStorageItemLines(ctx, tooltip, itemID, limit, added)
    if GetOption(ctx, "showBankAlts", false) == true then
        local roster = GetRosterService()
        local entries = roster and type(roster.GetEntries) == "function"
            and select(2, pcall(roster.GetEntries, roster)) or nil
        if type(entries) == "table" then
            local parts = {}
            for _, entry in ipairs(entries) do
                if #parts >= limit then
                    break
                end
                local bankTags = type(entry) == "table" and type(entry.bankTypes) == "table"
                    and entry.bankTypes or nil
                local name = type(entry) == "table" and ReadString(entry.name) or nil
                if bankTags and #bankTags > 0 and name then
                    local realm = ReadString(entry.realm)
                    if realm and not name:find("-", 1, true) then
                        name = name .. "-" .. realm
                    end
                    parts[#parts + 1] = string.format("%s [%s]", name, table.concat(bankTags, ", "))
                end
            end
            if #parts > 0 then
                local text = string.format(ns.T("Storage characters: %s", "仓库角色：%s"),
                    table.concat(parts, " · "))
                if AddTooltipLine(tooltip, text, 0.72, 0.78, 0.92) then
                    added[#added + 1] = text
                end
            end
        end
    end
    if GetOption(ctx, "showHearthstones", false) == true and itemID == 6948 then
        local roster = GetRosterService()
        local entries = roster and type(roster.GetEntries) == "function"
            and select(2, pcall(roster.GetEntries, roster)) or nil
        if type(entries) == "table" then
            local parts = {}
            local recorded = 0
            for _, entry in ipairs(entries) do
                if type(entry) == "table" then
                    local binding = ReadString(entry.hearthstone)
                    local name = ReadString(entry.name)
                    if binding and name then
                        recorded = recorded + 1
                        if #parts < limit then
                            local realm = ReadString(entry.realm)
                            if realm and not name:find("-", 1, true) then
                                name = name .. "-" .. realm
                            end
                            parts[#parts + 1] = string.format("%s: %s", name, binding)
                        end
                    end
                end
            end
            if recorded > 0 and #parts > 0 then
                local text = string.format(
                    ns.T("Hearthstone bindings (%d): %s", "炉石绑定（%d）：%s"),
                    recorded, table.concat(parts, " · "))
                if AddTooltipLine(tooltip, text, 0.62, 0.82, 0.92) then
                    added[#added + 1] = text
                end
            end
        end
    end
    AddRecipeKnowledgeLine(ctx, tooltip, itemID, added)
    AddRecipeSourceLines(ctx, tooltip, itemID, added)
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
local collectionsState = { ctx = nil, catalyzeLines = setmetatable({}, { __mode = "k" }) }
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
    return tostring(copper)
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
    local Data = ns.UI and ns.UI.Data
    if not Data or type(Data.ItemProfile) ~= "function" then
        return nil, nil
    end
    local profile = Data.ItemProfile(linkOrID, { detailedLevel = true })
    return profile.displayItemLevel, profile.sellPrice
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
    local parts = {}
    if GetOption(ctx, "showIlvl", true) ~= false and itemLevel then
        parts[#parts + 1] = string.format(ns.T("Item level %d", "物品等级 %d"),
            math.floor(itemLevel + 0.5))
    end
    if GetOption(ctx, "showPrice", true) ~= false and sellPrice and sellPrice > 0 then
        local money = FormatMoneyText(sellPrice)
        if money then
            parts[#parts + 1] = string.format(ns.T("Sell price %s", "出售价格 %s"), money)
        end
    end
    if #parts > 0 then
        local text = table.concat(parts, " · ")
        if AddTooltipLine(tooltip, text, 0.68, 0.82, 0.96) then
            RefreshTooltip(tooltip)
        end
    end
end

local function ResolveCollectionTarget(tooltip, data)
    if type(data) == "table" then
        local link = data.hyperlink or data.link or data.itemLink
        if type(link) == "string" and link ~= "" then
            return link
        end
        local id = ReadID(data.itemID or data.id or data.itemId)
        if id then
            return id
        end
    end
    if tooltip and type(tooltip.GetItem) == "function" then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return ResolveItemID(tooltip, data)
end

local function AddCollectionLines(ctx, tooltip, data)
    if not IsActiveCtx(ctx) then
        return
    end
    local UI = ns.UI
    local status = UI and UI.CollectionStatus
    if not status or type(status.Resolve) ~= "function" or type(status.GetTooltipLines) ~= "function" then
        return
    end
    local target = ResolveCollectionTarget(tooltip, data)
    if not target then
        return
    end
    local location = type(data) == "table" and (data.location or data.itemLocation) or nil
    local state
    local utility = UI and UI.ItemUtility
    if utility and type(utility.Evaluate) == "function" then
        local okUtility, result = pcall(utility.Evaluate, target, {
            location = location,
            source = "tooltip",
        })
        if okUtility and type(result) == "table" and type(result.collection) == "table" then
            state = result.collection
        end
    end
    if not state then
        local ok, resolved = pcall(status.Resolve, target, { location = location })
        if ok and resolved then
            state = resolved
        end
    end
    if not state then
        return
    end
    local lines = status.GetTooltipLines(state, {
        showTransmog = GetOption(ctx, "transmog", true) ~= false,
        showBindType = GetOption(ctx, "bindType", true) ~= false,
        -- Catalyze readiness needs an ItemLocation and is added once from the
        -- guarded SetBagItem / SetInventoryItem post-hooks instead.
        showCatalyze = false,
    })
    local added = false
    for _, line in ipairs(lines or {}) do
        local text = line.text
        if type(text) ~= "string" or text == "" then
            text = nil
        end
        if text then
            if type(line.icon) == "string" and line.icon ~= "" then
                text = "|T" .. line.icon .. ":12:12:0:0|t " .. text
            end
            if AddTooltipLine(tooltip, text, line.r, line.g, line.b) then
                added = true
            end
        end
    end
    if added then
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

local collectionCatalyzeHooksInstalled = false

local function AddCatalyzedLine(ctx, tooltip, location)
    if not IsActiveCtx(ctx) or GetOption(ctx, "catalyze", true) == false then
        return
    end
    local UI = ns.UI
    local status = UI and UI.CollectionStatus
    if not status or type(status.CanCatalyze) ~= "function" or not status.CanCatalyze(location) then
        return
    end
    local existing = collectionsState.catalyzeLines[tooltip]
    local line = SetOrAddTooltipLine(tooltip, existing,
        ns.T("Can be catalyzed", "可催化"), 1.0, 0.82, 0.35)
    if line then
        collectionsState.catalyzeLines[tooltip] = line
        RefreshTooltip(tooltip)
    end
end

local function EnsureCollectionCatalyzeHooks()
    if collectionCatalyzeHooksInstalled then
        return
    end
    if not GameTooltip or type(hooksecurefunc) ~= "function" then
        return
    end
    collectionCatalyzeHooksInstalled = true
    if type(GameTooltip.SetBagItem) == "function" then
        pcall(hooksecurefunc, GameTooltip, "SetBagItem", function(tooltip, bag, slot)
            local activeCtx = collectionsState.ctx
            if not IsActiveCtx(activeCtx) then
                return
            end
            local locAPI = _G.ItemLocation
            if not locAPI or type(locAPI.CreateFromBagAndSlot) ~= "function" then
                return
            end
            local ok, location = pcall(locAPI.CreateFromBagAndSlot, locAPI, bag, slot)
            if ok and location then
                AddCatalyzedLine(activeCtx, tooltip, location)
            end
        end)
    end
    if type(GameTooltip.SetInventoryItem) == "function" then
        pcall(hooksecurefunc, GameTooltip, "SetInventoryItem", function(tooltip, unit, slot)
            local activeCtx = collectionsState.ctx
            if not IsActiveCtx(activeCtx) then
                return
            end
            local locAPI = _G.ItemLocation
            if not locAPI or type(locAPI.CreateFromEquipmentSlot) ~= "function" then
                return
            end
            local ok, location = pcall(locAPI.CreateFromEquipmentSlot, locAPI, slot)
            if ok and location then
                AddCatalyzedLine(activeCtx, tooltip, location)
            end
        end)
    end
    if type(GameTooltip.HookScript) == "function" then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", function(tooltip)
            collectionsState.catalyzeLines[tooltip] = nil
        end)
    end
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
        description = ns.T("Adds item and spell details, price information, warband inventory totals, unit targets, cursor anchoring and instant hiding to game tooltips.",
            "在游戏鼠标提示中显示物品与法术详情、价格信息、战团背包总数、单位目标，并提供光标定位与立即隐藏。"),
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
                        key = "showBreakdown",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show storage breakdown", "显示存储拆分"),
                        description = ns.T("List how many copies are in bags, bank, warband bank, reagent bag, equipped, mail, auctions, guild bank and void storage.",
                            "列出物品在背包、角色银行、战团银行、材料包、已装备、邮件、拍卖行、公会银行与虚空仓库中的数量。"),
                        keywords = { "storage", "breakdown", "bank", "mail", "auction", "存储", "拆分", "银行", "邮件", "拍卖行" },
                    },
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
                        key = "showGuildTabs",
                        type = "boolean",
                        default = false,
                        parent = "tooltip.inventory",
                        dependsOn = "showGuilds",
                        name = ns.T("Show guild bank tabs", "显示公会银行页签"),
                        description = ns.T(
                            "Append per-tab quantities to each guild bank line, listing up to three tabs.",
                            "在每条公会银行数量后追加各页签数量，最多列出三个页签。"),
                        keywords = { "guild", "bank", "tab", "公会", "银行", "页签" },
                    },
                    {
                        key = "showBankAlts",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show storage characters", "显示仓库角色"),
                        description = ns.T("List up to four characters tagged with bank markers under the inventory total.", "在背包总数下方列出最多四个带银行标记的角色。"),
                        keywords = { "bank", "alt", "storage", "仓库", "银行", "角色", "小号" },
                    },
                    {
                        key = "showHearthstones",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show hearthstone bindings", "显示炉石绑定"),
                        description = ns.T(
                            "When hovering a Hearthstone, list how many characters have a recorded binding and up to four binding locations.",
                            "悬停炉石时，列出已记录绑定位置的角色数量及最多四个绑定地点。"),
                        keywords = { "hearthstone", "bind", "home", "炉石", "绑定", "位置", "角色" },
                    },
                    {
                        key = "listLimit",
                        type = "select",
                        default = "4",
                        name = ns.T("Detail lines per section", "每组明细条数"),
                        description = ns.T(
                            "Maximum characters, guild banks or storage characters listed under the inventory total (4–12).",
                            "背包总数下方每个分组最多列出的角色、公会银行或仓库角色数量（4–12）。"),
                        choices = {
                            { value = "4", label = ns.T("4 lines", "4 条") },
                            { value = "8", label = ns.T("8 lines", "8 条") },
                            { value = "12", label = ns.T("12 lines", "12 条") },
                        },
                        keywords = { "limit", "lines", "characters", "guild", "条数", "限制", "角色", "公会" },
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
                    {
                        key = "showRecipes",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show recipe sources", "显示配方归属"),
                        description = ns.T("List crafting professions, recipes and learned characters for the hovered item from profession scans.",
                            "根据打开专业窗口时扫描的数据，列出可制作该物品的专业、配方与已学角色。"),
                        keywords = { "recipe", "craft", "profession", "source", "配方", "专业", "来源", "制造", "归属" },
                    },
                    {
                        key = "showRecipeStatus",
                        type = "boolean",
                        default = false,
                        name = ns.T("Show recipe learned status", "显示配方学习状态"),
                        description = ns.T(
                            "When hovering a recipe item, show whether it is learned by any character and up to three learners from profession scans.",
                            "悬停配方物品时，根据专业扫描数据显示是否已有角色学会及最多三个已学角色。"),
                        keywords = { "recipe", "learn", "known", "status", "配方", "学习", "已学", "状态" },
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
                name = ns.T("Ledger Sale Prices", "账本成交价"),
                description = ns.T("Append recently recorded auction prices and sale rates from your Ledger to item tooltips.",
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
                description = ns.T("Append cached Auction House reference prices from the shared prices service (Auctionator, scans or manual entries) to item tooltips.",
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
                        parent = "tooltip.cursor",
                        dependsOn = "hideInCombat",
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
                name = ns.T("Item Level and Sell Price", "物品等级与出售价格"),
                description = ns.T("Show the item level and sell price on item tooltips.",
                    "在物品提示中显示物品等级与出售价格。"),
                default = false,
                order = 50,
                group = contentGroup,
                keywords = { "tooltip", "item level", "sell", "price", "提示信息", "物品等级", "出售价格" },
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
                name = ns.T("Collection & Appearance Status", "收藏与幻化状态"),
                description = ns.T("Append learned transmog appearance state, bind type, mount/pet/toy/decor collection status and catalyze reminders to item tooltips.",
                    "在物品提示中追加幻化外观学习状态、绑定类型、坐骑/宠物/玩具/装饰收集状态与可催化提醒。"),
                default = false,
                order = 55,
                group = contentGroup,
                keywords = { "tooltip", "collection", "mount", "pet", "toy", "transmog", "appearance", "bind", "catalyze",
                    "提示信息", "收藏", "坐骑", "宠物", "玩具", "幻化", "外观", "绑定", "催化" },
                options = {
                    {
                        key = "transmog",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show transmog appearance status", "显示幻化外观状态"),
                        description = ns.T("Show whether the item's appearance is learned, learned from another item, unusable by this character or not transmoggable.",
                            "显示该物品的幻化外观是否已学会、来自其他物品、当前角色无法使用或无法幻化。"),
                        keywords = { "transmog", "appearance", "learned", "幻化", "外观", "学会" },
                    },
                    {
                        key = "bindType",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show bind type", "显示绑定类型"),
                        description = ns.T("Show soulbound, bind on equip or warbound bind type with its color.",
                            "用对应颜色显示灵魂绑定、装备后绑定或战团绑定。"),
                        keywords = { "bind", "boe", "warbound", "soulbound", "绑定", "装备后绑定", "战团绑定", "灵魂绑定" },
                    },
                    {
                        key = "catalyze",
                        type = "boolean",
                        default = true,
                        name = ns.T("Show catalyze reminder", "显示可催化提醒"),
                        description = ns.T("Mark items that can currently be catalyzed for this character.",
                            "标记当前角色可以使用催化转化的物品。"),
                        keywords = { "catalyze", "convert", "催化", "转化" },
                    },
                },
                activate = function(ctx)
                    collectionsState.ctx = ctx
                    if type(ctx.AddCleanup) == "function" then
                        ctx:AddCleanup(function()
                            if collectionsState.ctx == ctx then
                                collectionsState.ctx = nil
                            end
                        end)
                    end
                    EnsureCollectionCatalyzeHooks()
                    local status = ns.UI and ns.UI.CollectionStatus
                    if status and type(status.Invalidate) == "function" then
                        for _, event in ipairs({
                            "TRANSMOG_COLLECTION_SOURCE_ADDED",
                            "TRANSMOG_COLLECTION_SOURCE_REMOVED",
                            "TRANSMOG_COLLECTION_UPDATED",
                            "TRANSMOG_COLLECTION_UPDATE",
                            "TRANSMOG_CATEGORY_UPDATE",
                            "TRANSMOG_SET_COLLECTION_UPDATE",
                            "NEW_MOUNT_ADDED",
                            "NEW_TOY_ADDED",
                            "NEW_PET_ADDED",
                            "PET_JOURNAL_LIST_UPDATE",
                            "HOUSE_DECOR_ADDED_TO_CHEST",
                            "GARRISON_HIDE_LANDING_PAGE",
                            "ITEM_DATA_LOAD_RESULT",
                        }) do
                            ctx:RegisterEvent(event, function()
                                pcall(status.Invalidate)
                            end)
                        end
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
                order = 11,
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
                order = 12,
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
                order = 13,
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
