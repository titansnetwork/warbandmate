local addonName, ns = ...

local QUALITY_VALUES = {
    poor = 0,
    common = 1,
    uncommon = 2,
    rare = 3,
    epic = 4,
}

local QUALITY_FALLBACK_NAMES = {
    [0] = ns.T("Poor", "粗糙"),
    [1] = ns.T("Common", "普通"),
    [2] = ns.T("Uncommon", "优秀"),
    [3] = ns.T("Rare", "精良"),
    [4] = ns.T("Epic", "史诗"),
    [5] = ns.T("Legendary", "传说"),
    [6] = ns.T("Artifact", "神器"),
    [7] = ns.T("Heirloom", "传家宝"),
}

local function CurrentLootStoreKey()
    if type(ns.CurrentCharacterKey) == "function" then
        local ok, key = pcall(ns.CurrentCharacterKey, ns)
        if ok and type(key) == "string" and key ~= "" then
            return key
        end
    end
    return "default"
end

local function GetLootStore()
    local db = ns.db
    if not db then
        return nil
    end
    db.data = db.data or {}
    if type(db.data.lootByCharacter) ~= "table" then
        db.data.lootByCharacter = {}
    end
    local key = CurrentLootStoreKey()
    local store = db.data.lootByCharacter[key]
    if type(store) ~= "table" then
        store = {}
        -- Migrate legacy account-wide loot history into the first character.
        if next(db.data.lootByCharacter) == nil and type(db.data.loot) == "table" then
            if type(db.data.loot.recent) == "table" then
                store.recent = db.data.loot.recent
            end
            db.data.loot = nil
        end
        db.data.lootByCharacter[key] = store
    end
    if type(store.recent) ~= "table" then
        store.recent = {}
    end
    return store
end

local function GetQualityLabel(quality)
    quality = tonumber(quality) or 1
    local key = "ITEM_QUALITY" .. tostring(quality) .. "_DESC"
    local global = _G[key]
    if type(global) == "string" and global ~= "" then
        return global
    end
    return QUALITY_FALLBACK_NAMES[quality] or QUALITY_FALLBACK_NAMES[1]
end

local function GetQualityColor(quality)
    local UI = ns.UI
    if UI and UI.Data and type(UI.Data.QualityColor) == "function" then
        return UI.Data.QualityColor(quality)
    end
    return { 1, 1, 1 }
end

local function GetCVarSafe(name)
    if type(GetCVar) ~= "function" then
        return nil
    end
    local ok, value = pcall(GetCVar, name)
    if ok then
        return value
    end
    return nil
end

local function SetCVarSafe(name, value)
    if type(SetCVar) ~= "function" then
        return false
    end
    local ok = pcall(SetCVar, name, value)
    return ok
end

local function Now()
    if type(GetServerTime) == "function" then
        local ok, value = pcall(GetServerTime)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and tonumber(value) then
            return tonumber(value)
        end
    end
    return 0
end

