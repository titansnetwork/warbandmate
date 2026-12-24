local addonName, ns = ...

local UI = ns.UI
local Data = UI.Data
local UtilityOverlay = UI.ItemUtilityOverlay
local RecipeOverlay = UI.RecipeOverlay

-- Shared item level helpers and overlay badges. Item level badge colors follow
-- the item's quality color so they match the equipment name/border color.
-- Badges are anchored only to the top-left / top-center / top-right so they
-- never collide with Blizzard's bottom stack counts.

local ItemLevel = {}
UI.ItemLevel = ItemLevel

local function InCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(InCombatLockdown)
    return ok and value and true or false
end
ItemLevel.InCombat = InCombat

local function ToNumber(value)
    if type(value) ~= "number" then
        if type(value) ~= "string" then
            return nil
        end
        value = tonumber(value)
        if not value then
            return nil
        end
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return nil
        end
    end
    return value
end

local function SafeCall(func, ...)
    if type(func) ~= "function" then
        return false
    end
    return pcall(func, ...)
end

local function RoundLevel(level)
    level = ToNumber(level)
    if not level or level <= 0 then
        return nil
    end
    return math.floor(level + 0.5)
end

local DISPLAY_EQUIP_LOC = {
    INVTYPE_HEAD = true,
    INVTYPE_NECK = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST = true,
    INVTYPE_ROBE = true,
    INVTYPE_WAIST = true,
    INVTYPE_LEGS = true,
    INVTYPE_FEET = true,
    INVTYPE_WRIST = true,
    INVTYPE_HAND = true,
    INVTYPE_FINGER = true,
    INVTYPE_TRINKET = true,
    INVTYPE_CLOAK = true,
    INVTYPE_WEAPON = true,
    INVTYPE_SHIELD = true,
    INVTYPE_2HWEAPON = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true,
    INVTYPE_RANGEDRIGHT = true,
    INVTYPE_THROWN = true,
}

local TRACK_TIER_COLORS = {
    explorer = { 157 / 255, 157 / 255, 157 / 255 },
    adventurer = { 30 / 255, 1, 0 },
    veteran = { 0, 112 / 255, 221 / 255 },
    champion = { 163 / 255, 53 / 255, 238 / 255 },
    hero = { 1, 128 / 255, 0 },
    myth = { 230 / 255, 204 / 255, 128 / 255 },
    crafted = { 1, 0.5, 0 },
    ascendant = { 102 / 255, 204 / 255, 1 },
}

-- Current-season item level track thresholds, used only when
-- C_Item.GetItemUpgradeInfo cannot classify an item.
local ITEM_LEVEL_TRACK_STARTS = {
    { key = "myth", startItemLevel = 318 },
    { key = "hero", startItemLevel = 305 },
    { key = "champion", startItemLevel = 292 },
    { key = "veteran", startItemLevel = 279 },
}

local function NormalizeLink(value)
    if type(value) ~= "string" or value == "" then
        return nil
    end
    if value:find("|Hitem:", 1, true) then
        return value
    end
    if value:match("^item[%-?%d:]+") then
        return value
    end
    return nil
end
ItemLevel.NormalizeLink = NormalizeLink

local function GetItemInfoInstant(item)
    if item == nil then
        return nil
    end
    local fn
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        fn = C_Item.GetItemInfoInstant
    elseif type(GetItemInfoInstant) == "function" then
        fn = GetItemInfoInstant
    end
    if not fn then
        return nil
    end
    local results = { pcall(fn, item) }
    if not results[1] then
        return nil
    end
    local first = results[2]
    if type(first) == "table" then
        return ToNumber(first.id or first.itemID), first.itemType, first.itemSubType,
            first.equipLoc or first.itemEquipLoc, first.icon or first.iconTexture,
            ToNumber(first.classID), ToNumber(first.subclassID)
    end
    return ToNumber(first), results[3], results[4], results[5], results[6],
        ToNumber(results[7]), ToNumber(results[8])
end
ItemLevel.GetItemInstant = GetItemInfoInstant

local function GetItemInfo(item)
    local fn
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        fn = C_Item.GetItemInfo
    elseif type(GetItemInfo) == "function" then
        fn = GetItemInfo
    end
    if not fn then
        return nil
    end
    local results = { pcall(fn, item) }
    if not results[1] then
        return nil
    end
    return results[2], results[3], results[4], results[5]
end

local function GetItemIDFrom(item)
    if type(item) == "number" then
        return tonumber(item)
    elseif type(item) == "table" then
        return tonumber(item.id or item.itemID or item.itemId)
    elseif type(item) == "string" then
        return tonumber(item:match("item:(%d+)")) or tonumber(item:match("^item:(%d+)")) or tonumber(item)
    end
    return nil
end

local function GetItemLink(item)
    if type(item) == "table" then
        local link = NormalizeLink(item.link or item.hyperlink)
        if link then
            return link
        end
        local id = tonumber(item.id or item.itemID or item.itemId)
        if id and id > 0 then
            return "item:" .. tostring(id)
        end
        return nil
    end
    if type(item) == "number" and item > 0 then
        return "item:" .. tostring(item)
    end
    if type(item) == "string" then
        local link = NormalizeLink(item)
        if link then
            return link
        end
        local id = tonumber(item) or tonumber(item:match("item:(%d+)"))
        if id and id > 0 then
            local _, itemLink = GetItemInfo(id)
            link = NormalizeLink(itemLink)
            return link or ("item:" .. tostring(id))
        end
    end
    return nil
end
ItemLevel.GetItemLink = GetItemLink

local function GetItemQuality(item, fallbackQuality)
    local itemLink = GetItemLink(item)
    if itemLink then
        local _, _, itemQuality = GetItemInfo(itemLink)
        local quality = ToNumber(itemQuality)
        if quality then
            return quality
        end
        local prefixQuality = tonumber(itemLink:match("|cnIQ(%d+):"))
        if prefixQuality then
            return prefixQuality
        end
    end
    local fallback = ToNumber(fallbackQuality)
    if fallback then
        return fallback
    end
    if C_Item and type(C_Item.GetItemQuality) == "function" then
        local ok, value = pcall(C_Item.GetItemQuality, itemLink or item)
        local quality = ok and ToNumber(value) or nil
        if quality then
            return quality
        end
    end
    return 1
end
ItemLevel.GetQuality = GetItemQuality

local function IsEquippableItem(item, equipLocOverride)
    if item == nil then
        return false
    end
    local itemLink = GetItemLink(item) or item
    if C_Item then
        if type(C_Item.IsCosmeticItem) == "function" then
            local ok, cosmetic = pcall(C_Item.IsCosmeticItem, itemLink)
            if ok and cosmetic == true then
                return false
            end
        end
        if type(C_Item.IsDecorItem) == "function" then
            local ok, decor = pcall(C_Item.IsDecorItem, itemLink)
            if ok and decor == true then
                return false
            end
        end
        if type(C_Item.IsEquippableItem) == "function" then
            local ok, equippable = pcall(C_Item.IsEquippableItem, itemLink)
            if ok and equippable == false then
                return false
            end
        end
    end
    local _, _, _, equipLoc = GetItemInfoInstant(itemLink)
    if (not equipLoc or equipLoc == "") and type(equipLocOverride) == "string" then
        equipLoc = equipLocOverride
    end
    return type(equipLoc) == "string" and DISPLAY_EQUIP_LOC[equipLoc] == true
end
ItemLevel.IsEquippable = IsEquippableItem

local function GetDetailedItemLevel(itemLink)
    local link = NormalizeLink(itemLink) or GetItemLink(itemLink)
    if not link then
        return nil
    end
    if C_Item and type(C_Item.GetDetailedItemLevelInfo) == "function" then
        local ok, level = pcall(C_Item.GetDetailedItemLevelInfo, link)
        local rounded = ok and RoundLevel(level) or nil
        if rounded then
            return rounded
        end
    end
    if type(GetDetailedItemLevelInfo) == "function" then
        local ok, level = pcall(GetDetailedItemLevelInfo, link)
        local rounded = ok and RoundLevel(level) or nil
        if rounded then
            return rounded
        end
    end
    return nil
end
ItemLevel.GetDetailedLevel = GetDetailedItemLevel

function ItemLevel.GetRoundedLevel(itemLink, location)
    if location and C_Item and type(C_Item.GetCurrentItemLevel) == "function" then
        local exists = true
        if type(C_Item.DoesItemExist) == "function" then
            local ok, value = pcall(C_Item.DoesItemExist, location)
            exists = (not ok) or value == true
        end
        if exists then
            local ok, level = pcall(C_Item.GetCurrentItemLevel, location)
            local rounded = ok and RoundLevel(level) or nil
            if rounded then
                return rounded
            end
        end
    end
    return GetDetailedItemLevel(itemLink)
end

