local addonName, ns = ...

local L = ns.L

local Views = {}
ns.Views = Views

local refreshers = setmetatable({}, { __mode = "k" })

local FISHING_SKILL_LINE = 356
local MAX_HISTORY = 20

local function GetUI()
    if type(WarbandMateAPI) == "table" and type(WarbandMateAPI.GetUI) == "function" then
        local ok, ui = pcall(WarbandMateAPI.GetUI, WarbandMateAPI)
        if ok and type(ui) == "table" then
            return ui
        end
    end
    return nil
end

local function Now()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then
            return value
        end
    end
    return 0
end
ns.Now = Now

local function GetCurrentZone()
    local map = C_Map
    if type(map) == "table" and type(map.GetBestMapForUnit) == "function" and type(map.GetMapInfo) == "function" then
        local okMap, mapID = pcall(map.GetBestMapForUnit, "player")
        if okMap and type(mapID) == "number" then
            local okInfo, info = pcall(map.GetMapInfo, mapID)
            if okInfo and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
                return info.name
            end
        end
    end
    if type(GetZoneText) == "function" then
        local ok, zone = pcall(GetZoneText)
        if ok and type(zone) == "string" and zone ~= "" then
            return zone
        end
    end
    return nil
end
ns.GetCurrentZone = GetCurrentZone

local function EnsureData(module, ctx)
    local db = module and module.db
    if type(db) ~= "table" and type(ctx) == "table" then
        db = ctx.db
    end
    if type(db) ~= "table" then
        return nil
    end
    if type(db.data) ~= "table" then
        db.data = {}
    end
    return db.data
end
ns.EnsureData = EnsureData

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

local function FormatTimestamp(timestamp)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return L.VALUE_UNKNOWN
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" then
            return text
        end
    end
    return tostring(timestamp)
end
ns.FormatTimestamp = FormatTimestamp

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, secs)
    end
    return string.format("%d:%02d", minutes, secs)
end
ns.FormatDuration = FormatDuration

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
ns.GetSkill = GetSkill

local function FormatSkillValue(rank, maxRank)
    if type(rank) ~= "number" then
        return L.VALUE_NOT_LEARNED
    end
    if type(maxRank) == "number" and maxRank > 0 then
        return string.format(L.SKILL_FORMAT, rank, maxRank)
    end
    return tostring(rank)
end
ns.FormatSkillValue = FormatSkillValue

local function FormatBonus(modifier)
    modifier = tonumber(modifier) or 0
    if modifier > 0 then
        return string.format(L.BONUS_FORMAT, modifier)
    end
    return L.VALUE_NONE
end
ns.FormatBonus = FormatBonus

local function KeepHistoryEnabled(module)
    local settings = module and module.settings
    local options = settings and settings.options
    local tracker = type(options) == "table" and options["fishing.tracker"] or nil
    if type(tracker) == "table" and tracker.keepHistory ~= nil then
        return tracker.keepHistory and true or false
    end
    return true
end
ns.KeepHistoryEnabled = KeepHistoryEnabled

local function FormatBest(best)
    if type(best) == "table" then
        local name = best.name
        if type(name) == "string" and name ~= "" then
            return name
        end
    elseif type(best) == "string" and best ~= "" then
        return best
    end
    return L.VALUE_NONE
end

local function StartSession(ctx, refresh)
    local data = EnsureData(ctx and ctx.module, ctx)
    if not data then
        return
    end
    if type(data.session) == "table" then
        if ctx and type(ctx.Print) == "function" then
            ctx:Print(L.MSG_SESSION_ACTIVE)
        end
        return
    end
    local now = Now()
    data.session = {
        casts = 0,
        catches = 0,
        startedAt = now,
        updatedAt = now,
        zone = GetCurrentZone() or L.VALUE_UNKNOWN,
    }
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(L.MSG_SESSION_STARTED)
    end
    if refresh then
        refresh()
    end
end

