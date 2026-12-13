local addonName, ns = ...
local L = ns.L

local Coverage = {}
ns.Coverage = Coverage
ns:RegisterModule("Coverage", Coverage)

Coverage.cache = nil

function Coverage:Invalidate()
    self.cache = nil
end

local function AddMissing(list, race, class, faction)
    list[#list + 1] = {
        race = race,
        class = class,
        faction = faction,
    }
end

function Coverage:Get()
    if self.cache then
        return self.cache
    end

    local result = {
        cells = {},
        total = ns.Data.validComboCount,
        covered = 0,
        missing = {},
        factions = {
            Alliance = { total = 0, covered = 0, missing = {} },
            Horde = { total = 0, covered = 0, missing = {} },
        },
        classCounts = {},
        characterCount = 0,
        specCounts = {},
        specChars = {},
        missingSpecs = {},
        coveredSpecCount = 0,
        totalSpecCount = ns.Data.specs and #ns.Data.specs or 0,
        roleCounts = {
            All = { TANK = 0, HEALER = 0, DAMAGER = 0 },
            Alliance = { TANK = 0, HEALER = 0, DAMAGER = 0 },
            Horde = { TANK = 0, HEALER = 0, DAMAGER = 0 },
        },
    }

    local characters = ns.Roster:GetAllCharacters()
    result.characterCount = #characters

    for _, char in ipairs(characters) do
        local race = ns.Data.raceByToken[char.raceFile]
        local classToken = char.classFile and string.upper(char.classFile) or nil
        local class = classToken and ns.Data.classByToken[classToken] or nil

        if race and class and race.classes[class.token] then
            result.cells[race.token] = result.cells[race.token] or {}
            local bucket = result.cells[race.token][class.token]
            if not bucket then
                bucket = { count = 0, chars = {} }
                result.cells[race.token][class.token] = bucket
            end
            bucket.count = bucket.count + 1
            bucket.chars[#bucket.chars + 1] = char
        end

        if class then
            local faction = char.faction or "Unknown"
            result.classCounts[faction] = result.classCounts[faction] or {}
            result.classCounts[faction][class.id] = (result.classCounts[faction][class.id] or 0) + 1
        end

        if char.specID and ns.Data.specByID[char.specID] then
            result.specCounts[char.specID] = (result.specCounts[char.specID] or 0) + 1
            result.specChars[char.specID] = result.specChars[char.specID] or {}
            table.insert(result.specChars[char.specID], char)
        end

        local role = char.role or ns.Data:GetSpecRole(char.specID)
        if role and result.roleCounts.All[role] ~= nil then
            result.roleCounts.All[role] = result.roleCounts.All[role] + 1
            local faction = char.faction
            if faction == "Alliance" or faction == "Horde" then
                result.roleCounts[faction][role] = result.roleCounts[faction][role] + 1
            end
        end
    end

    for _, spec in ipairs(ns.Data.specs or {}) do
        local count = result.specCounts[spec.id] or 0
        if count > 0 then
            result.coveredSpecCount = result.coveredSpecCount + 1
        else
            result.missingSpecs[#result.missingSpecs + 1] = spec
        end
    end

    for _, race in ipairs(ns.Data.races) do
        for _, class in ipairs(ns.Data.classes) do
            if race.classes[class.token] then
                local bucket = result.cells[race.token] and result.cells[race.token][class.token]
                local covered = bucket ~= nil and bucket.count > 0

                if covered then
                    result.covered = result.covered + 1
                else
                    AddMissing(result.missing, race, class, nil)
                end

                local factions = race.faction == "Both" and { "Alliance", "Horde" } or { race.faction }
                for _, faction in ipairs(factions) do
                    local stats = result.factions[faction]
                    stats.total = stats.total + 1

                    local factionCovered = false
                    if bucket then
                        for _, char in ipairs(bucket.chars) do
                            if char.faction == faction then
                                factionCovered = true
                                break
                            end
                        end
                    end

                    if factionCovered then
                        stats.covered = stats.covered + 1
                    else
                        AddMissing(stats.missing, race, class, faction)
                    end
                end
            end
        end
    end

    self.cache = result
    return result
end

function Coverage:GetCell(raceToken, classToken)
    local coverage = self:Get()
    local row = coverage.cells[raceToken]
    return row and row[classToken] or nil
end

function Coverage:GetCoveragePercent(stats)
    if not stats or stats.total <= 0 then
        return 0
    end
    return math.floor((stats.covered / stats.total) * 100 + 0.5)
end