local function ParseTierFromText(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local lowerText = string.lower(text)
    local checks = {
        { key = "ascendant", tokens = { "ascendant", "voidforged", "venomforged", "晋升", "卓越", "虛空鑄造", "虚空铸造", "劇毒鑄造", "剧毒铸造" } },
        { key = "explorer", tokens = { "explorer", "探索", "探險" } },
        { key = "adventurer", tokens = { "adventurer", "冒险", "冒險" } },
        { key = "veteran", tokens = { "veteran", "老兵", "精兵" } },
        { key = "champion", tokens = { "champion", "勇士" } },
        { key = "hero", tokens = { "hero", "英雄" } },
        { key = "myth", tokens = { "myth", "神话", "神話" } },
    }
    for _, check in ipairs(checks) do
        for _, token in ipairs(check.tokens) do
            if lowerText:find(string.lower(token), 1, true) or text:find(token, 1, true) then
                return check.key
            end
        end
    end
    local globals = {
        explorer = _G.ITEM_UPGRADE_TRACK_EXPLORER,
        adventurer = _G.ITEM_UPGRADE_TRACK_ADVENTURER,
        veteran = _G.ITEM_UPGRADE_TRACK_VETERAN,
        champion = _G.ITEM_UPGRADE_TRACK_CHAMPION,
        hero = _G.ITEM_UPGRADE_TRACK_HERO,
        myth = _G.ITEM_UPGRADE_TRACK_MYTH,
    }
    for key, globalText in pairs(globals) do
        if type(globalText) == "string" and globalText ~= "" and text:find(globalText, 1, true) then
            return key
        end
    end
    return nil
end

local function ParseColorValue(value)
    if type(value) == "table" then
        local r, g, b = ToNumber(value.r or value[1]), ToNumber(value.g or value[2]), ToNumber(value.b or value[3])
        if not (r and g and b) then
            return nil
        end
        if r > 1 or g > 1 or b > 1 then
            r, g, b = r / 255, g / 255, b / 255
        end
        return r, g, b
    end
    if type(value) == "string" then
        local hex = value:match("|c%x%x(%x%x%x%x%x%x)|r")
            or value:match("|c%x%x(%x%x%x%x%x%x)$")
            or value:match("^#?(%x%x%x%x%x%x)$")
        if hex then
            return tonumber(hex:sub(1, 2), 16) / 255,
                tonumber(hex:sub(3, 4), 16) / 255,
                tonumber(hex:sub(5, 6), 16) / 255
        end
    end
    return nil
end

local function GetItemLevelTier(itemLink, level)
    local link = NormalizeLink(itemLink) or GetItemLink(itemLink)
    local infoItem = link and (link:match("item[%-?%d:]+") or link) or nil
    if infoItem and C_Item and type(C_Item.GetItemUpgradeInfo) == "function" then
        local ok, info = pcall(C_Item.GetItemUpgradeInfo, infoItem)
        if ok and type(info) == "table" then
            local tierKey = ParseTierFromText(info.itemUpgradePathName)
                or ParseTierFromText(info.upgradeTrackString)
                or ParseTierFromText(info.itemUpgradeTrackString)
                or ParseTierFromText(info.upgradeTrackName)
                or ParseTierFromText(info.trackString)
                or ParseTierFromText(info.trackName)
                or ParseTierFromText(info.upgradeText)
                or ParseTierFromText(info.customUpgradeString)
            local r, g, b = ParseColorValue(info.upgradeTrackColor)
            if not r then
                r, g, b = ParseColorValue(info.trackColor)
            end
            if not r then
                r, g, b = ParseColorValue(info.color)
            end
            if r and g and b then
                return tierKey, r, g, b
            end
            if tierKey then
                local color = TRACK_TIER_COLORS[tierKey]
                if color then
                    return tierKey, color[1], color[2], color[3]
                end
                return tierKey
            end
        end
    end
    local rounded = RoundLevel(level)
    if rounded then
        for _, entry in ipairs(ITEM_LEVEL_TRACK_STARTS) do
            if rounded >= entry.startItemLevel then
                local color = TRACK_TIER_COLORS[entry.key]
                return entry.key, color[1], color[2], color[3]
            end
        end
    end
    return nil
end
ItemLevel.GetTier = GetItemLevelTier

function ItemLevel.GetColor(item, level, quality)
    local link = NormalizeLink(item) or GetItemLink(item)
    local itemQuality = GetItemQuality(link or item, quality)
    local color
    if Data and type(Data.QualityColor) == "function" then
        local ok, value = pcall(Data.QualityColor, itemQuality)
        color = ok and type(value) == "table" and value or nil
    end
    if color and color[1] and color[2] and color[3] then
        return color[1], color[2], color[3]
    end
    return 1, 0.82, 0
end

function ItemLevel.ShouldDisplay(item, equipLocOverride)
    if item == nil then
        return false
    end
    return IsEquippableItem(item, equipLocOverride)
end

function ItemLevel.Resolve(itemOrLink, extra)
    extra = extra or {}
    local id = GetItemIDFrom(itemOrLink)
    local link = extra.link or extra.hyperlink or NormalizeLink(itemOrLink)
    if not link and type(itemOrLink) == "table" then
        link = itemOrLink.link or itemOrLink.hyperlink
    end
    link = NormalizeLink(link)
    if not link and type(itemOrLink) == "string" then
        link = itemOrLink
    end
    if not link and id then
        local _, infoLink = GetItemInfo(id)
        link = NormalizeLink(infoLink) or ("item:" .. tostring(id))
    end
    if not link and type(itemOrLink) ~= "string" then
        return nil
    end
    local equipLoc = extra.equipLoc
    if not equipLoc and type(itemOrLink) == "table" then
        equipLoc = itemOrLink.equipLoc
    end
    if not ItemLevel.ShouldDisplay(link, equipLoc) then
        return nil
    end
    local level = ItemLevel.GetRoundedLevel(link, extra.location)
    if not level then
        level = RoundLevel(extra.itemLevel or (type(itemOrLink) == "table" and itemOrLink.itemLevel))
    end
    if not level then
        return nil
    end
    local quality = extra.quality or (type(itemOrLink) == "table" and itemOrLink.quality)
    local r, g, b = ItemLevel.GetColor(link, level, quality)
    return {
        level = level,
        link = link,
        quality = quality or GetItemQuality(link),
        color = { r, g, b },
    }
end

-- Badge rendering -------------------------------------------------------------

local function ApplyBadgeStyle(label, compact, tiny, baseFontSize)
    if not label then
        return
    end
    local style = UI.Style.itemLevelBadge or {}
    local kind = "itemLevelBadge"
    if UI.StyleOutlinedText then
        pcall(UI.StyleOutlinedText, UI, label, kind, style.flags or "OUTLINE")
    end
    local base = tonumber(baseFontSize) or tonumber(style.fontSize) or 13
    if base < 6 then
        base = 6
    elseif base > 24 then
        base = 24
    end
    local size = base
    local minSize = tonumber(style.minFontSize) or 8
    if tiny then
        local offset = (tonumber(style.tinyFontSize) or 10) - (tonumber(style.fontSize) or 13)
        size = math.max(minSize, base + offset)
    elseif compact then
        local offset = (tonumber(style.compactFontSize) or 11) - (tonumber(style.fontSize) or 13)
        size = math.max(minSize, base + offset)
    end
    if label.SetFont and label.GetFont then
        local ok, path, _, _ = pcall(label.GetFont, label)
        if ok and type(path) == "string" and path ~= "" then
            pcall(label.SetFont, label, path, size, style.flags or "OUTLINE")
        end
    end
    if label.SetWordWrap then
        pcall(label.SetWordWrap, label, false)
    end
    if label.SetDrawLayer then
        pcall(label.SetDrawLayer, label, style.drawLayer or "OVERLAY", style.drawSubLevel or 7)
    end
end

function ItemLevel.CreateBadge(target, opts)
    if not target or type(target.CreateFontString) ~= "function" then
        return nil
    end
    opts = opts or {}
    local style = UI.Style.itemLevelBadge or {}
    local ok, label = pcall(UI.CreateLabel, UI, target, {
        kind = "itemLevelBadge",
        text = "",
        layer = style.drawLayer or "OVERLAY",
        point = "TOP",
        relativePoint = "TOP",
        x = 0,
        y = -(style.insetTop or 3),
        wrap = false,
    })
    if not ok or not label then
        return nil
    end
    ApplyBadgeStyle(label, opts.compact, opts.tiny, opts.fontSize)
    if label.Hide then
        pcall(label.Hide, label)
    end
    return label
end

local function ResolvePosition(position, style)
    local positions = style.positions or {}
    local entry = positions[position] or positions.topCenter
    if entry then
        return entry
    end
    if position == "topLeft" then
        return { "TOPLEFT", "TOPLEFT", "LEFT" }
    elseif position == "topRight" then
        return { "TOPRIGHT", "TOPRIGHT", "RIGHT" }
    end
    return { "TOP", "TOP", "CENTER" }
end

function ItemLevel.SetBadgePosition(label, target, position, compact)
    if not label or not target then
        return
    end
    local style = UI.Style.itemLevelBadge or {}
    local anchor = ResolvePosition(position, style)
    local insetX = compact and (style.compactInsetX or 1) or (style.insetX or 3)
    local insetTop = compact and (style.compactInsetTop or 2) or (style.insetTop or 3)
    local x = 0
    if anchor[3] == "LEFT" then
        x = insetX
    elseif anchor[3] == "RIGHT" then
        x = -insetX
    end
    if label.ClearAllPoints then
        pcall(label.ClearAllPoints, label)
    end
    pcall(label.SetPoint, label, anchor[1], target, anchor[2], x, -insetTop)
    if label.SetJustifyH then
        pcall(label.SetJustifyH, label, anchor[3])
    end
end

function ItemLevel.HideBadge(label)
    if not label then
        return
    end
    pcall(label.SetText, label, "")
    if label.Hide then
        pcall(label.Hide, label)
    end
end

function ItemLevel.UpdateBadge(label, target, level, itemLink, quality, opts)
    if not label or not target then
        return false
    end
    opts = opts or {}
    ApplyBadgeStyle(label, opts.compact, opts.tiny, opts.fontSize)
    ItemLevel.SetBadgePosition(label, target, opts.position or "topCenter", opts.compact)
    local rounded = RoundLevel(level)
    if not rounded then
        ItemLevel.HideBadge(label)
        return false
    end
    local r, g, b = ItemLevel.GetColor(itemLink, rounded, quality)
    pcall(label.SetText, label, tostring(rounded))
    pcall(label.SetTextColor, label, r, g, b)
    if label.Show then
        pcall(label.Show, label)
    end
    return true
end

-- Custom host item buttons ----------------------------------------------------

local customState = {
    enabled = false,
    position = "topCenter",
}
local customButtons = setmetatable({}, { __mode = "k" })

local function TrackCustomButton(button)
    if not button then
        return
    end
    local state = customButtons[button]
    if not state then
        state = {}
        customButtons[button] = state
    end
    return state
end

local collectionState
local UpdateCustomButtonCollectionBadge

local function UpdateCustomButton(button)
    local state = customButtons[button]
    if not state then
        return
    end
    local label = state.label
    if customState.enabled then
        local resolved = ItemLevel.Resolve(state.item, state.extra)
        if not resolved then
            if label then
                ItemLevel.HideBadge(label)
            end
        else
            local width = 0
            if button.GetWidth then
                local ok, value = pcall(button.GetWidth, button)
                width = ok and ToNumber(value) or 0
            end
            state.compact = width > 0 and width < 24 or false
            state.tiny = width > 0 and width < 18 or false
            if not label then
                label = ItemLevel.CreateBadge(button, {
                    compact = state.compact,
                    tiny = state.tiny,
                    fontSize = customState.fontSize,
                })
                state.label = label
            end
            if label then
                ItemLevel.UpdateBadge(label, button, resolved.level, resolved.link, resolved.quality, {
                    position = customState.position,
                    compact = state.compact,
                    tiny = state.tiny,
                    fontSize = customState.fontSize,
                })
            end
        end
    elseif label then
        ItemLevel.HideBadge(label)
    end
    if UpdateCustomButtonCollectionBadge then
        UpdateCustomButtonCollectionBadge(button, state)
    end
end

function ItemLevel.TrackCustomButton(button, item, extra)
    if not button then
        return
    end
    local state = TrackCustomButton(button)
    state.item = item
    state.extra = extra or {}
    UpdateCustomButton(button)
end

function ItemLevel.RefreshCustomButtons()
    for button in pairs(customButtons) do
        UpdateCustomButton(button)
    end
end

function ItemLevel.GetCustomLabel(button)
    local state = customButtons[button]
    return state and state.label or nil
end

-- Native Blizzard item buttons -------------------------------------------------

local EQUIP_SLOT_NAMES = {
    "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot",
    "WristSlot", "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot",
    "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot",
    "MainHandSlot", "SecondaryHandSlot", "OffHandSlot", "RangedSlot",
}

local function IsButtonObject(candidate)
    if candidate == nil then
        return false
    end
    local kind = type(candidate)
    if kind ~= "table" and kind ~= "userdata" then
        return false
    end
    return type(candidate.CreateFontString) == "function"
        or type(candidate.GetObjectType) == "function"
end

local function IsFrameVisible(frame)
    if not frame then
        return false
    end
    if type(frame.IsVisible) == "function" then
        local ok, value = pcall(frame.IsVisible, frame)
        if ok and type(value) == "boolean" then
            return value
        end
    end
    if type(frame.IsShown) == "function" then
        local ok, value = pcall(frame.IsShown, frame)
        if ok and type(value) == "boolean" then
            return value
        end
    end
    return false
end

local function GetButtonName(button)
    if button and type(button.GetName) == "function" then
        local ok, name = pcall(button.GetName, button)
        if ok and type(name) == "string" then
            return name
        end
    end
    return nil
end

local function IsMerchantItemButton(button)
    if not button then
        return false
    end
    local name = GetButtonName(button)
    if type(name) == "string" and name:match("^MerchantItem%d+ItemButton$") then
        return true
    end
    local parent = type(button.GetParent) == "function" and button:GetParent() or nil
    local parentName = parent and GetButtonName(parent) or nil
    return type(parentName) == "string" and parentName:match("^MerchantItem%d+$") ~= nil
end

local function GetMerchantButtonIndex(button)
    if not button then
        return nil
    end
    local name = GetButtonName(button)
    if type(name) == "string" then
        local index = tonumber(name:match("^MerchantItem(%d+)ItemButton$"))
        if index then
            return index
        end
    end
    local parent = type(button.GetParent) == "function" and button:GetParent() or nil
    local parentName = parent and GetButtonName(parent) or nil
    if type(parentName) == "string" then
        return tonumber(parentName:match("^MerchantItem(%d+)$"))
    end
    return nil
end

local function IsPaperDollSlotButton(button)
    if not button then
        return false
    end
    local name = GetButtonName(button)
    if type(name) == "string" then
        if name:match("^Character[A-Za-z0-9]+Slot$") or name:match("^Inspect[A-Za-z0-9]+Slot$") then
            return true
        end
    end
    for _, prefix in ipairs({ "Character", "Inspect" }) do
        for _, slotName in ipairs(EQUIP_SLOT_NAMES) do
            if _G[prefix .. slotName] == button then
                return true
            end
        end
    end
    return false
end

local function GetInventoryConstant(name)
    local constants = _G.Constants and _G.Constants.InventoryConstants
    return constants and ToNumber(constants[name]) or nil
end

local function GetBagIndexID(name)
    local bagIndex = _G.Enum and _G.Enum.BagIndex
    return bagIndex and ToNumber(bagIndex[name]) or nil
end

local function IsBankBagID(bagID)
    bagID = ToNumber(bagID)
    if not bagID then
        return false
    end
    if bagID < 0 then
        return true
    end
    local function InRange(startName, countName)
        local startID = GetBagIndexID(startName)
        local count = GetInventoryConstant(countName)
        return startID and count and count > 0 and bagID >= startID and bagID < startID + count
    end
    return InRange("CharacterBankTab_1", "NumCharacterBankSlots")
        or InRange("AccountBankTab_1", "NumAccountBankSlots")
end

local function GetContainerBagID(containerFrame)
    if not containerFrame then
        return nil
    end
    if type(containerFrame.GetBagID) == "function" then
        local ok, bagID = pcall(containerFrame.GetBagID, containerFrame)
        if ok then
            local numeric = ToNumber(bagID)
            if numeric then
                return numeric
            end
        end
    end
    return ToNumber(containerFrame.bagID)
end

local UpdateTrackedItemButton

local nativeState = {
    active = false,
    itemLevelActive = false,
    options = nil,
    trackedButtons = setmetatable({}, { __mode = "k" }),
    buttonLabels = setmetatable({}, { __mode = "k" }),
    buttonItemIDs = setmetatable({}, { __mode = "k" }),
    buttonQualities = setmetatable({}, { __mode = "k" }),
    buttonCategories = setmetatable({}, { __mode = "k" }),
    flyoutButtons = setmetatable({}, { __mode = "k" }),
    hookedFrames = setmetatable({}, { __mode = "k" }),
    extraHookedFrames = setmetatable({}, { __mode = "k" }),
    dirtyButtons = setmetatable({}, { __mode = "k" }),
    pendingSet = setmetatable({}, { __mode = "k" }),
    pendingQueue = {},
    pendingTimerToken = nil,
    refreshTimerToken = nil,
    pendingCategories = {},
    pendingAll = false,
    pendingForce = false,
    hooksInstalled = false,
    flyoutRetryPending = false,
    generation = 0,
}

collectionState = {
    active = false,
    options = nil,
    badges = setmetatable({}, { __mode = "k" }),
    badgeStates = setmetatable({}, { __mode = "k" }),
    customBadges = setmetatable({}, { __mode = "k" }),
}

local function SyncNativeActive()
    local utilityActive = UtilityOverlay and type(UtilityOverlay.IsEnabled) == "function"
        and UtilityOverlay.IsEnabled() or false
    local recipeActive = RecipeOverlay and type(RecipeOverlay.IsEnabled) == "function"
        and RecipeOverlay.IsEnabled() or false
    nativeState.active = nativeState.itemLevelActive == true or collectionState.active == true
        or utilityActive or recipeActive
end

local function IsCollectionCategoryEnabled(category)
    local options = collectionState.options or {}
    if category == "bag" then
        return options.showBags ~= false
    elseif category == "bank" then
        return options.showBank ~= false
    elseif category == "merchant" then
        return options.showMerchant ~= false
    elseif category == "auction" then
        return options.showAuction ~= false
    elseif category == "flyout" then
        return options.showFlyout ~= false
    end
    return options.showOther ~= false
end

local function ScheduleButtonQueue()
    if nativeState.pendingTimerToken or not nativeState.active then
        return
    end
    local token = {}
    nativeState.pendingTimerToken = token
    local generation = nativeState.generation
    local function Drain()
        if nativeState.pendingTimerToken ~= token then
            return
        end
        nativeState.pendingTimerToken = nil
        if not nativeState.active or generation ~= nativeState.generation or InCombat() then
            return
        end
        local queue = nativeState.pendingQueue
        local profile = type(debugprofilestop) == "function" and debugprofilestop() or nil
        local processed = 0
        while #queue > 0 do
            local button = table.remove(queue, 1)
            nativeState.pendingSet[button] = nil
            if IsButtonObject(button) then
                nativeState.trackedButtons[button] = true
                nativeState.dirtyButtons[button] = nil
                UpdateTrackedItemButton(button)
            end
            processed = processed + 1
            if profile then
                if debugprofilestop() - profile >= 3 then
                    break
                end
            elseif processed >= 20 then
                break
            end
        end
        if #queue > 0 then
            if C_Timer and type(C_Timer.After) == "function" then
                C_Timer.After(0, Drain)
            else
                Drain()
            end
        end
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.05, Drain)
    else
        Drain()
    end
