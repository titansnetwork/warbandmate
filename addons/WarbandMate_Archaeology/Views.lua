local addonName, ns = ...

local L = ns.L

local Views = {}
ns.Views = Views

local refreshers = setmetatable({}, { __mode = "k" })

local ARCHAEOLOGY_SKILL_LINE = 794
local MAX_RACES = 64

local function GetUI()
    if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and type(ui) == "table" then
            return ui
        end
    end
    return nil
end

local function PrepareViewData(ctx)
    if type(ctx) ~= "table" then
        return
    end
    local module = ctx.module
    if type(module) == "table" then
        if type(module.db) ~= "table" and type(ctx.db) == "table" then
            module.db = ctx.db
        end
        if type(module.db) == "table" then
            if type(module.db.data) ~= "table" then
                module.db.data = {}
            end
            if type(ctx.db) ~= "table" then
                ctx.db = module.db
            end
        end
    end
    if type(ctx.db) == "table" and type(ctx.db.data) ~= "table" then
        ctx.db.data = {}
    end
end

local function ParseSkillInfo(info)
    if type(info) ~= "table" then
        return nil
    end
    local rank = tonumber(info.rank or info.skillRank or info.currentRank or info.skillLevel or info.rankValue)
    if rank == nil then
        return nil
    end
    local maxRank = tonumber(info.maxRank or info.skillMaxRank or info.maxSkillLevel or info.maxRankValue) or 0
    local modifier = tonumber(info.modifier or info.skillModifier) or 0
    return rank, maxRank, modifier
end

local function SkillFromProfessions(slot)
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
        return nil
    end
    local ok, prof1, prof2, archaeology, fishing, cooking = pcall(GetProfessions)
    if not ok then
        return nil
    end
    local slots = { prof1, prof2, archaeology, fishing, cooking }
    local index = slot and slots[slot] or nil
    if type(index) ~= "number" then
        return nil
    end
    local okInfo, name, icon, skillLevel, maxSkillLevel, numAbilities, spellOffset, skillLine, skillModifier = pcall(GetProfessionInfo, index)
    if not okInfo then
        return nil
    end
    if type(name) ~= "string" and type(skillLevel) ~= "number" then
        return nil
    end
    return tonumber(skillLevel) or 0, tonumber(maxSkillLevel) or 0, tonumber(skillModifier) or 0
end

local function SkillFromCGame(skillLineID, fallbackName)
    local info = C_SkillInfo
    if type(info) ~= "table" then
        return nil
    end
    if type(info.GetSkillLineInfoByID) == "function" then
        local ok, value = pcall(info.GetSkillLineInfoByID, skillLineID)
        if ok then
            local rank, maxRank, modifier = ParseSkillInfo(value)
            if rank then
                return rank, maxRank, modifier
            end
        end
    end
    if type(info.GetNumSkillLines) == "function" and type(info.GetSkillLineInfo) == "function" then
        local okCount, count = pcall(info.GetNumSkillLines)
        if okCount and type(count) == "number" then
            for index = 1, count do
                local ok, value = pcall(info.GetSkillLineInfo, index)
                if ok and type(value) == "table" then
                    local id = tonumber(value.skillLine or value.skillLineID or value.skillID or value.id)
                    if id == skillLineID or (type(fallbackName) == "string" and value.name == fallbackName) then
                        local rank, maxRank, modifier = ParseSkillInfo(value)
                        if rank then
                            return rank, maxRank, modifier
                        end
                    end
                end
            end
        end
    end
    return nil
end

local function SkillFromLegacy(fallbackName)
    if type(GetNumSkillLines) ~= "function" or type(GetSkillLineInfo) ~= "function" then
        return nil
    end
    local okCount, count = pcall(GetNumSkillLines)
    if not okCount or type(count) ~= "number" then
        return nil
    end
    for index = 1, count do
        local ok, name, header, isExpanded, skillRank, numTempPoints, skillModifier, skillMaxRank = pcall(GetSkillLineInfo, index)
        if ok and type(name) == "string" and name == fallbackName then
            return tonumber(skillRank) or 0, tonumber(skillMaxRank) or 0, tonumber(skillModifier) or 0
        end
    end
    return nil
