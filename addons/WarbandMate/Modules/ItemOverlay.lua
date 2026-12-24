local addonName, ns = ...

local UI = ns.UI

local function T(en, zh)
    return ns.T(en, zh)
end

local activeCtx = {}

local SCOPE_KEYS = { "showBags", "showBank", "showMerchant", "showAuction", "showOther", "showFlyout" }

local function ReadScope(key)
    local module = ns.Registry and type(ns.Registry.GetModule) == "function"
        and ns.Registry:GetModule("itemoverlay") or nil
    local values = module and module.settings and module.settings.values
    if type(values) == "table" and values["itemoverlay." .. key] ~= nil then
        return values["itemoverlay." .. key] ~= false
    end
    return true
end

local function ScopeOptions()
    local options = {}
    for _, key in ipairs(SCOPE_KEYS) do
        options[key] = ReadScope(key)
    end
    return options
end

local function SyncItemLevelOverlay(ctx)
    if not UI or not UI.ItemLevel or not UI.ItemLevel.ConfigureOverlay then
        return
    end
    local scope = ScopeOptions()
    UI.ItemLevel.ConfigureOverlay({
        enabled = true,
        position = ctx:GetOption("position") or "topCenter",
        fontSize = tonumber(ctx:GetOption("fontSize")) or 13,
        showBags = scope.showBags,
        showBank = scope.showBank,
        showMerchant = scope.showMerchant,
        showAuction = scope.showAuction,
        showOther = scope.showOther,
        showFlyout = scope.showFlyout,
    })
end

local function SyncCollectionItemOverlay(ctx)
    if not UI or not UI.ItemLevel or not UI.ItemLevel.ConfigureCollectionOverlay then
        return
    end
    local scope = ScopeOptions()
    UI.ItemLevel.ConfigureCollectionOverlay({
        enabled = true,
        position = ctx:GetOption("position") or "topLeft",
        hideKnown = ctx:GetOption("hideKnown") == true,
        showBags = scope.showBags,
        showBank = scope.showBank,
        showMerchant = scope.showMerchant,
        showAuction = scope.showAuction,
        showOther = scope.showOther,
        showFlyout = scope.showFlyout,
    })
end

local function SyncUtilityOverlay(ctx)
    if not UI or not UI.ItemLevel or not UI.ItemLevel.ConfigureUtilityOverlay then
        return
    end
    UI.ItemLevel.ConfigureUtilityOverlay({
        enabled = true,
        showMerchant = ctx:GetOption("showMerchant") ~= false,
        showAuction = ctx:GetOption("showAuction") ~= false,
    })
end

local function SyncRecipeOverlay(ctx)
    if not UI or not UI.ItemLevel or not UI.ItemLevel.ConfigureRecipeOverlay then
        return
    end
    UI.ItemLevel.ConfigureRecipeOverlay({
        enabled = true,
        showMerchant = ctx:GetOption("showMerchant") ~= false,
        showAuction = ctx:GetOption("showAuction") ~= false,
    })
end

local function InvalidateCollectionStatus()
    if UI and UI.CollectionStatus and type(UI.CollectionStatus.Invalidate) == "function" then
        pcall(UI.CollectionStatus.Invalidate)
    end
end

local function AnyOverlayActive()
    return activeCtx.itemLevel ~= nil or activeCtx.collection ~= nil
        or activeCtx.utility ~= nil or activeCtx.recipe ~= nil
end

local function BroadcastOverlaySync()
    if activeCtx.itemLevel then
        SyncItemLevelOverlay(activeCtx.itemLevel)
    end
    if activeCtx.collection then
        SyncCollectionItemOverlay(activeCtx.collection)
    end
    if activeCtx.utility then
        SyncUtilityOverlay(activeCtx.utility)
    end
    if activeCtx.recipe then
        SyncRecipeOverlay(activeCtx.recipe)
    end
end

-- One debounce scheduler shared by every item overlay feature.
local overlayPending = {
    token = nil,
    categories = {},
    items = {},
    all = false,
    force = false,
}

