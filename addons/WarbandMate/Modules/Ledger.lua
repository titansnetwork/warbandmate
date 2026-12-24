local addonName, ns = ...

local MAX_ENTRIES_DEFAULT = 2000
local MAX_ENTRIES_MIN = 500
local MAX_ENTRIES_MAX = 5000

local KIND_LABELS = {
    ah_sale = { en = "Auction sale", zh = "拍卖成交" },
    ah_buy = { en = "Auction purchase", zh = "拍卖买入" },
    ah_posting = { en = "Auction listing", zh = "拍卖寄售" },
    ah_fail = { en = "Auction failed", zh = "拍卖失败" },
    token = { en = "WoW Token", zh = "时光徽章" },
    vendor_sell = { en = "Vendor sale", zh = "商人出售" },
    vendor_buy = { en = "Vendor purchase", zh = "商人购买" },
    repair = { en = "Repair", zh = "装备修理" },
    taxi = { en = "Flight", zh = "飞行交通" },
    training = { en = "Training", zh = "训练费用" },
    tradingpost = { en = "Trading Post", zh = "贸易站" },
    mail_sent = { en = "Mail sent", zh = "邮件发送" },
    mail_recv = { en = "Mail received", zh = "邮件收取" },
    trade = { en = "Trade", zh = "玩家交易" },
    craft_place = { en = "Order placed", zh = "制作订单下单" },
    craft_fulfill = { en = "Order fulfilled", zh = "制作订单完成" },
    craft_mail = { en = "Order mail", zh = "制作订单邮件" },
    quest = { en = "Quest", zh = "任务奖励" },
    loot = { en = "Loot", zh = "拾取物品" },
    mission = { en = "Mission", zh = "任务台" },
}

local SUB_LABELS = {
    expired = { en = "Expired", zh = "已过期" },
    cancelled = { en = "Cancelled", zh = "已取消" },
    purchase = { en = "Purchase", zh = "购买" },
    refund = { en = "Refund", zh = "退款" },
    fulfilled = { en = "Fulfilled", zh = "已完成" },
    rejected = { en = "Rejected", zh = "已拒绝" },
    gm = { en = "Game Master", zh = "游戏管理员" },
    invalid = { en = "Unavailable", zh = "不可用" },
}

local CATEGORY_KINDS = {
    auction = { ah_sale = true, ah_buy = true, ah_posting = true, ah_fail = true, token = true },
    vendors = { vendor_sell = true, vendor_buy = true, repair = true, taxi = true, training = true, tradingpost = true },
    records = {
        mail_sent = true, mail_recv = true, trade = true,
        craft_place = true, craft_fulfill = true, craft_mail = true,
        quest = true, loot = true, mission = true,
    },
}

local MONITOR_FEATURE_IDS = {
    "ledger.monitor.auction",
    "ledger.monitor.vendor",
    "ledger.monitor.crafting",
    "ledger.monitor.quest",
    "ledger.monitor.loot",
    "ledger.monitor.mail",
    "ledger.monitor.trade",
    "ledger.monitor.mission",
}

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

