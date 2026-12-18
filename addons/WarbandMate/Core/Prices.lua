local addonName, ns = ...

-- Shared read-only price service ------------------------------------------------
-- Caches prices in WarbandMateDB.prices, supports optional providers such as
-- Auctionator's public API v1, and provides a user-triggered single-item
-- C_AuctionHouse scan. No third-party addon is required.
local Prices = {}
ns.Prices = Prices

local SCHEMA_VERSION = 1
local MAX_ENTRIES = 5000
local CACHE_TTL = 6 * 60 * 60
local MISS_TTL = 30
local CALLER_ID = "WarbandMate"

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    items = {},
    updatedAt = 0,
}

local function Now()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end

local function MergeDefaults(dst, src)
    for key, value in pairs(src) do
        if type(value) == "table" then
            if type(dst[key]) ~= "table" then
                dst[key] = {}
            end
            if next(value) == nil and next(dst[key]) == nil then
                dst[key] = {}
            else
                MergeDefaults(dst[key], value)
            end
        elseif dst[key] == nil then
            dst[key] = value
        end
    end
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

local function CopyEntry(entry)
    if type(entry) ~= "table" then
        return nil
    end
    return {
        itemID = entry.itemID,
        price = entry.price,
        unit = entry.unit or entry.price,
        source = entry.source,
        scannedAt = entry.scannedAt,
        ageDays = entry.ageDays,
        exact = entry.exact,
        manual = entry.manual,
        quantity = entry.quantity,
    }
end

function Prices:EnsureDB()
    local root = rawget(_G, "WarbandMateDB")
    if type(root) ~= "table" then
        root = {}
        _G.WarbandMateDB = root
    end
    if type(root.prices) ~= "table" then
        root.prices = {}
    end
    local db = root.prices
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    if type(db.items) ~= "table" then
        db.items = {}
    end
    self.db = db
    self.misses = self.misses or {}
    if not self.providerOrder then
        self.providerOrder = {}
        self.providers = {}
    end
    return db
end