end

local function EnqueueButton(button)
    if not nativeState.active or not IsButtonObject(button) then
        return
    end
    nativeState.dirtyButtons[button] = true
    if nativeState.pendingSet[button] then
        return
    end
    nativeState.pendingSet[button] = true
    nativeState.pendingQueue[#nativeState.pendingQueue + 1] = button
    ScheduleButtonQueue()
end

local function ScheduleNativeRefresh(categories, force)
    if not nativeState.active then
        return
    end
    if force then
        nativeState.pendingForce = true
    end
    if categories then
        for key, value in pairs(categories) do
            if value then
                nativeState.pendingCategories[key] = true
            end
        end
    else
        nativeState.pendingAll = true
    end
    if nativeState.refreshTimerToken then
        return
    end
    local token = {}
    nativeState.refreshTimerToken = token
    local generation = nativeState.generation
    local function Run()
        if nativeState.refreshTimerToken ~= token then
            return
        end
        nativeState.refreshTimerToken = nil
        if not nativeState.active or generation ~= nativeState.generation or InCombat() then
            return
        end
        local categoriesPending = nativeState.pendingCategories
        local all = nativeState.pendingAll
        local forcePending = nativeState.pendingForce
        nativeState.pendingCategories = {}
        nativeState.pendingAll = false
        nativeState.pendingForce = false
        pcall(ItemLevel.RefreshNativeOverlay, all and nil or categoriesPending, nil, forcePending)
    end
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(0.2, Run)
    else
        Run()
    end
end

local function ScheduleFlyoutRetries()
    if not nativeState.active or nativeState.flyoutRetryPending then
        return
    end
    if not (C_Timer and type(C_Timer.After) == "function") then
        return
    end
    nativeState.flyoutRetryPending = true
    local generation = nativeState.generation
    local delays = { 0.05, 0.2, 0.45 }
    local function Step(index)
        if not nativeState.active or generation ~= nativeState.generation then
            return
        end
        if ItemLevel.RefreshFlyoutOverlay then
            pcall(ItemLevel.RefreshFlyoutOverlay)
        end
        if index >= #delays then
            nativeState.flyoutRetryPending = false
            return
        end
        C_Timer.After(delays[index + 1], function()
            Step(index + 1)
        end)
    end
    C_Timer.After(delays[1], function()
        Step(1)
    end)
end

local function HookNativeWindow(frame, special, category)
    if not frame or nativeState.hookedFrames[frame] or type(frame.HookScript) ~= "function" then
        return
    end
    nativeState.hookedFrames[frame] = true
    local categories = category and { [category] = true } or nil
    pcall(frame.HookScript, frame, "OnShow", function()
        if not nativeState.active then
            return
        end
        if special == "flyout" then
            if ItemLevel.RefreshFlyoutOverlay then
                pcall(ItemLevel.RefreshFlyoutOverlay)
            end
            ScheduleFlyoutRetries()
        else
            ScheduleNativeRefresh(categories)
        end
    end)
    pcall(frame.HookScript, frame, "OnHide", function()
        if not nativeState.active then
            return
        end
        if special == "flyout" then
            for button in pairs(nativeState.flyoutButtons) do
                local label = nativeState.buttonLabels[button]
                if label then
                    ItemLevel.HideBadge(label)
                end
            end
        else
            ScheduleNativeRefresh(categories)
        end
    end)
end

local function EnumerateContainerFrames()
    if type(_G.ContainerFrameUtil_EnumerateContainerFrames) == "function" then
        local ok, frames = pcall(_G.ContainerFrameUtil_EnumerateContainerFrames)
        if ok and type(frames) == "table" then
            return frames
        end
    end
    local frames = {}
    local seen = {}
    local function Add(frame)
        if frame and not seen[frame] then
            seen[frame] = true
            frames[#frames + 1] = frame
        end
    end
    Add(rawget(_G, "ContainerFrameCombinedBags"))
    Add(rawget(_G, "ContainerFrameContainer"))
    local count = tonumber(_G.NUM_CONTAINER_FRAMES) or 13
    for index = 1, count do
        Add(rawget(_G, "ContainerFrame" .. index))
    end
    return frames
end

local function HookNativeWindows()
    HookNativeWindow(rawget(_G, "MerchantFrame"), nil, "merchant")
    HookNativeWindow(rawget(_G, "BankFrame"), nil, "bank")
    if rawget(_G, "BankPanel") ~= rawget(_G, "BankFrame") then
        HookNativeWindow(rawget(_G, "BankPanel"), nil, "bank")
    end
    for _, root in ipairs({
        { rawget(_G, "AuctionHouseFrame"), "auction" },
        { rawget(_G, "BlackMarketFrame"), "auction" },
        { rawget(_G, "InboxFrame"), "other" },
        { rawget(_G, "OpenMailFrame"), "other" },
        { rawget(_G, "GuildBankFrame"), "bank" },
        { rawget(_G, "GreatVaultFrame"), "other" },
        { rawget(_G, "VaultFrame"), "other" },
        { rawget(_G, "EquipmentFlyoutFrame"), nil, "flyout" },
    }) do
        HookNativeWindow(root[1], root[3], root[2])
    end
    for _, frame in ipairs(EnumerateContainerFrames()) do
        HookNativeWindow(frame, nil, "bag")
    end
    -- Merchant pages swap item links inside the same button frames without an
    -- item-set hook on every path, so refresh explicitly on page/tab switches
    -- and mouse wheel scrolling as well as on MERCHANT_UPDATE.
    for _, name in ipairs({ "MerchantNextPageButton", "MerchantPrevPageButton",
        "MerchantFrameTab1", "MerchantFrameTab2" }) do
        local button = rawget(_G, name)
        if button and type(button.HookScript) == "function"
            and not nativeState.extraHookedFrames[button] then
            nativeState.extraHookedFrames[button] = true
            pcall(button.HookScript, button, "OnClick", function()
                if nativeState.active then
                    ScheduleNativeRefresh({ merchant = true }, true)
                end
            end)
        end
    end
    local merchantFrame = rawget(_G, "MerchantFrame")
    if merchantFrame and type(merchantFrame.HookScript) == "function"
        and not nativeState.extraHookedFrames[merchantFrame] then
        nativeState.extraHookedFrames[merchantFrame] = true
        pcall(merchantFrame.HookScript, merchantFrame, "OnMouseWheel", function()
            if nativeState.active then
                ScheduleNativeRefresh({ merchant = true }, true)
            end
        end)
    end
end

local VisitFrameTree

local function VisitChildList(frame, callback, visited, state, depth, ...)
    local count = select("#", ...)
    for index = 1, count do
        local child = select(index, ...)
        if type(child) == "table" or type(child) == "userdata" then
            if IsButtonObject(child) or type(child.GetChildren) == "function" then
                VisitFrameTree(child, callback, visited, state, depth + 1)
            elseif type(child) == "table" then
                for _, nested in pairs(child) do
                    if type(nested) == "table"
                        and (IsButtonObject(nested) or type(nested.GetChildren) == "function") then
                        VisitFrameTree(nested, callback, visited, state, depth + 1)
                    end
                end
            end
        end
    end
end

VisitFrameTree = function(frame, callback, visited, state, depth)
    if not frame or visited[frame] or depth > 12 or state.count >= 1500 then
        return
    end
    visited[frame] = true
    state.count = state.count + 1
    callback(frame)
    if type(frame.GetChildren) ~= "function" then
        return
    end
    pcall(function()
        VisitChildList(frame, callback, visited, state, depth, frame:GetChildren())
    end)
end

local function ForEachActivePoolButton(pool, callback)
    if not (pool and type(pool.EnumerateActive) == "function") then
        return
    end
    local ok, iterator, state, control = pcall(pool.EnumerateActive, pool)
    if not ok or type(iterator) ~= "function" then
        return
    end
    local count = 0
    local a, b, c = iterator(state, control)
    while a ~= nil and count < 1000 do
        count = count + 1
        if IsButtonObject(a) then
            callback(a)
        elseif IsButtonObject(b) then
            callback(b)
        elseif IsButtonObject(c) then
            callback(c)
        end
        control = a
        a, b, c = iterator(state, control)
    end
end

local function ForEachContainerButton(containerFrame, callback)
    if not containerFrame then
        return
    end
    if containerFrame.itemButtonPool and type(containerFrame.itemButtonPool.EnumerateActive) == "function" then
        ForEachActivePoolButton(containerFrame.itemButtonPool, callback)
        return
    end
    if type(containerFrame.EnumerateValidItems) == "function" then
        local ok, iterator, state, control = pcall(containerFrame.EnumerateValidItems, containerFrame)
        if ok and type(iterator) == "function" then
            local count = 0
            local a, b, c = iterator(state, control)
            while a ~= nil and count < 1000 do
                count = count + 1
                if IsButtonObject(a) then
                    callback(a)
                elseif IsButtonObject(b) then
                    callback(b)
                elseif IsButtonObject(c) then
                    callback(c)
                end
                control = a
                a, b, c = iterator(state, control)
            end
            return
        end
    end
    local itemButtons = containerFrame.itemButtons
    if type(itemButtons) == "table" then
        for _, button in pairs(itemButtons) do
            if IsButtonObject(button) then
                callback(button)
            end
        end
        return
    end
    local items = containerFrame.Items
    if type(items) == "table" then
        for _, button in pairs(items) do
            if IsButtonObject(button) then
                callback(button)
            end
        end
        return
    end
    if type(containerFrame.GetChildren) == "function" then
        VisitFrameTree(containerFrame, function(candidate)
            if candidate ~= containerFrame and IsButtonObject(candidate) then
                local name = GetButtonName(candidate)
                local isItemButton = type(name) == "string"
                    and (name:find("Item", 1, true) ~= nil or name:find("ItemButton", 1, true) ~= nil)
                if not isItemButton then
                    isItemButton = type(candidate.GetItemLocation) == "function"
                        or type(candidate.GetBagAndSlot) == "function"
                        or type(candidate.GetItemID) == "function"
                        or type(candidate.itemID) == "number"
                        or type(candidate.itemLink) == "string"
                end
                if isItemButton then
                    callback(candidate)
                end
            end
        end, {}, { count = 0 }, 0)
    end
end

local function CreateBagItemLocation(bagID, slotID)
    if bagID == nil or slotID == nil or slotID <= 0 then
        return nil
    end
    if not ItemLocation or not ItemLocation.CreateFromBagAndSlot then
        return nil
    end
    local ok, location = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bagID, slotID)
    if ok and location then
        if type(location.IsValid) == "function" then
            local validOk, valid = pcall(location.IsValid, location)
            if validOk and valid == false then
                return nil
            end
        end
        return location
    end
    return nil
end

local function GetItemLinkFromLocation(location)
    if not location or not C_Item or type(C_Item.GetItemLink) ~= "function" then
        return nil
    end
    local ok, link = pcall(C_Item.GetItemLink, location)
    if ok then
        return NormalizeLink(link)
    end
    return nil
end

local function GetContainerLink(bagID, slotID)
    if bagID == nil or slotID == nil then
        return nil
    end
    if C_Container and type(C_Container.GetContainerItemInfo) == "function" then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bagID, slotID)
        if ok and type(info) == "table" and info.hyperlink then
            local link = NormalizeLink(info.hyperlink)
            if link then
                return link
            end
        end
    end
    if type(GetContainerItemLink) == "function" then
        local ok, link = pcall(GetContainerItemLink, bagID, slotID)
        if ok then
            return NormalizeLink(link)
        end
    end
    return nil