local function EndSession(ctx, refresh)
    local module = ctx and ctx.module
    local data = EnsureData(module, ctx)
    if not data then
        return
    end
    local session = data.session
    if type(session) ~= "table" then
        if ctx and type(ctx.Print) == "function" then
            ctx:Print(L.MSG_NO_SESSION)
        end
        return
    end
    local casts = tonumber(session.casts) or 0
    local catches = tonumber(session.catches) or 0
    local saved = false
    if KeepHistoryEnabled(module) and (casts > 0 or catches > 0) then
        local history = type(data.history) == "table" and data.history or {}
        data.history = history
        local now = Now()
        local best = type(session.best) == "table" and session.best.name or session.best
        table.insert(history, 1, {
            startedAt = tonumber(session.startedAt) or now,
            endedAt = now,
            casts = casts,
            catches = catches,
            best = best,
            zone = session.zone or "",
        })
        while #history > MAX_HISTORY do
            table.remove(history)
        end
        saved = true
    end
    data.session = nil
    if ctx and type(ctx.Print) == "function" then
        ctx:Print(saved and L.MSG_SESSION_ENDED_SAVED or L.MSG_SESSION_ENDED)
    end
    if refresh then
        refresh()
    end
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

function Views.CreateProfession(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local left = UI:CreatePanel(parent, {
        variant = "panel",
        width = 468,
        height = 300,
        x = 0,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })
    local right = UI:CreatePanel(parent, {
        variant = "panel",
        width = 456,
        height = 200,
        x = 492,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })

    local professionIcon = UI.Data and type(UI.Data.ProfessionIcon) == "function"
        and UI.Data.ProfessionIcon("fishing") or nil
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
        width = professionIcon and 414 or 436,
        wrap = false,
    })
    local skillLabel = UI:CreateLabel(left, {
        kind = "secondary",
        text = L.LABEL_SKILL,
        x = 16,
        y = -44,
        width = 130,
        wrap = false,
    })
    local skillBar = UI:CreateInlineProgress(left, {
        point = "TOPLEFT",
        x = 146,
        y = -40,
    })
    local bonusLabel, bonusValue = AddStatPair(UI, left, 16, -68, 130, 290, L.LABEL_SKILL_BONUS, L.VALUE_NONE)

    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = L.SECTION_SESSION,
        x = 16,
        y = -118,
        width = 436,
        wrap = false,
    })
    local castsLabel, castsValue = AddStatPair(UI, left, 16, -146, 130, 290, L.LABEL_CASTS, L.VALUE_NONE)
    local catchesLabel, catchesValue = AddStatPair(UI, left, 16, -170, 130, 290, L.LABEL_CATCHES, L.VALUE_NONE)
    local timeLabel, timeValue = AddStatPair(UI, left, 16, -194, 130, 290, L.LABEL_TIME, L.VALUE_NONE)
    local bestLabel, bestValue = AddStatPair(UI, left, 16, -218, 130, 290, L.LABEL_BEST, L.VALUE_NONE)

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.SECTION_STATUS,
        x = 16,
        y = -15,
        width = 424,
        wrap = false,
    })
    local statusLabel, statusValue = AddStatPair(UI, right, 16, -44, 130, 290, L.LABEL_STATUS, L.STATUS_IDLE)

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.SECTION_NOTES,
        x = 16,
        y = -84,
        width = 424,
        wrap = false,
    })
    local notes = UI:CreateLabel(right, {
        kind = "body",
        text = L.NOTES_TEXT,
        x = 16,
        y = -114,
        width = 424,
        wrap = true,
    })

    local refresh
    local startButton = UI:CreateButton(left, {
        text = L.BUTTON_START,
        width = 110,
        height = 22,
        x = 16,
        y = -254,
        onClick = function()
            StartSession(ctx, refresh)
        end,
    })

    local endButton = UI:CreateButton(left, {
        text = L.BUTTON_END,
        width = 110,
        height = 22,
        point = "LEFT",
        relativeTo = startButton,
        relativePoint = "RIGHT",
        x = 6,
        y = 0,
        onClick = function()
            EndSession(ctx, refresh)
        end,
    })

    local refreshButton = UI:CreateButton(left, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "LEFT",
        relativeTo = endButton,
        relativePoint = "RIGHT",
        x = 6,
        y = 0,
        onClick = function()
            if refresh then
                refresh()
            end
        end,
    })

    refresh = function()
        local data = EnsureData(ctx and ctx.module, ctx) or {}
        local session = type(data.session) == "table" and data.session or nil
        local rank, maxRank, modifier = GetSkill(FISHING_SKILL_LINE, 4, "fishing", L.SKILL_NAME)
        local skillText = FormatSkillValue(rank, maxRank)
        if type(rank) == "number" and type(maxRank) == "number" and maxRank > 0 then
            skillBar:SetValue(rank, maxRank, skillText)
        else
            skillBar:SetValue(0, 0, skillText)
        end
        bonusValue:SetText(FormatBonus(modifier))
        if session then
            castsValue:SetText(tostring(tonumber(session.casts) or 0))
            catchesValue:SetText(tostring(tonumber(session.catches) or 0))
            local startedAt = tonumber(session.startedAt) or Now()
            timeValue:SetText(FormatDuration(Now() - startedAt))
            bestValue:SetText(FormatBest(session.best))
            statusValue:SetText(L.STATUS_ACTIVE)
            UI:SetTextColor(statusValue, "good")
        else
            castsValue:SetText(L.VALUE_NONE)
            catchesValue:SetText(L.VALUE_NONE)
            timeValue:SetText(L.VALUE_NONE)
            bestValue:SetText(L.VALUE_NONE)
            statusValue:SetText(L.STATUS_IDLE)
            UI:SetTextColor(statusValue, "muted")
        end
    end

    refreshers[parent] = refresh
    refresh()