end

local function SkillFromService(professionID)
    local api = WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "professions")
    if not ok or type(service) ~= "table" or type(service.GetSkill) ~= "function" then
        return nil
    end
    local okSkill, rank, maxRank, modifier = pcall(service.GetSkill, service, professionID)
    if okSkill and type(rank) == "number" then
        return rank, type(maxRank) == "number" and maxRank or 0, type(modifier) == "number" and modifier or 0
    end
    return nil
end

local function GetSkill(skillLineID, professionSlot, professionID, fallbackName)
    local rank, maxRank, modifier = SkillFromProfessions(professionSlot)
    if rank then
        return rank, maxRank, modifier
    end
    rank, maxRank, modifier = SkillFromCGame(skillLineID, fallbackName)
    if rank then
        return rank, maxRank, modifier
    end
    rank, maxRank, modifier = SkillFromLegacy(fallbackName)
    if rank then
        return rank, maxRank, modifier
    end
    return SkillFromService(professionID)
end

local function GetArchaeologySkill()
    return GetSkill(ARCHAEOLOGY_SKILL_LINE, 3, "archaeology", L.SKILL_NAME)
end

local function FormatSkillValue(rank, maxRank)
    if type(rank) ~= "number" then
        return L.VALUE_NOT_LEARNED
    end
    if type(maxRank) == "number" and maxRank > 0 then
        return string.format(L.SKILL_FORMAT, rank, maxRank)
    end
    return tostring(rank)
end

local function FormatBonus(modifier)
    modifier = tonumber(modifier) or 0
    if modifier > 0 then
        return string.format(L.BONUS_FORMAT, modifier)
    end
    return L.VALUE_NONE
end

local function GetDigSiteCount()
    local research = C_ResearchInfo
    if type(research) ~= "table" or type(research.GetDigSitesForMap) ~= "function" then
        return nil
    end
    local map = C_Map
    if type(map) ~= "table" or type(map.GetBestMapForUnit) ~= "function" then
        return nil
    end
    local okMap, mapID = pcall(map.GetBestMapForUnit, "player")
    if not okMap or type(mapID) ~= "number" then
        return nil
    end
    local ok, sites = pcall(research.GetDigSitesForMap, mapID)
    if ok and type(sites) == "table" then
        return #sites
    end
    return nil
end

local function QueryArchaeologyRaces()
    local races = {}
    local apiAvailable = false

    local function AddRace(index, name, texture, itemID, collected, required, maxFragments)
        if type(name) ~= "string" or name == "" or name == "UNKNOWN" then
            return false
        end
        local artifacts = nil
        if type(GetNumArtifactsByRace) == "function" then
            local ok, count = pcall(GetNumArtifactsByRace, index)
            if ok and type(count) == "number" then
                artifacts = count
            end
        end
        local raceTexture = nil
        if type(texture) == "string" and texture ~= "" then
            raceTexture = texture
        elseif type(texture) == "number" and texture > 0 then
            raceTexture = texture
        end
        races[#races + 1] = {
            index = index,
            name = name,
            texture = raceTexture,
            itemID = itemID,
            collected = tonumber(collected) or 0,
            required = tonumber(required) or 0,
            maxFragments = tonumber(maxFragments) or 0,
            artifacts = artifacts,
        }
        return true
    end

    if type(GetNumArchaeologyRaces) == "function" and type(GetArchaeologyRaceInfo) == "function" then
        local okCount, count = pcall(GetNumArchaeologyRaces)
        if okCount and type(count) == "number" and count > 0 then
            apiAvailable = true
            for index = 1, math.min(count, MAX_RACES) do
                local ok, name, texture, itemID, collected, required, maxFragments = pcall(GetArchaeologyRaceInfo, index)
                if ok then
                    AddRace(index, name, texture, itemID, collected, required, maxFragments)
                end
            end
        end
    end

    if not apiAvailable and type(GetArchaeologyRaceInfo) == "function" then
        local misses = 0
        for index = 1, MAX_RACES do
            local ok, name, texture, itemID, collected, required, maxFragments = pcall(GetArchaeologyRaceInfo, index)
            local added = ok and AddRace(index, name, texture, itemID, collected, required, maxFragments)
            if added then
                misses = 0
                apiAvailable = true
            else
                misses = misses + 1
                if misses >= 2 then
                    break
                end
            end
        end
    end

    return races, apiAvailable