end

local function ResolveEquipmentManagerLocation(location)
    if type(location) ~= "number" then
        return nil, nil, false
    end
    if type(EquipmentManager_GetLocationData) == "function" then
        local ok, data = pcall(EquipmentManager_GetLocationData, location)
        if ok and type(data) == "table" then
            local slotID = data.slot or data.slotID or data.slotIndex
            local bagID = data.bag or data.bagID or data.container or data.containerIndex
            if data.bags then
                return bagID or _G.BACKPACK_CONTAINER, slotID, false
            end
            if data.player then
                return nil, slotID, true
            end
            if data.bank then
                return bagID or _G.BANK_CONTAINER, slotID, false
            end
        end
    end
    if type(EquipmentManager_UnpackLocation) == "function" then
        local ok, player, bank, bags, slotID, bagID = pcall(EquipmentManager_UnpackLocation, location)
        if ok then
            if bags then
                return bagID or _G.BACKPACK_CONTAINER, slotID, false
            end
            if player then
                return nil, slotID, true
            end
            if bank then
                return bagID or _G.BANK_CONTAINER, slotID, false
            end
        end
    end
    return nil, nil, false
end

local function GetMerchantTooltipData(index)
    if not C_TooltipInfo or type(C_TooltipInfo.GetMerchantItem) ~= "function" then
        return nil
    end
    local ok, data = pcall(C_TooltipInfo.GetMerchantItem, index)
    if ok and type(data) == "table" then
        return data
    end
    return nil
