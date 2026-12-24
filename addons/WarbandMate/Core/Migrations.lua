local addonName, ns = ...

-- Central persisted migration registry. Each database owns a `migrations`
-- table keyed by a stable migration id; modules never write ad-hoc migration
-- flags into settings or schema-version fields.
local Migrations = {}
ns.Migrations = Migrations

function Migrations:EnsureTable(db)
    if type(db) ~= "table" then
        return nil
    end
    if type(db.migrations) ~= "table" then
        db.migrations = {}
    end
    return db.migrations
end

function Migrations:HasRun(db, key)
    if type(db) ~= "table" or type(key) ~= "string" or key == "" then
        return false
    end
    local migrations = self:EnsureTable(db)
    return migrations[key] ~= nil
end

function Migrations:Run(db, key, callback, opts)
    opts = type(opts) == "table" and opts or {}
    local migrations = self:EnsureTable(db)
    if not migrations or type(key) ~= "string" or key == "" then
        return false
    end
    if migrations[key] ~= nil and opts.force ~= true then
        return false
    end
    if type(callback) ~= "function" then
        migrations[key] = opts.token or true
        return true
    end
    local ok, result = pcall(callback, db)
    if not ok then
        if ns.LogError then
            ns:LogError("migration:" .. key, tostring(result))
        end
        return false
    end
    if result == false then
        migrations[key] = opts.token or true
        return false
    end
    migrations[key] = opts.token or true
    return true
end

function Migrations:List(db)
    local migrations = self:EnsureTable(db)
    local keys = {}
    for key in pairs(migrations) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end