end

local function AddStatPair(UI, parent, x, y, labelWidth, valueWidth, label, value)
    local labelText = UI:CreateLabel(parent, {
        kind = "secondary",
        text = label,
        x = x,
        y = y,
        width = labelWidth,
        wrap = false,
    })
    local valueText = UI:CreateLabel(parent, {
        kind = "value",
        text = value,
        x = x + labelWidth,
        y = y,
        width = valueWidth,
        wrap = false,
    })
    return labelText, valueText
end

function Views.CreateOverview(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local left = UI:CreatePanel(parent, {
        variant = "panel",
        width = 468,
        height = 164,
        x = 0,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })
    local right = UI:CreatePanel(parent, {
        variant = "panel",
        width = 456,
        height = 164,
        x = 492,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })

    local professionIcon = UI.Data and type(UI.Data.ProfessionIcon) == "function"
        and UI.Data.ProfessionIcon("archaeology") or nil
    if professionIcon then
        UI:CreateIcon(left, {
            size = 16,
            point = "TOPLEFT",
            relativePoint = "TOPLEFT",
            x = 16,
            y = -13,
            icon = professionIcon,
        })
    end
    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = L.SECTION_SKILL,
        x = professionIcon and 38 or 16,
        y = -15,
        width = professionIcon and 238 or 260,
        wrap = false,
    })
    local skillLabel = UI:CreateLabel(left, {
        kind = "secondary",
        text = L.LABEL_SKILL,
        x = 16,
        y = -42,
        width = 150,
        wrap = false,
    })
    local skillBar = UI:CreateInlineProgress(left, {
        point = "TOPLEFT",
        x = 166,
        y = -38,
    })
    local bonusLabel, bonusValue = AddStatPair(UI, left, 16, -66, 150, 280, L.LABEL_SKILL_BONUS, L.VALUE_NONE)
    local digLabel, digValue = AddStatPair(UI, left, 16, -90, 150, 280, L.LABEL_DIG_SITES, L.VALUE_NOT_AVAILABLE)

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.SECTION_RACES,
        x = 16,
        y = -15,
        width = 260,
        wrap = false,
    })
    local racesLabel, racesValue = AddStatPair(UI, right, 16, -42, 170, 250, L.LABEL_RACES, L.VALUE_NOT_AVAILABLE)
    local artifactsLabel, artifactsValue = AddStatPair(UI, right, 16, -66, 170, 250, L.LABEL_ARTIFACTS, L.VALUE_NOT_AVAILABLE)

    local empty = UI:CreateEmptyState(parent, {
        text = L.OVERVIEW_UNAVAILABLE,
        x = 0,
        y = -190,
        width = 900,
    })

    local refresh
    local refreshButton = UI:CreateButton(right, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -16,
        y = -10,
        onClick = function()
            if refresh then
                refresh()
            end
        end,
    })

    refresh = function()
        local rank, maxRank, modifier = GetArchaeologySkill()
        local skillText = FormatSkillValue(rank, maxRank)
        if type(rank) == "number" and type(maxRank) == "number" and maxRank > 0 then
            skillBar:SetValue(rank, maxRank, skillText)
        else
            skillBar:SetValue(0, 0, skillText)
        end
        bonusValue:SetText(FormatBonus(modifier))

        local digSites = GetDigSiteCount()
        digValue:SetText(digSites and tostring(digSites) or L.VALUE_NOT_AVAILABLE)

        local races = QueryArchaeologyRaces()
        local totalRaces = #races
        local withFragments = 0
        local artifactTotal = 0
        local hasArtifacts = false
        for index = 1, totalRaces do
            local race = races[index]
            if race.collected > 0 then
                withFragments = withFragments + 1
            end
            if type(race.artifacts) == "number" then
                artifactTotal = artifactTotal + race.artifacts
                hasArtifacts = true
            end
        end
        if totalRaces > 0 then
            racesValue:SetText(string.format(L.RACES_FORMAT, withFragments, totalRaces))
        else
            racesValue:SetText(L.VALUE_NOT_AVAILABLE)
        end
        artifactsValue:SetText(hasArtifacts and tostring(artifactTotal) or L.VALUE_NOT_AVAILABLE)

        if totalRaces > 0 then
            empty:Hide()
        else
            empty:SetText(L.OVERVIEW_UNAVAILABLE)
            empty:Show()
        end
    end

    refreshers[parent] = refresh
    refresh()