local function FlushOverlayRefresh()
    overlayPending.token = nil
    local categories = overlayPending.categories
    local items = overlayPending.items
    local all = overlayPending.all
    local force = overlayPending.force
    overlayPending.categories = {}
    overlayPending.items = {}
    overlayPending.all = false
    overlayPending.force = false
    if not UI or not UI.ItemLevel or not AnyOverlayActive() then
        return
    end
    if all then
        UI.ItemLevel.RefreshNativeOverlay(nil, nil, force)
    else
        if next(items) ~= nil then
            UI.ItemLevel.RefreshNativeOverlay(nil, items, force)
        end
        if next(categories) ~= nil then
            UI.ItemLevel.RefreshNativeOverlay(categories, nil, force)
        end
    end
    UI.ItemLevel.RefreshCustomButtons()
end

local function RequestOverlayRefresh(categories, itemID, force)
    if force then
        overlayPending.force = true
    end
    if itemID then
        overlayPending.items[itemID] = true
    elseif categories == nil then
        overlayPending.all = true
    else
        for key, value in pairs(categories) do
            if value then
                overlayPending.categories[key] = true
            end
        end
    end
    if not overlayPending.token then
        local token = {}
        overlayPending.token = token
        local function Run()
            if overlayPending.token ~= token then
                return
            end
            FlushOverlayRefresh()
        end
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.2, Run)
        else
            Run()
        end
    end
end

local function BindOverlayFeature(ctx, featureId, onDisable)
    activeCtx[featureId] = ctx
    ctx:AddCleanup(function()
        if activeCtx[featureId] == ctx then
            activeCtx[featureId] = nil
        end
        if onDisable then
            onDisable()
        end
    end)
    return function(categories, itemID, force)
        if activeCtx[featureId] ~= ctx then
            return
        end
        RequestOverlayRefresh(categories, itemID, force)
    end
end

local function ApplyLegacyOverlayMigration(module)
    local settings = module and module.settings
    if type(settings) ~= "table" then
        return false
    end
    if type(settings.migrations) == "table" and settings.migrations.itemOverlay then
        return false
    end
    local registry = ns.Registry
    local function GetOldSettings(moduleId)
        local oldModule = registry and type(registry.GetModule) == "function"
            and registry:GetModule(moduleId) or nil
        if oldModule and type(registry.Prepare) == "function" then
            pcall(registry.Prepare, registry, oldModule)
        end
        return oldModule and oldModule.settings or nil
    end
    local gearSettings = GetOldSettings("gearlv")
    local collectionSettings = GetOldSettings("collection")
    local gearFeature = "gearlv.itemOverlay"
    local collectionFeature = "collection.itemOverlay"
    local gearEnabled = type(gearSettings) == "table" and type(gearSettings.enabled) == "table"
        and gearSettings.enabled[gearFeature] or nil
    local collectionEnabled = type(collectionSettings) == "table" and type(collectionSettings.enabled) == "table"
        and collectionSettings.enabled[collectionFeature] or nil
    local gearOptions = type(gearSettings) == "table" and type(gearSettings.options) == "table"
        and gearSettings.options[gearFeature] or nil
    local collectionOptions = type(collectionSettings) == "table" and type(collectionSettings.options) == "table"
        and collectionSettings.options[collectionFeature] or nil
    settings.enabled = type(settings.enabled) == "table" and settings.enabled or {}
    settings.options = type(settings.options) == "table" and settings.options or {}
    settings.options["itemoverlay.itemLevel"] = settings.options["itemoverlay.itemLevel"] or {}
    settings.options["itemoverlay.collection"] = settings.options["itemoverlay.collection"] or {}
    if gearEnabled ~= nil then
        settings.enabled["itemoverlay.itemLevel"] = gearEnabled and true or false
    end
    if collectionEnabled ~= nil then
        settings.enabled["itemoverlay.collection"] = collectionEnabled and true or false
    end
    if type(gearOptions) == "table" then
        for _, key in ipairs({ "position", "fontSize" }) do
            if gearOptions[key] ~= nil then
                settings.options["itemoverlay.itemLevel"][key] = gearOptions[key]
            end
        end
    end
    if type(collectionOptions) == "table" then
        for _, key in ipairs({ "position", "hideKnown" }) do
            if collectionOptions[key] ~= nil then
                settings.options["itemoverlay.collection"][key] = collectionOptions[key]
            end
        end
    end
    local scopeSource = nil
    if gearEnabled ~= false and type(gearOptions) == "table" then
        scopeSource = gearOptions
    elseif collectionEnabled ~= false and type(collectionOptions) == "table" then
        scopeSource = collectionOptions
    elseif type(gearOptions) == "table" then
        scopeSource = gearOptions
    elseif type(collectionOptions) == "table" then
        scopeSource = collectionOptions
    end
    if type(scopeSource) == "table" then
        settings.values = type(settings.values) == "table" and settings.values or {}
        for _, key in ipairs(SCOPE_KEYS) do
            if scopeSource[key] ~= nil then
                settings.values["itemoverlay." .. key] = scopeSource[key] and true or false
            end
        end
    end
