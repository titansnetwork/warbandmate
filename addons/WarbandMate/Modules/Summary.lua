local addonName, ns = ...

local API = _G.WarbandMateAPI
if not API then
    return
end

local function GetRosterService()
    local service = ns.RosterService
    if type(service) == "table" then
        return service
    end
    if type(API.GetService) == "function" then
        local ok, resolved = pcall(API.GetService, API, "roster")
        if ok and type(resolved) == "table" then
            return resolved
        end
    end
    return nil
end

local function GetItemsService()
    if type(API.GetService) == "function" then
        local ok, resolved = pcall(API.GetService, API, "items")
        if ok and type(resolved) == "table" then
            return resolved
        end
    end
    return nil
end

local function GetProfessionsService()
    if type(API.GetService) == "function" then
        local ok, resolved = pcall(API.GetService, API, "professions")
        if ok and type(resolved) == "table" then
            return resolved
        end
    end
    return nil
end

local function ProfessionDefinitions()
    local service = GetProfessionsService()
    local items = {}
    if not service or type(service.GetProfessionDefs) ~= "function" then
        return items
    end
    local ok, defs = pcall(service.GetProfessionDefs, service)
    if not ok or type(defs) ~= "table" then
        return items
    end
    for _, def in ipairs(defs) do
        local id = type(def) == "table" and def.id or nil
        if type(id) == "string" and id ~= "" then
            local name = ns.isZh and def.zh or def.en
            if type(service.GetProfessionName) == "function" then
                local okName, localized = pcall(service.GetProfessionName, service, id)
                if okName and type(localized) == "string" and localized ~= "" then
                    name = localized
                end
            end
            items[#items + 1] = { id = id, name = name or id }
        end
    end
    return items
end

local function CollectSkillData(source)
    local defs = ProfessionDefinitions()
    local byChar = {}
    local service = GetProfessionsService()
    if not service or type(service.GetSkillEntries) ~= "function" then
        return defs, byChar
    end
    local version = "current"
    if type(service.GetCurrentExpansionKey) == "function" then
        local ok, key = pcall(service.GetCurrentExpansionKey, service)
        if ok and type(key) == "string" and key ~= "" then
            version = key
        end
    end
    for _, def in ipairs(defs) do
        local ok, entries = pcall(service.GetSkillEntries, service, def.id, version)
        if ok and type(entries) == "table" then
            for _, skillEntry in ipairs(entries) do
                local charKey = type(skillEntry) == "table" and skillEntry.charKey or nil
                if type(charKey) == "string" and charKey ~= "" then
                    local map = byChar[charKey]
                    if not map then
                        map = {}
                        byChar[charKey] = map
                    end
                    map[def.id] = {
                        skill = tonumber(skillEntry.skill) or 0,
                        maxSkill = tonumber(skillEntry.maxSkill) or 0,
                    }
                end
            end
        end
    end
    return defs, byChar
end

local function CollectCurrencyData(source)
    local defs = {}
    local byChar = {}
    local service = GetItemsService()
    if not service then
        return defs, byChar
    end
    if type(service.GetCurrencies) == "function" then
        local ok, rows = pcall(service.GetCurrencies, service)
        if ok and type(rows) == "table" then
            for _, row in ipairs(rows) do
                local id = type(row) == "table" and tonumber(row.currencyID) or nil
                if id and id > 0 then
                    defs[#defs + 1] = {
                        currencyID = id,
                        name = tostring(row.name or ("#" .. tostring(id))),
                        accountWide = row.accountWide == true,
                    }
                end
            end
        end
    end
    if type(service.GetCharacterCurrencies) == "function" then
        for _, entry in ipairs(source) do
            local key = type(entry) == "table" and entry.key or nil
            if type(key) == "string" and key ~= "" then
                local ok, currencies = pcall(service.GetCharacterCurrencies, service, key)
                if ok and type(currencies) == "table" then
                    byChar[key] = currencies
                end
            end
        end
    end
    return defs, byChar
end

local function TagsValue(tags)
    if type(tags) ~= "table" then
        return ""
    end
    local parts = {}
    for _, tag in ipairs(tags) do
        local text = tostring(tag or "")
        if text ~= "" then
            parts[#parts + 1] = text
        end
    end
    return table.concat(parts, ", ")
end

local function TagsText(tags)
    local text = TagsValue(tags)
    return text ~= "" and text or "·"
end

local function FormatMoney(UI, copper)
    if UI and type(UI.FormatMoney) == "function" then
        local ok, text = pcall(UI.FormatMoney, UI, copper)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(tonumber(copper) or 0))
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds <= 0 then
        return "·"
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format(ns.T("%dd %dh", "%d天 %d小时"), days, hours)
    elseif hours > 0 then
        return string.format(ns.T("%dh %dm", "%d小时 %d分"), hours, minutes)
    end
    return string.format(ns.T("%dm", "%d分"), minutes)
end

local function FormatTimestamp(timestamp)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return "·"
    end
    if type(date) == "function" then
        local ok, text = pcall(date, "%Y-%m-%d %H:%M", timestamp)
        if ok and type(text) == "string" and text ~= "" then
            return text
        end
    end
    return tostring(math.floor(timestamp))
end

local function FormatExpiry(timestamp, now)
    timestamp = tonumber(timestamp)
    if not timestamp or timestamp <= 0 then
        return "·", false
    end
    now = tonumber(now) or 0
    if now > 0 and timestamp <= now then
        return ns.T("Expired", "已过期"), true
    end
    return FormatTimestamp(timestamp), false
end

local function FormatIlvl(value)
    value = tonumber(value)
    if not value or value <= 0 then
        return "·"
    end
    if value == math.floor(value) then
        return tostring(math.floor(value))
    end
    return string.format("%.1f", value)
end

local function RestStateText(entry)
    local stateName = entry.restStateName
    if type(stateName) == "string" and stateName ~= "" then
        return stateName
    end
    if (tonumber(entry.restXP) or 0) > 0 then
        return ns.T("Rested", "休息中")
    end
    return ns.T("Normal", "正常")
end

local function FactionLabel(value)
    if value == "Alliance" then
        return ns.T("Alliance", "联盟")
    elseif value == "Horde" then
        return ns.T("Horde", "部落")
    end
    return ns.T("Unknown", "未知")
end

local function ClassLabel(token, classID)
    local UI = ns.UI
    if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
        local ok, info = pcall(UI.Data.ClassInfo, token, classID)
        if ok and type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
            return info.name
        end
    end
    return token or ""
end

local function ClassInfo(token, classID)
    local UI = ns.UI
    if UI and UI.Data and type(UI.Data.ClassInfo) == "function" then
        local ok, info = pcall(UI.Data.ClassInfo, token, classID)
        if ok and type(info) == "table" then
            return info
        end
    end
    return nil
end

local function RaceLabel(token)
    local game = ns.GameData or {}
    for _, race in ipairs(game.races or {}) do
        if race.token == token then
            return ns.isZh and race.nameZh or race.nameEn
        end
    end
    return token or ns.T("All", "全部")
end

local function EquippedName(entry, slot)
    local equipment = type(entry) == "table" and type(entry.equipment) == "table"
        and entry.equipment or nil
    local itemID = equipment and tonumber(equipment[slot]) or nil
    if not itemID or itemID <= 0 then
        return nil
    end
    local Data = ns.UI and ns.UI.Data
    if Data and type(Data.ItemProfile) == "function" then
        local ok, profile = pcall(Data.ItemProfile, itemID, { detailedLevel = false })
        if ok and profile and profile.name then
            return profile.name
        end
    end
    return string.format(ns.T("Item #%d", "物品 #%d"), itemID)
end

local function CurrentLevelCap()
    local game = ns.GameInfo
    if game and type(game.GetMaxLevel) == "function" then
        local ok, value = pcall(game.GetMaxLevel, game)
        if ok and tonumber(value) and tonumber(value) > 0 then
            return math.floor(tonumber(value))
        end
    end
    return 90
end

local function LevelBandKey(level)
    local cap = CurrentLevelCap()
    level = tonumber(level) or 0
    if level >= cap then
        return "max"
    elseif level >= cap - 10 then
        return "near"
    elseif level >= cap - 20 then
        return "mid"
    end
    return "low"
end

local function LevelBandOptions()
    local cap = CurrentLevelCap()
    return {
        { value = "max", text = string.format(ns.T("Max level (%d)", "满级（%d）"), cap) },
        { value = "near", text = string.format("%d–%d", cap - 10, cap - 1) },
        { value = "mid", text = string.format("%d–%d", cap - 20, cap - 11) },
        { value = "low", text = string.format(ns.T("Below %d", "%d 级以下"), cap - 20) },
    }
end

local function BagUsageValue(entry, key)
    local usage = type(entry) == "table" and type(entry._bagUsage) == "table"
        and entry._bagUsage or nil
    return usage and tonumber(usage[key]) or 0
end

local function BagUsageColumn(key, title, width)
    return {
        key = "usage:" .. key,
        title = title,
        width = width or 88,
        align = "right",
        color = "value",
        sortValue = function(entry)
            return BagUsageValue(entry, key)
        end,
        formatter = function(entry)
            return tostring(math.floor(BagUsageValue(entry, key)))
        end,
    }
end

local function EquipmentColumn(slot, label, width)
    return {
        key = "slot:" .. tostring(slot),
        title = label,
        width = width or 130,
        color = "value",
        sortValue = function(entry)
            return string.lower(tostring(EquippedName(entry, slot) or ""))
        end,
        formatter = function(entry)
            return EquippedName(entry, slot) or "·"
        end,
    }
end

local PROFILES = {
    {
        key = "account",
        label = ns.T("Account Summary", "账号汇总"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 220, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 72, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "rest", title = ns.T("Rest", "休息"), width = 96, color = "muted",
              sortValue = function(entry) return tonumber(entry.restXP) or 0 end,
              formatter = function(entry) return RestStateText(entry) end },
            { key = "money", title = ns.T("Money", "金币"), width = 150, align = "right", color = "value",
              sortValue = function(entry) return tonumber(entry.gold) or 0 end,
              formatter = function(entry, UI) return FormatMoney(UI, entry.gold) end,
              total = function(agg, UI) return FormatMoney(UI, agg.gold) end },
            { key = "played", title = ns.T("Played", "游戏时间"), width = 112, align = "right", color = "value",
              sortValue = function(entry) return tonumber(entry.played) or 0 end,
              formatter = function(entry) return FormatDuration(entry.played) end,
              total = function(agg) return FormatDuration(agg.played) end },
            { key = "ilvl", title = ns.T("Item Level", "物品等级"), width = 96, align = "right", color = "warn",
              sortValue = function(entry) return tonumber(entry.ilvl) or 0 end,
              formatter = function(entry) return FormatIlvl(entry.ilvl) end,
              total = function(agg)
                  local avg = tonumber(agg.avgIlvl) or 0
                  if avg <= 0 then
                      return "·"
                  end
                  return string.format(ns.T("Avg %s", "均 %s"), FormatIlvl(avg))
              end },
            { key = "lastSeen", title = ns.T("Last Seen", "最后在线"), width = 172, color = "muted",
              sortValue = function(entry) return tonumber(entry.lastSeen) or 0 end,
              formatter = function(entry) return FormatTimestamp(entry.lastSeen) end },
        },
    },
    {
        key = "experience",
        label = ns.T("Experience & Rest", "经验与休息"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 220, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 72, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "rest", title = ns.T("Rest State", "休息状态"), width = 126, color = "good",
              sortValue = function(entry) return string.lower(tostring(RestStateText(entry))) end,
              formatter = function(entry) return RestStateText(entry) end },
            { key = "restXP", title = ns.T("Rest XP", "休息经验"), width = 120, align = "right", color = "value",
              sortValue = function(entry) return tonumber(entry.restXP) or 0 end,
              formatter = function(entry)
                  local value = tonumber(entry.restXP)
                  return value and tostring(math.floor(value)) or "·"
              end },
            { key = "played", title = ns.T("Played", "游戏时间"), width = 130, align = "right", color = "value",
              sortValue = function(entry) return tonumber(entry.played) or 0 end,
              formatter = function(entry) return FormatDuration(entry.played) end,
              total = function(agg) return FormatDuration(agg.played) end },
            { key = "lastSeen", title = ns.T("Last Seen", "最后在线"), width = 180, color = "muted",
              sortValue = function(entry) return tonumber(entry.lastSeen) or 0 end,
              formatter = function(entry) return FormatTimestamp(entry.lastSeen) end },
        },
    },
    {
        key = "location",
        label = ns.T("Location & Hearthstone", "位置与炉石"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 220, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 72, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "zone", title = ns.T("Zone", "区域"), width = 200, color = "value",
              sortValue = function(entry) return string.lower(tostring(entry.zone or "")) end,
              formatter = function(entry) return entry.zone ~= "" and entry.zone or "·" end },
            { key = "subZone", title = ns.T("Sub-zone", "子区域"), width = 170, color = "muted",
              sortValue = function(entry) return string.lower(tostring(entry.subZone or "")) end,
              formatter = function(entry) return entry.subZone ~= "" and entry.subZone or "·" end },
            { key = "hearthstone", title = ns.T("Hearthstone", "炉石"), width = 220, color = "accent",
              sortValue = function(entry) return string.lower(tostring(entry.hearthstone or "")) end,
              formatter = function(entry) return entry.hearthstone ~= "" and entry.hearthstone or "·" end },
        },
    },
    {
        key = "guild",
        label = ns.T("Guild", "公会"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 220, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 72, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "guildName", title = ns.T("Guild", "公会"), width = 240, color = "good",
              sortValue = function(entry) return string.lower(tostring(entry.guildName or "")) end,
              formatter = function(entry) return entry.guildName ~= "" and entry.guildName or "·" end },
            { key = "guildRank", title = ns.T("Rank", "职位"), width = 180, color = "value",
              sortValue = function(entry) return string.lower(tostring(entry.guildRank or "")) end,
              formatter = function(entry) return entry.guildRank ~= "" and entry.guildRank or "·" end },
            { key = "faction", title = ns.T("Faction", "阵营"), width = 120, color = "muted",
              sortValue = function(entry) return string.lower(tostring(entry.faction or "")) end,
              formatter = function(entry) return entry.faction ~= "" and FactionLabel(entry.faction) or "·" end },
        },
    },
    {
        key = "equipment",
        label = ns.T("Equipment", "装备"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 220, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 72, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "ilvl", title = ns.T("Item Level", "物品等级"), width = 96, align = "right", color = "warn",
              sortValue = function(entry) return tonumber(entry.ilvl) or 0 end,
              formatter = function(entry) return FormatIlvl(entry.ilvl) end },
            EquipmentColumn(1, ns.T("Head", "头部"), 132),
            EquipmentColumn(5, ns.T("Chest", "胸部"), 132),
            EquipmentColumn(7, ns.T("Legs", "腿部"), 132),
            EquipmentColumn(16, ns.T("Main Hand", "主手"), 132),
        },
    },
    {
        key = "bagUsage",
        label = ns.T("Bag Usage", "背包使用"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 204, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 64, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            BagUsageColumn("itemTypes", ns.T("Item Types", "物品种类"), 92),
            BagUsageColumn("total", ns.T("Total Items", "物品总数"), 92),
            BagUsageColumn("bags", ns.T("Bags", "背包"), 78),
            BagUsageColumn("bank", ns.T("Bank", "银行"), 78),
            BagUsageColumn("warband", ns.T("Warband", "战团"), 82),
            BagUsageColumn("mail", ns.T("Mail", "邮件"), 70),
            BagUsageColumn("auctions", ns.T("Auctions", "拍卖"), 78),
            BagUsageColumn("currencies", ns.T("Currencies", "货币"), 86),
        },
    },
    {
        key = "skills",
        label = ns.T("Skills", "专业技能"),
        getColumns = function(state)
            local columns = {
                { key = "name", title = ns.T("Character", "角色"), width = 204, kind = "body", color = "class",
                  sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
                { key = "level", title = ns.T("Level", "等级"), width = 64, align = "right", color = "good",
                  sortValue = function(entry) return tonumber(entry.level) or 0 end,
                  formatter = function(entry) return tostring(entry.level or 0) end },
            }
            for _, def in ipairs(type(state) == "table" and state.skillDefs or {}) do
                local profId = def.id
                columns[#columns + 1] = {
                    key = "skill:" .. tostring(profId),
                    title = def.name,
                    width = 96,
                    align = "right",
                    color = "value",
                    sortValue = function(entry)
                        local skill = type(entry._skills) == "table" and entry._skills[profId] or nil
                        return skill and (tonumber(skill.skill) or -1) or -1
                    end,
                    formatter = function(entry)
                        local skill = type(entry._skills) == "table" and entry._skills[profId] or nil
                        if type(skill) ~= "table" then
                            return "·"
                        end
                        local current = tonumber(skill.skill) or 0
                        local maxSkill = tonumber(skill.maxSkill) or 0
                        if maxSkill > 0 then
                            return string.format("%d/%d", math.floor(current), math.floor(maxSkill))
                        end
                        return tostring(math.floor(current))
                    end,
                    colorizer = function(entry)
                        local skill = type(entry._skills) == "table" and entry._skills[profId] or nil
                        if type(skill) ~= "table" then
                            return "muted"
                        end
                        local current = tonumber(skill.skill) or 0
                        local maxSkill = tonumber(skill.maxSkill) or 0
                        if maxSkill > 0 and current >= maxSkill then
                            return "good"
                        end
                        return "value"
                    end,
                }
            end
            return columns
        end,
    },
    {
        key = "currencies",
        label = ns.T("Currencies", "货币"),
        getColumns = function(state)
            local columns = {
                { key = "name", title = ns.T("Character", "角色"), width = 204, kind = "body", color = "class",
                  sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
                { key = "level", title = ns.T("Level", "等级"), width = 64, align = "right", color = "good",
                  sortValue = function(entry) return tonumber(entry.level) or 0 end,
                  formatter = function(entry) return tostring(entry.level or 0) end },
            }
            for _, currency in ipairs(type(state) == "table" and state.currencyDefs or {}) do
                local id = tonumber(currency.currencyID)
                if id and id > 0 then
                    columns[#columns + 1] = {
                        key = "currency:" .. tostring(id),
                        title = currency.name,
                        width = 100,
                        align = "right",
                        color = currency.accountWide and "accent" or "value",
                        sortValue = function(entry)
                            local map = type(entry._currencies) == "table" and entry._currencies or nil
                            local info = map and (map[id] or map[tostring(id)]) or nil
                            return type(info) == "table" and (tonumber(info.quantity) or -1) or -1
                        end,
                        formatter = function(entry)
                            local map = type(entry._currencies) == "table" and entry._currencies or nil
                            local info = map and (map[id] or map[tostring(id)]) or nil
                            if type(info) ~= "table" then
                                return "·"
                            end
                            return tostring(math.floor(tonumber(info.quantity) or 0))
                        end,
                        colorizer = function(entry)
                            local map = type(entry._currencies) == "table" and entry._currencies or nil
                            local info = map and (map[id] or map[tostring(id)]) or nil
                            if type(info) ~= "table" then
                                return "muted"
                            end
                            if (tonumber(info.quantity) or 0) <= 0 then
                                return "muted"
                            end
                            return currency.accountWide and "accent" or "value"
                        end,
                        aggregate = currency.accountWide and "max" or "sum",
                        aggregateValue = function(entry)
                            local map = type(entry._currencies) == "table" and entry._currencies or nil
                            local info = map and (map[id] or map[tostring(id)]) or nil
                            if type(info) ~= "table" then
                                return nil
                            end
                            return tonumber(info.quantity) or 0
                        end,
                        aggregateFormat = function(value)
                            return tostring(math.floor(tonumber(value) or 0))
                        end,
                        aggregateDescription = currency.accountWide
                            and ns.T("Maximum account-wide value across filtered characters.",
                                "当前筛选角色的账号共享数值最大值。")
                            or ns.T("Sum across filtered characters.",
                                "当前筛选角色的合计。"),
                    }
                end
            end
            return columns
        end,
    },
    {
        key = "misc",
        label = ns.T("Misc & Notes", "杂项与备注"),
        columns = {
            { key = "name", title = ns.T("Character", "角色"), width = 204, kind = "body", color = "class",
              sortValue = function(entry) return string.lower(tostring(entry.name or "")) end },
            { key = "level", title = ns.T("Level", "等级"), width = 64, align = "right", color = "good",
              sortValue = function(entry) return tonumber(entry.level) or 0 end,
              formatter = function(entry) return tostring(entry.level or 0) end },
            { key = "notes", title = ns.T("Notes", "备注"), width = 260, color = "muted",
              sortValue = function(entry) return string.lower(tostring(entry.notes or "")) end,
              formatter = function(entry)
                  return type(entry.notes) == "string" and entry.notes ~= "" and entry.notes or "·"
              end },
            { key = "altGroups", title = ns.T("Alt Groups", "小号分组"), width = 150, color = "accent",
              sortValue = function(entry) return string.lower(TagsValue(entry.altGroups)) end,
              formatter = function(entry) return TagsText(entry.altGroups) end },
            { key = "bankTypes", title = ns.T("Bank Markers", "银行标记"), width = 150, color = "value",
              sortValue = function(entry) return string.lower(TagsValue(entry.bankTypes)) end,
              formatter = function(entry) return TagsText(entry.bankTypes) end },
            { key = "favorite", title = ns.T("Favorite", "收藏"), width = 96, color = "warn",
              sortValue = function(entry) return entry.favorite and 1 or 0 end,
              formatter = function(entry)
                  return entry.favorite and ns.T("Yes", "是") or ns.T("No", "否")
              end },
        },
    },
}

local PROFILES_BY_KEY = {}
for _, profile in ipairs(PROFILES) do
    PROFILES_BY_KEY[profile.key] = profile
end

local TitleBarWidth = 240
local FilterBarWidth = 688
local ColumnPadding = 8
local IconOffset = 20
local ArrowWidth = 7
local ArrowHeight = 12
local ArrowIconWidth = 7
local ArrowIconHeight = 5
local ArrowGap = 3
local SortUpIcon = ns.UI:GetStyleTexture("glyph.sortUp")
local SortDownIcon = ns.UI:GetStyleTexture("glyph.sortDown")

local function BuildAccountSummaryView()
    local state = {
        panel = nil,
        ctx = nil,
        profileKey = "account",
        factions = {},
        classTokens = {},
        raceTokens = {},
        realms = {},
        altGroups = {},
        bankTypes = {},
        levelBands = {},
        professions = {},
        onlyWithNotes = false,
        onlyFavorites = false,
        skillDefs = {},
        currencyDefs = {},
        search = "",
        sortColumn = "name",
        sortAscending = true,
        collapsedRealms = {},
        hiddenColumns = {},
        entries = {},
        columns = nil,
        table = nil,
    }
    local profileLabels = {}
    for _, profile in ipairs(PROFILES) do
        profileLabels[profile.key] = profile.label
    end

    local function CurrentProfile()
        return PROFILES_BY_KEY[state.profileKey] or PROFILES[1]
    end

    local function ProfileColumns(profile)
        if type(profile) ~= "table" then
            return {}
        end
        if type(profile.getColumns) == "function" then
            local ok, columns = pcall(profile.getColumns, state)
            if ok and type(columns) == "table" then
                return columns
            end
            return {}
        end
        return profile.columns or {}
    end

    local function FindColumn(columns, key)
        for _, column in ipairs(columns) do
            if column.key == key then
                return column
            end
        end
        return nil
    end

    local function NormalizeFilter(value)
        if type(value) ~= "string" then
            return ""
        end
        return value
    end

    local function GetEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local revision
            if type(service.GetRevision) == "function" then
                local okRevision, value = pcall(service.GetRevision, service)
                if okRevision and value ~= nil then
                    revision = tostring(value)
                end
            end
            if revision and state._rosterRevision == revision
                and type(state._rosterEntries) == "table"
            then
                return state._rosterEntries
            end
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                if revision then
                    state._rosterEntries = entries
                    state._rosterRevision = revision
                end
                return entries
            end
        end
        return {}
    end

    local function EntryMatches(entry)
        if next(state.levelBands) ~= nil and not state.levelBands[LevelBandKey(entry.level)] then
            return false
        end
        if next(state.realms) ~= nil and not state.realms[entry.realm or ""] then
            return false
        end
        if next(state.altGroups) ~= nil then
            local matched = false
            for _, tag in ipairs(entry.altGroups or {}) do
                if state.altGroups[tag] then
                    matched = true
                    break
                end
            end
            if not matched then
                return false
            end
        end
        if next(state.bankTypes) ~= nil then
            local matched = false
            for _, tag in ipairs(entry.bankTypes or {}) do
                if state.bankTypes[tag] then
                    matched = true
                    break
                end
            end
            if not matched then
                return false
            end
        end
        if next(state.professions) ~= nil then
            local matched = false
            local skills = type(entry._skills) == "table" and entry._skills or nil
            if skills then
                for profId in pairs(state.professions) do
                    if skills[profId] then
                        matched = true
                        break
                    end
                end
            end
            if not matched then
                return false
            end
        end
        if next(state.factions) ~= nil and not state.factions[entry.faction or ""] then
            return false
        end
        if next(state.classTokens) ~= nil and not state.classTokens[entry.classToken or ""] then
            return false
        end
        if next(state.raceTokens) ~= nil and not state.raceTokens[entry.raceFile or ""] then
            return false
        end
        if state.onlyWithNotes and not (type(entry.notes) == "string" and entry.notes ~= "") then
            return false
        end
        if state.onlyFavorites and not entry.favorite then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(table.concat({
                tostring(entry.name or ""),
                tostring(entry.realm or ""),
                tostring(entry.class or ""),
                tostring(entry.raceName or ""),
                tostring(entry.guildName or ""),
                tostring(entry.notes or ""),
                TagsValue(entry.altGroups),
                TagsValue(entry.bankTypes),
            }, " "))
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local function CompareEntries(a, b)
        local profile = CurrentProfile()
        local columns = ProfileColumns(profile)
        local column = FindColumn(columns, state.sortColumn) or columns[1]
        local va, vb
        if column and type(column.sortValue) == "function" then
            va = column.sortValue(a)
            vb = column.sortValue(b)
        elseif column then
            va = a[column.key]
            vb = b[column.key]
        end
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        else
            va = string.lower(tostring(va or ""))
            vb = string.lower(tostring(vb or ""))
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local function BuildViewRows()
        local source = GetEntries()
        local profile = CurrentProfile()
        if profile.key == "skills" or next(state.professions) ~= nil then
            local defs, byChar = CollectSkillData(source)
            state.skillDefs = defs
            for _, entry in ipairs(source) do
                local key = type(entry) == "table" and entry.key or nil
                entry._skills = key and byChar[key] or nil
            end
        end
        if profile.key == "currencies" then
            local defs, byChar = CollectCurrencyData(source)
            state.currencyDefs = defs
            for _, entry in ipairs(source) do
                local key = type(entry) == "table" and entry.key or nil
                entry._currencies = key and byChar[key] or nil
            end
        end
        local byRealm = {}
        local realmNames = {}
        local matched = {}
        local global = {
            gold = 0, played = 0, characters = 0,
            ilvlSum = 0, ilvlCount = 0, avgIlvl = 0,
        }
        local itemsService = GetItemsService()
        local usageCache = {}
        for _, entry in ipairs(source) do
            if EntryMatches(entry) then
                matched[#matched + 1] = entry
                if itemsService and type(itemsService.GetCharacterUsage) == "function" then
                    local charKey = entry.key
                    local usage = charKey and usageCache[charKey] or nil
                    if usage == nil then
                        local okUsage, value = pcall(itemsService.GetCharacterUsage,
                            itemsService, charKey)
                        usage = okUsage and value or false
                        if charKey then
                            usageCache[charKey] = usage
                        end
                    end
                    if type(usage) == "table" then
                        entry._bagUsage = usage
                    end
                end
                local realm = entry.realm ~= "" and entry.realm or ns.T("Unknown Realm", "未知服务器")
                local bucket = byRealm[realm]
                if not bucket then
                    bucket = {
                        characters = {}, count = 0, gold = 0, played = 0,
                        ilvlSum = 0, ilvlCount = 0, avgIlvl = 0,
                    }
                    byRealm[realm] = bucket
                    realmNames[#realmNames + 1] = realm
                end
                bucket.characters[#bucket.characters + 1] = entry
                bucket.count = bucket.count + 1
                local gold = tonumber(entry.gold) or 0
                local played = tonumber(entry.played) or 0
                bucket.gold = bucket.gold + gold
                bucket.played = bucket.played + played
                global.gold = global.gold + gold
                global.played = global.played + played
                local ilvl = tonumber(entry.ilvl) or 0
                if ilvl > 0 then
                    bucket.ilvlSum = bucket.ilvlSum + ilvl
                    bucket.ilvlCount = bucket.ilvlCount + 1
                    global.ilvlSum = global.ilvlSum + ilvl
                    global.ilvlCount = global.ilvlCount + 1
                end
                global.characters = global.characters + 1
            end
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        local collapsed = state.collapsedRealms or {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            local count = #bucket.characters
            bucket.avgIlvl = bucket.ilvlCount > 0 and (bucket.ilvlSum / bucket.ilvlCount) or 0
            table.sort(bucket.characters, CompareEntries)
            local isCollapsed = collapsed[realm] == true
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = count,
                members = bucket.characters,
                agg = bucket,
                collapsed = isCollapsed,
            }
            if not isCollapsed then
                for _, entry in ipairs(bucket.characters) do
                    rows[#rows + 1] = {
                        type = "character",
                        key = "char:" .. tostring(entry.key or entry.name),
                        char = entry,
                    }
                end
            end
        end
        global.avgIlvl = global.ilvlCount > 0 and (global.ilvlSum / global.ilvlCount) or 0
        return rows, global, #realmNames, matched
    end

    local function FormatColumnValue(column, entry, UI)
        if column.formatter then
            local ok, value = pcall(column.formatter, entry, UI)
            if ok then
                return tostring(value or "")
            end
        end
        local value = entry[column.key]
        if value == nil or value == "" then
            return "·"
        end
        return tostring(value)
    end

    local function FormatColumnTotal(column, agg, UI)
        if type(agg) ~= "table" then
            return ""
        end
        if column.total then
            local ok, value = pcall(column.total, agg, UI)
            if ok then
                return tostring(value or "")
            end
        elseif column.key == "name" then
            return string.format(ns.T("Total: %d characters", "总计：%d 个角色"),
                tonumber(agg.count or agg.characters) or 0)
        end
        return ""
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if type(columnKey) ~= "string" or columnKey == "" then
            return
        end
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function BuildSummaryColumns(profile, panel, UI)
        local dir = state.sortAscending and "asc" or "desc"
        local columns = {}
        for index, source in ipairs(ProfileColumns(profile)) do
            local column = {
                key = source.key,
                title = source.title,
                label = source.title,
                configLabel = source.title,
                width = source.width,
                padding = 8,
                align = source.align == "right" and "right" or "left",
                kind = source.kind or "body",
                color = source.color,
                source = source,
                required = index == 1,
                configurable = index ~= 1,
                sortable = true,
                sortDir = state.sortColumn == source.key and dir or nil,
                onClick = function()
                    SortByColumn(panel, source.key)
                end,
                footerColor = source.color ~= "class" and source.color or "value",
            }
            if index == 1 then
                column.headerIndent = 24
            end
            if source.key == "name" then
                column.aggregate = "count"
                column.aggregateTitle = source.title
                column.aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。")
            elseif source.key == "money" then
                column.dataType = "money"
                column.aggregateValue = function(entry)
                    return tonumber(entry.gold) or 0
                end
                column.aggregateFormat = function(value)
                    return FormatMoney(UI, value)
                end
                column.aggregateTitle = source.title
                column.aggregateDescription = ns.T(
                    "Sum of gold across filtered characters.",
                    "当前筛选角色的金币合计。")
            elseif source.key == "played" then
                column.dataType = "duration"
                column.aggregateValue = function(entry)
                    return tonumber(entry.played) or 0
                end
                column.aggregateFormat = function(value)
                    return FormatDuration(value)
                end
                column.aggregateTitle = source.title
                column.aggregateDescription = ns.T(
                    "Sum of played time across filtered characters.",
                    "当前筛选角色的游戏时间合计。")
            elseif source.key == "ilvl" then
                column.dataType = "average"
                column.aggregateValue = function(entry)
                    local value = tonumber(entry.ilvl)
                    if value and value > 0 then
                        return value
                    end
                    return nil
                end
                column.aggregateFormat = function(value)
                    return FormatIlvl(value)
                end
                column.aggregateTitle = source.title
                column.aggregateDescription = ns.T(
                    "Average over characters with an item level greater than 0.",
                    "仅统计物品等级大于 0 的角色。")
            elseif source.key == "restXP" then
                column.dataType = "number"
                column.aggregateValue = function(entry)
                    local value = tonumber(entry.restXP)
                    if value then
                        return value
                    end
                    return nil
                end
                column.aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end
                column.aggregateTitle = source.title
                column.aggregateDescription = ns.T(
                    "Sum of rest experience across filtered characters.",
                    "当前筛选角色的休息经验合计。")
            elseif source.aggregate ~= nil and source.aggregate ~= "none" then
                column.aggregate = source.aggregate
                if type(source.aggregateValue) == "function" then
                    column.aggregateValue = source.aggregateValue
                end
                if type(source.aggregateFormat) == "function" then
                    column.aggregateFormat = source.aggregateFormat
                end
                column.aggregateTitle = source.title
                column.aggregateDescription = source.aggregateDescription or ns.T(
                    "Aggregate across filtered characters.",
                    "当前筛选角色的汇总。")
            else
                column.aggregate = "none"
            end
            columns[#columns + 1] = column
        end
        return columns
    end

    local function BuildFilterGroups(panel, UI)
        local profileOptions = {}
        for _, profile in ipairs(PROFILES) do
            profileOptions[#profileOptions + 1] = {
                value = profile.key,
                text = profile.label,
            }
        end
        return {
            {
                key = "profile",
                title = ns.T("View", "视图"),
                options = function()
                    return profileOptions
                end,
                getValue = function()
                    return state.profileKey
                end,
                onSelect = function(value)
                    if PROFILES_BY_KEY[value] then
                        state.profileKey = value
                        Refresh(panel, UI)
                    end
                end,
            },
            {
                key = "faction",
                title = ns.T("Faction", "阵营"),
                multiple = true,
                options = function()
                    return {
                        { value = "Alliance", text = ns.T("Alliance", "联盟") },
                        { value = "Horde", text = ns.T("Horde", "部落") },
                    }
                end,
                getSelected = function()
                    return state.factions
                end,
                onChange = function(selected)
                    state.factions = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "class",
                title = ns.T("Class", "职业"),
                multiple = true,
                options = function()
                    local items = {}
                    local game = ns.GameData or {}
                    for _, class in ipairs(game.classes or {}) do
                        items[#items + 1] = {
                            value = class.token,
                            text = ns.isZh and class.nameZh or class.nameEn,
                        }
                    end
                    return items
                end,
                getSelected = function()
                    return state.classTokens
                end,
                onChange = function(selected)
                    state.classTokens = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "race",
                title = ns.T("Race", "种族"),
                multiple = true,
                options = function()
                    local items = {}
                    local game = ns.GameData or {}
                    for _, race in ipairs(game.races or {}) do
                        items[#items + 1] = {
                            value = race.token,
                            text = ns.isZh and race.nameZh or race.nameEn,
                        }
                    end
                    return items
                end,
                getSelected = function()
                    return state.raceTokens
                end,
                onChange = function(selected)
                    state.raceTokens = selected
                    Refresh(panel, UI)
                end,
            },
            {
                key = "realm",
                title = ns.T("Realm", "服务器"),
                multiple = true,
                options = function()
                    local seen, items = {}, {}
                    for _, entry in ipairs(GetEntries()) do
                        local realm = type(entry.realm) == "string" and entry.realm or ""
                        if realm ~= "" and not seen[realm] then
                            seen[realm] = true
                            items[#items + 1] = { value = realm, text = realm }
                        end
                    end
                    table.sort(items, function(a, b)
                        return string.lower(a.text) < string.lower(b.text)
                    end)
                    return items
                end,
                getSelected = function()
                    return state.realms
                end,
                onChange = function(selected)
                    state.realms = selected or {}
                    Refresh(panel, UI)
                end,
            },
            {
                key = "level",
                title = ns.T("Level Range", "等级区间"),
                multiple = true,
                options = LevelBandOptions,
                getSelected = function()
                    return state.levelBands
                end,
                onChange = function(selected)
                    state.levelBands = selected or {}
                    Refresh(panel, UI)
                end,
            },
            {
                key = "profession",
                title = ns.T("Profession", "专业"),
                multiple = true,
                options = function()
                    local items = {}
                    for _, def in ipairs(ProfessionDefinitions()) do
                        items[#items + 1] = { value = def.id, text = def.name }
                    end
                    return items
                end,
                getSelected = function()
                    return state.professions
                end,
                onChange = function(selected)
                    state.professions = selected or {}
                    Refresh(panel, UI)
                end,
            },
            {
                key = "altGroup",
                title = ns.T("Alt Group", "小号分组"),
                multiple = true,
                options = function()
                    local seen = {}
                    local items = {}
                    local function AddTag(tag)
                        if type(tag) == "string" and tag ~= "" and not seen[tag] then
                            seen[tag] = true
                            items[#items + 1] = { value = tag, text = tag }
                        end
                    end
                    for tag in pairs(state.altGroups or {}) do
                        AddTag(tag)
                    end
                    for _, entry in ipairs(GetEntries()) do
                        for _, tag in ipairs(entry.altGroups or {}) do
                            AddTag(tag)
                        end
                    end
                    table.sort(items, function(a, b)
                        return string.lower(a.text) < string.lower(b.text)
                    end)
                    return items
                end,
                getSelected = function()
                    return state.altGroups
                end,
                onChange = function(selected)
                    state.altGroups = selected or {}
                    Refresh(panel, UI)
                end,
            },
            {
                key = "bank",
                title = ns.T("Bank Marker", "银行标记"),
                multiple = true,
                options = function()
                    local items = {
                        { value = "bank", text = ns.T("Character bank", "角色银行") },
                        { value = "guild", text = ns.T("Guild bank", "公会银行") },
                        { value = "warband", text = ns.T("Warband bank", "战团银行") },
                        { value = "mail", text = ns.T("Mail", "邮件") },
                        { value = "auction", text = ns.T("Auction house", "拍卖行") },
                        { value = "void", text = ns.T("Void storage", "虚空仓库") },
                    }
                    local known = {}
                    for _, item in ipairs(items) do
                        known[item.value] = true
                    end
                    for tag in pairs(state.bankTypes or {}) do
                        if not known[tag] then
                            known[tag] = true
                            items[#items + 1] = { value = tag, text = tag }
                        end
                    end
                    for _, entry in ipairs(GetEntries()) do
                        for _, tag in ipairs(entry.bankTypes or {}) do
                            if not known[tag] then
                                known[tag] = true
                                items[#items + 1] = { value = tag, text = tag }
                            end
                        end
                    end
                    return items
                end,
                getSelected = function()
                    return state.bankTypes
                end,
                onChange = function(selected)
                    state.bankTypes = selected or {}
                    Refresh(panel, UI)
                end,
            },
            {
                key = "favorites",
                title = ns.T("Favorites", "收藏"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("Favorites only", "仅收藏") },
                    }
                end,
                getValue = function()
                    return state.onlyFavorites and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyFavorites = value == "only"
                    Refresh(panel, UI)
                end,
            },
            {
                key = "notes",
                title = ns.T("Notes", "备注"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T("With notes only", "仅有备注") },
                    }
                end,
                getValue = function()
                    return state.onlyWithNotes and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyWithNotes = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    local function GetCell(entry, column, UI)
        local source = column.source
        if entry.type == "character" then
            local src = entry.char
            if column.key == "name" then
                local info = ClassInfo(src.classToken, src.raw and src.raw.classID or nil)
                return {
                    text = src.name or "?",
                    color = info and info.color or "text",
                    icon = info and info.icon or nil,
                    kind = "body",
                }
            end
            local color = source.color or "text"
            if type(source.colorizer) == "function" then
                local okColor, custom = pcall(source.colorizer, src, UI)
                if okColor and type(custom) == "string" and custom ~= "" then
                    color = custom
                end
            end
            return {
                text = FormatColumnValue(source, src, UI),
                color = color,
                kind = source.kind or "body",
            }
        end
        if entry.type == "total" then
            return {
                text = FormatColumnTotal(source, entry.agg, UI),
                color = "muted",
                kind = source.kind or "body",
            }
        end
        return { text = "", color = "muted" }
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local profile = CurrentProfile()
        state._rosterRevision = nil
        state._rosterEntries = nil
        local profileColumns = ProfileColumns(profile)
        if not FindColumn(profileColumns, state.sortColumn) then
            state.sortColumn = profileColumns[1] and profileColumns[1].key or "name"
            state.sortAscending = true
        end
        local rows, totals, realmCount, matched = BuildViewRows()
        state.entries = rows
        panel.summaryRows = rows
        panel.summaryTotals = totals
        panel.summaryProfile = profile.key
        panel.summaryMatchedEntries = matched
        if panel.summaryBar then
            panel.summaryBar:SetTitle(profile.label)
            panel.summaryBar:SetStat("")
        end
        local columns = BuildSummaryColumns(profile, panel, UI)
        state.columns = columns
        panel.summaryColumns = columns
        if state.table then
            state.table:Update(columns, rows, matched)
        end
    end

    local view = {
        id = "summary.account",
        title = ns.T("Account Summary", "账号汇总"),
        keywords = { "summary", "account", "characters", "rest", "guild", "equipment", "bag usage", "skills", "currencies", "汇总", "账号", "角色", "休息", "公会", "装备", "专业", "货币" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.summaryState = state

            local bar = UI:CreateSectionBar(panel, {
                title = CurrentProfile().label,
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.summaryBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "summaryAccountList",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No characters match these filters. Log in on each character to refresh its snapshot.",
                    "没有符合筛选条件的角色。请逐个登录角色以刷新快照。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search character", "搜索角色"),
                    value = state.search,
                    onChange = function(value)
                        state.search = NormalizeFilter(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if entry.type == "realm" then
                        return "group"
                    elseif entry.type == "total" then
                        return "subtotal"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    local collapsed = state.collapsedRealms[entry.realm] == true
                    return {
                        label = tostring(entry.realm or ""),
                        color = "section",
                        toggle = {
                            text = collapsed and "+" or "-",
                            onClick = function()
                                if state.collapsedRealms[entry.realm] then
                                    state.collapsedRealms[entry.realm] = nil
                                else
                                    state.collapsedRealms[entry.realm] = true
                                end
                                Refresh(panel, UI)
                            end,
                        },
                    }
                end,
                getCell = function(entry, column)
                    return GetCell(entry, column, UI)
                end,
                onRowClick = function(entry)
                    if entry and entry.type == "character"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
            })
            panel.summaryTable = state.table
            panel.summaryHeader = state.table.header
            panel.summaryList = state.table.list

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

local function BuildActivityView()
    local state = {
        panel = nil,
        ctx = nil,
        search = "",
        onlyWithActivity = false,
        sortColumn = "name",
        sortAscending = true,
        activityByKey = {},
        entries = {},
        rows = {},
        collapsedRealms = {},
        hiddenColumns = {},
        columns = {},
        table = nil,
        now = 0,
    }

    local function Normalize(value)
        if type(value) ~= "string" then
            return ""
        end
        return value
    end

    local function GetEntries()
        local service = GetRosterService()
        if service and type(service.GetEntries) == "function" then
            local ok, entries = pcall(service.GetEntries, service)
            if ok and type(entries) == "table" then
                return entries
            end
        end
        return {}
    end

    local function EntryKey(entry)
        return entry and (entry.key or entry.name) or nil
    end

    local function GetActivity(entry)
        local key = EntryKey(entry)
        if not key then
            return nil
        end
        return state.activityByKey[key]
    end

    local function GetMail(entry)
        local activity = GetActivity(entry)
        if type(activity) == "table" and type(activity.mail) == "table" then
            return activity.mail
        end
        return nil
    end

    local function GetAuctions(entry)
        local activity = GetActivity(entry)
        if type(activity) == "table" and type(activity.auctions) == "table" then
            return activity.auctions
        end
        return nil
    end

    local function MailCount(mail)
        if type(mail) ~= "table" then
            return nil
        end
        local count = tonumber(mail.count)
        if count then
            return math.max(0, math.floor(count))
        end
        return #(mail.entries or {})
    end

    local function AuctionCount(auctions)
        if type(auctions) ~= "table" then
            return nil
        end
        local count = tonumber(auctions.count)
        if count then
            return math.max(0, math.floor(count))
        end
        return #(auctions.entries or {})
    end

    local function LastScanned(entry)
        local scanned = 0
        local mail = GetMail(entry)
        local auctions = GetAuctions(entry)
        if mail and tonumber(mail.scannedAt) then
            scanned = math.max(scanned, tonumber(mail.scannedAt) or 0)
        end
        if auctions and tonumber(auctions.scannedAt) then
            scanned = math.max(scanned, tonumber(auctions.scannedAt) or 0)
        end
        return scanned
    end

    local function SortValue(entry, columnKey)
        if columnKey == "level" then
            return tonumber(entry.level) or 0
        elseif columnKey == "mail" then
            local count = MailCount(GetMail(entry))
            return count ~= nil and count or -1
        elseif columnKey == "mailMoney" then
            local mail = GetMail(entry)
            return mail and (tonumber(mail.money) or 0) or -1
        elseif columnKey == "mailExpiry" then
            local mail = GetMail(entry)
            local expires = mail and tonumber(mail.earliestExpiry)
            return expires or math.huge
        elseif columnKey == "auctions" then
            local count = AuctionCount(GetAuctions(entry))
            return count ~= nil and count or -1
        elseif columnKey == "auctionValue" then
            local auctions = GetAuctions(entry)
            return auctions and (tonumber(auctions.totalBuyout) or 0) or -1
        elseif columnKey == "auctionExpiry" then
            local auctions = GetAuctions(entry)
            local expires = auctions and tonumber(auctions.earliestExpiry)
            return expires or math.huge
        elseif columnKey == "scanned" then
            return LastScanned(entry)
        end
        return string.lower(tostring(entry.name or ""))
    end

    local function CompareEntries(a, b)
        local columnKey = state.sortColumn or "name"
        local va, vb = SortValue(a, columnKey), SortValue(b, columnKey)
        if type(va) == "number" and type(vb) == "number" then
            if va ~= vb then
                if state.sortAscending then
                    return va < vb
                end
                return va > vb
            end
        elseif va ~= vb then
            if state.sortAscending then
                return va < vb
            end
            return va > vb
        end
        return string.lower(tostring(a.name or "")) < string.lower(tostring(b.name or ""))
    end

    local function EntryMatches(entry)
        if state.onlyWithActivity and GetActivity(entry) == nil then
            return false
        end
        if state.search ~= "" then
            local haystack = string.lower(table.concat({
                tostring(entry.name or ""),
                tostring(entry.realm or ""),
                tostring(entry.class or ""),
                ClassLabel(entry.classToken, entry.raw and entry.raw.classID or nil),
            }, " "))
            if not haystack:find(string.lower(state.search), 1, true) then
                return false
            end
        end
        return true
    end

    local Refresh

    local function SortByColumn(panel, columnKey)
        if state.sortColumn == columnKey then
            state.sortAscending = not state.sortAscending
        else
            state.sortColumn = columnKey
            state.sortAscending = true
        end
        if Refresh then
            Refresh(panel, ns.UI)
        end
    end

    local function SortTooltip(title, description)
        return function()
            return {
                title = title,
                description = description,
                width = 250,
            }
        end
    end

    local function BuildActivityColumns(UI)
        local dir = state.sortAscending and "asc" or "desc"
        local function SortDir(key)
            return state.sortColumn == key and dir or nil
        end
        local function SortOnClick(key)
            return function()
                SortByColumn(state.panel, key)
            end
        end
        return {
            {
                key = "name",
                title = ns.T("Character", "角色"),
                label = ns.T("Character", "角色"),
                width = 132,
                padding = 4,
                headerIndent = 24,
                align = "left",
                kind = "body",
                required = true,
                configurable = false,
                sortable = true,
                sortDir = SortDir("name"),
                onClick = SortOnClick("name"),
                aggregate = "count",
                aggregateTitle = ns.T("Character", "角色"),
                aggregateDescription = ns.T(
                    "Number of characters after filters are applied.",
                    "当前筛选后的角色数量。"),
                tooltip = SortTooltip(ns.T("Character", "角色"),
                    ns.T("Click to sort by character name.", "点击按角色名称排序。")),
            },
            {
                key = "level",
                title = ns.T("Level", "等级"),
                label = ns.T("Level", "等级"),
                width = 44,
                padding = 2,
                align = "right",
                color = "good",
                configurable = true,
                sortable = true,
                sortDir = SortDir("level"),
                onClick = SortOnClick("level"),
                aggregate = "none",
                tooltip = SortTooltip(ns.T("Level", "等级"),
                    ns.T("Character level. Click to sort.", "角色等级。点击排序。")),
            },
            {
                key = "mail",
                title = ns.T("Mail", "邮件"),
                label = ns.T("Mail", "邮件"),
                width = 68,
                padding = 2,
                align = "right",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = SortDir("mail"),
                onClick = SortOnClick("mail"),
                aggregate = "sum",
                aggregateValue = function(entry)
                    return MailCount(GetMail(entry))
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = ns.T("Mail", "邮件"),
                aggregateDescription = ns.T(
                    "Sum of recorded mail messages across filtered characters.",
                    "当前筛选角色已记录邮件数量合计。"),
                tooltip = SortTooltip(ns.T("Mail", "邮件"),
                    ns.T("Recorded mailbox messages from the last mailbox snapshot. Click to sort.",
                        "最近一次邮箱快照中记录的邮件数量。点击排序。")),
            },
            {
                key = "mailMoney",
                title = ns.T("Mail Gold", "邮件金币"),
                label = ns.T("Mail Gold", "邮件金币"),
                width = 112,
                padding = 2,
                align = "right",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = SortDir("mailMoney"),
                onClick = SortOnClick("mailMoney"),
                aggregate = "sum",
                aggregateValue = function(entry)
                    local mail = GetMail(entry)
                    return mail and (tonumber(mail.money) or 0) or nil
                end,
                aggregateFormat = function(value)
                    return FormatMoney(UI, value)
                end,
                aggregateTitle = ns.T("Mail Gold", "邮件金币"),
                aggregateDescription = ns.T(
                    "Sum of money attached to recorded mail across filtered characters.",
                    "当前筛选角色邮件附带金币合计。"),
                tooltip = SortTooltip(ns.T("Mail Gold", "邮件金币"),
                    ns.T("Total money attached to recorded mail. Click to sort.",
                        "已记录邮件附带的金钱合计。点击排序。")),
            },
            {
                key = "mailExpiry",
                title = ns.T("Mail Expiry", "邮件到期"),
                label = ns.T("Mail Expiry", "邮件到期"),
                width = 112,
                padding = 2,
                align = "right",
                color = "muted",
                configurable = true,
                sortable = true,
                sortDir = SortDir("mailExpiry"),
                onClick = SortOnClick("mailExpiry"),
                aggregate = "none",
                tooltip = SortTooltip(ns.T("Mail Expiry", "邮件到期"),
                    ns.T("Earliest recorded mail expiry. Click to sort.",
                        "已记录邮件中最早的到期时间。点击排序。")),
            },
            {
                key = "auctions",
                title = ns.T("Auctions", "拍卖"),
                label = ns.T("Auctions", "拍卖"),
                width = 68,
                padding = 2,
                align = "right",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = SortDir("auctions"),
                onClick = SortOnClick("auctions"),
                aggregate = "sum",
                aggregateValue = function(entry)
                    return AuctionCount(GetAuctions(entry))
                end,
                aggregateFormat = function(value)
                    return tostring(math.floor(tonumber(value) or 0))
                end,
                aggregateTitle = ns.T("Auctions", "拍卖"),
                aggregateDescription = ns.T(
                    "Sum of active owned auctions across filtered characters.",
                    "当前筛选角色进行中拍卖数量合计。"),
                tooltip = SortTooltip(ns.T("Auctions", "拍卖"),
                    ns.T("Active owned auctions from the last auction house snapshot. Click to sort.",
                        "最近一次拍卖行快照中记录的在拍数量。点击排序。")),
            },
            {
                key = "auctionValue",
                title = ns.T("Auction Value", "拍卖总额"),
                label = ns.T("Auction Value", "拍卖总额"),
                width = 118,
                padding = 2,
                align = "right",
                color = "value",
                configurable = true,
                sortable = true,
                sortDir = SortDir("auctionValue"),
                onClick = SortOnClick("auctionValue"),
                aggregate = "sum",
                aggregateValue = function(entry)
                    local auctions = GetAuctions(entry)
                    return auctions and (tonumber(auctions.totalBuyout) or 0) or nil
                end,
                aggregateFormat = function(value)
                    return FormatMoney(UI, value)
                end,
                aggregateTitle = ns.T("Auction Value", "拍卖总额"),
                aggregateDescription = ns.T(
                    "Sum of buyout prices on recorded active auctions across filtered characters.",
                    "当前筛选角色已记录在拍物品一口价合计。"),
                tooltip = SortTooltip(ns.T("Auction Value", "拍卖总额"),
                    ns.T("Total buyout value of recorded active auctions. Click to sort.",
                        "已记录进行中拍卖的一口价合计。点击排序。")),
            },
            {
                key = "auctionExpiry",
                title = ns.T("Auction Expiry", "拍卖到期"),
                label = ns.T("Auction Expiry", "拍卖到期"),
                width = 112,
                padding = 2,
                align = "right",
                color = "muted",
                configurable = true,
                sortable = true,
                sortDir = SortDir("auctionExpiry"),
                onClick = SortOnClick("auctionExpiry"),
                aggregate = "none",
                tooltip = SortTooltip(ns.T("Auction Expiry", "拍卖到期"),
                    ns.T("Earliest recorded auction expiry. Click to sort.",
                        "已记录拍卖中最早的到期时间。点击排序。")),
            },
            {
                key = "scanned",
                title = ns.T("Updated", "更新时间"),
                label = ns.T("Updated", "更新时间"),
                width = 132,
                padding = 2,
                align = "left",
                color = "muted",
                configurable = true,
                sortable = true,
                sortDir = SortDir("scanned"),
                onClick = SortOnClick("scanned"),
                aggregate = "none",
                tooltip = SortTooltip(ns.T("Updated", "更新时间"),
                    ns.T("Latest mail or auction snapshot time. Click to sort.",
                        "最近一次邮件或拍卖快照时间。点击排序。")),
            },
        }
    end

    local function ItemLabel(itemID)
        itemID = tonumber(itemID)
        if not itemID or itemID <= 0 then
            return "?"
        end
        local Data = ns.UI and ns.UI.Data
        if Data and type(Data.ItemProfile) == "function" then
            local ok, profile = pcall(Data.ItemProfile, itemID, { detailedLevel = false })
            if ok and type(profile) == "table" and profile.resolved == true
                and type(profile.name) == "string" and profile.name ~= ""
            then
                return profile.name
            end
        end
        return "#" .. tostring(math.floor(itemID))
    end

    local function BuildActivityCell(entry, column, UI)
        if column.key == "name" then
            local info = ClassInfo(entry.classToken, entry.raw and entry.raw.classID or nil)
            return {
                text = entry.name or "?",
                color = info and info.color or "text",
                icon = info and info.icon or nil,
                kind = "body",
            }
        elseif column.key == "level" then
            return {
                text = tostring(tonumber(entry.level) or 0),
                color = "good",
            }
        end
        local mail = GetMail(entry)
        local auctions = GetAuctions(entry)
        if column.key == "mail" then
            local count = MailCount(mail)
            if count == nil then
                return { text = "·", color = "muted" }
            end
            return { text = tostring(count), color = count > 0 and "value" or "muted" }
        elseif column.key == "mailMoney" then
            if type(mail) ~= "table" then
                return { text = "·", color = "muted" }
            end
            local amount = tonumber(mail.money) or 0
            return {
                text = FormatMoney(UI, amount),
                color = amount > 0 and "value" or "muted",
            }
        elseif column.key == "mailExpiry" then
            if type(mail) ~= "table" then
                return { text = "·", color = "muted" }
            end
            local text, expired = FormatExpiry(mail.earliestExpiry, state.now)
            if text == "·" then
                return { text = text, color = "muted" }
            end
            return { text = text, color = expired and "warn" or "value" }
        elseif column.key == "auctions" then
            local count = AuctionCount(auctions)
            if count == nil then
                return { text = "·", color = "muted" }
            end
            return { text = tostring(count), color = count > 0 and "value" or "muted" }
        elseif column.key == "auctionValue" then
            if type(auctions) ~= "table" then
                return { text = "·", color = "muted" }
            end
            local amount = tonumber(auctions.totalBuyout) or 0
            return {
                text = FormatMoney(UI, amount),
                color = amount > 0 and "value" or "muted",
            }
        elseif column.key == "auctionExpiry" then
            if type(auctions) ~= "table" then
                return { text = "·", color = "muted" }
            end
            local text, expired = FormatExpiry(auctions.earliestExpiry, state.now)
            if text == "·" then
                return { text = text, color = "muted" }
            end
            return { text = text, color = expired and "warn" or "value" }
        elseif column.key == "scanned" then
            local scanned = LastScanned(entry)
            if scanned <= 0 then
                return { text = "·", color = "muted" }
            end
            return { text = FormatTimestamp(scanned), color = "muted" }
        end
        return { text = "·", color = "muted" }
    end

    local function BuildActivityTooltip(entry, UI)
        local info = ClassInfo(entry.classToken, entry.raw and entry.raw.classID or nil)
        local lines = {
            string.format(ns.T("Level %d · %s", "等级 %d · %s"),
                tonumber(entry.level) or 0,
                info and info.name or ClassLabel(entry.classToken,
                    entry.raw and entry.raw.classID or nil)),
        }
        local mail = GetMail(entry)
        if not mail then
            lines[#lines + 1] = ns.T(
                "Mail: no snapshot. Open the mailbox on this character to record mail metadata.",
                "邮件：尚未记录。请在该角色打开邮箱以记录邮件元数据。")
        else
            local bits = {
                string.format(ns.T("%d mail", "邮件 %d 封"), MailCount(mail) or 0),
            }
            if (tonumber(mail.unread) or 0) > 0 then
                bits[#bits + 1] = string.format(ns.T("Unread %d", "未读 %d"), tonumber(mail.unread))
            end
            if (tonumber(mail.returned) or 0) > 0 then
                bits[#bits + 1] = string.format(ns.T("Returned %d", "退回 %d"), tonumber(mail.returned))
            end
            if (tonumber(mail.money) or 0) > 0 then
                bits[#bits + 1] = string.format(ns.T("Gold %s", "附金 %s"),
                    FormatMoney(UI, mail.money))
            end
            if (tonumber(mail.cod) or 0) > 0 then
                bits[#bits + 1] = string.format(ns.T("COD %s", "货到付款 %s"),
                    FormatMoney(UI, mail.cod))
            end
            if tonumber(mail.earliestExpiry) then
                bits[#bits + 1] = string.format(ns.T("Earliest expiry %s", "最早到期 %s"),
                    FormatTimestamp(mail.earliestExpiry))
            end
            lines[#lines + 1] = ns.T("Mail: ", "邮件：") .. table.concat(bits, " · ")
            local entries = type(mail.entries) == "table" and mail.entries or {}
            for index, item in ipairs(entries) do
                if index > 4 then
                    lines[#lines + 1] = string.format(
                        ns.T("  ... +%d more mail", "  ……另有 %d 封邮件"), #entries - 4)
                    break
                end
                local sender = type(item.sender) == "string" and item.sender ~= ""
                    and item.sender or "?"
                local subject = type(item.subject) == "string" and item.subject ~= ""
                    and item.subject or ns.T("(no subject)", "（无主题）")
                local extras = {}
                if item.returned then
                    extras[#extras + 1] = ns.T("returned", "已退回")
                end
                if (tonumber(item.money) or 0) > 0 then
                    extras[#extras + 1] = FormatMoney(UI, item.money)
                end
                if (tonumber(item.cod) or 0) > 0 then
                    extras[#extras + 1] = string.format(ns.T("COD %s", "货到付款 %s"),
                        FormatMoney(UI, item.cod))
                end
                if type(item.items) == "table" and #item.items > 0 then
                    local count = 0
                    for _, attachment in ipairs(item.items) do
                        count = count + (tonumber(attachment.count) or 0)
                    end
                    extras[#extras + 1] = string.format(ns.T("%d attachments", "%d 件附件"), count)
                end
                if tonumber(item.expiresAt) then
                    extras[#extras + 1] = FormatTimestamp(item.expiresAt)
                end
                local line = string.format("%s — %s", sender, subject)
                if #extras > 0 then
                    line = line .. " (" .. table.concat(extras, " · ") .. ")"
                end
                lines[#lines + 1] = "  " .. line
            end
        end

        local auctions = GetAuctions(entry)
        if not auctions then
            lines[#lines + 1] = ns.T(
                "Auctions: no snapshot. Open the auction house on this character to record owned auctions.",
                "拍卖：尚未记录。请在该角色打开拍卖行以记录在拍物品。")
        else
            local bits = {
                string.format(ns.T("%d active", "%d 件在拍"), AuctionCount(auctions) or 0),
            }
            if (tonumber(auctions.totalBuyout) or 0) > 0 then
                bits[#bits + 1] = string.format(ns.T("Buyout %s", "一口价 %s"),
                    FormatMoney(UI, auctions.totalBuyout))
            end
            if tonumber(auctions.earliestExpiry) then
                bits[#bits + 1] = string.format(ns.T("Earliest expiry %s", "最早到期 %s"),
                    FormatTimestamp(auctions.earliestExpiry))
            end
            lines[#lines + 1] = ns.T("Auctions: ", "拍卖：") .. table.concat(bits, " · ")
            local entries = type(auctions.entries) == "table" and auctions.entries or {}
            for index, item in ipairs(entries) do
                if index > 4 then
                    lines[#lines + 1] = string.format(
                        ns.T("  ... +%d more auctions", "  ……另有 %d 件拍卖"), #entries - 4)
                    break
                end
                local extras = {}
                extras[#extras + 1] = string.format(ns.T("Bid %s", "起拍 %s"),
                    FormatMoney(UI, item.bid or 0))
                extras[#extras + 1] = string.format(ns.T("Buyout %s", "一口价 %s"),
                    FormatMoney(UI, item.buyout or 0))
                if tonumber(item.expiresAt) then
                    extras[#extras + 1] = FormatTimestamp(item.expiresAt)
                end
                lines[#lines + 1] = "  " .. string.format("%s ×%d (%s)",
                    ItemLabel(item.itemID), tonumber(item.quantity) or 1,
                    table.concat(extras, " · "))
            end
        end
        return {
            title = string.format("%s - %s", entry.name or "?", entry.realm or "?"),
            description = table.concat(lines, "\n"),
            width = 460,
        }
    end

    local function BuildFilterGroups(panel, UI)
        return {
            {
                key = "activity",
                title = ns.T("Activity data", "活动数据"),
                mode = "toggle",
                options = function()
                    return {
                        { value = "only", text = ns.T(
                            "Only characters with activity data",
                            "仅显示有活动记录的角色") },
                    }
                end,
                getValue = function()
                    return state.onlyWithActivity and "only" or ""
                end,
                onSelect = function(value)
                    state.onlyWithActivity = value == "only"
                    Refresh(panel, UI)
                end,
            },
        }
    end

    local function BuildActivityRows(entries)
        local byRealm = {}
        local realmNames = {}
        for _, entry in ipairs(entries) do
            local realm = type(entry.realm) == "string" and entry.realm ~= ""
                and entry.realm or ns.T("Unknown Realm", "未知服务器")
            local bucket = byRealm[realm]
            if not bucket then
                bucket = {}
                byRealm[realm] = bucket
                realmNames[#realmNames + 1] = realm
            end
            bucket[#bucket + 1] = entry
        end
        table.sort(realmNames, function(a, b)
            return string.lower(a) < string.lower(b)
        end)
        local rows = {}
        for _, realm in ipairs(realmNames) do
            local bucket = byRealm[realm]
            table.sort(bucket, CompareEntries)
            rows[#rows + 1] = {
                type = "realm",
                key = "realm:" .. realm,
                realm = realm,
                count = #bucket,
                members = bucket,
            }
            if state.collapsedRealms[realm] ~= true then
                for _, entry in ipairs(bucket) do
                    rows[#rows + 1] = entry
                end
            end
        end
        return rows
    end

    Refresh = function(panel, UI)
        if not panel then
            return
        end
        UI = UI or ns.UI
        if not UI then
            return
        end
        local now = 0
        if type(time) == "function" then
            now = tonumber(time()) or 0
        end
        state.now = now

        local activityByKey = {}
        local service = GetItemsService()
        local source = GetEntries()
        if service and type(service.GetCharacterActivity) == "function" then
            for _, entry in ipairs(source) do
                local key = EntryKey(entry)
                if key then
                    local ok, activity = pcall(service.GetCharacterActivity, service, key)
                    if ok and type(activity) == "table" then
                        activityByKey[key] = activity
                    end
                end
            end
        end
        state.activityByKey = activityByKey
        state.entries = source

        local filtered = {}
        for _, entry in ipairs(source) do
            if EntryMatches(entry) then
                filtered[#filtered + 1] = entry
            end
        end
        table.sort(filtered, CompareEntries)
        local rows = BuildActivityRows(filtered)
        state.rows = rows

        local columns = BuildActivityColumns(UI)
        state.columns = columns
        panel.activityCharacters = filtered
        panel.activityRows = rows
        panel.activityColumns = columns
        if panel.activityBar then
            panel.activityBar:SetStat("")
        end
        if state.table then
            state.table:Update(columns, rows, filtered)
        end
    end

    local view = {
        id = "summary.activity",
        title = ns.T("Activity Overview", "活动总览"),
        keywords = { "activity", "mail", "auction", "expiry", "cache", "活动", "邮件", "拍卖", "到期", "缓存" },
        create = function(panel, ctx)
            local UI = ns.UI
            if not UI then
                return
            end
            state.panel = panel
            state.ctx = ctx
            panel.activityState = state

            local bar = UI:CreateSectionBar(panel, {
                title = ns.T("Activity Overview", "活动总览"),
                stat = "",
                width = 260,
                x = 0,
                y = 0,
            })
            panel.activityBar = bar

            state.table = UI:CreateDataTable(panel, {
                name = "summaryActivityTable",
                width = 948,
                rowWidth = 928,
                topOffset = -32,
                bottomOffset = 10,
                toolbarY = 0,
                headerHeight = 26,
                footerHeight = 26,
                rowHeight = 28,
                columnConfig = true,
                hiddenColumns = state.hiddenColumns,
                emptyText = ns.T(
                    "No character activity data matches these filters. Open the mailbox or auction house once on a character to record mail and auction metadata.",
                    "没有符合筛选条件的角色活动数据。请在角色上打开一次邮箱或拍卖行以记录邮件与拍卖元数据。"),
                search = {
                    width = 190,
                    placeholder = ns.T("Search character", "搜索角色"),
                    value = state.search,
                    onChange = function(value)
                        state.search = Normalize(value)
                        Refresh(panel, UI)
                    end,
                },
                filters = function()
                    return BuildFilterGroups(panel, UI)
                end,
                onRefresh = function()
                    Refresh(panel, UI)
                end,
                getRowKind = function(entry)
                    if type(entry) == "table" and entry.type == "realm" then
                        return "group"
                    end
                    return "data"
                end,
                groupHeader = function(entry)
                    local realm = entry.realm
                        or ns.T("Unknown Realm", "未知服务器")
                    local collapsed = state.collapsedRealms[realm] == true
                    return {
                        label = realm,
                        color = "section",
                        toggle = {
                            text = collapsed and "+" or "-",
                            onClick = function()
                                if state.collapsedRealms[realm] then
                                    state.collapsedRealms[realm] = nil
                                else
                                    state.collapsedRealms[realm] = true
                                end
                                Refresh(panel, UI)
                            end,
                        },
                    }
                end,
                getCell = function(entry, column)
                    return BuildActivityCell(entry, column, UI)
                end,
                rowTooltip = function(entry)
                    if type(entry) ~= "table" or entry.type == "realm" then
                        return nil
                    end
                    return BuildActivityTooltip(entry, UI)
                end,
                onRowClick = function(entry)
                    if type(entry) == "table" and entry.type ~= "realm"
                        and type(UI.OpenTab) == "function" then
                        pcall(UI.OpenTab, UI, "characters")
                    end
                end,
                onRowContextMenu = function(entry)
                    if type(entry) ~= "table" or entry.type == "realm"
                        or type(UI.ShowConfirmDialog) ~= "function" then
                        return
                    end
                    local key = EntryKey(entry)
                    if not key then
                        return
                    end
                    local name = tostring(entry.name or key)
                    UI:ShowConfirmDialog({
                        title = ns.T("Clear Activity Cache", "清除活动缓存"),
                        message = string.format(ns.T(
                            "Clear recorded mail and auction metadata for %s?",
                            "清除 %s 已记录的邮件与拍卖元数据？"), name),
                        confirmText = ns.T("Clear", "清除"),
                        danger = true,
                        onConfirm = function()
                            local itemsService = GetItemsService()
                            if itemsService and type(itemsService.ClearActivity) == "function" then
                                pcall(itemsService.ClearActivity, itemsService, key)
                            end
                            Refresh(panel, UI)
                        end,
                    })
                end,
            })
            panel.activityGrid = state.table
            panel.activityTable = state.table

            Refresh(panel, UI)
        end,
        refresh = function(panel, ctx)
            state.panel = panel
            state.ctx = ctx
            Refresh(panel, ns.UI)
        end,
    }
    view._state = state
    return view
end

API:DefineModule({
    id = "summary",
    api = 1,
    title = ns.T("Warband Summary", "战团汇总"),
    description = ns.T("Review every character's account summary, rest state, location, hearthstone, guild snapshot, mail and auction activity.",
        "查看全部角色的账号汇总、休息状态、位置、炉石、公会快照以及邮件与拍卖活动。"),
    category = "character",
    group = "warband",
    order = 25,
    keywords = {
        "summary", "account", "roster", "overview", "rest", "played", "hearthstone",
        "guild", "activity", "mail", "auction", "auctions", "warband",
        "skills", "professions", "currencies", "notes", "misc",
        "汇总", "账号", "角色", "总览", "休息", "游戏时间", "炉石", "公会",
        "活动", "邮件", "拍卖", "邮箱", "技能", "专业技能", "专业", "货币", "备注", "杂项",
    },
    requires = {
        { id = "items", min = 1, optional = true },
        { id = "professions", min = 1, optional = true },
    },
    hasSettings = false,
    views = { BuildAccountSummaryView(), BuildActivityView() },
})