end

function Views.CreateProgress(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local races = {}
    local UpdateList

    local summaryLabel = UI:CreateLabel(parent, {
        kind = "muted",
        text = "",
        x = 0,
        y = -5,
        width = 520,
        wrap = false,
    })

    local refreshAll
    local refreshButton = UI:CreateButton(parent, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = parent,
        relativePoint = "TOPRIGHT",
        x = -24,
        y = 0,
        onClick = function()
            if refreshAll then
                refreshAll()
            end
        end,
    })

    UI:CreateLabel(parent, {
        kind = "columnHeader",
        text = L.COLUMN_RACE,
        x = 8,
        y = -30,
        width = 180,
        wrap = false,
    })

    UI:CreateLabel(parent, {
        kind = "columnHeader",
        text = L.COLUMN_FRAGMENTS,
        x = 190,
        y = -30,
        width = 340,
        wrap = false,
    })

    UI:CreateLabel(parent, {
        kind = "columnHeader",
        text = L.COLUMN_ARTIFACTS,
        x = 560,
        y = -30,
        width = 180,
        wrap = false,
    })

    local function BindRaceRow(row, entry)
        if not row.raceText then
            row.raceIcon = UI:CreateIcon(row, {
                size = 18,
                point = "LEFT",
                relativePoint = "LEFT",
                x = 8,
                y = 0,
            })
            row.raceText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 32,
                y = 0,
                width = 146,
                wrap = false,
            })

            row.fragmentsText = UI:CreateLabel(row, {
                kind = "secondary",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 190,
                y = 0,
                width = 200,
                wrap = false,
            })

            row.fragmentsBar = UI:CreateProgressBar(row, {
                width = 130,
                height = 12,
                value = 0,
                text = "",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 410,
                y = 0,
            })

            row.artifactsText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 560,
                y = 0,
                width = 180,
                wrap = false,
            })
        end
        if type(entry) ~= "table" then
            entry = {}
        end
        local collected = tonumber(entry.collected) or 0
        local required = tonumber(entry.required) or 0
        if row.raceIcon then
            row.raceIcon:SetIcon(entry.texture)
        end
        row.raceText:SetText(tostring(entry.name or L.VALUE_UNKNOWN))
        row.fragmentsText:SetText(string.format(
            L.FRAGMENTS_FORMAT,
            collected,
            required,
            tonumber(entry.maxFragments) or 0
        ))
        local fraction = 0
        if required > 0 then
            fraction = math.max(0, math.min(1, collected / required))
        end
        row.fragmentsBar:SetValue(fraction, fraction > 0 and UI:FormatPercent(fraction, 0) or "")
        if type(entry.artifacts) == "number" then
            row.artifactsText:SetText(tostring(entry.artifacts))
        else
            row.artifactsText:SetText(L.VALUE_NOT_AVAILABLE)
        end
    end

    local listHolder = UI:CreatePanel(parent, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", parent, "TOPLEFT", 0, -52 },
            { "BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local list = UI:CreateList(listHolder, {
        rowHeight = 26,
        rowWidth = 900,
        emptyText = L.EMPTY_PROGRESS,
        onBind = BindRaceRow,
    })

    UpdateList = function()
        summaryLabel:SetText(string.format(L.PROGRESS_SUMMARY_FORMAT, #races))
        list:SetData(races)
    end

    refreshAll = function()
        local loaded = QueryArchaeologyRaces()
        races = loaded
        UpdateList()
    end

    refreshers[parent] = refreshAll
    refreshAll()
end

function Views.RefreshOverview(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end

function Views.RefreshProgress(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end