end

local function MigrateLegacyOverlaySettings(module)
    local db = module and (module.db or ns.db) or ns.db
    if ns.Migrations and type(ns.Migrations.Run) == "function" then
        return ns.Migrations:Run(db, "itemoverlay.legacy", function()
            return ApplyLegacyOverlayMigration(module)
        end, { token = 1 })
    end
    return ApplyLegacyOverlayMigration(module)
end

local function BadgeFontSizeOption()
    return {
        key = "fontSize",
        type = "slider",
        default = 13,
        min = 8,
        max = 20,
        step = 1,
        name = T("Badge font size", "角标字体大小"),
        description = T("Item level badge font size. Default 13 is a medium-small value; compact item icons scale down automatically.",
            "物品等级角标的字体大小；默认 13 为中间偏小值，小图标会自动缩小。"),
        formatter = function(value)
            return string.format("%d", math.floor((tonumber(value) or 13) + 0.5))
        end,
        keywords = { "font", "size", "badge", "ilvl", "字体", "大小", "角标" },
    }
end

local function ScopeControl(key, en, zh, descriptionEn, descriptionZh, keywords)
    return {
        type = "boolean",
        key = "itemoverlay." .. key,
        name = T(en, zh),
        description = T(descriptionEn, descriptionZh),
        default = true,
        keywords = keywords,
    }
end

local SCOPE_CONTROLS = {
    { type = "header", name = T("Display Scope", "显示范围") },
    {
        type = "info",
        name = T("Shared by item level and collection badges on native item buttons.",
            "物品等级角标与收藏提醒角标共用以下图标显示范围。"),
    },
    ScopeControl("showBags", "Show in bags", "显示于背包",
        "Show both item badges on bag items.", "在背包物品上显示两种图标角标。",
        { "bag", "backpack", "背包" }),
    ScopeControl("showBank", "Show in banks", "显示于银行",
        "Show both item badges in character banks, warband banks and guild banks.",
        "在角色银行、战团银行与公会银行中显示两种图标角标。",
        { "bank", "warband", "guild", "银行", "战团", "公会" }),
    ScopeControl("showMerchant", "Show at merchants", "显示于商人",
        "Show both item badges on items sold by merchants.", "在商人出售的物品上显示两种图标角标。",
        { "merchant", "vendor", "商人" }),
    ScopeControl("showAuction", "Show at auction house", "显示于拍卖行",
        "Show both item badges on auction house items.", "在拍卖行物品上显示两种图标角标。",
        { "auction", "拍卖行" }),
    ScopeControl("showOther", "Show in mail and other windows", "显示于邮件与其他窗口",
        "Show both item badges in mail, vault and other item windows.",
        "在邮件、宝库与其他物品窗口中显示两种图标角标。",
        { "mail", "vault", "other", "邮件", "宝库", "其他" }),
    ScopeControl("showFlyout", "Show in equipment flyouts", "显示于装备选择弹窗",
        "Show both item badges on equipment selection candidates.",
        "在装备选择弹窗的候选装备上显示两种图标角标。",
        { "flyout", "equipment", "装备选择", "弹窗" }),
}