local function SafeString(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    return value
end

local function CleanText(value, maxLength)
    if type(value) == "number" then
        local number = ReadNumber(value)
        if not number then
            return nil
        end
        value = tostring(number)
    end
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if IsSecretValue(value) then
        return nil
    end
    local ok, cleaned = pcall(function()
        local text = value:gsub("[%c]+", " ")
        text = text:gsub("^%s+", ""):gsub("%s+$", "")
        if maxLength and #text > maxLength then
            text = text:sub(1, maxLength)
        end
        return text
    end)
    if ok and type(cleaned) == "string" and cleaned ~= "" then
        return cleaned
    end
    return nil
end

local function Now()
    if type(GetServerTime) == "function" then
        local ok, value = pcall(GetServerTime)
        if ok and ReadNumber(tonumber(value)) then
            return tonumber(value)
        end
    end
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and ReadNumber(tonumber(value)) then
            return tonumber(value)
        end
    end
    return 0
end

local function GetModule()
    if ns.Registry and type(ns.Registry.GetModule) == "function" then
        return ns.Registry:GetModule("ledger")
    end
    return nil
end

local function GetData()
    local db = ns.db
    if type(db) ~= "table" then
        return nil
    end
    db.modules = db.modules or {}
    local slice = db.modules.ledger
    if type(slice) ~= "table" then
        slice = {}
        db.modules.ledger = slice
    end
    if type(slice.data) ~= "table" then
        slice.data = {}
    end
    local data = slice.data
    data.version = 1
    if type(data.entries) ~= "table" then
        data.entries = {}
    end
    if type(data.market) ~= "table" then
        data.market = {}
    end
    return data
end

local function GetSettingValue(key, default)
    local module = GetModule()
    local settings = module and module.settings or nil
    if type(settings) ~= "table" then
        return default
    end
    local values = settings.values
    if type(values) ~= "table" then
        return default
    end
    local value = values[key]
    if value == nil then
        return default
    end
    return value
end

local function GetMaxEntries()
    local value = tonumber(GetSettingValue("ledger.maxEntries", MAX_ENTRIES_DEFAULT))
    if not value then
        value = MAX_ENTRIES_DEFAULT
    end
    value = math.floor(value)
    if value < MAX_ENTRIES_MIN then
        value = MAX_ENTRIES_MIN
    elseif value > MAX_ENTRIES_MAX then
        value = MAX_ENTRIES_MAX
    end
    return value
end

local function ShouldIgnoreTransfers()
    return GetSettingValue("ledger.ignoreTransfers", true) ~= false
end

local function ItemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local id = link:match("item:(%d+)")
    if not id then
        return nil
    end
    return tonumber(id)
end

local function NormalizeRealm(realm)
    if type(realm) == "string" and realm ~= "" then
        local ok, normalized = pcall(ns.RealmNormalized, ns, realm)
        if ok and type(normalized) == "string" and normalized ~= "" then
            return normalized
        end
        return realm
    end
    local key = ns:CurrentCharacterKey()
    if type(key) == "string" then
        local _, currentRealm = key:match("^(.-)%-(.+)$")
        if type(currentRealm) == "string" and currentRealm ~= "" then
            return currentRealm
        end
    end
    if type(GetRealmName) == "function" then
        local ok, name = pcall(GetRealmName)
        if ok and type(name) == "string" and name ~= "" then
            return name
        end
    end
    return "Default"
end

local function MarketKeyFor(data)
    if type(data) ~= "table" then
        return nil
    end
    local itemID = ReadID(data.itemID) or ItemIDFromLink(data.itemLink)
    if itemID then
        return "id:" .. tostring(itemID)
    end
    local name = CleanText(data.itemName, 120)
    if name then
        return "name:" .. name
    end
    return nil
end

local function EnsureMarketEntry(realm, key)
    local data = GetData()
    if not data then
        return nil
    end
    data.market[realm] = data.market[realm] or {}
    local entry = data.market[realm][key]
    if type(entry) ~= "table" then
        entry = {
            successes = 0,
            failures = 0,
            sold = { min = nil, max = nil, sum = 0, count = 0 },
            bought = { min = nil, max = nil, sum = 0, count = 0 },
        }
        data.market[realm][key] = entry
    end
    entry.sold = entry.sold or { min = nil, max = nil, sum = 0, count = 0 }
    entry.bought = entry.bought or { min = nil, max = nil, sum = 0, count = 0 }
    return entry
end

local function UpdateMarketStats(record, unitPrice, count)
    local kind = record.kind
    if kind ~= "ah_sale" and kind ~= "ah_buy" and kind ~= "ah_fail" then
        return
    end
    local key = MarketKeyFor(record)
    if not key then
        return
    end
    local entry = EnsureMarketEntry(record.realm, key)
    if not entry then
        return
    end
    count = math.max(1, math.floor(tonumber(count) or tonumber(record.count) or 1))
    if kind == "ah_sale" then
        entry.successes = (entry.successes or 0) + count
        if unitPrice then
            entry.lastSold = { value = unitPrice, time = record.t }
            local sold = entry.sold
            sold.min = (sold.min and math.min(sold.min, unitPrice)) or unitPrice
            sold.max = (sold.max and math.max(sold.max, unitPrice)) or unitPrice
            sold.sum = (sold.sum or 0) + unitPrice * count
            sold.count = (sold.count or 0) + count
        end
    elseif kind == "ah_buy" then
        if unitPrice then
            entry.lastBought = { value = unitPrice, time = record.t }
            local bought = entry.bought
            bought.min = (bought.min and math.min(bought.min, unitPrice)) or unitPrice
            bought.max = (bought.max and math.max(bought.max, unitPrice)) or unitPrice
            bought.sum = (bought.sum or 0) + unitPrice * count
            bought.count = (bought.count or 0) + count
        end
    elseif kind == "ah_fail" then
        entry.failures = (entry.failures or 0) + count
    end
end

local function IsOwnCharacter(other)
    if type(other) ~= "string" or other == "" then
        return false
    end
    local db = ns.db
    local characters = type(db) == "table" and type(db.characters) == "table" and db.characters or {}
    if characters[other] then
        return true
    end
    local name, realm = other:match("^([^%-]+)%-(.+)$")
    local shortName = name or other
    if name and realm then
        local key = ns:CharacterKey(name, realm)
        if characters[key] then
            return true
        end
    end
    local targetLower = string.lower(shortName)
    for key in pairs(characters) do
        if type(key) == "string" then
            local keyName = key:match("^([^%-]+)")
            if keyName and string.lower(keyName) == targetLower then
                return true
            end
        end
    end
    local currentKey = ns:CurrentCharacterKey()
    if type(currentKey) == "string" then
        if currentKey == other then
            return true
        end
        local currentName = currentKey:match("^([^%-]+)")
        if currentName and string.lower(currentName) == targetLower then
            return true
        end
    end
    return false
end

local function AppendEntry(entry)
    if type(entry) ~= "table" then
        return nil
    end
    local kind = SafeString(entry.kind)
    if not kind then
        return nil
    end
    local amount = 0
    if entry.amount ~= nil then
        local parsed = ReadNumber(entry.amount)
        if not parsed then
            return nil
        end
        amount = parsed
    end
    local t = ReadNumber(entry.t)
    if not t or t <= 0 then
        t = Now()
    end
    local data = GetData()
    if not data then
        return nil
    end
    local count = ReadNumber(entry.count)
    count = count and math.max(0, math.floor(count)) or 1
    local itemLink = CleanText(entry.itemLink, 512)
    local itemID = ReadID(entry.itemID) or ItemIDFromLink(itemLink)
    local itemName = CleanText(entry.itemName, 120)
    local other = CleanText(entry.other, 80)
    local src = CleanText(entry.src, 120)
    local sub = CleanText(entry.sub, 40)
    local charKey = CleanText(entry.char, 80) or ns:CurrentCharacterKey() or "?"
    local record = {
        t = math.floor(t),
        kind = kind,
        amount = amount,
        count = count,
        itemID = itemID,
        itemLink = itemLink,
        itemName = itemName,
        char = charKey,
        realm = NormalizeRealm(entry.realm),
        other = other,
        src = src,
        sub = sub,
    }
    local unitPrice = ReadNumber(entry.unitPrice)
    if unitPrice then
        record.unitPrice = unitPrice
    end
    if type(entry.detail) == "table" then
        local detail = {}
        for key, value in pairs(entry.detail) do
            if type(value) == "string" then
                local cleaned = CleanText(value, 160)
                if cleaned then
                    detail[key] = cleaned
                end
            elseif type(value) == "number" and ReadNumber(value) then
                detail[key] = value
            elseif type(value) == "boolean" then
                detail[key] = value
            end
        end
        if next(detail) then
            record.detail = detail
        end
    end
    if (kind == "mail_sent" or kind == "mail_recv" or kind == "trade") and other and IsOwnCharacter(other) then
        record.transfer = true
    end

    local entries = data.entries
    entries[#entries + 1] = record
    local maxEntries = GetMaxEntries()
    while #entries > maxEntries do
        table.remove(entries, 1)
    end
    UpdateMarketStats(record, unitPrice, count)
    if ns.UI and type(ns.UI.RequestRefresh) == "function" then
        ns.UI:RequestRefresh()
    end
    return record
end

local function MatchesFilter(record, filter, ignoreTransfers)
    if type(record) ~= "table" then
        return false
    end
    if ignoreTransfers and record.transfer then
        return false
    end
    local from = tonumber(filter.from) or 0
    local to = tonumber(filter.to) or 0
    local t = tonumber(record.t) or 0
    if from > 0 and t < from then
        return false
    end
    if to > 0 and t > to then
        return false
    end
    if filter.char and filter.char ~= "" and record.char ~= filter.char then
        return false
    end
    if type(filter.kinds) == "table" and not filter.kinds[record.kind] then
        return false
    end
    return true
end

local function GetEntries(filter)
    filter = filter or {}
    local data = GetData()
    if not data then
        return {}
    end
    local ignoreTransfers = filter.ignoreTransfers
    if ignoreTransfers == nil then
        ignoreTransfers = ShouldIgnoreTransfers()
    end
    local out = {}
    local limit = tonumber(filter.limit)
    local entries = data.entries
    for index = #entries, 1, -1 do
        local record = entries[index]
        if MatchesFilter(record, filter, ignoreTransfers) then
            out[#out + 1] = record
            if limit and limit > 0 and #out >= limit then
                break
            end
        end
    end
    return out
end

local function GetSummary(filter)
    filter = filter or {}
    local data = GetData()
    local summary = {
        totalIncome = 0,
        totalOutgoing = 0,
        net = 0,
        count = 0,
        byKind = {},
        byChar = {},
    }
    if not data then
        return summary
    end
    local ignoreTransfers = filter.ignoreTransfers
    if ignoreTransfers == nil then
        ignoreTransfers = ShouldIgnoreTransfers()
    end
    for _, record in ipairs(data.entries) do
        if MatchesFilter(record, filter, ignoreTransfers) then
            local amount = tonumber(record.amount) or 0
            local income = amount > 0 and amount or 0
            local outgoing = amount < 0 and -amount or 0
            summary.totalIncome = summary.totalIncome + income
            summary.totalOutgoing = summary.totalOutgoing + outgoing
            summary.count = summary.count + 1
            local kind = record.kind or "?"
            local kindBucket = summary.byKind[kind]
            if not kindBucket then
                kindBucket = { income = 0, outgoing = 0, count = 0 }
                summary.byKind[kind] = kindBucket
            end
            kindBucket.income = kindBucket.income + income
            kindBucket.outgoing = kindBucket.outgoing + outgoing
            kindBucket.count = kindBucket.count + 1
            local charKey = record.char or "?"
            local charBucket = summary.byChar[charKey]
            if not charBucket then
                charBucket = { income = 0, outgoing = 0, count = 0 }
                summary.byChar[charKey] = charBucket
            end
            charBucket.income = charBucket.income + income
            charBucket.outgoing = charBucket.outgoing + outgoing
            charBucket.count = charBucket.count + 1
        end
    end
    summary.net = summary.totalIncome - summary.totalOutgoing
    return summary
end

local function GetItemStats(item, realm)
    local key
    if type(item) == "table" then
        key = MarketKeyFor(item)
        realm = realm or item.realm
    elseif type(item) == "number" then
        local id = ReadID(item)
        if id then
            key = "id:" .. tostring(id)
        end
    elseif type(item) == "string" then
        local id = ItemIDFromLink(item) or tonumber(item)
        if id then
            key = "id:" .. tostring(math.floor(id))
        else
            local name = CleanText(item, 120)
            if name then
                key = "name:" .. name
            end
        end
    end
    if not key then
        return nil
    end
    local data = GetData()
    if not data then
        return nil
    end
    realm = NormalizeRealm(realm)
    local market = data.market[realm]
    local entry = type(market) == "table" and market[key] or nil
    if type(entry) ~= "table" then
        return nil
    end
    return {
        successes = tonumber(entry.successes) or 0,
        failures = tonumber(entry.failures) or 0,
        lastSold = entry.lastSold,
        lastBought = entry.lastBought,
        sold = entry.sold,
        bought = entry.bought,
    }
end

local function ClearData()
    local data = GetData()
    if not data then
        return false
    end
    data.entries = {}
    data.market = {}
    if ns.UI and type(ns.UI.RequestRefresh) == "function" then
        ns.UI:RequestRefresh()
    end
    return true
end

-- Public read-only service ----------------------------------------------------
local LedgerService = {}
function LedgerService:GetEntries(filter)
    return ns.CopyTable(GetEntries(filter))
end
function LedgerService:GetItemStats(item, realm)
    return ns.CopyTable(GetItemStats(item, realm))
end
function LedgerService:GetSummary(filter)
    return ns.CopyTable(GetSummary(filter))
end
function LedgerService:HasData()
    local data = GetData()
    return data ~= nil and #data.entries > 0
end
WarbandMateAPI:RegisterService("ledger", 1, LedgerService)

-- Internal host helper exposed for tooltip/testing ----------------------------
ns.Ledger = {
    AppendEntry = AppendEntry,
    GetData = GetData,
    ClearData = ClearData,
    GetEntries = GetEntries,
    GetSummary = GetSummary,
    GetItemStats = GetItemStats,
    KindLabel = function(kind)
        local label = KIND_LABELS[kind]
        if label then
            return ns.T(label.en, label.zh)
        end
        return tostring(kind or "")
    end,
    SubLabel = function(sub)
        local label = SUB_LABELS[sub]
        if label then
            return ns.T(label.en, label.zh)
        end
        return sub ~= nil and tostring(sub) or nil
    end,
}

-- Monitor helpers -------------------------------------------------------------
local function HookMethod(ctx, target, name, callback)
    if type(target) ~= "table" then
        return
    end
    if type(target[name]) ~= "function" then
        return
    end
    if type(hooksecurefunc) ~= "function" then
        return
    end
    local ok = pcall(hooksecurefunc, target, name, function(...)
        if not ctx:IsActive() then
            return
        end
        pcall(callback, ...)
    end)
    local _ = ok
end

local function GetMoneySafe()
    if type(GetMoney) ~= "function" then
        return nil
    end
    local ok, money = pcall(GetMoney)
    if ok then
        return ReadNumber(tonumber(money))
    end
    return nil
end

local function GetItemNameFromLink(link)
    if type(link) ~= "string" or link == "" then
        return nil
    end
    local Data = ns.UI and ns.UI.Data
    if Data and type(Data.ItemProfile) == "function" then
        local ok, profile = pcall(Data.ItemProfile, link, { detailedLevel = false })
        if ok and type(profile) == "table" and profile.resolved == true then
            local safe = SafeString(profile.name)
            if safe then
                return safe
            end
        end
    end
    return nil
end

local function CallSafe(func, ...)
    if type(func) ~= "function" then
        return nil
    end
    local r = { pcall(func, ...) }
    if not r[1] then
        return nil
    end
    local unpackFn = unpack or table.unpack
    return unpackFn(r, 2)
end

local function BuildChatPattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then
        return nil
    end
    local out = {}
    local i = 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            local n = fmt:sub(i + 1, i + 1)
            if n == "s" then
                out[#out + 1] = "(.-)"
            elseif n == "%" then
                out[#out + 1] = "%%"
            else
                out[#out + 1] = "%" .. n
            end
            i = i + 2
        else
            if c:match("[%^%$%(%)%.%[%]%*%+%-%?]") then
                out[#out + 1] = "%" .. c
            else
                out[#out + 1] = c
            end
            i = i + 1
        end
    end
    return table.concat(out)
end

local function GetInboxHeader(index)
    if type(GetInboxHeaderInfo) ~= "function" then
        return nil
    end
    local r = { pcall(GetInboxHeaderInfo, index) }
    if not r[1] then
        return nil
    end
    return {
        sender = SafeString(r[4]),
        subject = SafeString(r[5]),
        money = ReadNumber(tonumber(r[6])) or 0,
        cod = ReadNumber(tonumber(r[7])) or 0,
        canReply = r[13] and true or false,
    }
end

local function GetInboxInvoice(index)
    if type(GetInboxInvoiceInfo) ~= "function" then
        return nil
    end
    local r = { pcall(GetInboxInvoiceInfo, index) }
    if not r[1] then
        return nil
    end
    return {
        invoiceType = SafeString(r[2]),
        itemName = SafeString(r[3]),
        playerName = SafeString(r[4]),
        value = ReadNumber(tonumber(r[5])),
        deposit = ReadNumber(tonumber(r[7])) or 0,
        consignment = ReadNumber(tonumber(r[8])) or 0,
        count = ReadNumber(tonumber(r[12])) or 1,
    }
end

local function GetFirstAttachment(mailIndex)
    if type(GetInboxItemLink) ~= "function" then
        return nil
    end
    local maxAttachments = tonumber(ATTACHMENTS_MAX) or 6
    for attachmentIndex = 1, maxAttachments do
        local ok, link = pcall(GetInboxItemLink, mailIndex, attachmentIndex)
        if ok and type(link) == "string" and link ~= "" and not IsSecretValue(link) then
            return link
        end
    end
    return nil
end

-- Monitor: Auction House ------------------------------------------------------
local function EnableAuctionMonitor(ctx)
    local state = { seen = {} }

    local function ProcessInvoice(invoice, header, itemLink)
        if type(invoice) ~= "table" or not invoice.invoiceType then
            return
        end
        if ctx:GetOption("invoices") == false then
            return
        end
        local count = math.max(1, math.floor(tonumber(invoice.count) or 1))
        local value = tonumber(invoice.value) or 0
        local unitPrice = value / count
        local isSeller = invoice.invoiceType == "seller"
        local amount
        if isSeller then
            amount = value + (tonumber(invoice.deposit) or 0) - (tonumber(invoice.consignment) or 0)
        else
            amount = -value
        end
        AppendEntry({
            kind = isSeller and "ah_sale" or "ah_buy",
            amount = amount,
            unitPrice = unitPrice,
            count = count,
            itemName = invoice.itemName,
            itemLink = itemLink,
            other = invoice.playerName,
            src = header and header.sender or nil,
            detail = {
                invoice = invoice.invoiceType,
                value = value,
                deposit = invoice.deposit or 0,
                consignment = invoice.consignment or 0,
            },
        })
    end

    local function ProcessFailure(subject, itemName, itemLink)
        if ctx:GetOption("failures") == false then
            return
        end
        local failedType
        local matchedName
        local expiredPattern = BuildChatPattern(AUCTION_EXPIRED_MAIL_SUBJECT)
        local cancelledPattern = BuildChatPattern(AUCTION_REMOVED_MAIL_SUBJECT)
        if expiredPattern and subject then
            local ok, result = pcall(string.match, subject, expiredPattern)
            if ok and result then
                failedType = "expired"
                matchedName = result
            end
        end
        if not failedType and cancelledPattern and subject then
            local ok, result = pcall(string.match, subject, cancelledPattern)
            if ok and result then
                failedType = "cancelled"
                matchedName = result
            end
        end
        if not failedType then
            return
        end
        local name = matchedName or itemName or itemLink
        local count = 1
        if type(name) == "string" then
            local baseName, quantity = name:match("^(.*) %((%d+)%)$")
            if baseName then
                name = baseName
                count = tonumber(quantity) or 1
            end
        end
        AppendEntry({
            kind = "ah_fail",
            amount = 0,
            itemName = name,
            itemLink = itemLink,
            count = count,
            sub = failedType,
        })
    end

    ctx:RegisterEvent("MAIL_INBOX_UPDATE", function()
        if ctx:GetOption("invoices") == false and ctx:GetOption("failures") == false then
            return
        end
        state.seen = {}
        local numItems = 0
        if type(GetInboxNumItems) == "function" then
            local ok, value = pcall(GetInboxNumItems)
            if ok then
                numItems = tonumber(value) or 0
            end
        end
        for mailIndex = 1, math.min(numItems, 120) do
            local header = GetInboxHeader(mailIndex)
            state.seen[mailIndex] = {
                money = header and header.money or 0,
                link = GetFirstAttachment(mailIndex),
            }
        end
    end)

    ctx:RegisterEvent("CLOSE_INBOX_ITEM", function(_, mailIndex)
        if ctx:GetOption("invoices") == false and ctx:GetOption("failures") == false then
            return
        end
        local attachment = state.seen[mailIndex]
        if not attachment then
            return
        end
        local header = GetInboxHeader(mailIndex)
        if not header then
            return
        end
        local invoice = GetInboxInvoice(mailIndex)
        if header.money > 0 then
            if invoice then
                ProcessInvoice(invoice, header, nil)
            end
        elseif attachment.link then
            if invoice then
                ProcessInvoice(invoice, header, attachment.link)
            else
                ProcessFailure(header.subject, nil, attachment.link)
            end
        end
        state.seen[mailIndex] = nil
    end)

    HookMethod(ctx, C_AuctionHouse, "PostItem", function(location, duration, quantity, bid, buyout)
        if ctx:GetOption("postings") == false then
            return
        end
        local deposit = 0
        if C_AuctionHouse and type(C_AuctionHouse.CalculateItemDeposit) == "function" then
            local ok, value = pcall(C_AuctionHouse.CalculateItemDeposit, location, duration, quantity)
            if ok then
                deposit = tonumber(value) or 0
            end
        end
        local itemLink
        if C_Item and type(C_Item.GetItemLink) == "function" then
            local ok, link = pcall(C_Item.GetItemLink, location)
            if ok then
                itemLink = SafeString(link)
            end
        end
        local itemName
        if C_Item and type(C_Item.GetItemName) == "function" then
            local ok, name = pcall(C_Item.GetItemName, location)
            if ok then
                itemName = SafeString(name)
            end
        end
        if not itemName then
            itemName = GetItemNameFromLink(itemLink)
        end
        AppendEntry({
            kind = "ah_posting",
            amount = -deposit,
            itemLink = itemLink,
            itemName = itemName,
            count = tonumber(quantity) or 1,
            detail = {
                bid = tonumber(bid) or 0,
                buyout = tonumber(buyout) or 0,
                deposit = deposit,
            },
        })
    end)

    HookMethod(ctx, C_AuctionHouse, "PostCommodity", function(location, duration, quantity, unitPrice)
        if ctx:GetOption("postings") == false then
            return
        end
        local deposit = 0
        if C_AuctionHouse and type(C_AuctionHouse.CalculateCommodityDeposit) == "function" then
            local ok, value = pcall(C_AuctionHouse.CalculateCommodityDeposit, location, duration, quantity)
            if ok then
                deposit = tonumber(value) or 0
            end
        end
        local itemLink = nil
        if type(location) == "string" then
            itemLink = SafeString(location)
        end
        local itemName = GetItemNameFromLink(itemLink)
        if not itemName and C_Item and type(C_Item.GetItemName) == "function" then
            local ok, name = pcall(C_Item.GetItemName, location)
            if ok then
                itemName = SafeString(name)
            end
        end
        AppendEntry({
            kind = "ah_posting",
            amount = -deposit,
            itemLink = itemLink,
            itemName = itemName,
            count = tonumber(quantity) or 1,
            detail = {
                unitPrice = tonumber(unitPrice) or 0,
                deposit = deposit,
            },
        })
    end)

    ctx:RegisterEvent("TOKEN_BUY_RESULT", function(_, result)
        if ctx:GetOption("tokens") == false then
            return
        end
        local success = LE_TOKEN_RESULT_SUCCESS
        if success ~= nil and result ~= success then
            return
        end
        if result == false then
            return
        end
        local price = 0
        if C_WowTokenPublic and type(C_WowTokenPublic.GetCurrentMarketPrice) == "function" then
            local ok, value = pcall(C_WowTokenPublic.GetCurrentMarketPrice)
            if ok then
                price = tonumber(value) or 0
            end
        end
        AppendEntry({
            kind = "token",
            amount = -price,
            count = 1,
            itemName = ns.T("WoW Token", "时光徽章"),
            detail = { value = price },
        })
    end)
end

-- Monitor: Vendors ------------------------------------------------------------
local function EnableVendorMonitor(ctx)
    local state = {
        merchantOpen = false,
        lastMoney = 0,
        pending = {},
        merchantName = nil,
        repairing = false,
        repairBill = 0,
        repairPaid = false,
    }

    local function OptionEnabled(key)
        return ctx:GetOption(key) ~= false
    end

    local function GetMerchantNameSafe()
        local frame = _G.MerchantFrame
        if frame and frame.TitleText and frame.TitleText.GetText then
            local ok, text = pcall(frame.TitleText.GetText, frame.TitleText)
            if ok and SafeString(text) then
                return text
            end
        end
        if type(UnitName) == "function" then
            local ok, name = pcall(UnitName, "npc")
            if ok and SafeString(name) then
                return name
            end
        end
        return nil
    end

    ctx:RegisterEvent("MERCHANT_SHOW", function()
        state.merchantOpen = true
        state.lastMoney = GetMoneySafe() or 0
        state.pending = {}
        state.merchantName = GetMerchantNameSafe()
    end)

    ctx:RegisterEvent("MERCHANT_CLOSED", function()
        state.merchantOpen = false
        state.pending = {}
        state.merchantName = nil
    end)

    ctx:RegisterEvent("MERCHANT_UPDATE", function()
        state.lastMoney = GetMoneySafe() or state.lastMoney
        if not state.merchantName then
            state.merchantName = GetMerchantNameSafe()
        end
    end)

    ctx:RegisterEvent("PLAYER_MONEY", function()
        local money = GetMoneySafe()
        if not money then
            return
        end
        local diff = money - (state.lastMoney or money)
        state.lastMoney = money
        if diff == 0 then
            return
        end
        if state.repairing then
            if diff < 0 then
                state.repairPaid = true
            end
            return
        end
        if state.merchantOpen and OptionEnabled("items") then
            local kind = diff > 0 and "vendor_sell" or "vendor_buy"
            local pendingItem = table.remove(state.pending, 1)
            AppendEntry({
                kind = kind,
                amount = diff,
                itemID = pendingItem and pendingItem.itemID or nil,
                itemLink = pendingItem and pendingItem.itemLink or nil,
                itemName = pendingItem and pendingItem.itemName or state.merchantName,
                count = pendingItem and pendingItem.count or 1,
                other = state.merchantName,
                src = state.merchantName,
            })
        end
    end)

    HookMethod(ctx, C_Container, "UseContainerItem", function(bag, slot)
        if not state.merchantOpen or not OptionEnabled("items") then
            return
        end
        if C_Container and type(C_Container.GetContainerItemInfo) == "function" then
            local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if ok and type(info) == "table" and info.hyperlink then
                state.pending[#state.pending + 1] = {
                    itemID = info.itemID,
                    itemLink = info.hyperlink,
                    itemName = GetItemNameFromLink(info.hyperlink),
                    count = tonumber(info.stackCount) or 1,
                }
            end
        end
    end)

    ctx:HookGlobal("BuyMerchantItem", function(index, quantity)
        if not state.merchantOpen or not OptionEnabled("items") then
            return
        end
        local itemName, itemLink
        if type(GetMerchantItemInfo) == "function" then
            local ok, name = pcall(GetMerchantItemInfo, index)
            if ok then
                itemName = SafeString(name)
            end
        end
        if type(GetMerchantItemLink) == "function" then
            local ok, link = pcall(GetMerchantItemLink, index)
            if ok then
                itemLink = SafeString(link)
            end
        end
        state.pending[#state.pending + 1] = {
            itemLink = itemLink,
            itemName = itemName or GetItemNameFromLink(itemLink),
            count = tonumber(quantity) or 1,
        }
    end)

    -- Repairs ----------------------------------------------------------------
    ctx:HookGlobal("RepairAllItems", function(useGuildFunds)
        if not OptionEnabled("repairs") or useGuildFunds then
            return
        end
        if type(CanMerchantRepair) == "function" then
            local ok, canRepair = pcall(CanMerchantRepair)
            if not ok or not canRepair then
                return
            end
        end
        local cost = 0
        if type(GetRepairAllCost) == "function" then
            local ok, value = pcall(GetRepairAllCost)
            if ok then
                cost = tonumber(value) or 0
            end
        end
        if cost <= 0 then
            return
        end
        state.repairing = true
        state.repairBill = cost
        state.repairPaid = false
    end)

    ctx:RegisterEvent("GUILDBANK_UPDATE_MONEY", function()
        if state.repairing then
            state.repairing = false
            state.repairBill = 0
            state.repairPaid = false
        end
    end)

    ctx:RegisterEvent("CHAT_MSG_SYSTEM", function(_, message)
        if not state.repairing then
            return
        end
        if type(ERR_NOT_ENOUGH_MONEY) == "string" and message == ERR_NOT_ENOUGH_MONEY then
            state.repairing = false
            state.repairBill = 0
            state.repairPaid = false
        end
    end)

    ctx:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
        if not state.repairing or not state.repairPaid then
            return
        end
        local newBill = 0
        if type(GetRepairAllCost) == "function" then
            local ok, value = pcall(GetRepairAllCost)
            if ok then
                newBill = tonumber(value) or 0
            end
        end
        if newBill >= state.repairBill then
            state.repairBill = newBill
            return
        end
        local paid = state.repairBill - newBill
        state.repairing = false
        state.repairBill = 0
        state.repairPaid = false
        if paid > 0 and OptionEnabled("repairs") then
            AppendEntry({
                kind = "repair",
                amount = -paid,
                itemName = ns.T("Equipment repair", "装备修理"),
                count = 1,
                other = state.merchantName,
            })
        end
    end)

    -- Taxis ------------------------------------------------------------------
    ctx:HookGlobal("TakeTaxiNode", function(slot)
        if not OptionEnabled("taxis") then
            return
        end
        local cost = 0
        if type(TaxiNodeCost) == "function" then
            local ok, value = pcall(TaxiNodeCost, slot)
            if ok then
                cost = tonumber(value) or 0
            end
        end
        local target
        if type(TaxiNodeName) == "function" then
            local ok, name = pcall(TaxiNodeName, slot)
            if ok then
                target = SafeString(name)
            end
        end
        if cost > 0 then
            AppendEntry({
                kind = "taxi",
                amount = -cost,
                itemName = target or ns.T("Flight path", "飞行路线"),
                src = target,
                count = 1,
            })
        end
    end)

    -- Training ---------------------------------------------------------------
    ctx:HookGlobal("BuyTrainerService", function(index)
        if not OptionEnabled("training") then
            return
        end
        local serviceName
        if type(GetTrainerServiceInfo) == "function" then
            local ok, name = pcall(GetTrainerServiceInfo, index)
            if ok then
                serviceName = SafeString(name)
            end
        end
        local cost = 0
        if type(GetTrainerServiceCost) == "function" then
            local ok, value = pcall(GetTrainerServiceCost, index)
            if ok then
                cost = tonumber(value) or 0
            end
        end
        if cost > 0 then
            AppendEntry({
                kind = "training",
                amount = -cost,
                itemName = serviceName or ns.T("Class training", "职业训练"),
                count = 1,
            })
        end
    end)

    -- Trading Post -----------------------------------------------------------
    local function HandleTradingPost(vendorItemID, isRefund)
        if not OptionEnabled("tradingPost") then
            return
        end
        local itemID, itemName, itemLink, price
        if C_PerksProgram and type(C_PerksProgram.GetVendorItemInfo) == "function" then
            local ok, info = pcall(C_PerksProgram.GetVendorItemInfo, vendorItemID)
            if ok and type(info) == "table" then
                itemID = ReadID(info.itemID)
                price = ReadNumber(tonumber(info.price))
            end
        end
        if itemID then
            local Data = ns.UI and ns.UI.Data
            if Data and type(Data.ItemProfile) == "function" then
                local ok, profile = pcall(Data.ItemProfile, itemID, { detailedLevel = false })
                if ok and type(profile) == "table" and profile.resolved == true then
                    itemName = SafeString(profile.name) or itemName
                    itemLink = SafeString(profile.link) or itemLink
                end
            end
        end
        AppendEntry({
            kind = "tradingpost",
            amount = 0,
            itemID = itemID,
            itemName = itemName or ns.T("Trading Post item", "贸易站物品"),
            itemLink = itemLink,
            count = 1,
            sub = isRefund and "refund" or "purchase",
            detail = { price = price or 0, refund = isRefund and true or false },
        })
    end

    ctx:RegisterEvent("PERKS_PROGRAM_PURCHASE_SUCCESS", function(_, vendorItemID)
        HandleTradingPost(vendorItemID, false)
    end)
    ctx:RegisterEvent("PERKS_PROGRAM_REFUND_SUCCESS", function(_, vendorItemID)
        HandleTradingPost(vendorItemID, true)
    end)
end

-- Monitor: Crafting orders ----------------------------------------------------
local function EnableCraftingMonitor(ctx)
    local state = { mailCache = {} }

    HookMethod(ctx, C_CraftingOrders, "PlaceNewOrder", function(orderInfo)
        if ctx:GetOption("placing") == false or type(orderInfo) ~= "table" then
            return
        end
        local tipAmount = ReadNumber(tonumber(orderInfo.tipAmount)) or 0
        local postingFee = 0
        if C_CraftingOrders and type(C_CraftingOrders.CalculateCraftingOrderPostingFee) == "function"
            and orderInfo.skillLineAbilityID and orderInfo.orderType and orderInfo.orderDuration then
            local ok, value = pcall(C_CraftingOrders.CalculateCraftingOrderPostingFee,
                orderInfo.skillLineAbilityID, orderInfo.orderType, orderInfo.orderDuration)
            if ok then
                postingFee = tonumber(value) or 0
            end
        end
        AppendEntry({
            kind = "craft_place",
            amount = -postingFee,
            itemName = ns.T("Crafting order", "制作订单"),
            count = 1,
            other = SafeString(orderInfo.orderTarget),
            detail = { postingFee = postingFee, tip = tipAmount },
        })
    end)

    ctx:RegisterEvent("CRAFTINGORDERS_FULFILL_ORDER_RESPONSE", function(_, result, orderID)
        if ctx:GetOption("fulfilling") == false then
            return
        end
        local resultEnum = type(Enum) == "table" and type(Enum.CraftingOrderResult) == "table"
            and Enum.CraftingOrderResult or nil
        if resultEnum and resultEnum.Ok ~= nil and result ~= resultEnum.Ok then
            return
        end
        if result == false then
            return
        end
        local claimed
        if C_CraftingOrders and type(C_CraftingOrders.GetClaimedOrder) == "function" then
            local ok, order = pcall(C_CraftingOrders.GetClaimedOrder)
            if ok and type(order) == "table" then
                claimed = order
            end
        end
        if not claimed then
            return
        end
        if orderID ~= nil and claimed.orderID ~= nil and orderID ~= claimed.orderID then
            return
        end
        if claimed.outputItemHyperlink ~= nil and IsSecretValue(claimed.outputItemHyperlink) then
            return
        end
        local itemLink = SafeString(claimed.outputItemHyperlink)
        local tip = ReadNumber(tonumber(claimed.tipAmount)) or 0
        local cut = ReadNumber(tonumber(claimed.consortiumCut)) or 0
        AppendEntry({
            kind = "craft_fulfill",
            amount = tip - cut,
            itemLink = itemLink,
            itemName = GetItemNameFromLink(itemLink) or ns.T("Crafted item", "制作物品"),
            count = 1,
            other = SafeString(claimed.customerName),
            detail = { tip = tip, consortiumCut = cut, orderType = claimed.orderType },
        })
    end)

    ctx:RegisterEvent("MAIL_INBOX_UPDATE", function()
        if ctx:GetOption("mail") == false then
            return
        end
        state.mailCache = {}
        local numItems = 0
        if type(GetInboxNumItems) == "function" then
            local ok, value = pcall(GetInboxNumItems)
            if ok then
                numItems = tonumber(value) or 0
            end
        end
        if not (C_Mail and type(C_Mail.GetCraftingOrderMailInfo) == "function") then
            return
        end
        for mailIndex = 1, math.min(numItems, 120) do
            local ok, details = pcall(C_Mail.GetCraftingOrderMailInfo, mailIndex)
            if ok and details ~= nil then
                state.mailCache[mailIndex] = GetFirstAttachment(mailIndex)
            end
        end
    end)

    ctx:RegisterEvent("CLOSE_INBOX_ITEM", function(_, mailIndex)
        if ctx:GetOption("mail") == false then
            return
        end
        if not (C_Mail and type(C_Mail.GetCraftingOrderMailInfo) == "function") then
            return
        end
        local ok, details = pcall(C_Mail.GetCraftingOrderMailInfo, mailIndex)
        if not ok or type(details) ~= "table" then
            return
        end
        local reason = details.reason
        local reasonEnum = type(Enum) == "table" and type(Enum.RcoCloseReason) == "table"
            and Enum.RcoCloseReason or nil
        local itemLink = state.mailCache[mailIndex]
        local sub
        if reasonEnum and reasonEnum.RcoCloseFulfill ~= nil and reason == reasonEnum.RcoCloseFulfill then
            sub = "fulfilled"
        elseif reasonEnum then
            local reasons = reasonEnum
            if reasons.RcoCloseExpire ~= nil and reason == reasons.RcoCloseExpire then
                sub = "expired"
            elseif reasons.RcoCloseCancel ~= nil and reason == reasons.RcoCloseCancel then
                sub = "cancelled"
            elseif reasons.RcoCloseReject ~= nil and reason == reasons.RcoCloseReject then
                sub = "rejected"
            elseif reasons.RcoCloseGmCancel ~= nil and reason == reasons.RcoCloseGmCancel then
                sub = "gm"
            elseif reasons.RcoCloseInvalid ~= nil and reason == reasons.RcoCloseInvalid then
                sub = "invalid"
            end
        end
        if not sub then
            sub = "fulfilled"
        end
        local recipeName = SafeString(details.recipeName)
        local itemName = GetItemNameFromLink(itemLink) or recipeName or ns.T("Crafting order", "制作订单")
        local commission = ReadNumber(tonumber(details.commissionPaid)) or 0
        AppendEntry({
            kind = "craft_mail",
            amount = 0,
            itemLink = itemLink,
            itemName = itemName,
            count = 1,
            sub = sub,
            other = SafeString(details.crafterName),
            detail = { commission = commission },
        })
        state.mailCache[mailIndex] = nil
    end)
end

-- Monitor: Quests -------------------------------------------------------------
local function GetQuestName(questID)
    local name = CallSafe(C_QuestLog and C_QuestLog.GetTitleForQuestID, questID)
    if SafeString(name) then
        return name
    end
    name = CallSafe(QuestUtils_GetQuestName, questID)
    if SafeString(name) then
        return name
    end
    return string.format(ns.T("Quest #%d", "任务 #%d"), tonumber(questID) or 0)
end

local function EnableQuestMonitor(ctx)
    ctx:RegisterEvent("QUEST_TURNED_IN", function(_, questID, experience, money)
        if ctx:GetOption("rewards") == false then
            return
        end
        local amount = ReadNumber(tonumber(money)) or 0
        local xp = ReadNumber(tonumber(experience)) or 0
        if amount == 0 and xp <= 0 then
            return
        end
        AppendEntry({
            kind = "quest",
            amount = amount,
            itemName = GetQuestName(questID),
            count = 1,
            detail = { experience = xp, questID = tonumber(questID) or 0 },
        })
    end)

    ctx:RegisterEvent("QUEST_LOOT_RECEIVED", function(_, questID, itemLink, quantity)
        if ctx:GetOption("rewards") == false then
            return
        end
        local link = SafeString(itemLink)
        AppendEntry({
            kind = "quest",
            amount = 0,
            itemLink = link,
            itemName = GetItemNameFromLink(link) or GetQuestName(questID),
            count = tonumber(quantity) or 1,
            detail = { questID = tonumber(questID) or 0 },
        })
    end)

    ctx:RegisterEvent("QUEST_CURRENCY_LOOT_RECEIVED", function(_, questID, currencyID, quantity)
        if ctx:GetOption("rewards") == false then
            return
        end
        local count = tonumber(quantity) or 0
        if count <= 0 then
            return
        end
        AppendEntry({
            kind = "quest",
            amount = 0,
            itemName = string.format(ns.T("Currency #%d", "货币 #%d"), tonumber(currencyID) or 0),
            count = count,
            detail = { questID = tonumber(questID) or 0, currencyID = tonumber(currencyID) or 0 },
        })
    end)
end

-- Monitor: Loot ---------------------------------------------------------------
local function EnableLootMonitor(ctx)
    ctx:RegisterEvent("LOOT_OPENED", function()
        if type(GetNumLootItems) ~= "function" then
            return
        end
        local okCount, count = pcall(GetNumLootItems)
        count = okCount and tonumber(count) or 0
        for slot = 1, count do
            local isItem = true
            if type(LootSlotIsItem) == "function" then
                local okFlag, flag = pcall(LootSlotIsItem, slot)
                if okFlag and flag == false then
                    isItem = false
                end
            end
            if isItem and type(GetLootSlotInfo) == "function" then
                local okInfo, _, name, quantity = pcall(GetLootSlotInfo, slot)
                if okInfo and SafeString(name) then
                    local link
                    if type(GetLootSlotLink) == "function" then
                        local okLink, value = pcall(GetLootSlotLink, slot)
                        if okLink then
                            link = SafeString(value)
                        end
                    end
                    AppendEntry({
                        kind = "loot",
                        amount = 0,
                        itemLink = link,
                        itemName = name,
                        count = tonumber(quantity) or 1,
                    })
                end
            end
        end
    end)
end

-- Monitor: Mail ---------------------------------------------------------------
local function EnableMailMonitor(ctx)
    local state = { pendingSend = nil, pendingReceive = nil }

    ctx:HookGlobal("SendMail", function(recipient, subject)
        if ctx:GetOption("sent") == false then
            return
        end
        local money = 0
        if type(GetSendMailMoney) == "function" then
            local ok, value = pcall(GetSendMailMoney)
            if ok then
                money = tonumber(value) or 0
            end
        end
        local price = money
        if type(GetSendMailPrice) == "function" then
            local ok, value = pcall(GetSendMailPrice)
            if ok then
                price = tonumber(value) or money
            end
        end
        local sendCost = math.max(0, price - money)
        local cod = 0
        if type(GetSendMailCOD) == "function" then
            local ok, value = pcall(GetSendMailCOD)
            if ok then
                cod = tonumber(value) or 0
            end
        end
        local items = {}
        local maxAttachments = tonumber(ATTACHMENTS_MAX_SEND) or 6
        if type(GetSendMailItemLink) == "function" then
            for index = 1, maxAttachments do
                local ok, link = pcall(GetSendMailItemLink, index)
                if ok and SafeString(link) then
                    local quantity = 1
                    if type(GetSendMailItem) == "function" then
                        local okItem, _, _, _, count = pcall(GetSendMailItem, index)
                        if okItem then
                            quantity = tonumber(count) or 1
                        end
                    end
                    items[#items + 1] = { itemLink = link, quantity = quantity }
                end
            end
        end
        state.pendingSend = {
            recipient = SafeString(recipient),
            subject = SafeString(subject),
            money = money,
            cod = cod,
            sendCost = sendCost,
            items = items,
        }
    end)

    ctx:RegisterEvent("MAIL_SEND_SUCCESS", function()
        local pending = state.pendingSend
        state.pendingSend = nil
        if not pending then
            return
        end
        if ctx:GetOption("sent") == false then
            return
        end
        local itemName = pending.subject
        local itemLink
        if pending.items[1] then
            itemLink = pending.items[1].itemLink
            itemName = GetItemNameFromLink(itemLink) or itemName
        end
        local count = 0
        for _, item in ipairs(pending.items) do
            count = count + (tonumber(item.quantity) or 1)
        end
        AppendEntry({
            kind = "mail_sent",
            amount = -(pending.money + pending.sendCost),
            itemLink = itemLink,
            itemName = itemName or ns.T("Mail", "邮件"),
            count = math.max(1, count),
            other = pending.recipient,
            detail = { money = pending.money, cod = pending.cod, postage = pending.sendCost },
        })
    end)

    ctx:RegisterEvent("MAIL_FAILED", function()
        state.pendingSend = nil
        state.pendingReceive = nil
    end)

    local function CaptureReceive(index, codRequired)
        if ctx:GetOption("received") == false then
            return
        end
        local header = GetInboxHeader(index)
        if not header or not header.canReply then
            return
        end
        if codRequired and header.cod == 0 then
            return
        end
        if not codRequired and header.money == 0 then
            return
        end
        state.pendingReceive = {
            sender = header.sender,
            subject = header.subject,
            money = header.money,
            cod = header.cod,
        }
    end

    ctx:HookGlobal("TakeInboxMoney", function(index)
        CaptureReceive(index, false)
    end)
    ctx:HookGlobal("AutoLootMailItem", function(index)
        CaptureReceive(index, true)
    end)
    ctx:HookGlobal("TakeInboxItem", function(index)
        CaptureReceive(index, true)
    end)

    ctx:RegisterEvent("MAIL_SUCCESS", function()
        local pending = state.pendingReceive
        state.pendingReceive = nil
        if not pending then
            return
        end
        if ctx:GetOption("received") == false then
            return
        end
        AppendEntry({
            kind = "mail_recv",
            amount = pending.money - pending.cod,
            itemName = pending.subject or ns.T("Mail", "邮件"),
            count = 1,
            other = pending.sender,
            detail = { money = pending.money, cod = pending.cod },
        })
    end)
end

-- Monitor: Trades -------------------------------------------------------------
local function EnableTradeMonitor(ctx)
    local state = { trade = nil }

    local function GetTradeItemList(getter)
        local items = {}
        if type(getter) ~= "function" then
            return items
        end
        local maxItems = tonumber(MAX_TRADABLE_ITEMS) or 6
        for index = 1, maxItems do
            local ok, link = pcall(getter, index)
            if ok and SafeString(link) then
                items[#items + 1] = link
            end
        end
        return items
    end

    local function RefreshTrade()
        local trade = state.trade
        if not trade then
            return
        end
        if type(GetPlayerTradeMoney) == "function" then
            local okOut, moneyOut = pcall(GetPlayerTradeMoney)
            if okOut then
                trade.moneyOut = tonumber(moneyOut) or 0
            end
        end
        if type(GetTargetTradeMoney) == "function" then
            local okIn, moneyIn = pcall(GetTargetTradeMoney)
            if okIn then
                trade.moneyIn = tonumber(moneyIn) or 0
            end
        end
        trade.itemsOut = GetTradeItemList(GetTradePlayerItemLink)
        trade.itemsIn = GetTradeItemList(GetTradeTargetItemLink)
    end

    ctx:RegisterEvent("TRADE_SHOW", function()
        local player
        if type(GetUnitName) == "function" then
            local ok, name = pcall(GetUnitName, "NPC", true)
            if ok then
                player = SafeString(name)
            end
        end
        if not player and type(UnitName) == "function" then
            local ok, name = pcall(UnitName, "npc")
            if ok then
                player = SafeString(name)
            end
        end
        state.trade = {
            player = player,
            moneyOut = 0,
            moneyIn = 0,
            itemsOut = {},
            itemsIn = {},
        }
        RefreshTrade()
    end)

    ctx:RegisterEvent("TRADE_UPDATE", RefreshTrade)
    ctx:RegisterEvent("TRADE_MONEY_CHANGED", RefreshTrade)
    ctx:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED", RefreshTrade)
    ctx:RegisterEvent("TRADE_TARGET_ITEM_CHANGED", RefreshTrade)

    ctx:RegisterEvent("UI_INFO_MESSAGE", function(_, message)
        local trade = state.trade
        if not trade then
            return
        end
        if type(ERR_TRADE_COMPLETE) == "string" and message == ERR_TRADE_COMPLETE then
            state.trade = nil
            local itemLinks = trade.itemsIn
            if #itemLinks == 0 then
                itemLinks = trade.itemsOut
            end
            local itemLink = itemLinks[1]
            local itemCount = #trade.itemsIn + #trade.itemsOut
            local amount = (tonumber(trade.moneyIn) or 0) - (tonumber(trade.moneyOut) or 0)
            if amount == 0 and itemCount == 0 then
                return
            end
            AppendEntry({
                kind = "trade",
                amount = amount,
                itemLink = itemLink,
                itemName = GetItemNameFromLink(itemLink) or ns.T("Trade", "交易物品"),
                count = math.max(1, itemCount),
                other = trade.player,
                detail = { moneyIn = trade.moneyIn, moneyOut = trade.moneyOut },
            })
        elseif type(ERR_TRADE_CANCELLED) == "string" and message == ERR_TRADE_CANCELLED then
            state.trade = nil
        end
    end)
end

-- Monitor: Mission tables -----------------------------------------------------
local function EnableMissionMonitor(ctx)
    local state = { missionID = nil, missionName = nil }
    ctx:RegisterEvent("GARRISON_MISSION_BONUS_ROLL_COMPLETE", function(_, missionID)
        state.missionID = missionID
        local ok, name = pcall(function()
            if C_Garrison and type(C_Garrison.GetMissionName) == "function" then
                return C_Garrison.GetMissionName(missionID)
            end
            return nil
        end)
        state.missionName = ok and SafeString(name) or nil
    end)
    ctx:RegisterEvent("GARRISON_MISSION_BONUS_ROLL_LOOT", function(_, itemID, count)
        count = tonumber(count) or 0
        if count <= 0 then
            return
        end
        local missionName = state.missionName or ns.T("Mission table reward", "任务台奖励")
        if tonumber(itemID) == 0 then
            AppendEntry({
                kind = "mission",
                amount = count,
                itemName = missionName,
                count = 1,
                detail = { missionID = state.missionID },
            })
        else
            local itemLink
            if C_Item and type(C_Item.GetItemLink) == "function" then
                local ok, link = pcall(C_Item.GetItemLink, tonumber(itemID) or 0)
                if ok then
                    itemLink = SafeString(link)
                end
            end
            AppendEntry({
                kind = "mission",
                amount = 0,
                itemID = tonumber(itemID),
                itemLink = itemLink,
                itemName = GetItemNameFromLink(itemLink) or missionName,
                count = count,
                detail = { missionID = state.missionID },
            })
        end
    end)
end

-- Views -----------------------------------------------------------------------
local TIME_RANGE_DEFS = {
    { value = "all", seconds = 0, en = "All time", zh = "全部时间" },
    { value = "year", seconds = 365 * 24 * 60 * 60, en = "Last year", zh = "最近一年" },
    { value = "6m", seconds = 180 * 24 * 60 * 60, en = "Last 6 months", zh = "最近 6 个月" },
    { value = "3m", seconds = 90 * 24 * 60 * 60, en = "Last 3 months", zh = "最近 3 个月" },
    { value = "month", seconds = 30 * 24 * 60 * 60, en = "Last month", zh = "最近 1 个月" },
    { value = "week", seconds = 7 * 24 * 60 * 60, en = "Last week", zh = "最近 1 周" },
    { value = "day", seconds = 24 * 60 * 60, en = "Last day", zh = "最近 1 天" },
    { value = "hour", seconds = 60 * 60, en = "Last hour", zh = "最近 1 小时" },
}

local function TimeRangeLabel(def)
    return ns.T(def.en, def.zh)
end

local function GetTimeRangeSeconds(value)
    for _, def in ipairs(TIME_RANGE_DEFS) do
        if def.value == value then
            return def.seconds
        end
    end
    return 0
end

local function FormatMoneyPlain(copper)
    return ns.UI:FormatMoney(copper or 0, { mode = "plain" })
end

local function FormatClock(timestamp)
    local t = tonumber(timestamp) or 0
    if t <= 0 then
        return "--"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%m-%d %H:%M", t)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return ns.UI:FormatDateTime(t)
end

local function GetKnownCharacters()
    local set = {}
    local current = ns:CurrentCharacterKey()
    if current then
        set[current] = true
    end
    local db = ns.db
    if type(db) == "table" and type(db.characters) == "table" then
        for key in pairs(db.characters) do
            if type(key) == "string" and key ~= "" then
                set[key] = true
            end
        end
    end
    local data = GetData()
    if data then
        for _, record in ipairs(data.entries) do
            if type(record.char) == "string" and record.char ~= "" then
                set[record.char] = true
            end
        end
    end
    local list = {}
    for key in pairs(set) do
        list[#list + 1] = key
    end
    table.sort(list)
    return list
end

local function CreateTimeRangeDropdown(parent, x, width, state, onChange)
    local dropdown
    dropdown = ns.UI:CreateDropdown(parent, {
        width = width,
        x = x,
        y = 0,
        maxHeight = 220,
        items = function()
            local items = {}
            for _, def in ipairs(TIME_RANGE_DEFS) do
                items[#items + 1] = {
                    value = def.value,
                    text = TimeRangeLabel(def),
                    selected = def.value == state.range,
                }
            end
            return items
        end,
        onChange = function(value)
            state.range = value
            for _, def in ipairs(TIME_RANGE_DEFS) do
                if def.value == value then
                    dropdown:SetValue(value, TimeRangeLabel(def))
                    break
                end
            end
            if onChange then
                onChange()
            end
        end,
    })
    for _, def in ipairs(TIME_RANGE_DEFS) do
        if def.value == state.range then
            dropdown:SetValue(def.value, TimeRangeLabel(def))
            break
        end
    end
    return dropdown
end

local function CreateCharacterDropdown(parent, x, width, state, onChange)
    local dropdown
    dropdown = ns.UI:CreateDropdown(parent, {
        width = width,
        x = x,
        y = 0,
        maxHeight = 240,
        items = function()
            local items = {
                {
                    value = "",
                    text = ns.T("All characters", "全部角色"),
                    selected = state.char == "",
                },
            }
            for _, key in ipairs(GetKnownCharacters()) do
                items[#items + 1] = {
                    value = key,
                    text = key,
                    selected = state.char == key,
                }
            end
            return items
        end,
        onChange = function(value)
            state.char = value or ""
            if value == "" or value == nil then
                dropdown:SetValue("", ns.T("All characters", "全部角色"))
            else
                dropdown:SetValue(value, value)
            end
            if onChange then
                onChange()
            end
        end,
    })
    if state.char == "" then
        dropdown:SetValue("", ns.T("All characters", "全部角色"))
    else
        dropdown:SetValue(state.char, state.char)
    end
    return dropdown
end

local function BuildFilter(state, kinds)
    local seconds = GetTimeRangeSeconds(state.range)
    local now = Now()
    return {
        from = seconds > 0 and (now - seconds) or 0,
        to = 0,
        char = state.char ~= "" and state.char or nil,
        kinds = kinds,
    }
end

local function BuildCategoryDropdown(parent, x, width, categories, state, onChange)
    local dropdown
    dropdown = ns.UI:CreateDropdown(parent, {
        width = width,
        x = x,
        y = 0,
        maxHeight = 240,
        items = function()
            local items = {}
            for _, category in ipairs(categories) do
                items[#items + 1] = {
                    value = category.value,
                    text = category.label,
                    selected = category.value == state.category,
                }
            end
            return items
        end,
        onChange = function(value)
            state.category = value
            for _, category in ipairs(categories) do
                if category.value == value then
                    dropdown:SetValue(value, category.label)
                    break
                end
            end
            if onChange then
                onChange()
            end
        end,
    })
    for _, category in ipairs(categories) do
        if category.value == state.category then
            dropdown:SetValue(category.value, category.label)
            break
        end
    end
    return dropdown
end

local function BindLedgerRow(row, entry)
    local UI = ns.UI
    if not row.time then
        row.time = UI:CreateLabel(row, {
            kind = "secondary",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 6,
            y = 0,
            width = 122,
        })
        row.itemButton = UI:CreateItemButton(row, {
            size = 16,
            showCount = false,
            point = "LEFT",
            relativePoint = "LEFT",
            x = 128,
            y = 0,
        })
        if row.itemButton.SetFrameLevel then
            local level = row.GetFrameLevel and row:GetFrameLevel() or 1
            row.itemButton:SetFrameLevel(level + 2)
        end
        row.itemButton:Hide()
        row.item = UI:CreateLabel(row, {
            kind = "body",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 132,
            y = 0,
            width = 258,
        })
        row.amount = UI:CreateLabel(row, {
            kind = "value",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 394,
            y = 0,
            width = 132,
            align = "right",
        })
        row.count = UI:CreateLabel(row, {
            kind = "value",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 532,
            y = 0,
            width = 48,
            align = "right",
        })
        row.char = UI:CreateLabel(row, {
            kind = "secondary",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 588,
            y = 0,
            width = 140,
        })
        row.source = UI:CreateLabel(row, {
            kind = "secondary",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 734,
            y = 0,
            width = 136,
        })
    end
    if not entry then
        return
    end
    row.time:SetText(FormatClock(entry.t))
    local itemText = entry.itemName or ns.Ledger.KindLabel(entry.kind)
    row.item:SetText(tostring(itemText or ""))
    local itemID = tonumber(entry.itemID)
    if itemID and itemID > 0 then
        row.itemButton:SetItem(itemID, { name = entry.itemName })
        row.itemButton:Show()
        row.item:ClearAllPoints()
        row.item:SetPoint("LEFT", 150, 0)
        row.item:SetWidth(240)
        UI:SetTextColor(row.item, "value")
    else
        row.itemButton:Hide()
        row.item:ClearAllPoints()
        row.item:SetPoint("LEFT", 132, 0)
        row.item:SetWidth(258)
        UI:StyleText(row.item, "body")
    end
    local amount = tonumber(entry.amount) or 0
    local amountText
    if amount > 0 then
        amountText = "+" .. FormatMoneyPlain(amount)
        UI:SetTextColor(row.amount, "good")
    elseif amount < 0 then
        amountText = FormatMoneyPlain(amount)
        UI:SetTextColor(row.amount, "bad")
    else
        amountText = ns.T("--", "--")
        UI:SetTextColor(row.amount, "muted")
    end
    row.amount:SetText(amountText)
    row.count:SetText("x" .. tostring(math.floor(tonumber(entry.count) or 1)))
    row.char:SetText(tostring(entry.char or ""))
    local sourceText = entry.other or entry.src or ns.Ledger.KindLabel(entry.kind)
    if entry.sub then
        sourceText = tostring(sourceText) .. " · "
            .. tostring(ns.Ledger.SubLabel(entry.sub) or entry.sub)
    end
    row.source:SetText(tostring(sourceText or ""))
end

local refreshSummaryView = nil
local refreshAuctionView = nil
local refreshVendorsView = nil
local refreshRecordsView = nil

local function CreateLedgerListView(panel, ctx, config)
    local UI = ns.UI
    local state = { range = "month", char = "", category = "all" }
    CreateTimeRangeDropdown(panel, 0, 170, state, function()
        if panel.refresh then panel.refresh() end
    end)
    BuildCategoryDropdown(panel, 178, 200, config.categories, state, function()
        if panel.refresh then panel.refresh() end
    end)
    UI:CreateButton(panel, {
        text = ns.T("Refresh", "刷新"),
        width = 84,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            if panel.refresh then panel.refresh() end
        end,
    })

    local listHolder = UI:CreatePanel(panel, {
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -34 },
            { "BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0 },
        },
        variant = "transparent",
    })
    local list = UI:CreateList(listHolder, {
        rowHeight = 28,
        rowWidth = 884,
        rightInset = 24,
        emptyText = config.emptyText,
        emptyX = 6,
        emptyY = -8,
        emptyWidth = 620,
        onBind = BindLedgerRow,
    })

    local function RefreshView()
        local kinds = config.categoriesMap[state.category]
        local filter = BuildFilter(state, kinds)
        local entries = GetEntries(filter)
        list:SetData(entries)
    end
    panel.refresh = RefreshView
    RefreshView()
    return RefreshView
end

local function CreateSummaryView(panel)
    local UI = ns.UI
    local state = { range = "month", char = "" }
    CreateTimeRangeDropdown(panel, 0, 170, state, function()
        if panel.refresh then panel.refresh() end
    end)
    CreateCharacterDropdown(panel, 178, 220, state, function()
        if panel.refresh then panel.refresh() end
    end)
    UI:CreateButton(panel, {
        text = ns.T("Refresh", "刷新"),
        width = 84,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            if panel.refresh then panel.refresh() end
        end,
    })

    local left = UI:CreatePanel(panel, {
        width = 468,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 0, -42 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0 },
        },
        variant = "transparent",
    })
    local right = UI:CreatePanel(panel, {
        width = 456,
        anchor = {
            { "TOPLEFT", panel, "TOPLEFT", 492, -42 },
            { "BOTTOMLEFT", panel, "BOTTOMLEFT", 492, 0 },
        },
        variant = "transparent",
    })

    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = ns.T("Summary", "汇总"),
        x = 0,
        y = 0,
        width = 460,
    })
    local incomeLabel = UI:CreateLabel(left, {
        kind = "body",
        text = "",
        x = 0,
        y = -26,
        width = 460,
    })
    local outgoingLabel = UI:CreateLabel(left, {
        kind = "body",
        text = "",
        x = 0,
        y = -48,
        width = 460,
    })
    local netLabel = UI:CreateLabel(left, {
        kind = "bodyStrong",
        text = "",
        x = 0,
        y = -70,
        width = 460,
    })
    local countLabel = UI:CreateLabel(left, {
        kind = "secondary",
        text = "",
        x = 0,
        y = -92,
        width = 460,
    })
    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = ns.T("By Type", "按类型"),
        x = 0,
        y = -120,
        width = 460,
    })
    local typeHolder = UI:CreatePanel(left, {
        anchor = {
            { "TOPLEFT", left, "TOPLEFT", 0, -146 },
            { "BOTTOMRIGHT", left, "BOTTOMRIGHT", 0, 0 },
        },
        variant = "transparent",
    })
    local typeList = UI:CreateList(typeHolder, {
        rowHeight = 26,
        rowWidth = 444,
        rightInset = 18,
        emptyText = ns.T("No records in this time range.", "该时间范围内没有记录。"),
        emptyX = 6,
        emptyY = -6,
        emptyWidth = 400,
        onBind = function(row, entry)
            if not row.name then
                row.name = UI:CreateLabel(row, {
                    kind = "body",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 6,
                    y = 0,
                    width = 160,
                })
                row.value = UI:CreateLabel(row, {
                    kind = "value",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 172,
                    y = 0,
                    width = 256,
                    align = "right",
                })
            end
            if entry then
                row.name:SetText(tostring(entry.name or ""))
                row.value:SetText(tostring(entry.value or ""))
                if entry.color then
                    UI:SetTextColor(row.value, entry.color)
                else
                    UI:SetTextColor(row.value, "value")
                end
            end
        end,
    })

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = ns.T("By Character", "按角色"),
        x = 0,
        y = 0,
        width = 440,
    })
    local infoLabel = UI:CreateLabel(right, {
        kind = "secondary",
        text = "",
        x = 0,
        y = -24,
        width = 440,
    })
    local charHolder = UI:CreatePanel(right, {
        anchor = {
            { "TOPLEFT", right, "TOPLEFT", 0, -52 },
            { "BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0 },
        },
        variant = "transparent",
    })
    local charList = UI:CreateList(charHolder, {
        rowHeight = 36,
        rowWidth = 432,
        rightInset = 18,
        emptyText = ns.T("No character records yet.", "还没有角色记录。"),
        emptyX = 6,
        emptyY = -6,
        emptyWidth = 380,
        onBind = function(row, entry)
            if not row.character then
                row.character = UI:CreateCharacterRow(row, {
                    width = 432,
                    height = 32,
                    x = 0,
                    y = -2,
                    showLevel = false,
                    showRealm = false,
                    showItemLevel = false,
                    showGold = false,
                    nameWidth = 140,
                    rightWidth = 180,
                })
            end
            if entry then
                row.character:SetCharacter({
                    name = entry.name or "",
                    classFile = entry.classFile,
                    classToken = entry.classToken,
                    classID = entry.classID,
                    className = entry.className,
                    meta = "",
                    rightText = entry.value or "",
                })
                UI:SetTextColor(row.character.rightLabel, entry.color or "value")
            else
                row.character:SetCharacter({ name = "", meta = "", rightText = "" })
            end
        end,
    })

    local function FormatBucket(income, outgoing)
        if income > 0 and outgoing > 0 then
            return string.format(ns.T("In %s / Out %s", "收入 %s / 支出 %s"),
                FormatMoneyPlain(income), FormatMoneyPlain(outgoing))
        end
        local net = income - outgoing
        if net > 0 then
            return "+" .. FormatMoneyPlain(net)
        elseif net < 0 then
            return FormatMoneyPlain(net)
        end
        return ns.T("--", "--")
    end

    local function RefreshView()
        local filter = BuildFilter(state, nil)
        local summary = GetSummary(filter)
        incomeLabel:SetText(string.format("%s: %s", ns.T("Income", "收入"), FormatMoneyPlain(summary.totalIncome)))
        UI:SetTextColor(incomeLabel, "good")
        outgoingLabel:SetText(string.format("%s: %s", ns.T("Outgoing", "支出"), FormatMoneyPlain(summary.totalOutgoing)))
        UI:SetTextColor(outgoingLabel, "bad")
        netLabel:SetText(string.format("%s: %s", ns.T("Net", "净额"),
            summary.net >= 0 and ("+" .. FormatMoneyPlain(summary.net)) or FormatMoneyPlain(summary.net)))
        UI:SetTextColor(netLabel, summary.net >= 0 and "good" or "bad")
        countLabel:SetText(string.format("%s: %d", ns.T("Records", "记录数"), summary.count))

        local typeEntries = {}
        local kinds = {}
        for kind in pairs(summary.byKind) do
            kinds[#kinds + 1] = kind
        end
        table.sort(kinds)
        for _, kind in ipairs(kinds) do
            local bucket = summary.byKind[kind]
            local net = bucket.income - bucket.outgoing
            typeEntries[#typeEntries + 1] = {
                key = kind,
                name = ns.Ledger.KindLabel(kind),
                value = FormatBucket(bucket.income, bucket.outgoing),
                total = bucket.income + bucket.outgoing,
                color = net > 0 and "good" or (net < 0 and "bad" or "muted"),
            }
        end
        table.sort(typeEntries, function(a, b)
            if a.total ~= b.total then
                return a.total > b.total
            end
            return tostring(a.key) < tostring(b.key)
        end)
        typeList:SetData(typeEntries)

        local charEntries = {}
        local knownCharacters = type(ns.db) == "table" and type(ns.db.characters) == "table"
            and ns.db.characters or {}
        for charKey, bucket in pairs(summary.byChar) do
            local net = bucket.income - bucket.outgoing
            local rawChar = knownCharacters[charKey]
            if type(rawChar) ~= "table" then
                rawChar = nil
            end
            charEntries[#charEntries + 1] = {
                key = charKey,
                name = rawChar and rawChar.name or charKey,
                value = FormatBucket(bucket.income, bucket.outgoing),
                total = bucket.income + bucket.outgoing,
                color = net > 0 and "good" or (net < 0 and "bad" or "muted"),
                classFile = rawChar and rawChar.classFile or nil,
                classToken = rawChar and rawChar.classToken or nil,
                classID = rawChar and rawChar.classID or nil,
                className = rawChar and rawChar.className or nil,
            }
        end
        table.sort(charEntries, function(a, b)
            if a.total ~= b.total then
                return a.total > b.total
            end
            return tostring(a.key) < tostring(b.key)
        end)
        charList:SetData(charEntries)

        local module = GetModule()
        local enabled = 0
        for _, featureID in ipairs(MONITOR_FEATURE_IDS) do
            if module and module.settings and module.settings.enabled and module.settings.enabled[featureID] then
                enabled = enabled + 1
            end
        end
        infoLabel:SetText(string.format(
            ns.T("Active monitors: %d / %d · Record limit: %d", "已开启监听器：%d / %d · 记录上限：%d"),
            enabled, #MONITOR_FEATURE_IDS, GetMaxEntries()))
    end

    panel.refresh = RefreshView
    RefreshView()
end

local function CreateAuctionView(panel)
    local categories = {
        { value = "all", label = ns.T("All auction records", "全部拍卖记录") },
        { value = "sale", label = ns.T("Sales", "成交") },
        { value = "buy", label = ns.T("Purchases", "买入") },
        { value = "posting", label = ns.T("Listings", "寄售") },
        { value = "fail", label = ns.T("Failures", "失败") },
        { value = "token", label = ns.T("WoW Tokens", "时光徽章") },
    }
    local map = {
        all = CATEGORY_KINDS.auction,
        sale = { ah_sale = true },
        buy = { ah_buy = true },
        posting = { ah_posting = true },
        fail = { ah_fail = true },
        token = { token = true },
    }
    return CreateLedgerListView(panel, nil, {
        categories = categories,
        categoriesMap = map,
        emptyText = ns.T("No auction records yet. Enable the Auction House monitor in Settings first.",
            "暂无拍卖记录，请先在设置中开启拍卖行监听器。"),
    })
end

local function CreateVendorsView(panel)
    local categories = {
        { value = "all", label = ns.T("All vendor records", "全部商人记录") },
        { value = "sell", label = ns.T("Sales", "出售") },
        { value = "buy", label = ns.T("Purchases", "购买") },
        { value = "repair", label = ns.T("Repairs", "修理") },
        { value = "taxi", label = ns.T("Flights", "交通") },
        { value = "training", label = ns.T("Training", "训练") },
        { value = "tradingpost", label = ns.T("Trading Post", "贸易站") },
    }
    local map = {
        all = CATEGORY_KINDS.vendors,
        sell = { vendor_sell = true },
        buy = { vendor_buy = true },
        repair = { repair = true },
        taxi = { taxi = true },
        training = { training = true },
        tradingpost = { tradingpost = true },
    }
    return CreateLedgerListView(panel, nil, {
        categories = categories,
        categoriesMap = map,
        emptyText = ns.T("No vendor records yet. Enable the Vendor monitor in Settings first.",
            "暂无商人记录，请先在设置中开启商人监听器。"),
    })
end

local function CreateRecordsView(panel)
    local categories = {
        { value = "all", label = ns.T("All records", "全部往来记录") },
        { value = "mail", label = ns.T("Mail", "邮件") },
        { value = "trade", label = ns.T("Trades", "玩家交易") },
        { value = "crafting", label = ns.T("Crafting orders", "制作订单") },
        { value = "quest", label = ns.T("Quests", "任务") },
        { value = "loot", label = ns.T("Loot", "拾取") },
        { value = "mission", label = ns.T("Missions", "任务台") },
    }
    local map = {
        all = CATEGORY_KINDS.records,
        mail = { mail_sent = true, mail_recv = true },
        trade = { trade = true },
        crafting = { craft_place = true, craft_fulfill = true, craft_mail = true },
        quest = { quest = true },
        loot = { loot = true },
        mission = { mission = true },
    }
    return CreateLedgerListView(panel, nil, {
        categories = categories,
        categoriesMap = map,
        emptyText = ns.T("No records yet. Enable the corresponding monitors in Settings first.",
            "暂无往来记录，请先在设置中开启对应监听器。"),
    })
end

-- Simple monitor option helper -------------------------------------------------
local function Option(key, en, zh, descriptionEn, descriptionZh)
    return {
        key = key,
        type = "boolean",
        default = true,
        name = ns.T(en, zh),
        description = ns.T(descriptionEn, descriptionZh),
        keywords = { "ledger", "monitor", "收支", "账本", "监听" },
    }
end

WarbandMateAPI:DefineModule({
    id = "ledger",
    api = 1,
    title = ns.T("Ledger", "收支账本"),
    description = ns.T("Records gold and item transactions from the auction house, vendors, mail, trades and rewards.",
        "记录拍卖行、商人、邮件、交易与各类奖励的金币和物品往来。"),
    category = "items",
    group = "economy",
    order = 55,
    keywords = {
        "ledger", "journal", "gold", "transaction", "auction", "vendor", "mail", "trade",
        "收支", "账本", "流水", "金币", "拍卖行", "商人", "邮件", "交易",
    },
    owns = {},
    features = {
        {
            id = "ledger.monitor.auction",
            group = ns.T("Monitors", "收支记录"),
            order = 10,
            name = ns.T("Auction House Monitor", "拍卖行记录"),
            description = ns.T("Record auction sales, purchases, listings, failures and WoW Token purchases.",
                "记录拍卖成交、买入、寄售、失败与时光徽章购买。"),
            default = false,
            keywords = { "auction", "ledger", "拍卖行", "账本", "成交", "寄售" },
            options = {
                Option("invoices", "Sales and purchases", "成交与买入",
                    "Record completed auction sales and purchases from the mailbox.", "从邮箱记录已完成的拍卖成交与买入。"),
                Option("postings", "Listings", "寄售",
                    "Record auction listing deposits when you post items.", "寄售物品时记录拍卖寄售费用。"),
                Option("failures", "Expired and cancelled", "过期与取消",
                    "Record expired or cancelled auctions returned by mail.", "记录通过邮件退回的过期或取消拍卖。"),
                Option("tokens", "WoW Tokens", "时光徽章",
                    "Record WoW Token purchases made with gold.", "记录使用金币购买时光徽章。"),
            },
            activate = function(ctx)
                EnableAuctionMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.vendor",
            group = ns.T("Monitors", "收支记录"),
            order = 20,
            name = ns.T("Vendor Monitor", "商人记录"),
            description = ns.T("Record merchant sales and purchases, repairs, flights, training and Trading Post purchases.",
                "记录商人出售与购买、装备修理、飞行交通、训练费用与贸易站购买。"),
            default = false,
            keywords = { "vendor", "merchant", "repair", "taxi", "trainer", "商人", "修理", "训练", "贸易站" },
            options = {
                Option("items", "Merchant items", "商人买卖",
                    "Record items bought from and sold to merchants.", "记录从商人购买和出售给商人的物品。"),
                Option("repairs", "Repairs", "装备修理",
                    "Record personal gold spent on equipment repairs.", "记录使用个人金币进行的装备修理。"),
                Option("taxis", "Flight paths", "飞行交通",
                    "Record gold spent on flight path fees.", "记录飞行路线的费用。"),
                Option("training", "Class training", "职业训练",
                    "Record gold spent on trainer services.", "记录训练师服务的费用。"),
                Option("tradingPost", "Trading Post", "贸易站",
                    "Record Trading Post purchases and refunds.", "记录贸易站的购买与退款。"),
            },
            activate = function(ctx)
                EnableVendorMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.crafting",
            group = ns.T("Monitors", "收支记录"),
            order = 30,
            name = ns.T("Crafting Order Monitor", "制作订单记录"),
            description = ns.T("Record crafting orders placed, fulfilled and their result mails.",
                "记录制作订单的下单、完成与结果邮件。"),
            default = false,
            keywords = { "crafting", "order", "制作", "订单", "账本" },
            options = {
                Option("placing", "Orders placed", "订单下单",
                    "Record posting fees when you place crafting orders.", "下达制作订单时记录发布费用。"),
                Option("fulfilling", "Orders fulfilled", "订单完成",
                    "Record tips received when you fulfill crafting orders.", "完成制作订单时记录收到的报酬。"),
                Option("mail", "Order mails", "订单邮件",
                    "Record crafting order success and failure mails.", "记录制作订单的成功与失败邮件。"),
            },
            activate = function(ctx)
                EnableCraftingMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.quest",
            group = ns.T("Monitors", "收支记录"),
            order = 40,
            name = ns.T("Quest Monitor", "任务记录"),
            description = ns.T("Record quest gold rewards and reward items.", "记录任务的金币与物品奖励。"),
            default = false,
            keywords = { "quest", "reward", "任务", "奖励", "账本" },
            options = {
                Option("rewards", "Quest rewards", "任务奖励",
                    "Record quest completion money and reward items.", "记录任务完成时的金币与物品奖励。"),
            },
            activate = function(ctx)
                EnableQuestMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.loot",
            group = ns.T("Monitors", "收支记录"),
            order = 50,
            name = ns.T("Loot Monitor", "拾取记录"),
            description = ns.T("Record items looted into the ledger.", "把拾取到的物品记入收支账本。"),
            default = false,
            keywords = { "loot", "pickup", "拾取", "账本" },
            activate = function(ctx)
                EnableLootMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.mail",
            group = ns.T("Monitors", "收支记录"),
            order = 60,
            name = ns.T("Mail Monitor", "邮件记录"),
            description = ns.T("Record player mail sent and received with money or items.",
                "记录发送与接收的带金币或物品的玩家邮件。"),
            default = false,
            keywords = { "mail", "post", "邮件", "账本" },
            options = {
                Option("sent", "Mail sent", "邮件发送",
                    "Record outgoing player mail and postage.", "记录发出的玩家邮件与邮资。"),
                Option("received", "Mail received", "邮件收取",
                    "Record incoming player mail money and C.O.D.", "记录收到的玩家邮件金币与货到付款。"),
            },
            activate = function(ctx)
                EnableMailMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.trade",
            group = ns.T("Monitors", "收支记录"),
            order = 70,
            name = ns.T("Trade Monitor", "玩家交易记录"),
            description = ns.T("Record completed player trades and exchanged gold.", "记录完成的玩家交易与交换的金币。"),
            default = false,
            keywords = { "trade", "交易", "账本" },
            activate = function(ctx)
                EnableTradeMonitor(ctx)
            end,
        },
        {
            id = "ledger.monitor.mission",
            group = ns.T("Monitors", "收支记录"),
            order = 80,
            name = ns.T("Mission Table Monitor", "任务台记录"),
            description = ns.T("Record mission table bonus roll rewards.", "记录任务台额外奖励。"),
            default = false,
            keywords = { "mission", "garrison", "任务台", "账本" },
            activate = function(ctx)
                EnableMissionMonitor(ctx)
            end,
        },
    },
    controls = {
        { type = "header", name = ns.T("Records & Storage", "记录与存储") },
        {
            type = "slider",
            key = "ledger.maxEntries",
            name = ns.T("Record limit", "记录上限"),
            description = ns.T("Maximum number of ledger entries kept in saved variables. Older entries are removed first.",
                "存档中保留的收支记录条数上限，超出后优先移除最旧的记录。"),
            default = MAX_ENTRIES_DEFAULT,
            min = MAX_ENTRIES_MIN,
            max = MAX_ENTRIES_MAX,
            step = 500,
            formatter = function(value)
                local number = math.floor(tonumber(value) or MAX_ENTRIES_DEFAULT)
                return string.format(ns.T("%d entries", "%d 条"), number)
            end,
            keywords = { "ledger", "limit", "storage", "记录", "上限", "存档" },
        },
        {
            type = "boolean",
            key = "ledger.ignoreTransfers",
            default = true,
            name = ns.T("Ignore warband transfers", "忽略战团角色间转移"),
            description = ns.T("Exclude mail and trades between your own characters from summaries and lists.",
                "在汇总与列表中忽略战团内部角色之间的邮件和交易转移。"),
            keywords = { "ledger", "transfer", "ignore", "转移", "忽略", "战团" },
        },
        {
            type = "button",
            key = "ledger.clear",
            name = ns.T("Clear ledger data", "清空账本数据"),
            description = ns.T("Remove all recorded transactions and market statistics.", "清除所有已记录的流水与行情统计。"),
            label = ns.T("Clear Data", "清空数据"),
            confirm = {
                title = ns.T("Clear Ledger Data", "清空账本数据"),
                message = ns.T("Delete all recorded ledger entries and market statistics? This cannot be undone.",
                    "要删除所有已记录的收支条目和行情统计吗？此操作无法撤销。"),
                confirmText = ns.T("Clear", "清空"),
                danger = true,
            },
            keywords = { "ledger", "clear", "reset", "清空", "重置", "账本" },
            onClick = function()
                ClearData()
                ns:Print(ns.T("Ledger data cleared.", "已清空收支账本数据。"))
            end,
        },
    },
    views = {
        {
            id = "ledger.summary",
            title = ns.T("Overview", "流水总览"),
            keywords = { "ledger", "summary", "overview", "收支", "账本", "总览", "汇总" },
            create = function(panel, ctx)
                CreateSummaryView(panel)
                refreshSummaryView = panel.refresh
            end,
            refresh = function(panel, ctx)
                if refreshSummaryView then
                    refreshSummaryView()
                end
            end,
        },
        {
            id = "ledger.auction",
            title = ns.T("Auction House", "拍卖行"),
            keywords = { "ledger", "auction", "sale", "拍卖行", "账本", "成交" },
            create = function(panel, ctx)
                refreshAuctionView = CreateAuctionView(panel)
            end,
            refresh = function(panel, ctx)
                if refreshAuctionView then
                    refreshAuctionView()
                end
            end,
        },
        {
            id = "ledger.vendors",
            title = ns.T("Vendor History", "商人往来"),
            keywords = { "ledger", "vendor", "merchant", "repair", "商人", "账本", "修理" },
            create = function(panel, ctx)
                refreshVendorsView = CreateVendorsView(panel)
            end,
            refresh = function(panel, ctx)
                if refreshVendorsView then
                    refreshVendorsView()
                end
            end,
        },
        {
            id = "ledger.records",
            title = ns.T("Records", "往来记录"),
            keywords = { "ledger", "records", "mail", "trade", "quest", "loot", "账本", "邮件", "交易", "任务" },
            create = function(panel, ctx)
                refreshRecordsView = CreateRecordsView(panel)
            end,
            refresh = function(panel, ctx)
                if refreshRecordsView then
                    refreshRecordsView()
                end
            end,
        },
    },
})
