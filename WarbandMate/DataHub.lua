local addonName, ns = ...

-- Small read-only data hub shared by the host and optional plug-ins.
-- Providers expose rows on demand; consumers can ask for a cached snapshot.
local DataHub = {}
ns.DataHub = DataHub

DataHub.streams = {}
DataHub.streamOrder = {}
DataHub.subscribers = {}
DataHub.cache = {}

local DEFAULT_POLL = 30

local function IsValidID(id)
    return type(id) == "string" and id ~= ""
end

function DataHub:RegisterStream(provider)
    if type(provider) ~= "table" or not IsValidID(provider.id) then
        return false, "invalid stream"
    end
    if type(provider.collect) ~= "function" then
        return false, "stream collect() required"
    end
    if self.streams[provider.id] then
        return false, "stream already registered: " .. provider.id
    end

    provider.poll = tonumber(provider.poll) or DEFAULT_POLL
    provider.version = tonumber(provider.version) or 1
    provider.rows = nil

    self.streams[provider.id] = provider
    self.streamOrder[#self.streamOrder + 1] = provider
    return true
end

function DataHub:GetStream(id)
    return self.streams[id]
end

function DataHub:GetStreams()
    return self.streamOrder
end

function DataHub:Invalidate(id)
    if id then
        self.cache[id] = nil
    else
        self.cache = {}
    end
    self:Publish(id)
end

function DataHub:Collect(id, force)
    local provider = self.streams[id]
    if not provider then
        return nil
    end

    local cached = self.cache[id]
    if not force and cached then
        local age = time() - (cached.updatedAt or 0)
        if age < provider.poll then
            return cached
        end
    end

    local ctx = {
        streamID = id,
        rows = {},
    }
    ctx.acquireRow = function(rowOrSelf, maybeRow)
        local row = maybeRow or rowOrSelf
        if row ~= ctx and type(row) == "table" then
            ctx.rows[#ctx.rows + 1] = row
        end
    end

    local ok, err = pcall(provider.collect, ctx)
    if not ok then
        ns:Debug("DataHub[" .. id .. "]: " .. tostring(err))
        return nil
    end

    local snapshot = {
        id = id,
        rows = ctx.rows,
        version = provider.version,
        updatedAt = time(),
    }
    self.cache[id] = snapshot
    self:Publish(id, snapshot)
    return snapshot
end

function DataHub:GetSnapshot(id, force)
    return self:Collect(id, force)
end

function DataHub:Subscribe(id, callback)
    if type(callback) ~= "function" then
        return nil
    end
    local token = {
        id = id,
        callback = callback,
    }
    self.subscribers[#self.subscribers + 1] = token
    return token
end

function DataHub:Unsubscribe(token)
    if not token then
        return false
    end
    for index = #self.subscribers, 1, -1 do
        if self.subscribers[index] == token then
            table.remove(self.subscribers, index)
            return true
        end
    end
    return false
end

function DataHub:Publish(id, snapshot)
    for index = 1, #self.subscribers do
        local token = self.subscribers[index]
        if token.id == "*" or token.id == id then
            local ok, err = pcall(token.callback, snapshot)
            if not ok then
                ns:Debug("DataHub subscriber failed: " .. tostring(err))
            end
        end
    end
end

if ns.API then
    ns.API.DataHub = DataHub
end