if WarbandMateAPI and WarbandMateAPI.DefineModule then
    WarbandMateAPI:DefineModule({
        id = "itemoverlay",
        api = 1,
        title = T("Item Icon Overlays", "物品图标叠加"),
        description = T("Shared display scope and positioning for item level badges, collection reminders and duplicate-item dimming on item icons.",
            "统一管理物品图标上的物品等级角标、收藏提醒与重复物品暗色显示的位置和范围。"),
        category = "items",
        group = "bags",
        order = 40,
        keywords = {
            "overlay", "badge", "icon", "item level", "ilvl", "collection", "transmog", "dim", "duplicate",
            "角标", "图标", "物品等级", "收藏", "幻化", "背包", "银行", "商人", "拍卖行", "黑市拍卖行", "暗色", "重复",
        },
        hasSettings = true,
        OnEnable = MigrateLegacyOverlaySettings,
        OnSettingsChanged = function(module)
            InvalidateCollectionStatus()
            BroadcastOverlaySync()
        end,
        features = {
        {
            id = "itemoverlay.itemLevel",
            name = T("Item level on item icons", "物品图标显示物品等级"),
            description = T("Displays item levels on equippable items in bags, banks, merchants, auction house, mail, guild bank, vault, equipment flyouts and WarbandMate item lists, colored by item quality.",
                "在背包、银行、战团银行、商人、拍卖行、邮件、公会银行、宝库、装备选择弹窗以及 WarbandMate 物品列表中为装备物品显示物品等级，并按物品品质着色。"),
            group = T("Gear", "装备"),
            order = 30,
            default = false,
            keywords = { "item level", "ilvl", "badge", "bag", "bank", "merchant", "auction", "mail", "物品等级", "角标", "背包", "银行", "商人", "拍卖行", "邮件" },
            options = {
                {
                    key = "position",
                    type = "select",
                    default = "topCenter",
                    name = T("Badge position", "角标位置"),
                    description = T("Top edge position of item level badges. Only the top-left, top-center and top-right positions are offered so stack counts at the bottom stay readable.",
                        "物品等级角标在图标顶部的位置。仅提供左上、上中、右上，避免遮挡下方的堆叠数量。"),
                    choices = {
                        { value = "topLeft", label = T("Top left", "左上") },
                        { value = "topCenter", label = T("Top center", "上中") },
                        { value = "topRight", label = T("Top right", "右上") },
                    },
                    keywords = { "position", "corner", "位置", "左上", "上中", "右上" },
                },
                BadgeFontSizeOption(),
            },
            activate = function(ctx)
                local RequestRefresh = BindOverlayFeature(ctx, "itemLevel", function()
                    if UI and UI.ItemLevel then
                        UI.ItemLevel.ConfigureOverlay({ enabled = false })
                    end
                end)
                SyncItemLevelOverlay(ctx)
                local eventCategories = {
                    PLAYER_ENTERING_WORLD = true,
                    PLAYER_REGEN_ENABLED = true,
                    PLAYER_EQUIPMENT_CHANGED = true,
                    BAG_UPDATE_DELAYED = { bag = true },
                    BAG_OPEN = { bag = true },
                    BAG_CLOSED = { bag = true },
                    BANKFRAME_OPENED = { bank = true },
                    BANKFRAME_CLOSED = { bank = true },
                    PLAYERBANKSLOTS_CHANGED = { bank = true },
                    PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED = { bank = true },
                    BANK_TABS_CHANGED = { bank = true },
                    MERCHANT_SHOW = { merchant = true },
                    MERCHANT_UPDATE = { merchant = true },
                    MERCHANT_CLOSED = { merchant = true },
                    MAIL_SHOW = { other = true },
                    MAIL_CLOSED = { other = true },
                    MAIL_INBOX_UPDATE = { other = true },
                    AUCTION_HOUSE_SHOW = { auction = true },
                    AUCTION_HOUSE_CLOSED = { auction = true },
                    BLACK_MARKET_OPEN = { auction = true },
                    BLACK_MARKET_CLOSE = { auction = true },
                    BLACK_MARKET_ITEM_UPDATE = { auction = true },
                    GUILDBANKFRAME_OPENED = { bank = true, other = true },
                    GUILDBANKFRAME_CLOSED = { bank = true, other = true },
                    GUILDBANK_UPDATE_TABS = { bank = true, other = true },
                }
                for event, categories in pairs(eventCategories) do
                    ctx:RegisterEvent(event, function()
                        if categories == true then
                            RequestRefresh(nil, nil, true)
                        else
                            RequestRefresh(categories, nil, true)
                        end
                    end)
                end
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(_, itemID)
                    local id = tonumber(itemID)
                    RequestRefresh(nil, id and id > 0 and id or false, true)
                end)
                local addonLoadCategories = {
                    Blizzard_CharacterUI = { flyout = true, other = true },
                    Blizzard_InspectUI = { flyout = true, other = true },
                    Blizzard_BankUI = { bank = true },
                    Blizzard_AuctionHouseUI = { auction = true },
                    Blizzard_BlackMarketUI = { auction = true },
                    Blizzard_BlackMarket = { auction = true },
                    Blizzard_MailFrame = { other = true },
                    Blizzard_GuildBankUI = { bank = true, other = true },
                    Blizzard_GreatVault = { other = true },
                    Blizzard_UIPanels_Game = { bag = true, other = true },
                }
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    local categories = addonLoadCategories[name]
                    if categories then
                        RequestRefresh(categories, nil, true)
                    end
                end)
            end,
            applyOption = function(ctx)
                -- Module OnSettingsChanged performs the single sync pass.
            end,
        },
        {
            id = "itemoverlay.collection",
            group = T("Reminders", "提醒"),
            order = 20,
            name = T("Collection reminders on item icons", "物品图标显示收藏提醒"),
            description = T("Show a compact reminder badge on bag, bank, merchant, auction, mail, loot and WarbandMate item icons for transmog appearances, mounts, pets, toys and decor, colored by bind type and refreshed whenever items move or pages change.",
                "在背包、银行、商人、拍卖行、邮件、战利品与 WarbandMate 物品图标上显示幻化外观、坐骑、宠物、玩具与装饰的收藏提醒，按绑定类型着色，并在物品移动或翻页后自动刷新。"),
            default = false,
            keywords = { "collection", "overlay", "badge", "icon", "transmog", "appearance", "mount", "pet", "toy", "decor", "bind", "bag", "bank", "merchant", "收藏", "提醒", "图标", "幻化", "外观", "坐骑", "宠物", "玩具", "装饰", "绑定", "背包", "银行", "商人" },
            options = {
                {
                    key = "position",
                    type = "select",
                    default = "topLeft",
                    name = T("Badge position", "角标位置"),
                    description = T("Corner of the item icon used for the collection reminder. Avoid using the same corner as item level badges.",
                        "收藏提醒角标在物品图标上的位置；建议与物品等级角标错开。"),
                    choices = {
                        { value = "topLeft", label = T("Top left", "左上") },
                        { value = "topRight", label = T("Top right", "右上") },
                        { value = "bottomLeft", label = T("Bottom left", "左下") },
                    },
                    keywords = { "position", "corner", "badge", "位置", "角落", "角标" },
                },
                {
                    key = "hideKnown",
                    type = "boolean",
                    default = false,
                    name = T("Only remind uncollected items", "只提醒未收集物品"),
                    description = T("Hide reminder badges on appearances and collectibles already learned or collected.",
                        "在已学会幻化或已收集的收藏品上隐藏提醒角标。"),
                    keywords = { "hide", "known", "collected", "隐藏", "已学会", "已收集" },
                },
            },
            activate = function(ctx)
                local RequestRefresh = BindOverlayFeature(ctx, "collection", function()
                    if UI and UI.ItemLevel and UI.ItemLevel.ConfigureCollectionOverlay then
                        UI.ItemLevel.ConfigureCollectionOverlay({ enabled = false })
                    end
                end)
                InvalidateCollectionStatus()
                SyncCollectionItemOverlay(ctx)

                local collectionEvents = {
                    "TRANSMOG_COLLECTION_SOURCE_ADDED",
                    "TRANSMOG_COLLECTION_SOURCE_REMOVED",
                    "TRANSMOG_COLLECTION_UPDATED",
                    "TRANSMOG_COLLECTION_UPDATE",
                    "TRANSMOG_CATEGORY_UPDATE",
                    "TRANSMOG_SET_COLLECTION_UPDATE",
                    "NEW_MOUNT_ADDED",
                    "NEW_TOY_ADDED",
                    "NEW_PET_ADDED",
                    "PET_JOURNAL_LIST_UPDATE",
                    "HOUSE_DECOR_ADDED_TO_CHEST",
                    "GARRISON_HIDE_LANDING_PAGE",
                    "PLAYER_LOGIN",
                }
                for _, event in ipairs(collectionEvents) do
                    ctx:RegisterEvent(event, function()
                        InvalidateCollectionStatus()
                        RequestRefresh(nil, nil, true)
                    end)
                end
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(_, itemID)
                    InvalidateCollectionStatus()
                    local id = tonumber(itemID)
                    RequestRefresh(nil, id and id > 0 and id or nil)
                end)
                local eventCategories = {
                    BAG_UPDATE = { bag = true },
                    BAG_UPDATE_DELAYED = { bag = true },
                    BAG_OPEN = { bag = true },
                    BAG_CLOSED = { bag = true },
                    BAG_NEW_ITEMS_UPDATED = { bag = true },
                    BANKFRAME_OPENED = { bank = true },
                    BANKFRAME_CLOSED = { bank = true },
                    PLAYERBANKSLOTS_CHANGED = { bank = true },
                    PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED = { bank = true },
                    BANK_TABS_CHANGED = { bank = true },
                    BANK_BAG_SLOT_FLAGS_UPDATED = { bank = true },
                    MERCHANT_SHOW = { merchant = true },
                    MERCHANT_UPDATE = { merchant = true },
                    MERCHANT_CLOSED = { merchant = true },
                    MAIL_SHOW = { other = true },
                    MAIL_CLOSED = { other = true },
                    MAIL_INBOX_UPDATE = { other = true },
                    AUCTION_HOUSE_SHOW = { auction = true },
                    AUCTION_HOUSE_CLOSED = { auction = true },
                    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = { auction = true },
                    AUCTION_HOUSE_NEW_RESULTS_RECEIVED = { auction = true },
                    BLACK_MARKET_OPEN = { auction = true },
                    BLACK_MARKET_CLOSE = { auction = true },
                    BLACK_MARKET_ITEM_UPDATE = { auction = true },
                    GUILDBANKFRAME_OPENED = { bank = true, other = true },
                    GUILDBANKFRAME_CLOSED = { bank = true, other = true },
                    GUILDBANK_UPDATE_TABS = { bank = true, other = true },
                    GUILDBANKBAGSLOTS_CHANGED = { bank = true, other = true },
                    ITEM_LOCK_CHANGED = {},
                    PLAYER_ENTERING_WORLD = {},
                    PLAYER_REGEN_ENABLED = {},
                    PLAYER_EQUIPMENT_CHANGED = {},
                    PLAYER_SPECIALIZATION_CHANGED = {},
                }
                for event, categories in pairs(eventCategories) do
                    ctx:RegisterEvent(event, function()
                        if next(categories) == nil then
                            RequestRefresh(nil, nil, true)
                        else
                            RequestRefresh(categories, nil, true)
                        end
                    end)
                end
                local addonLoadCategories = {
                    Blizzard_CharacterUI = { flyout = true, other = true },
                    Blizzard_InspectUI = { flyout = true, other = true },
                    Blizzard_BankUI = { bank = true },
                    Blizzard_AuctionHouseUI = { auction = true },
                    Blizzard_BlackMarketUI = { auction = true },
                    Blizzard_BlackMarket = { auction = true },
                    Blizzard_MailFrame = { other = true },
                    Blizzard_GuildBankUI = { bank = true, other = true },
                    Blizzard_GreatVault = { other = true },
                    Blizzard_UIPanels_Game = { bag = true, other = true },
                }
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    local categories = addonLoadCategories[name]
                    if categories then
                        RequestRefresh(categories, nil, true)
                    end
                end)
            end,
            applyOption = function(ctx)
                -- Module OnSettingsChanged performs the single sync pass.
            end,
        },
        {
            id = "itemoverlay.utility",
            group = T("Display", "显示"),
            order = 30,
            name = T("Dim duplicate vendor and auction items", "商人、拍卖行与黑市拍卖行的重复物品变暗"),
            description = T("Dims merchant, auction house and Black Market Auction House item icons when the appearance or collectible is already owned. Missing or uncollected items stay bright.",
                "当幻化外观或收藏品已经拥有时，将商人、拍卖行与黑市拍卖行的物品图标显示为暗色；未收集或仍有用的物品保持正常亮度。"),
            default = false,
            keywords = { "merchant", "auction", "black market", "dim", "duplicate", "known", "collected", "transmog", "商人", "拍卖行", "黑市拍卖行", "暗色", "重复", "已收集", "已学", "幻化" },
            options = {
                {
                    key = "showMerchant",
                    type = "boolean",
                    default = true,
                    name = T("Dim at merchants", "在商人处暗色显示"),
                    description = T("Dim duplicate items on merchant item buttons.", "在商人物品按钮上暗色显示重复物品。"),
                    keywords = { "merchant", "vendor", "商人" },
                },
                {
                    key = "showAuction",
                    type = "boolean",
                    default = true,
                    name = T("Dim at auction house and Black Market Auction House", "在拍卖行与黑市拍卖行暗色显示"),
                    description = T("Dim duplicate items on auction house and Black Market Auction House item buttons.", "在拍卖行与黑市拍卖行的物品按钮上暗色显示重复物品。"),
                    keywords = { "auction", "black market", "拍卖行", "黑市拍卖行" },
                },
            },
            activate = function(ctx)
                local RequestRefresh = BindOverlayFeature(ctx, "utility", function()
                    if UI and UI.ItemLevel and UI.ItemLevel.ConfigureUtilityOverlay then
                        UI.ItemLevel.ConfigureUtilityOverlay({ enabled = false })
                    end
                end)
                InvalidateCollectionStatus()
                SyncUtilityOverlay(ctx)

                for _, event in ipairs({
                    "TRANSMOG_COLLECTION_SOURCE_ADDED",
                    "TRANSMOG_COLLECTION_SOURCE_REMOVED",
                    "TRANSMOG_COLLECTION_UPDATED",
                    "TRANSMOG_COLLECTION_UPDATE",
                    "TRANSMOG_CATEGORY_UPDATE",
                    "TRANSMOG_SET_COLLECTION_UPDATE",
                    "NEW_MOUNT_ADDED",
                    "NEW_TOY_ADDED",
                    "NEW_PET_ADDED",
                    "PET_JOURNAL_LIST_UPDATE",
                    "HOUSE_DECOR_ADDED_TO_CHEST",
                    "GARRISON_HIDE_LANDING_PAGE",
                    "PLAYER_LOGIN",
                }) do
                    ctx:RegisterEvent(event, function()
                        InvalidateCollectionStatus()
                        RequestRefresh(nil, nil, true)
                    end)
                end
                ctx:RegisterEvent("ITEM_DATA_LOAD_RESULT", function(_, itemID)
                    InvalidateCollectionStatus()
                    local id = tonumber(itemID)
                    RequestRefresh(nil, id and id > 0 and id or nil, true)
                end)
                local refreshEvents = {
                    PLAYER_ENTERING_WORLD = {},
                    PLAYER_REGEN_ENABLED = {},
                    PLAYER_EQUIPMENT_CHANGED = {},
                    PLAYER_SPECIALIZATION_CHANGED = {},
                    MERCHANT_SHOW = { merchant = true },
                    MERCHANT_UPDATE = { merchant = true },
                    MERCHANT_CLOSED = { merchant = true },
                    AUCTION_HOUSE_SHOW = { auction = true },
                    AUCTION_HOUSE_CLOSED = { auction = true },
                    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = { auction = true },
                    AUCTION_HOUSE_NEW_RESULTS_RECEIVED = { auction = true },
                    BLACK_MARKET_OPEN = { auction = true },
                    BLACK_MARKET_CLOSE = { auction = true },
                    BLACK_MARKET_ITEM_UPDATE = { auction = true },
                    ITEM_LOCK_CHANGED = {},
                }
                for event, categories in pairs(refreshEvents) do
                    ctx:RegisterEvent(event, function()
                        if next(categories) == nil then
                            RequestRefresh(nil, nil, true)
                        else
                            RequestRefresh(categories, nil, true)
                        end
                    end)
                end
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    if name == "Blizzard_AuctionHouseUI" or name == "Blizzard_BlackMarketUI"
                        or name == "Blizzard_BlackMarket"
                    then
                        RequestRefresh({ auction = true }, nil, true)
                    end
                end)
            end,
            applyOption = function(ctx)
                -- Module OnSettingsChanged performs the single sync pass.
            end,
        },
        {
            id = "itemoverlay.recipe",
            group = T("Display", "显示"),
            order = 35,
            name = T("Color recipe items at vendors and auction houses", "在商人与拍卖行给配方物品着色"),
            description = T("Outlines recipe items sold by merchants or the auction house in green when any warband character knows the recipe and amber when it is still unlearned, using scanned profession recipes.",
                "根据已扫描的专业配方，为商人与拍卖行出售的配方物品添加边框：战团任一角色已学显示绿色，尚未学习显示琥珀色。"),
            default = false,
            keywords = {
                "merchant", "vendor", "auction", "recipe", "profession", "known", "learn",
                "商人", "拍卖行", "配方", "专业", "已学", "可学", "着色",
            },
            options = {
                {
                    key = "showMerchant",
                    type = "boolean",
                    default = true,
                    name = T("Color at merchants", "在商人处着色"),
                    description = T("Add recipe knowledge borders to merchant item buttons.", "在商人物品按钮上显示配方知识边框。"),
                    keywords = { "merchant", "vendor", "商人" },
                },
                {
                    key = "showAuction",
                    type = "boolean",
                    default = true,
                    name = T("Color at auction house and Black Market Auction House", "在拍卖行与黑市拍卖行着色"),
                    description = T("Add recipe knowledge borders to auction house and Black Market Auction House item buttons.", "在拍卖行与黑市拍卖行的物品按钮上显示配方知识边框。"),
                    keywords = { "auction", "black market", "拍卖行", "黑市拍卖行" },
                },
            },
            activate = function(ctx)
                local RequestRefresh = BindOverlayFeature(ctx, "recipe", function()
                    if UI and UI.ItemLevel and UI.ItemLevel.ConfigureRecipeOverlay then
                        UI.ItemLevel.ConfigureRecipeOverlay({ enabled = false })
                    end
                end)
                SyncRecipeOverlay(ctx)
                local refreshEvents = {
                    PLAYER_ENTERING_WORLD = {},
                    PLAYER_LOGIN = {},
                    MERCHANT_SHOW = { merchant = true },
                    MERCHANT_UPDATE = { merchant = true },
                    MERCHANT_CLOSED = { merchant = true },
                    AUCTION_HOUSE_SHOW = { auction = true },
                    AUCTION_HOUSE_CLOSED = { auction = true },
                    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = { auction = true },
                    AUCTION_HOUSE_NEW_RESULTS_RECEIVED = { auction = true },
                    BLACK_MARKET_OPEN = { auction = true },
                    BLACK_MARKET_CLOSE = { auction = true },
                    BLACK_MARKET_ITEM_UPDATE = { auction = true },
                    TRADE_SKILL_SHOW = { merchant = true, auction = true },
                    TRADE_SKILL_LIST_UPDATE = { merchant = true, auction = true },
                }
                for event, categories in pairs(refreshEvents) do
                    ctx:RegisterEvent(event, function()
                        if next(categories) == nil then
                            RequestRefresh(nil, nil, true)
                        else
                            RequestRefresh(categories, nil, true)
                        end
                    end)
                end
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    local name = type(loadedAddon) == "string" and loadedAddon or ""
                    if name == "Blizzard_AuctionHouseUI" or name == "Blizzard_BlackMarketUI"
                        or name == "Blizzard_BlackMarket"
                    then
                        RequestRefresh({ auction = true }, nil, true)
                    end
                end)
            end,
            applyOption = function(ctx)
                -- Module OnSettingsChanged performs the single sync pass.
            end,
        },
        },
        controls = SCOPE_CONTROLS,
    })
end