end

local function ResolveMerchantButtonItem(button)
    local index = GetMerchantButtonIndex(button)
    if not index then
        return nil, nil, false, nil
    end
    local frame = rawget(_G, "MerchantFrame")
    local page = frame and ToNumber(frame.page) or 1
    local rows = ToNumber(rawget(_G, "MERCHANT_ITEMS_PER_PAGE")) or 10
    local itemIndex = (page - 1) * rows + index
    if itemIndex <= 0 then
        return nil, nil, false, nil
    end
    local data = GetMerchantTooltipData(itemIndex)
    local link
    local presetLevel
    if data then
        link = NormalizeLink(data.hyperlink)
        presetLevel = RoundLevel(data.overrideItemLevel)
    end
    if not link and type(GetMerchantItemLink) == "function" then
        local ok, value = pcall(GetMerchantItemLink, itemIndex)
        if ok then
            link = NormalizeLink(value)
        end
    end
    if not link then
        return nil, nil, false, nil
    end
    return link, nil, ItemLevel.ShouldDisplay(link), presetLevel
end

local function ResolveButtonItem(button)
    if not IsButtonObject(button) then
        return nil, nil, false, nil
    end
    if IsMerchantItemButton(button) then
        local link, location, shouldDisplay, preset = ResolveMerchantButtonItem(button)
        if link then
            return link, location, shouldDisplay, preset
        end
        return nil, nil, false, nil
    end

    local location
    if type(button.GetItemLocation) == "function" then
        local ok, value = pcall(button.GetItemLocation, button)
        if ok and value then
            location = value
        end
    end
    if not location and type(button.itemLocation) == "table" then
        location = button.itemLocation
    end

    local link = GetItemLinkFromLocation(location)
    if not link and type(button.GetItemLink) == "function" then
        local ok, value = pcall(button.GetItemLink, button)
        if ok then
            link = NormalizeLink(value)
        end
    end
    if not link and type(button.GetBankTabID) == "function" and type(button.GetContainerSlotID) == "function" then
        local tabOk, tabID = pcall(button.GetBankTabID, button)
        local slotOk, slotID = pcall(button.GetContainerSlotID, button)
        tabID, slotID = tabOk and ToNumber(tabID) or nil, slotOk and ToNumber(slotID) or nil
        if tabID and slotID then
            link = GetContainerLink(tabID, slotID)
            if not link and not location then
                location = CreateBagItemLocation(tabID, slotID)
                link = GetItemLinkFromLocation(location)
            end
        end
    end
    if not link and type(button.GetBagAndSlot) == "function" then
        local ok, bagID, slotID = pcall(button.GetBagAndSlot, button)
        bagID, slotID = ok and ToNumber(bagID) or nil, ok and ToNumber(slotID) or nil
        if bagID and slotID then
            if not location then
                location = CreateBagItemLocation(bagID, slotID)
            end
            link = GetItemLinkFromLocation(location) or GetContainerLink(bagID, slotID)
        end
    end
    if not link and type(button.location) == "number" then
        local bagID, slotID, isEquipment = ResolveEquipmentManagerLocation(button.location)
        if isEquipment then
            if not location and ItemLocation and type(ItemLocation.CreateFromEquipmentSlot) == "function" then
                local okLoc, value = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slotID)
                location = okLoc and value or nil
            end
            link = GetItemLinkFromLocation(location)
        elseif bagID ~= nil and slotID ~= nil then
            if not location then
                location = CreateBagItemLocation(bagID, slotID)
            end
            link = GetItemLinkFromLocation(location) or GetContainerLink(bagID, slotID)
        end
    end
    if not link and type(button.GetItemID) == "function" then
        local ok, itemID = pcall(button.GetItemID, button)
        itemID = ok and ToNumber(itemID) or nil
        if itemID and itemID > 0 then
            link = "item:" .. tostring(itemID)
        end
    end
    if not link and type(button.itemID) == "number" and button.itemID > 0 then
        link = "item:" .. tostring(button.itemID)
    end
    if not link then
        local hasLiveAccessor = type(button.GetItemLocation) == "function"
            or type(button.GetItemLink) == "function"
            or type(button.GetItemID) == "function"
            or type(button.GetBagAndSlot) == "function"
            or type(button.GetBankTabID) == "function"
        -- The cached item id is only a last-resort fallback for custom
        -- Blizzard buttons that expose no live accessor. Recycled bag and
        -- merchant buttons must never keep drawing the previous item's badge.
        if not hasLiveAccessor and type(nativeState.buttonItemIDs[button]) == "number"
            and nativeState.buttonItemIDs[button] > 0 then
            link = "item:" .. tostring(nativeState.buttonItemIDs[button])
        end
    end
    if not link and type(button.GetItem) == "function" then
        local ok, _, itemLink = pcall(button.GetItem, button)
        if ok then
            link = NormalizeLink(itemLink)
        end
    end
    if not link then
        link = NormalizeLink(button.itemLink or button.link or button.hyperlink)
    end
    if not link then
        return nil, location, false, nil
    end
    return link, location, ItemLevel.ShouldDisplay(link), nil
