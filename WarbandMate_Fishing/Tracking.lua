local addonName, ns = ...
local L = ns.L

local Tracking = {}
ns.Tracking = Tracking
ns:RegisterModule("Tracking", Tracking)

local FISHING_SKILL_ID = 356
local IDLE_TIMEOUT = 300

Tracking.session = nil
Tracking.lootHandled = false
Tracking.ticker = nil

function Tracking:GetZoneName()
    local mapID = C_Map.GetBestMapForUnit("player")
    if mapID then
        local info = C_Map.GetMapInfo(mapID)
        if info and info.name then
            return info.name
        end
    end
    return GetZoneText() or L.WM_FISH_CORE_MSG_UNKNOWN
end

function Tracking:GetFishingSkill()
    local info = C_SkillInfo.GetSkillLineInfoByID(FISHING_SKILL_ID)
    if not info then
        local count = C_SkillInfo.GetNumSkillLines()
        for index = 1, count do
            local line = C_SkillInfo.GetSkillLineInfo(index)
            if line and line.skillID == FISHING_SKILL_ID then
                info = line
                break
            end
        end
    end

    if info then
        return info.rank or 0, info.maxRank or 0, info.modifier or 0
    end
    return 0, 0, 0
end

function Tracking:NewSession()
    local rank = self:GetFishingSkill()
    return {
        startTime = GetTime(),
        startClock = time(),
        lastActivity = GetTime(),
        zone = self:GetZoneName(),
        casts = 0,
        catches = 0,
        value = 0,
        items = {},
        best = nil,
        skillStart = rank,
        skillEnd = nil,
    }
end

function Tracking:OnInitialize()
    self.session = ns.db.session
    if self.session then
        -- A reload or crash can leave a session behind. Keep its counters but
        -- restart the timer so duration does not include offline time.
        self.session.startTime = GetTime()
        self.session.lastActivity = GetTime()
        ns.db.session = self.session
    end
end

function Tracking:OnEnable()
    if not self.ticker then
        self.ticker = C_Timer.NewTicker(30, function()
            self:CheckIdle()
        end)
    end
end

function Tracking:OnDisable()
    self:EndSession("logout")
    if self.ticker then
        self.ticker:Cancel()
        self.ticker = nil
    end
end

function Tracking:CheckIdle()
    local session = self.session
    if not session then
        return
    end
    local lastActivity = session.lastActivity or session.startTime or GetTime()
    if GetTime() - lastActivity >= IDLE_TIMEOUT then
        self:EndSession("idle")
        ns:Print(L.WM_FISH_TRACKING_SESSION_END)
    end
end

function Tracking:OnCastStarted()
    if not self.session then
        self.session = self:NewSession()
        ns.db.session = self.session
    end

    self.session.casts = self.session.casts + 1
    self.session.lastActivity = GetTime()
    self.session.zone = self:GetZoneName()

    if ns.UI then
        ns.UI:Refresh()
    end
end

function Tracking:OnLootReady()
    if self.lootHandled then
        return
    end
    self.lootHandled = true

    local count = GetNumLootItems()
    if count <= 0 then
        return
    end

    for index = 1, count do
        local link = GetLootSlotLink(index)
        local _, name, quantity = GetLootSlotInfo(index)
        quantity = quantity or 1

        if link then
            local itemID = C_Item.GetItemInfoInstant(link)
            if itemID then
                self:AddCatch(itemID, quantity, link, name)
            end
        end
    end

    if ns.settings.autoLoot then
        for index = count, 1, -1 do
            pcall(LootSlot, index)
        end
    end
end

function Tracking:AddCatch(itemID, quantity, link, lootName)
    local session = self.session
    if not session then
        return
    end

    local itemName, _, quality, _, _, _, _, _, _, _, sellPrice = C_Item.GetItemInfo(itemID)
    local name = itemName or lootName or link or L.WM_FISH_CORE_MSG_UNKNOWN
    local value = (sellPrice or 0) * quantity

    session.catches = session.catches + quantity
    session.value = session.value + value
    session.items[itemID] = (session.items[itemID] or 0) + quantity
    session.lastActivity = GetTime()

    if not session.best or value > session.best.value then
        session.best = {
            itemID = itemID,
            name = name,
            link = link,
            quantity = quantity,
            value = value,
            quality = quality,
        }
    end

    if ns.UI then
        ns.UI:ShowCatch(itemID, name, link, quantity, value, quality)
        ns.UI:Refresh()
    end
end

function Tracking:OnCastFinished(reason)
    self.lootHandled = false
    if self.session then
        self.session.lastActivity = GetTime()
    end
    if ns.UI then
        ns.UI:Refresh()
    end
    ns:Debug("tracking cast finished: " .. tostring(reason))
end

function Tracking:EndSession(reason)
    local session = self.session
    if not session then
        return
    end

    session.endTime = GetTime()
    session.duration = math.max(0, session.endTime - session.startTime)
    session.skillEnd = self:GetFishingSkill()
    session.zone = session.zone or self:GetZoneName()

    local best = session.best
    table.insert(ns.db.history, 1, {
        startClock = session.startClock,
        date = session.startClock and date("%Y-%m-%d %H:%M", session.startClock) or "",
        duration = session.duration,
        zone = session.zone,
        casts = session.casts,
        catches = session.catches,
        value = session.value,
        bestName = best and best.name or nil,
        bestValue = best and best.value or 0,
        reason = reason,
    })
    while #ns.db.history > 20 do
        table.remove(ns.db.history)
    end

    self.session = nil
    ns.db.session = nil
    self.lootHandled = false

    if ns.Gear then
        ns.Gear:OnSessionEnd()
    end
    if ns.UI then
        ns.UI:Refresh()
    end
end

function Tracking:DiscardSession()
    if not self.session then
        return
    end
    self.session = nil
    ns.db.session = nil
    self.lootHandled = false
    if ns.Gear then
        ns.Gear:OnSessionEnd()
    end
    if ns.UI then
        ns.UI:Refresh()
    end
end

function Tracking:GetStats()
    local session = self.session
    if not session then
        return nil
    end

    local now = GetTime()
    local duration = math.max(1, now - (session.startTime or now))
    local hours = duration / 3600
    local rank, maxRank, modifier = self:GetFishingSkill()

    return {
        casts = session.casts or 0,
        catches = session.catches or 0,
        duration = duration,
        catchesPerHour = (session.catches or 0) / hours,
        value = session.value or 0,
        goldPerHour = (session.value or 0) / hours,
        best = session.best,
        zone = session.zone or self:GetZoneName(),
        skill = rank,
        skillMax = maxRank,
        skillModifier = modifier,
    }
end