local function CleanLootText(text)
    if type(text) ~= "string" then
        return ""
    end
    local cleaned = text
        :gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", "")
        :gsub("|T.-|t", " ")
    cleaned = cleaned:gsub("[\r\n]+", " ")
    cleaned = cleaned:gsub("%s+", " ")
    return (cleaned:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function FindMoneyAmount(text, patterns)
    for _, pattern in ipairs(patterns) do
        local numberText = text:match("([%d][%d,]*)%s*[：:]?%s*" .. pattern)
        if not numberText then
            numberText = text:match("([%d][%d,]*)[^%d\r\n]-" .. pattern)
        end
        if numberText then
            local value = tonumber((numberText:gsub(",", "")))
            if value then
                return value
            end
        end
    end
    return nil
end

local function ParseMoneyText(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local cleaned = text
        :gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|r", "")
        :gsub("|T.-|t", " ")
        :gsub("\194\160", " ")
        :lower()
    local gold = FindMoneyAmount(cleaned, { "金币", "金", "gold", "g" })
    local silver = FindMoneyAmount(cleaned, { "银币", "银", "silver", "s" })
    local copper = FindMoneyAmount(cleaned, { "铜币", "铜", "copper", "c" })
    if not gold and not silver and not copper then
        return nil
    end
    return math.floor((gold or 0) * 10000 + (silver or 0) * 100 + (copper or 0))
end

local function FormatMoneyCopper(copper)
    copper = math.floor(tonumber(copper) or 0)
    local UI = ns.UI
    if UI and type(UI.FormatMoney) == "function" then
        local ok, text = pcall(UI.FormatMoney, UI, copper)
        if ok and type(text) == "string" and text ~= "" then
            return (text:gsub("[\r\n]+", " "))
        end
    end
    return string.format("%d", copper)
end

local function NormalizeLootEntry(entry)
    if type(entry) ~= "table" then
        return entry
    end
    if entry.kind == "money" or entry.money ~= nil then
        entry.kind = "money"
        local copper = tonumber(entry.money)
        if not copper then
            copper = ParseMoneyText(entry.name) or 0
        end
        entry.money = math.floor(copper)
        entry.name = FormatMoneyCopper(entry.money)
        entry.count = 0
        return entry
    end
    if entry.kind ~= "currency" and tonumber(entry.count) == 0 then
        local copper = ParseMoneyText(entry.name) or 0
        entry.kind = "money"
        entry.money = copper
        entry.name = FormatMoneyCopper(copper)
        entry.count = 0
        entry.quality = 0
        return entry
    end
    if type(entry.name) == "string" then
        entry.name = CleanLootText(entry.name)
    end
    return entry
end

local function ScanLootSlots()
    local items = {}
    if type(GetNumLootItems) ~= "function" then
        return items
    end
    local okCount, count = pcall(GetNumLootItems)
    count = okCount and tonumber(count) or 0
    for slot = 1, count do
        local okInfo, icon, name, quantity, currencyID, quality, locked, isQuestItem, questID, isActive, isCoin =
            pcall(GetLootSlotInfo, slot)
        if okInfo and type(name) == "string" and name ~= "" then
            local quantityNumber = tonumber(quantity)
            local isMoney = isCoin == true or (type(isCoin) == "number" and isCoin ~= 0)
            if not isMoney and currencyID == nil and quantityNumber == 0 then
                isMoney = true
            end
            if isMoney then
                local copper = ParseMoneyText(name) or 0
                items[#items + 1] = {
                    kind = "money",
                    money = copper,
                    name = FormatMoneyCopper(copper),
                    count = 0,
                    quality = 0,
                    link = nil,
                    itemID = nil,
                    icon = (type(icon) == "string" and icon ~= "") and icon or nil,
                }
            elseif currencyID ~= nil then
                items[#items + 1] = {
                    kind = "currency",
                    currencyID = currencyID,
                    name = CleanLootText(name),
                    count = (quantityNumber and quantityNumber > 0) and quantityNumber or 1,
                    quality = tonumber(quality) or 1,
                    link = nil,
                    itemID = nil,
                    icon = (type(icon) == "string" and icon ~= "") and icon or nil,
                }
            else
                local link
                if type(GetLootSlotLink) == "function" then
                    local okLink, value = pcall(GetLootSlotLink, slot)
                    if okLink and type(value) == "string" then
                        link = value
                    end
                end
                local itemID = nil
                if type(link) == "string" then
                    itemID = tonumber(link:match("item:(%d+)"))
                end
                items[#items + 1] = {
                    kind = "item",
                    name = CleanLootText(name),
                    count = quantityNumber or 1,
                    quality = tonumber(quality) or 1,
                    link = link,
                    itemID = itemID,
                    icon = (type(icon) == "string" and icon ~= "") and icon or nil,
                }
            end
        end
    end
    return items
end

local lootTokens = {}

local function RecordCurrentLoot()
    local items = ScanLootSlots()
    if #items == 0 then
        return
    end
    local store = GetLootStore()
    if not store then
        return
    end
    if type(store.recent) ~= "table" then
        store.recent = {}
    end
    local now = Now()
    for _, item in ipairs(items) do
        store.recent[#store.recent + 1] = {
            kind = item.kind,
            money = item.money,
            currencyID = item.currencyID,
            name = item.name,
            count = item.count,
            quality = item.quality,
            at = now,
            itemID = item.itemID,
            icon = item.icon,
            link = item.link,
        }
    end
    while #store.recent > 50 do
        table.remove(store.recent, 1)
    end
    if ns.UI and ns.UI.RequestRefresh then
        ns.UI:RequestRefresh()
    end
end

local function OnModuleEnable(module)
    if #lootTokens > 0 then
        return
    end
    local token = ns.API:RegisterEvent("LOOT_OPENED", function()
        RecordCurrentLoot()
    end)
    if token then
        lootTokens[#lootTokens + 1] = token
    end
end

local function OnModuleDisable(module)
    for index = #lootTokens, 1, -1 do
        ns.API:UnregisterEvent(lootTokens[index])
        lootTokens[index] = nil
    end
end

local refreshRecentView

local function CreateRecentLootView(panel, ctx)
    local UI = ns.UI
    local contentWidth = (UI.Style and UI.Style.spacing and UI.Style.spacing.contentWidth) or 948
    local rightInset = 24
    local rowWidth = contentWidth - rightInset
    local timeWidth = 128
    local qualityWidth = 110
    local countWidth = 62
    local nameWidth = rowWidth - 36 - 8 - timeWidth - 12 - qualityWidth - 12 - countWidth - 12

    local summary = UI:CreateLabel(panel, {
        kind = "value",
        text = "",
        x = 0,
        y = -6,
        width = 580,
        align = "left",
    })

    local listView

    local function RefreshView()
        local store = GetLootStore()
        local recent = store and store.recent or {}
        local entries = {}
        for index = #recent, 1, -1 do
            local entry = recent[index]
            if type(entry) == "table" then
                NormalizeLootEntry(entry)
                entries[#entries + 1] = entry
            end
        end
        local total = 0
        for _, entry in ipairs(entries) do
            if entry.kind ~= "money" and entry.money == nil then
                total = total + (tonumber(entry.count) or 1)
            end
        end
        summary:SetText(string.format(ns.T("Recent loot: %d entries, %d items total", "最近拾取：%d 条记录，共 %d 件物品"),
            #entries, total))
        if listView then
            listView:SetData(entries)
        end
    end

    local refreshButton = UI:CreateButton(panel, {
        text = ns.T("Refresh", "刷新"),
        width = 84,
        height = 22,
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -24,
        y = -2,
        onClick = function()
            RefreshView()
        end,
    })

    UI:CreateButton(panel, {
        text = ns.T("Clear", "清空记录"),
        width = 104,
        height = 22,
        point = "TOPRIGHT",
        relativeTo = refreshButton,
        relativePoint = "TOPLEFT",
        x = -8,
        y = 0,
        onClick = function()
            local store = GetLootStore()
            if store then
                store.recent = {}
            end
            ctx:Print(ns.T("Recent loot cleared.", "已清空最近拾取记录。"))
            RefreshView()
        end,
    })

    listView = UI:CreateList(panel, {
        rowHeight = 28,
        rowWidth = rowWidth,
        rightInset = rightInset,
        emptyText = ns.T("No loot recorded yet.", "暂无拾取记录。"),
        emptyX = 6,
        emptyY = -48,
        emptyWidth = 440,
        onBind = function(row, entry)
            if not row.name then
                row.item = UI:CreateItemButton(row, {
                    size = UI.Style.sizes.iconMd,
                    showCount = false,
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 8,
                    y = 0,
                })
                row.name = UI:CreateLabel(row, {
                    kind = "body",
                    text = "",
                    point = "LEFT",
                    relativePoint = "LEFT",
                    x = 36,
                    y = 0,
                    width = nameWidth,
                    align = "left",
                    wrap = false,
                })
                row.time = UI:CreateLabel(row, {
                    kind = "secondary",
                    text = "",
                    point = "RIGHT",
                    relativePoint = "RIGHT",
                    x = -8,
                    y = 0,
                    width = timeWidth,
                    align = "right",
                    wrap = false,
                    color = "muted",
                })
                row.quality = UI:CreateLabel(row, {
                    kind = "label",
                    text = "",
                    point = "RIGHT",
                    relativeTo = row.time,
                    relativePoint = "LEFT",
                    x = -12,
                    y = 0,
                    width = qualityWidth,
                    align = "left",
                    wrap = false,
                })
                row.count = UI:CreateLabel(row, {
                    kind = "value",
                    text = "",
                    point = "RIGHT",
                    relativeTo = row.quality,
                    relativePoint = "LEFT",
                    x = -12,
                    y = 0,
                    width = countWidth,
                    align = "right",
                    wrap = false,
                })
            end
            if entry then
                local isMoney = entry.kind == "money" or entry.money ~= nil
                local timeText = ""
                if type(entry.at) == "number" and entry.at > 0 and type(date) == "function" then
                    local ok, formatted = pcall(date, "%m-%d %H:%M", entry.at)
                    if ok and type(formatted) == "string" then
                        timeText = formatted
                    end
                end
                if isMoney then
                    local copper = tonumber(entry.money) or ParseMoneyText(entry.name) or 0
                    entry.money = math.floor(copper)
                    local moneyText = FormatMoneyCopper(entry.money)
                    row.name:SetText(moneyText)
                    if UI.SetTextColor then
                        UI:SetTextColor(row.name, "accent")
                    end
                    row.count:SetText("")
                    row.quality:SetText("")
                    row.item:SetItem({
                        name = moneyText,
                        icon = entry.icon or "Interface\\MoneyFrame\\UI-GoldIcon",
                    })
                else
                    local quality = tonumber(entry.quality) or 1
                    local color = GetQualityColor(quality)
                    local count = tonumber(entry.count) or 1
                    local itemName = CleanLootText(entry.name)
                    row.name:SetText(itemName)
                    if row.name.SetTextColor then
                        row.name:SetTextColor(color[1], color[2], color[3])
                    end
                    row.item:SetItem({
                        id = entry.itemID,
                        itemID = entry.itemID,
                        name = itemName,
                        count = count,
                        quality = quality,
                        qualityColor = color,
                        icon = entry.icon or (entry.itemID == nil and "Interface\\Icons\\INV_Misc_QuestionMark" or nil),
                    })
                    row.count:SetText("x" .. tostring(count))
                    row.quality:SetText(GetQualityLabel(quality))
                end
                row.time:SetText(timeText)
            end
        end,
    })
    listView.scroll:ClearAllPoints()
    listView.scroll:SetPoint("TOPLEFT", 0, -38)
    listView.scroll:SetPoint("BOTTOMRIGHT", -rightInset, 0)

    panel.recentList = listView
    panel.recentSummary = summary
    panel.refresh = RefreshView
    refreshRecentView = RefreshView
    RefreshView()
end

WarbandMateAPI:DefineModule({
    id = "loot",
    api = 1,
    title = ns.T("Loot", "拾取"),
    description = ns.T("Auto loot, loot notifications and recent loot history for the current character.", "自动拾取、拾取提示与当前角色的最近拾取记录。"),
    category = "items",
    order = 30,
    keywords = { "loot", "pickup", "recent", "拾取", "自动拾取", "最近拾取" },
    owns = {},
    features = {
        {
            id = "loot.quick",
            group = ns.T("Loot", "拾取"),
            order = 10,
            name = ns.T("Quick Auto Loot", "快速自动拾取"),
            description = ns.T("Enable the game's automatic loot option and restore the previous setting when disabled.",
                "开启游戏自带的自动拾取，关闭时恢复原来的设置。"),
            default = false,
            keywords = { "loot", "auto", "quick", "拾取", "自动拾取" },
            activate = function(ctx)
                ctx._previousAutoLoot = GetCVarSafe("autoLootDefault")
                SetCVarSafe("autoLootDefault", "1")
            end,
            deactivate = function(ctx)
                local previous = ctx._previousAutoLoot
                if type(previous) ~= "string" or previous == "" then
                    previous = "0"
                end
                SetCVarSafe("autoLootDefault", previous)
                ctx._previousAutoLoot = nil
            end,
        },
        {
            id = "loot.toast",
            group = ns.T("Loot", "拾取"),
            order = 20,
            name = ns.T("Loot Notification", "拾取提示"),
            description = ns.T("Print a chat notification when looting items that meet the minimum quality.",
                "拾取到达到最低品质要求的物品时在聊天框提示。"),
            default = false,
            keywords = { "loot", "toast", "notify", "quality", "拾取", "提示", "品质" },
            options = {
                {
                    key = "minQuality",
                    type = "select",
                    default = "common",
                    name = ns.T("Minimum Quality", "最低品质"),
                    description = ns.T("Items below this quality do not trigger a notification.", "低于该品质的物品不会提示。"),
                    choices = {
                        { value = "poor", label = ns.T("Poor", "粗糙") },
                        { value = "common", label = ns.T("Common", "普通") },
                        { value = "uncommon", label = ns.T("Uncommon", "优秀") },
                        { value = "rare", label = ns.T("Rare", "精良") },
                        { value = "epic", label = ns.T("Epic", "史诗") },
                    },
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("LOOT_OPENED", function()
                    local threshold = QUALITY_VALUES[ctx:GetOption("minQuality") or "common"] or 1
                    local items = ScanLootSlots()
                    for _, item in ipairs(items) do
                        local quality = tonumber(item.quality) or 1
                        if quality >= threshold then
                            local label = item.link or item.name
                            if (tonumber(item.count) or 1) > 1 then
                                ctx:Print(string.format(ns.T("Looted: %s x%d", "拾取：%s x%d"), label, item.count))
                            else
                                ctx:Print(string.format(ns.T("Looted: %s", "拾取：%s"), label))
                            end
                        end
                    end
                end)
            end,
        },
    },
    views = {
        {
            id = "loot.recent",
            title = ns.T("Recent Loot", "最近拾取"),
            keywords = { "loot", "recent", "history", "拾取", "最近拾取", "记录" },
            create = function(panel, ctx)
                CreateRecentLootView(panel, ctx)
            end,
            refresh = function(panel, ctx)
                if refreshRecentView then
                    refreshRecentView()
                end
            end,
        },
    },
    OnEnable = OnModuleEnable,
    OnDisable = OnModuleDisable,
})