end

local function IsCategoryEnabled(category)
    local options = nativeState.options or {}
    if category == "bag" then
        return options.showBags ~= false
    elseif category == "bank" then
        return options.showBank ~= false
    elseif category == "merchant" then
        return options.showMerchant ~= false
    elseif category == "auction" then
        return options.showAuction ~= false
    elseif category == "flyout" then
        return options.showFlyout ~= false
    end
    return options.showOther ~= false
end

local function ClassifyButton(button)
    if IsPaperDollSlotButton(button) then
        return "slot"
    end
    if IsMerchantItemButton(button) then
        return "merchant"
    end
    local current = button
    for _ = 1, 12 do
        if not current then
            break
        end
        local name = GetButtonName(current)
        if type(name) == "string" and name ~= "" then
            if name:find("EquipmentFlyout", 1, true) or name:match("^PaperDollFrameItemFlyout") then
                return "flyout"
            end
            if name:find("Merchant", 1, true) then
                return "merchant"
            end
            if name:find("Auction", 1, true) or name:find("BlackMarket", 1, true) then
                return "auction"
            end
            if name:find("Bank", 1, true) then
                return "bank"
            end
            if name:find("ContainerFrame", 1, true) then
                local bagID = GetContainerBagID(current)
                if bagID then
                    return IsBankBagID(bagID) and "bank" or "bag"
                end
                return "bag"
            end
        end
        local bagID = GetContainerBagID(current)
        if bagID then
            return IsBankBagID(bagID) and "bank" or "bag"
        end
        if type(current.GetBagAndSlot) == "function" then
            local ok, bag = pcall(current.GetBagAndSlot, current)
            bag = ok and ToNumber(bag) or nil
            if bag then
                return IsBankBagID(bag) and "bank" or "bag"
            end
        end
        current = type(current.GetParent) == "function" and current.GetParent(current) or nil
    end
    return "other"
end

local function ResolveCollectionPoint(position)
    if position == "topRight" then
        return "TOPRIGHT", -1, -1
    elseif position == "bottomLeft" then
        return "BOTTOMLEFT", 1, 1
    end
    return "TOPLEFT", 1, -1
end

local function CollectionBadgeSize(button)
    local width = 0
    if button and type(button.GetWidth) == "function" then
        local ok, value = pcall(button.GetWidth, button)
        width = ok and ToNumber(value) or 0
    end
    if width > 0 and width < 18 then
        return 10
    elseif width > 0 and width < 24 then
        return 12
    end
    return 14
end

local function PositionCollectionBadge(badge, button, position)
    if not badge or not button then
        return
    end
    local point, x, y = ResolveCollectionPoint(position)
    local size = CollectionBadgeSize(button)
    pcall(badge.ClearAllPoints, badge)
    pcall(badge.SetPoint, badge, point, button, point, x, y)
    pcall(badge.SetSize, badge, size, size)
end

local function CreateCollectionBadge(button)
    if not button or type(button.CreateTexture) ~= "function" then
        return nil
    end
    local ok, badge = pcall(button.CreateTexture, button, nil, "OVERLAY", nil, 7)
    if not ok or not badge then
        return nil
    end
    pcall(badge.Hide, badge)
    return badge
end

local function HideCollectionBadgeTexture(badge)
    if not badge then
        return
    end
    pcall(badge.Hide, badge)
    collectionState.badgeStates[badge] = nil
end

local function ResolveButtonBagSlot(button)
    if not button then
        return nil, nil
    end
    if type(button.GetBagAndSlot) == "function" then
        local ok, bagID, slotID = pcall(button.GetBagAndSlot, button)
        bagID, slotID = ok and ToNumber(bagID) or nil, ok and ToNumber(slotID) or nil
        if bagID and slotID then
            return bagID, slotID
        end
    end
    if type(button.GetBankTabID) == "function" and type(button.GetContainerSlotID) == "function" then
        local okTab, tabID = pcall(button.GetBankTabID, button)
        local okSlot, slotID = pcall(button.GetContainerSlotID, button)
        tabID, slotID = okTab and ToNumber(tabID) or nil, okSlot and ToNumber(slotID) or nil
        if tabID and slotID then
            return tabID, slotID
        end
    end
    local parent = type(button.GetParent) == "function" and button:GetParent() or nil
    if parent and type(parent.GetSlotAndBagID) == "function" then
        local ok, slotID, bagID = pcall(parent.GetSlotAndBagID, parent)
        bagID, slotID = ok and ToNumber(bagID) or nil, ok and ToNumber(slotID) or nil
        if bagID and slotID then
            return bagID, slotID
        end
    end
    return nil, nil
end

local function ResolveCollectionOptions(button, location)
    local opts = {}
    if location ~= nil then
        opts.location = location
    end
    local bagID, slotID = ResolveButtonBagSlot(button)
    if bagID ~= nil and slotID ~= nil then
        opts.bag = bagID
        opts.slot = slotID
    end
    return opts
end

local function ApplyCollectionBadge(badge, button, target, location)
    if not badge or not collectionState.options then
        return false
    end
    local CS = UI and UI.CollectionStatus
    if not CS or type(CS.Resolve) ~= "function" then
        HideCollectionBadgeTexture(badge)
        return false
    end
    local opts = ResolveCollectionOptions(button, location)
    local ok, state = pcall(CS.Resolve, target, opts)
    if not ok then
        state = nil
    end
    local hideKnown = collectionState.options.hideKnown == true
    local hiddenByFilter = state and hideKnown and (state.known == true or state.status == "collected")
    local spec
    if state and not hiddenByFilter and type(CS.GetOverlaySpec) == "function" then
        local okSpec, value = pcall(CS.GetOverlaySpec, state)
        if okSpec then
            spec = value
        end
    end
    if not spec then
        HideCollectionBadgeTexture(badge)
        return false
    end
    PositionCollectionBadge(badge, button, collectionState.options.position or "topLeft")
    pcall(badge.SetTexture, badge, spec.icon)
    if type(badge.SetTexCoord) == "function" then
        pcall(badge.SetTexCoord, badge, 0, 1, 0, 1)
    end
    if type(badge.SetVertexColor) == "function" then
        pcall(badge.SetVertexColor, badge, spec.r, spec.g, spec.b)
    end
    if type(badge.SetAlpha) == "function" then
        pcall(badge.SetAlpha, badge, spec.alpha or 1)
    end
    if type(badge.Show) == "function" then
        pcall(badge.Show, badge)
    end
    local badgeState = {
        icon = spec.icon,
        status = spec.status,
        bindType = spec.bindType,
        known = spec.known == true,
        category = state.category,
        itemID = state.itemID,
        appearanceID = state.appearanceID,
    }
    collectionState.badgeStates[badge] = badgeState
    return true
end

local function UpdateNativeCollectionBadge(button, link, location)
    if not collectionState.active then
        local badge = collectionState.badges[button]
        if badge then
            HideCollectionBadgeTexture(badge)
        end
        return
    end
    local badge = collectionState.badges[button]
    if not badge then
        if InCombat() then
            return
        end
        badge = CreateCollectionBadge(button)
        if not badge then
            return
        end
        collectionState.badges[button] = badge
    end
    if not link then
        HideCollectionBadgeTexture(badge)
        return
    end
    ApplyCollectionBadge(badge, button, link, location)
end

local function ClearNativeCollectionBadge(button)
    local badge = collectionState.badges[button]
    if badge then
        HideCollectionBadgeTexture(badge)
    end
end

UpdateCustomButtonCollectionBadge = function(button, state)
    if not collectionState.active or not state then
        local badge = collectionState.customBadges[button]
        if badge then
            HideCollectionBadgeTexture(badge)
        end
        return
    end
    local badge = collectionState.customBadges[button]
    local item = state.item
    if not badge then
        if InCombat() then
            return
        end
        badge = CreateCollectionBadge(button)
        if not badge then
            return
        end
        collectionState.customBadges[button] = badge
    end
    if not item then
        HideCollectionBadgeTexture(badge)
        return
    end
    local link = type(item) == "table" and (item.link or item.hyperlink) or nil
    local target = link or item
    if type(item) == "table" then
        local itemID = item.id or item.itemID or item.itemId
        if not link and itemID then
            target = itemID
        end
    end
    local location = state.location or (type(item) == "table" and item.location) or nil
    ApplyCollectionBadge(badge, button, target, location)
end