function Prices:RegisterProvider(source, getter)
    if type(source) ~= "string" or source == "" or type(getter) ~= "function" then
        return false, "invalid provider"
    end
    self.providerOrder = self.providerOrder or {}
    self.providers = self.providers or {}
    if not self.providers[source] then
        self.providerOrder[#self.providerOrder + 1] = source
    end
    self.providers[source] = getter
    return true
end

function Prices:UnregisterProvider(source)
    if type(source) ~= "string" or not self.providers or not self.providers[source] then
        return false
    end
    self.providers[source] = nil
    for index = #(self.providerOrder or {}), 1, -1 do
        if self.providerOrder[index] == source then
            table.remove(self.providerOrder, index)
            break
        end
    end
    return true
end

-- Auctionator public API v1 (optional, read-only) -----------------------------
local function AuctionatorGetter(itemID, link)
    local addon = rawget(_G, "Auctionator")
    local api = addon and addon.API and addon.API.v1
    if type(api) ~= "table" then
        return nil
    end
    local price
    if type(api.GetAuctionPriceByItemID) == "function" then
        local ok, value = pcall(api.GetAuctionPriceByItemID, CALLER_ID, itemID)
        if ok and type(value) == "number" and value > 0 then
            price = value
        end
    end
    if not price and link and type(api.GetAuctionPriceByItemLink) == "function" then
        local ok, value = pcall(api.GetAuctionPriceByItemLink, CALLER_ID, link)
        if ok and type(value) == "number" and value > 0 then
            price = value
        end
    end
    if not price then
        return nil
    end
    local ageDays
    if type(api.GetAuctionAgeByItemID) == "function" then
        local ok, value = pcall(api.GetAuctionAgeByItemID, CALLER_ID, itemID)
        if ok and type(value) == "number" then
            ageDays = value
        end
    end
    if not ageDays and link and type(api.GetAuctionAgeByItemLink) == "function" then
        local ok, value = pcall(api.GetAuctionAgeByItemLink, CALLER_ID, link)
        if ok and type(value) == "number" then
            ageDays = value
        end
    end
    local exact
    if type(api.IsAuctionDataExactByItemID) == "function" then
        local ok, value = pcall(api.IsAuctionDataExactByItemID, CALLER_ID, itemID)
        if ok then
            exact = value and true or false
        end
    end
    return {
        price = price,
        unit = price,
        ageDays = ageDays,
        exact = exact,
    }
end

local function NormalizeProviderResult(itemID, raw, source, scannedAt)
    local price, unit, ageDays, exact
    if type(raw) == "number" then
        price = raw
        unit = raw
    elseif type(raw) == "table" then
        price = tonumber(raw.price or raw.unit)
        unit = tonumber(raw.unit or raw.price)
        ageDays = tonumber(raw.ageDays)
        exact = raw.exact
    end
    if not price or price <= 0 then
        return nil
    end
    return {
        itemID = itemID,
        price = price,
        unit = unit or price,
        source = source,
        scannedAt = scannedAt or Now(),
        ageDays = ageDays,
        exact = exact,
    }
end

function Prices:Trim()
    local db = self:EnsureDB()
    local count = 0
    local oldest = {}
    for itemID, entry in pairs(db.items) do
        count = count + 1
        if type(entry) == "table" and not entry.manual then
            oldest[#oldest + 1] = {
                itemID = itemID,
                scannedAt = tonumber(entry.scannedAt) or 0,
            }
        end
    end
    if count <= MAX_ENTRIES then
        return
    end
    table.sort(oldest, function(a, b)
        if a.scannedAt == b.scannedAt then
            return tostring(a.itemID) < tostring(b.itemID)
        end
        return a.scannedAt < b.scannedAt
    end)
    local removeCount = count - MAX_ENTRIES
    for index = 1, math.min(removeCount, #oldest) do
        db.items[oldest[index].itemID] = nil
    end
end

function Prices:StoreEntry(itemID, entry)
    local db = self:EnsureDB()
    db.items[itemID] = entry
    db.updatedAt = Now()
    if self.misses then
        self.misses[itemID] = nil
    end
    self:Trim()
    return entry
end

function Prices:Get(itemID, link, options)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return nil
    end
    options = options or {}
    local db = self:EnsureDB()
    local now = Now()
    local cached = db.items[itemID]
    if cached and cached.manual then
        return CopyEntry(cached)
    end
    if cached and not options.force and (now - (tonumber(cached.scannedAt) or 0)) < CACHE_TTL then
        return CopyEntry(cached)
    end
    if options.noProviders then
        if cached then
            local copy = CopyEntry(cached)
            copy.stale = true
            return copy
        end
        return nil
    end
    self.misses = self.misses or {}
    if not options.force and self.misses[itemID] and (now - self.misses[itemID]) < MISS_TTL then
        if cached then
            local copy = CopyEntry(cached)
            copy.stale = true
            return copy
        end
        return nil
    end

    local sourceName, result
    for _, source in ipairs(self.providerOrder or {}) do
        local getter = self.providers and self.providers[source]
        if type(getter) == "function" then
            local ok, raw = pcall(getter, itemID, link)
            if ok and raw ~= nil then
                local normalized = NormalizeProviderResult(itemID, raw, source, now)
                if normalized then
                    sourceName = source
                    result = normalized
                    break
                end
            end
        end
    end
    if result then
        self:StoreEntry(itemID, result)
        return CopyEntry(result)
    end
    self.misses[itemID] = now
    if cached then
        local copy = CopyEntry(cached)
        copy.stale = true
        return copy
    end
    return nil
end

function Prices:Refresh(itemID, link)
    return self:Get(itemID, link, { force = true })
end

function Prices:GetPrice(itemID, link, options)
    local entry = self:Get(itemID, link, options)
    return entry and entry.price or nil
end

function Prices:SetManual(itemID, price)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return false, "invalid item"
    end
    local db = self:EnsureDB()
    if price == nil or tonumber(price) == nil or tonumber(price) <= 0 then
        db.items[itemID] = nil
        db.updatedAt = Now()
        return true
    end
    local value = tonumber(price)
    self:StoreEntry(itemID, {
        itemID = itemID,
        price = value,
        unit = value,
        source = "manual",
        scannedAt = Now(),
        manual = true,
        exact = true,
    })
    return true
end

function Prices:Clear()
    local db = self:EnsureDB()
    db.items = {}
    db.updatedAt = 0
    self.misses = {}
    return true
end

function Prices:GetDiagnostics()
    local db = self:EnsureDB()
    local count = 0
    for _ in pairs(db.items) do
        count = count + 1
    end
    local names = self.providerOrder and table.concat(self.providerOrder, ", ") or ""
    return {
        entries = count,
        updatedAt = db.updatedAt or 0,
        providers = names,
        providerCount = self.providerOrder and #self.providerOrder or 0,
    }
end

-- Built-in read-only single-item Auction House scan ----------------------------
function Prices:IsAuctionHouseOpen()
    local frame = rawget(_G, "AuctionHouseFrame")
    if frame and type(frame.IsShown) == "function" then
        local ok, shown = pcall(frame.IsShown, frame)
        if ok and shown then
            return true
        end
    end
    return false
end

function Prices:ScanItem(itemID)
    itemID = tonumber(itemID)
    if not itemID or itemID <= 0 then
        return false, "invalid_item"
    end
    local ah = rawget(_G, "C_AuctionHouse")
    if type(ah) ~= "table" or type(ah.SendSearchQuery) ~= "function" then
        return false, "no_api"
    end
    if not self:IsAuctionHouseOpen() then
        return false, "auction_house_closed"
    end
    local now = Now()
    if self.pendingSearch and (now - (self.pendingSearch.at or 0)) < 5 then
        return false, "busy"
    end
    local itemKey
    if type(ah.MakeItemKey) == "function" then
        local ok, key = pcall(ah.MakeItemKey, itemID)
        if ok and type(key) == "table" then
            itemKey = key
        end
    end
    if not itemKey then
        return false, "no_api"
    end
    local ok = pcall(ah.SendSearchQuery, itemKey, { sortOrder = 0, reverseSort = false }, false)
    if not ok then
        return false, "query_failed"
    end
    self.pendingSearch = {
        itemID = itemID,
        itemKey = itemKey,
        at = now,
    }
    return true
end

function Prices:OnSearchResults(kind, payload)
    local pending = self.pendingSearch
    if not pending then
        return nil
    end
    local ah = rawget(_G, "C_AuctionHouse")
    if type(ah) ~= "table" then
        return nil
    end
    local itemID = pending.itemID
    local price, quantity
    if kind == "commodity" then
        if tonumber(payload) ~= itemID then
            return nil
        end
        if type(ah.GetNumCommoditySearchResults) ~= "function"
            or type(ah.GetCommoditySearchResultInfo) ~= "function" then
            return nil
        end
        local okNum, num = pcall(ah.GetNumCommoditySearchResults, itemID)
        if not okNum then
            return nil
        end
        for index = 1, tonumber(num) or 0 do
            local okInfo, info = pcall(ah.GetCommoditySearchResultInfo, itemID, index)
            if okInfo and type(info) == "table" then
                local unit = tonumber(info.unitPrice)
                if unit and unit > 0 then
                    if not price or unit < price then
                        price = unit
                    end
                    quantity = (quantity or 0) + (tonumber(info.quantity) or 0)
                end
            end
        end
    else
        if type(payload) == "table" and payload.itemID
            and tonumber(payload.itemID) ~= itemID then
            return nil
        end
        if type(ah.GetNumItemSearchResults) ~= "function"
            or type(ah.GetItemSearchResultInfo) ~= "function" then
            return nil
        end
        local key = pending.itemKey
        local okNum, num = pcall(ah.GetNumItemSearchResults, key)
        if not okNum then
            return nil
        end
        for index = 1, tonumber(num) or 0 do
            local okInfo, info = pcall(ah.GetItemSearchResultInfo, key, index)
            if okInfo and type(info) == "table" then
                local unit = tonumber(info.buyoutAmount or info.bidAmount)
                if unit and unit > 0 then
                    if not price or unit < price then
                        price = unit
                    end
                    quantity = (quantity or 0) + (tonumber(info.quantity) or 1)
                end
            end
        end
    end
    self.pendingSearch = nil
    if price then
        local entry = {
            itemID = itemID,
            price = price,
            unit = price,
            source = "warbandmate",
            scannedAt = Now(),
            exact = kind ~= "commodity",
            ageDays = 0,
            quantity = quantity,
        }
        self:StoreEntry(itemID, entry)
        return CopyEntry(entry)
    end
    self.misses = self.misses or {}
    self.misses[itemID] = Now()
    return nil
end

-- Command interface ------------------------------------------------------------
local function ParseItemArg(rest)
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if rest == "" then
        return nil
    end
    local itemID = tonumber(rest:match("^%d+$"))
    if not itemID then
        itemID = tonumber(rest:match("item:(%d+)")) or tonumber(rest:match("itemID:(%d+)"))
    end
    return itemID
end

local function RunPriceCommand(rest)
    local text = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local lower = string.lower(text)
    local first, afterFirst = text:match("^(%S+)%s*(.-)$")
    if first and string.lower(first) == "scan" then
        local itemID = ParseItemArg(afterFirst)
        if not itemID then
            ns:Print(ns.T("Usage: /wm price [itemID | scan <itemID> | clear | status]", "用法：/wm price [物品ID | scan <物品ID> | clear | status]"))
            return
        end
        local okScan, reason = Prices:ScanItem(itemID)
        if okScan then
            ns:Print(string.format(ns.T("Price scan queued for item #%d.", "已排队扫描物品 #%d 的价格。"), itemID))
        elseif reason == "auction_house_closed" then
            ns:Print(ns.T("Open the Auction House before scanning prices.", "请先打开拍卖行再扫描价格。"))
        elseif reason == "busy" then
            ns:Print(ns.T("A price scan is already in progress.", "已有价格扫描正在进行。"))
        else
            ns:Print(ns.T("Price scan is unavailable right now.", "当前无法扫描拍卖价格。"))
        end
        return
    end
    if lower == "clear" then
        Prices:Clear()
        ns:Print(ns.T("Price cache cleared.", "价格缓存已清空。"))
        return
    end
    if lower == "" or lower == "status" then
        local info = Prices:GetDiagnostics()
        local providers = info.providers ~= "" and info.providers or ns.T("none", "无")
        ns:Print(string.format(ns.T("Price cache: %d items; providers: %s", "价格缓存：%d 条；来源：%s"),
            info.entries, providers))
        return
    end
    local itemID = ParseItemArg(text)
    if not itemID then
        ns:Print(ns.T("Usage: /wm price [itemID | scan <itemID> | clear | status]", "用法：/wm price [物品ID | scan <物品ID> | clear | status]"))
        return
    end
    local link = text:find("item:", 1, true) and text or nil
    local entry = Prices:Get(itemID, link)
    if not entry then
        ns:Print(string.format(ns.T("No cached price for item #%d.", "没有物品 #%d 的缓存价格。"), itemID))
        return
    end
    local source = entry.source or ns.T("unknown", "未知")
    ns:Print(string.format(ns.T("Item #%d price: %s (source: %s)", "物品 #%d 价格：%s（来源：%s）"),
        itemID, FormatMoney(entry.price), source))
end

Prices:RegisterProvider("auctionator", AuctionatorGetter)
Prices:EnsureDB()
if ns.API and type(ns.API.RegisterService) == "function" then
    ns.API:RegisterService("prices", 1, Prices)
end
if ns.API and type(ns.API.RegisterCommand) == "function" then
    ns.API:RegisterCommand("price", {
        usage = "/wm price [itemID | scan <itemID> | clear | status]",
        help = ns.T("Query cached market prices or scan one item at the Auction House.", "查询缓存市场价，或在拍卖行扫描单个物品。"),
        run = RunPriceCommand,
    })
end
if ns.Runtime and type(ns.Runtime.RegisterEvent) == "function" then
    ns.Runtime:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
        local entry = Prices:OnSearchResults("commodity", itemID)
        if entry then
            ns:Print(string.format(ns.T("Auction price cached for item #%d: %s", "已缓存物品 #%d 的拍卖价：%s"),
                entry.itemID, FormatMoney(entry.price)))
        end
    end)
    ns.Runtime:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey)
        local entry = Prices:OnSearchResults("item", itemKey)
        if entry then
            ns:Print(string.format(ns.T("Auction price cached for item #%d: %s", "已缓存物品 #%d 的拍卖价：%s"),
                entry.itemID, FormatMoney(entry.price)))
        end
    end)
end