end

function Views.CreateStats(parent, ctx)
    PrepareViewData(ctx)
    local UI = GetUI()
    if not UI then
        return
    end

    local left = UI:CreatePanel(parent, {
        variant = "panel",
        width = 468,
        height = 156,
        x = 0,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })
    local right = UI:CreatePanel(parent, {
        variant = "panel",
        width = 456,
        height = 156,
        x = 492,
        y = 0,
        point = "TOPLEFT",
        relativeTo = parent,
        relativePoint = "TOPLEFT",
    })

    UI:CreateLabel(left, {
        kind = "sectionTitle",
        text = L.SECTION_SESSION,
        x = 16,
        y = -15,
        width = 260,
        wrap = false,
    })
    local castsLabel, castsValue = AddStatPair(UI, left, 16, -44, 130, 290, L.LABEL_CASTS, L.VALUE_NONE)
    local catchesLabel, catchesValue = AddStatPair(UI, left, 16, -68, 130, 290, L.LABEL_CATCHES, L.VALUE_NONE)
    local cphLabel, cphValue = AddStatPair(UI, left, 16, -92, 130, 290, L.LABEL_CPH, L.VALUE_NONE)

    UI:CreateLabel(right, {
        kind = "sectionTitle",
        text = L.SECTION_DETAILS,
        x = 16,
        y = -15,
        width = 220,
        wrap = false,
    })
    local bestLabel, bestValue = AddStatPair(UI, right, 16, -44, 130, 290, L.LABEL_BEST, L.VALUE_NONE)
    local zoneLabel, zoneValue = AddStatPair(UI, right, 16, -68, 130, 290, L.LABEL_ZONE, L.VALUE_UNKNOWN)
    local updatedLabel, updatedValue = AddStatPair(UI, right, 16, -92, 130, 290, L.LABEL_UPDATED, L.VALUE_NEVER)

    local refresh
    local resetButton = UI:CreateButton(right, {
        text = L.BUTTON_RESET,
        width = 110,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = right,
        relativePoint = "TOPRIGHT",
        x = -16,
        y = -10,
        onClick = function()
            local data = EnsureData(ctx and ctx.module, ctx)
            if data then
                data.session = nil
            end
            if ctx and type(ctx.Print) == "function" then
                ctx:Print(L.MSG_SESSION_RESET)
            end
            if refresh then
                refresh()
            end
        end,
    })

    local refreshButton = UI:CreateButton(right, {
        text = L.BUTTON_REFRESH,
        width = 90,
        height = 22,
        point = "RIGHT",
        relativeTo = resetButton,
        relativePoint = "LEFT",
        x = -6,
        y = 0,
        onClick = function()
            if refresh then
                refresh()
            end
        end,
    })

    UI:CreateLabel(parent, {
        kind = "sectionTitle",
        text = L.SECTION_HISTORY,
        x = 0,
        y = -180,
        width = 600,
        wrap = false,
    })

    local historyColumns = {
        { x = 8, width = 160, text = L.HISTORY_DATE },
        { x = 176, width = 180, text = L.HISTORY_ZONE },
        { x = 364, width = 80, text = L.HISTORY_CASTS },
        { x = 452, width = 80, text = L.HISTORY_CATCHES },
        { x = 540, width = 340, text = L.HISTORY_BEST },
    }
    for _, column in ipairs(historyColumns) do
        UI:CreateLabel(parent, {
            kind = "columnHeader",
            text = column.text,
            x = column.x,
            y = -208,
            width = column.width,
            wrap = false,
        })
    end

    local historyHolder = UI:CreatePanel(parent, {
        variant = "transparent",
        anchor = {
            { "TOPLEFT", parent, "TOPLEFT", 0, -234 },
            { "BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0 },
        },
    })

    local function BindHistoryRow(row, entry)
        if not row.dateText then
            row.dateText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 8,
                y = 0,
                width = 160,
                wrap = false,
            })
            row.zoneText = UI:CreateLabel(row, {
                kind = "body",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 176,
                y = 0,
                width = 180,
                wrap = false,
            })
            row.castsText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 364,
                y = 0,
                width = 80,
                wrap = false,
            })
            row.catchesText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 452,
                y = 0,
                width = 80,
                wrap = false,
            })
            row.bestText = UI:CreateLabel(row, {
                kind = "value",
                point = "LEFT",
                relativePoint = "LEFT",
                x = 540,
                y = 0,
                width = 340,
                wrap = false,
            })
        end
        if type(entry) ~= "table" then
            entry = {}
        end
        row.dateText:SetText(FormatTimestamp(entry.endedAt or entry.startedAt))
        local zone = entry.zone
        if type(zone) ~= "string" or zone == "" then
            zone = L.VALUE_UNKNOWN
        end
        row.zoneText:SetText(zone)
        row.castsText:SetText(tostring(tonumber(entry.casts) or 0))
        row.catchesText:SetText(tostring(tonumber(entry.catches) or 0))
        local best = entry.best
        if type(best) ~= "string" or best == "" then
            best = L.VALUE_NONE
        end
        row.bestText:SetText(best)
    end

    local historyList = UI:CreateList(historyHolder, {
        rowHeight = 26,
        rowWidth = 900,
        emptyText = L.HISTORY_EMPTY,
        onBind = BindHistoryRow,
    })

    refresh = function()
        local data = EnsureData(ctx and ctx.module, ctx) or {}
        local session = type(data.session) == "table" and data.session or nil
        local history = type(data.history) == "table" and data.history or {}
        data.history = history
        while #history > MAX_HISTORY do
            table.remove(history)
        end

        if session then
            local casts = tonumber(session.casts) or 0
            local catches = tonumber(session.catches) or 0
            local startedAt = tonumber(session.startedAt)
            local elapsed = startedAt and math.max(0, Now() - startedAt) or 0
            castsValue:SetText(tostring(casts))
            catchesValue:SetText(tostring(catches))
            if elapsed >= 1 then
                cphValue:SetText(string.format(L.CPH_FORMAT, catches / (elapsed / 3600)))
            elseif catches > 0 then
                cphValue:SetText(string.format(L.CPH_FORMAT, catches))
            else
                cphValue:SetText(L.VALUE_NONE)
            end
            bestValue:SetText(FormatBest(session.best))
            local zone = session.zone
            if type(zone) ~= "string" or zone == "" then
                zone = L.VALUE_UNKNOWN
            end
            zoneValue:SetText(zone)
            local updated = tonumber(session.updatedAt) or startedAt
            updatedValue:SetText(updated and FormatTimestamp(updated) or L.VALUE_NEVER)
        else
            castsValue:SetText(L.VALUE_NONE)
            catchesValue:SetText(L.VALUE_NONE)
            cphValue:SetText(L.VALUE_NONE)
            bestValue:SetText(L.VALUE_NONE)
            zoneValue:SetText(L.VALUE_UNKNOWN)
            updatedValue:SetText(L.VALUE_NEVER)
        end

        historyList:SetData(history)
    end

    refreshers[parent] = refresh
    refresh()
end

function Views.RefreshProfession(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end

function Views.RefreshStats(page, ctx)
    local refresh = page and refreshers[page]
    if refresh then
        refresh()
    end
end