local function ClearCollectionBadges()
    for _, badge in pairs(collectionState.badges) do
        HideCollectionBadgeTexture(badge)
    end
    for _, badge in pairs(collectionState.customBadges) do
        HideCollectionBadgeTexture(badge)
    end
end

local function ClearNativeButtonLabel(button)
    local label = nativeState.buttonLabels[button]
    if label then
        ItemLevel.HideBadge(label)
    end
end

UpdateTrackedItemButton = function(button)
    if not IsButtonObject(button) then
        return
    end
    local category = nativeState.buttonCategories[button]
    if category == nil then
        category = ClassifyButton(button)
        nativeState.buttonCategories[button] = category
    end
    if category == "slot" then
        ClearNativeButtonLabel(button)
        ClearNativeCollectionBadge(button)
        if UtilityOverlay then UtilityOverlay.Restore(button) end
        if RecipeOverlay then RecipeOverlay.Restore(button) end
        return
    end
    local itemLevelEnabled = nativeState.itemLevelActive == true and IsCategoryEnabled(category)
    local collectionEnabled = collectionState.active == true
        and IsCollectionCategoryEnabled(category)
    local utilityEnabled = UtilityOverlay ~= nil
        and UtilityOverlay.IsEnabled()
        and UtilityOverlay.IsCategoryEnabled(category)
    local recipeEnabled = RecipeOverlay ~= nil
        and RecipeOverlay.IsEnabled()
        and RecipeOverlay.IsCategoryEnabled(category)

    local visible = IsFrameVisible(button)
    if not visible then
        nativeState.buttonItemIDs[button] = nil
        nativeState.buttonQualities[button] = nil
        ClearNativeButtonLabel(button)
        ClearNativeCollectionBadge(button)
        if UtilityOverlay then UtilityOverlay.Restore(button) end
        if RecipeOverlay then RecipeOverlay.Restore(button) end
        return
    end
    if not itemLevelEnabled and not collectionEnabled and not utilityEnabled and not recipeEnabled then
        ClearNativeButtonLabel(button)
        ClearNativeCollectionBadge(button)
        if UtilityOverlay then UtilityOverlay.Restore(button) end
        if RecipeOverlay then RecipeOverlay.Restore(button) end
        return
    end
    local link, location, shouldDisplay, presetLevel = ResolveButtonItem(button)
    if link then
        -- Keep the cached id in sync with the live link so recycled bag and
        -- merchant buttons can never fall back to the previously shown item.
        local itemID = link:match("item:(%d+)")
        itemID = itemID and ToNumber(itemID) or nil
        if itemID then
            nativeState.buttonItemIDs[button] = itemID
        end
    else
        nativeState.buttonItemIDs[button] = nil
        nativeState.buttonQualities[button] = nil
    end
    if itemLevelEnabled then
        local level
        if link and shouldDisplay then
            level = presetLevel or ItemLevel.GetRoundedLevel(link, location)
        end
        if not link or not shouldDisplay or not level or level <= 0 then
            ClearNativeButtonLabel(button)
        else
            local label = nativeState.buttonLabels[button]
            if not label and not InCombat() then
                label = ItemLevel.CreateBadge(button)
                if label then
                    nativeState.buttonLabels[button] = label
                end
            end
            if label then
                ItemLevel.UpdateBadge(label, button, level, link, nativeState.buttonQualities[button], {
                    position = (nativeState.options and nativeState.options.position) or "topCenter",
                    fontSize = nativeState.options and nativeState.options.fontSize or nil,
                })
            end
        end
    else
        ClearNativeButtonLabel(button)
    end
    if collectionEnabled and link then
        UpdateNativeCollectionBadge(button, link, location)
    else
        ClearNativeCollectionBadge(button)
    end
    if UtilityOverlay and type(UtilityOverlay.Apply) == "function" then
        UtilityOverlay.Apply(button, link, location, category)
    end
    if RecipeOverlay and type(RecipeOverlay.Apply) == "function" then
        RecipeOverlay.Apply(button, link, category)
    end
end

local function TrackItemButton(button)
    if IsButtonObject(button) and not nativeState.trackedButtons[button] then
        nativeState.trackedButtons[button] = true
        nativeState.dirtyButtons[button] = true
    end
end

local function MaybeProcessButton(button, force)
    if not IsButtonObject(button) then
        return
    end
    TrackItemButton(button)
    if force then
        nativeState.dirtyButtons[button] = nil
        UpdateTrackedItemButton(button)
    elseif nativeState.dirtyButtons[button] then
        EnqueueButton(button)
    end
end

function ItemLevel.GetNativeLabel(button)
    return nativeState.buttonLabels[button]
end

local function IsFlyoutButton(button)
    if not IsButtonObject(button) then
        return false
    end
    local name = GetButtonName(button)
    if type(name) == "string"
        and (name:match("^EquipmentFlyoutFrameButton%d+$") or name:match("^PaperDollFrameItemFlyoutButtons?%d*$")) then
        return true
    end
    local parent = type(button.GetParent) == "function" and button.GetParent(button) or nil
    local parentName = parent and GetButtonName(parent) or nil
    return parentName == "EquipmentFlyoutFrame" and button.location ~= nil
end

function ItemLevel.RefreshFlyoutOverlay()
    if not nativeState.active or InCombat() then
        return
    end
    local frame = rawget(_G, "EquipmentFlyoutFrame")
    local enabled = IsCategoryEnabled("flyout")
    if not enabled or not frame or not IsFrameVisible(frame) then
        for button in pairs(nativeState.flyoutButtons) do
            ClearNativeButtonLabel(button)
        end
        return
    end
    HookNativeWindow(frame, "flyout", "flyout")
    VisitFrameTree(frame, function(candidate)
        if IsFlyoutButton(candidate) then
            nativeState.flyoutButtons[candidate] = true
            TrackItemButton(candidate)
            nativeState.dirtyButtons[candidate] = nil
            UpdateTrackedItemButton(candidate)
        end
    end, {}, { count = 0 }, 0)
end

local function EnsureNativeHooks()
    if nativeState.hooksInstalled then
        return
    end
    nativeState.hooksInstalled = true
    if type(hooksecurefunc) ~= "function" then
        return
    end
    local function OnButtonFunction(name, button, ...)
        if not nativeState.active or not IsButtonObject(button) then
            return
        end
        nativeState.trackedButtons[button] = true
        if name == "SetItemButtonQuality" then
            local quality = select(1, ...)
            local numericQuality = ToNumber(quality)
            if numericQuality and numericQuality >= 0 and numericQuality <= 10 then
                nativeState.buttonQualities[button] = numericQuality
            end
            local foundItemID
            for index = 1, select("#", ...) do
                local value = ToNumber(select(index, ...))
                if value and value > 7 and value < 2000000 then
                    foundItemID = value
                    break
                end
            end
            if foundItemID then
                nativeState.buttonItemIDs[button] = foundItemID
            elseif numericQuality and numericQuality <= 0 then
                nativeState.buttonItemIDs[button] = nil
            end
        elseif name == "SetItemButtonTexture" then
            local texture = select(1, ...)
            if texture == nil or texture == 0 or texture == "" or texture == false then
                nativeState.buttonItemIDs[button] = nil
                nativeState.buttonQualities[button] = nil
            end
        elseif name == "SetItemButton" or name == "SetItemButtonStock"
            or name == "SetItemButtonNameFrame" or name == "SetItemButtonSlotTexture" then
            nativeState.buttonItemIDs[button] = nil
            nativeState.buttonQualities[button] = nil
        end
        -- Clear cached item hints when Blizzard restyles a recycled button.
        if name == "SetItemButtonDeserialized" then
            nativeState.buttonItemIDs[button] = nil
            nativeState.buttonQualities[button] = nil
        end
        EnqueueButton(button)
    end
    for _, name in ipairs({
        "SetItemButtonQuality",
        "SetItemButtonTexture",
        "SetItemButtonCount",
        "SetItemButtonDesaturated",
        "SetItemButtonDeserialized",
        "SetItemButton",
        "SetItemButtonStock",
        "SetItemButtonNameFrame",
        "SetItemButtonSlotTexture",
        "SetItemButtonTextureVertexColor",
        "SetItemButtonNameFrameVertexColor",
        "SetItemButtonSlotVertexColor",
        "SetItemButtonNormalTextureVertexColor",
    }) do
        if type(_G[name]) == "function" then
            pcall(hooksecurefunc, name, function(button, ...)
                OnButtonFunction(name, button, ...)
            end)
        end
    end
    for _, name in ipairs({
        "EquipmentFlyout_Show",
        "EquipmentFlyout_DisplayButton",
        "EquipmentFlyout_UpdateItems",
        "EquipmentFlyout_UpdateFlyout",
    }) do
        if type(_G[name]) == "function" then
            pcall(hooksecurefunc, name, function()
                if nativeState.active then
                    if ItemLevel.RefreshFlyoutOverlay then
                        pcall(ItemLevel.RefreshFlyoutOverlay)
                    end
                    ScheduleFlyoutRetries()
                end
            end)
        end
    end
end

