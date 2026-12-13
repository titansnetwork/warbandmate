local addonName, ns = ...
local L = ns.L

local Gold = {}
ns.Gold = Gold

local SCHEMA_VERSION = 1
local MAX_ENTRIES = 500

local defaults = {
    schemaVersion = SCHEMA_VERSION,
    ledger = {},
    lastMoney = {},
    names = {},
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

local function GetCharInfo()
    if WarbandMateAPI and WarbandMateAPI.GetCurrentCharacter then
        local char = WarbandMateAPI:GetCurrentCharacter()
        if char and char.key then
            return char.key, char.name, char.realm
        end
    end
    local name, realm = UnitFullName("player")
    if not name then
        return nil, nil, nil
    end
    realm = realm or GetRealmName() or ""
    return name .. "-" .. realm, name, realm
end

function Gold:EnsureDB()
    if self.db then
        return self.db
    end
    local db = WarbandMate_GoldDB
    if type(db) ~= "table" then
        db = {}
        WarbandMate_GoldDB = db
    end
    MergeDefaults(db, defaults)
    db.schemaVersion = SCHEMA_VERSION
    self.db = db
    return db
end

function Gold:Record()
    local db = self:EnsureDB()
    local key, name, realm = GetCharInfo()
    if not key then
        return false
    end

    local money = GetMoney and GetMoney() or 0
    local previous = db.lastMoney[key]
    db.lastMoney[key] = money
    db.names[key] = name or key

    if previous and previous ~= money then
        table.insert(db.ledger, 1, {
            at = time(),
            key = key,
            name = name or key,
            realm = realm,
            delta = money - previous,
            total = money,
        })
        while #db.ledger > MAX_ENTRIES do
            table.remove(db.ledger)
        end
    end

    if WarbandMateAPI and WarbandMateAPI.RequestRefresh then
        WarbandMateAPI:RequestRefresh()
    end
    return true
end

function Gold:GetTotal()
    local db = self:EnsureDB()
    local total = 0
    local count = 0
    for _, money in pairs(db.lastMoney) do
        total = total + (money or 0)
        count = count + 1
    end
    if count == 0 then
        for _, char in ipairs(WarbandMateAPI and WarbandMateAPI:GetCharacters() or {}) do
            total = total + (char.gold or 0)
            count = count + 1
        end
    end
    return total, count
end

function Gold:GetCurrent()
    local db = self:EnsureDB()
    local key = GetCharInfo()
    if not key then
        return 0
    end
    return db.lastMoney[key] or (GetMoney and GetMoney() or 0)
end

function Gold:GetHistory(limit)
    local db = self:EnsureDB()
    local result = {}
    for index = 1, math.min(#db.ledger, limit or 20) do
        result[#result + 1] = db.ledger[index]
    end
    return result
end

function Gold:GetEntryCount()
    local db = self:EnsureDB()
    return #db.ledger
end

function Gold:RegisterStream()
    if not WarbandMateAPI or not WarbandMateAPI.DataHub then
        return
    end
    WarbandMateAPI.DataHub:RegisterStream({
        id = "gold.ledger",
        version = 1,
        title = L.WM_GOLD_TITLE,
        poll = 30,
        collect = function(ctx)
            for _, entry in ipairs(Gold:GetHistory(100)) do
                ctx.acquireRow({
                    at = entry.at,
                    key = entry.key,
                    name = entry.name,
                    delta = entry.delta,
                    total = entry.total,
                })
            end
        end,
    })
end

function Gold:RegisterService()
    if not WarbandMateAPI or not WarbandMateAPI.RegisterService then
        return
    end
    WarbandMateAPI:RegisterService("gold", {
        Record = function()
            return Gold:Record()
        end,
        GetTotal = function()
            return Gold:GetTotal()
        end,
        GetHistory = function(_, limit)
            return Gold:GetHistory(limit)
        end,
    })
end

if WarbandMateAPI and WarbandMateAPI.RegisterEvent then
    WarbandMateAPI:RegisterEvent("PLAYER_MONEY", function()
        Gold:Record()
    end)
    WarbandMateAPI:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        Gold:Record()
    end)
end

Gold:RegisterStream()
Gold:RegisterService()