local function RefreshTrackedButtons(categories, force)
    for button in pairs(nativeState.trackedButtons) do
        local category = nativeState.buttonCategories[button]
        if category == nil then
            category = ClassifyButton(button)
            nativeState.buttonCategories[button] = category
        end
        if not categories or categories.all or categories[category] then
            MaybeProcessButton(button, force)
        end
    end
end

local function RefreshContainerButtons(force)
    for _, containerFrame in ipairs(EnumerateContainerFrames()) do
        if IsFrameVisible(containerFrame) then
            ForEachContainerButton(containerFrame, function(button)
                MaybeProcessButton(button, force)
            end)
        end
    end
end

local function RefreshBankButtons(force)
    local genericCount = ToNumber(rawget(_G, "NUM_BANKGENERIC_SLOTS")) or 28
    for index = 1, genericCount do
        local button = rawget(_G, "BankFrameItem" .. index) or rawget(_G, "BankItem" .. index)
        if button then
            MaybeProcessButton(button, force)
        end
    end
    local bankPanel = rawget(_G, "BankPanel")
    if bankPanel and bankPanel.itemButtonPool then
        ForEachActivePoolButton(bankPanel.itemButtonPool, function(button)
            MaybeProcessButton(button, force)
        end)
    end
end

local function RefreshMerchantButtons(force)
    local rows = ToNumber(rawget(_G, "MERCHANT_ITEMS_PER_PAGE")) or 10
    for index = 1, rows do
        local button = rawget(_G, "MerchantItem" .. index .. "ItemButton")
        if button then
            MaybeProcessButton(button, force)
        end
    end
end

local function RefreshRootItemButtons(force)
    local roots = {
        rawget(_G, "AuctionHouseFrame"),
        rawget(_G, "BlackMarketFrame"),
        rawget(_G, "InboxFrame"),
        rawget(_G, "OpenMailFrame"),
        rawget(_G, "GuildBankFrame"),
        rawget(_G, "GreatVaultFrame"),
        rawget(_G, "VaultFrame"),
    }
    for _, root in pairs(roots) do
        local kind = type(root)
        if root and (kind == "table" or kind == "userdata") and root.GetChildren and IsFrameVisible(root) then
            VisitFrameTree(root, function(candidate)
                if IsButtonObject(candidate) then
                    MaybeProcessButton(candidate, force)
                end
            end, {}, { count = 0 }, 0)
        end
    end
end

function ItemLevel.RefreshNativeOverlay(categories, itemIDs, force)
    if not nativeState.active or InCombat() then
        return
    end
    EnsureNativeHooks()
    HookNativeWindows()
    if itemIDs and next(itemIDs) ~= nil then
        for button in pairs(nativeState.trackedButtons) do
            local itemID = nativeState.buttonItemIDs[button]
            if itemID and itemIDs[itemID] then
                MaybeProcessButton(button, force)
            end
        end
        for button, state in pairs(customButtons) do
            local item = state.item
            local id = item and ToNumber(item.id or item.itemID)
            if id and itemIDs[id] then
                UpdateCustomButton(button)
            end
        end
        return
    end
    local all = categories == nil or categories.all
    if all or (categories and categories.bag) then
        RefreshContainerButtons(force)
    end
    if all or (categories and categories.bank) then
        RefreshBankButtons(force)
    end
    if all or (categories and categories.merchant) then
        RefreshMerchantButtons(force)
    end
    if all or (categories and categories.flyout) then
        if ItemLevel.RefreshFlyoutOverlay then
            pcall(ItemLevel.RefreshFlyoutOverlay)
        end
    end
    if all or (categories and (categories.auction or categories.other)) then
        RefreshRootItemButtons(force)
    end
    RefreshTrackedButtons(categories, force)
end

local function ClearNativeOverlays()
    for _, label in pairs(nativeState.buttonLabels) do
        ItemLevel.HideBadge(label)
    end
    for button in pairs(nativeState.flyoutButtons) do
        ClearNativeButtonLabel(button)
    end
    if UtilityOverlay then UtilityOverlay.RestoreAll() end
    if RecipeOverlay then RecipeOverlay.RestoreAll() end
end

function ItemLevel.ConfigureOverlay(opts)
    opts = opts or {}
    nativeState.generation = nativeState.generation + 1
    nativeState.refreshPending = false
    nativeState.flyoutRetryPending = false
    if opts.enabled then
        local fontSize = ToNumber(opts.fontSize) or 13
        if fontSize < 8 then
            fontSize = 8
        elseif fontSize > 20 then
            fontSize = 20
        end
        nativeState.itemLevelActive = true
        nativeState.options = {
            position = opts.position or "topCenter",
            fontSize = fontSize,
            showBags = opts.showBags ~= false,
            showBank = opts.showBank ~= false,
            showMerchant = opts.showMerchant ~= false,
            showAuction = opts.showAuction ~= false,
            showOther = opts.showOther ~= false,
            showFlyout = opts.showFlyout ~= false,
        }
        SyncNativeActive()
        customState.enabled = true
        customState.position = nativeState.options.position
        customState.fontSize = fontSize
        EnsureNativeHooks()
        ItemLevel.RefreshCustomButtons()
        if not InCombat() then
            ItemLevel.RefreshNativeOverlay(nil, nil, true)
        end
        return true
    end
    nativeState.itemLevelActive = false
    nativeState.options = nil
    customState.enabled = false
    SyncNativeActive()
    ClearNativeOverlays()
    ItemLevel.RefreshCustomButtons()
    return false
end

function ItemLevel.IsOverlayEnabled()
    return nativeState.itemLevelActive == true
end

function ItemLevel.ConfigureCollectionOverlay(opts)
    opts = opts or {}
    nativeState.generation = nativeState.generation + 1
    nativeState.refreshPending = false
    nativeState.flyoutRetryPending = false
    if opts.enabled then
        collectionState.active = true
        collectionState.options = {
            position = opts.position or "topLeft",
            hideKnown = opts.hideKnown == true,
            showBags = opts.showBags ~= false,
            showBank = opts.showBank ~= false,
            showMerchant = opts.showMerchant ~= false,
            showAuction = opts.showAuction ~= false,
            showOther = opts.showOther ~= false,
            showFlyout = opts.showFlyout ~= false,
        }
        SyncNativeActive()
        EnsureNativeHooks()
        ItemLevel.RefreshCustomButtons()
        if not InCombat() then
            ItemLevel.RefreshNativeOverlay(nil, nil, true)
        end
        return true
    end
    collectionState.active = false
    collectionState.options = nil
    SyncNativeActive()
    ClearCollectionBadges()
    ItemLevel.RefreshCustomButtons()
    return false
end

function ItemLevel.IsCollectionOverlayEnabled()
    return collectionState.active == true
end

function ItemLevel.ConfigureUtilityOverlay(opts)
    opts = opts or {}
    nativeState.generation = nativeState.generation + 1
    nativeState.refreshPending = false
    nativeState.flyoutRetryPending = false
    local enabled = UtilityOverlay and UtilityOverlay.Configure(opts) or false
    if enabled then
        SyncNativeActive()
        EnsureNativeHooks()
        if not InCombat() then
            ItemLevel.RefreshNativeOverlay({ merchant = true, auction = true }, nil, true)
        end
        return true
    end
    SyncNativeActive()
    if not InCombat() and nativeState.active then
        ItemLevel.RefreshNativeOverlay({ merchant = true, auction = true }, nil, true)
    end
    return false
end

function ItemLevel.IsUtilityOverlayEnabled()
    return UtilityOverlay ~= nil and UtilityOverlay.IsEnabled() == true
end

function ItemLevel.IsUtilityDimmed(button)
    return UtilityOverlay ~= nil and UtilityOverlay.IsDimmed(button) == true
end

function ItemLevel.ConfigureRecipeOverlay(opts)
    opts = opts or {}
    nativeState.generation = nativeState.generation + 1
    nativeState.refreshPending = false
    nativeState.flyoutRetryPending = false
    local enabled = RecipeOverlay and RecipeOverlay.Configure(opts) or false
    if enabled then
        SyncNativeActive()
        EnsureNativeHooks()
        if not InCombat() then
            ItemLevel.RefreshNativeOverlay({ merchant = true, auction = true }, nil, true)
        end
        return true
    end
    SyncNativeActive()
    if not InCombat() and nativeState.active then
        ItemLevel.RefreshNativeOverlay({ merchant = true, auction = true }, nil, true)
    end
    return false
end

function ItemLevel.IsRecipeOverlayEnabled()
    return RecipeOverlay ~= nil and RecipeOverlay.IsEnabled() == true
end

function ItemLevel.GetRecipeOverlayColor(button)
    return RecipeOverlay and RecipeOverlay.GetColorKey(button) or nil
end

function ItemLevel.GetRecipeOverlayFrame(button)
    return RecipeOverlay and RecipeOverlay.GetFrame(button) or nil
end

function ItemLevel.GetRecipeOverlayBorder(button)
    return RecipeOverlay and RecipeOverlay.GetBorder(button) or nil
end

function ItemLevel.GetCollectionBadge(button)
    return collectionState.badges[button]
end

function ItemLevel.GetCustomCollectionBadge(button)
    return collectionState.customBadges[button]
end

function ItemLevel.GetCollectionState(button)
    local badge = collectionState.badges[button] or collectionState.customBadges[button]
    return badge and collectionState.badgeStates[badge] or nil
end
