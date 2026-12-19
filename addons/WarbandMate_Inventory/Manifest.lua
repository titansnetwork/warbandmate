local addonName, ns = ...

local L = ns.L
local API = _G.WarbandMateAPI

if not API then
    return
end

local Inventory = ns.Inventory
local Views = ns.Views

API:RegisterService("items", 1, ns.ItemsService)

local function Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function PrintTransferResult(ok, reason, moved, skipped)
    if ok then
        if reason == "empty" then
            API:Print(L.WM_INV_TRANSFER_EMPTY)
        else
            API:Print(string.format(L.WM_INV_TRANSFER_DONE,
                tonumber(moved) or 0, tonumber(skipped) or 0))
        end
        return
    end
    local messages = {
        combat = L.WM_INV_TRANSFER_COMBAT,
        bank_closed = L.WM_INV_TRANSFER_BANK_CLOSED,
        busy = L.WM_INV_TRANSFER_BUSY,
        cursor = L.WM_INV_TRANSFER_CURSOR,
        no_container = L.WM_INV_TRANSFER_NO_CONTAINER,
        guild_bank_closed = L.WM_INV_TRANSFER_GUILD_CLOSED,
        failed = L.WM_INV_TRANSFER_FAILED,
        no_api = L.WM_INV_TRANSFER_FAILED,
    }
    API:Print(messages[reason] or L.WM_INV_TRANSFER_FAILED)
end

local function RunTransfer(direction)
    if not ns.Transfer then
        API:Print(L.WM_INV_TRANSFER_FAILED)
        return false
    end
    return ns.Transfer:Transfer(direction, PrintTransferResult)
end

local function RunSort(kind)
    if not ns.Transfer then
        API:Print(L.WM_INV_SORT_FAILED)
        return false
    end
    local ok, reason = ns.Transfer:SortContainers(kind)
    if ok then
        API:Print(L.WM_INV_SORT_DONE)
    elseif reason == "combat" then
        API:Print(L.WM_INV_SORT_COMBAT)
    else
        API:Print(L.WM_INV_SORT_FAILED)
    end
    return ok
end

local SUBTAB_BY_KEY = {
    search = "inventory.search",
    currency = "inventory.currency",
    guilds = "inventory.guild",
    guild = "inventory.guild",
    shop = "inventory.shop",
    settings = "inventory.settings",
}

local function OpenInventorySubtab(key)
    if API.OpenTab then
        API:OpenTab("inventory")
    end
    local module = API.GetModule and API:GetModule("inventory") or nil
    local ui = API.GetUI and API:GetUI() or nil
    local subtab = SUBTAB_BY_KEY[key or "search"] or SUBTAB_BY_KEY.search
    if module and ui and type(ui.ShowModuleSubtab) == "function" then
        pcall(ui.ShowModuleSubtab, ui, module, subtab)
    end
end

local function ExtractCursorItemID()
    if type(GetCursorInfo) ~= "function" then
        return nil
    end
    local ok, kind, first, second = pcall(GetCursorInfo)
    if not ok or kind ~= "item" then
        return nil
    end
    local function Extract(value)
        if type(value) == "number" and value > 0 then
            return math.floor(value)
        end
        if type(value) == "string" then
            local id = value:match("item:(%d+)")
            if id then
                return tonumber(id)
            end
            local numeric = tonumber(value)
            if numeric and numeric > 0 then
                return math.floor(numeric)
            end
        end
    end
    return Extract(first) or Extract(second)
end

local function RunCommand(rest)
    if not Inventory then
        return
    end
    local raw = Trim(rest)
    local argument = string.lower(raw)
    if argument == "scan" then
        local ok, count = Inventory:Scan()
        if ok then
            API:Print(string.format(L.WM_INV_SCANNED, count or 0))
        else
            API:Print(string.format(L.WM_INV_SCAN_FAILED, tostring(count)))
        end
        return
    end
    local command, arg = raw:match("^(%S+)%s*(.-)$")
    local commandLower = command and string.lower(command) or ""
    if commandLower == "tobank" or commandLower == "frombank"
        or commandLower == "towarband" or commandLower == "fromwarband"
        or commandLower == "toguild" or commandLower == "fromguild" then
        RunTransfer(commandLower)
        return
    end
    if commandLower == "sortbags" or commandLower == "sortbank" or commandLower == "sortwarband" then
        RunSort(commandLower == "sortbags" and "bags"
            or (commandLower == "sortbank" and "bank" or "warband"))
        return
    end
    if commandLower == "shop" then
        local sub, subRest = arg:match("^(%S*)%s*(.-)$")
        sub = string.lower(Trim(sub or ""))
        subRest = Trim(subRest or "")
        if sub == "" or sub == "open" then
            OpenInventorySubtab("shop")
            return
        end
        if sub == "add" then
            local quantity = tonumber(subRest) or 1
            if quantity <= 0 then
                quantity = 1
            end
            local cursorID = ExtractCursorItemID()
            if not cursorID then
                API:Print(L.WM_INV_SHOP_CURSOR)
                return
            end
            local ok, target = Inventory:AddShoppingItem(cursorID, quantity)
            if ok then
                local row = Inventory:Find(cursorID)
                local name = row and row.name or tostring(cursorID)
                API:Print(string.format(L.WM_INV_SHOP_ADDED, tostring(name), tonumber(target) or quantity))
            end
            return
        end
        if sub == "remove" then
            local itemID = tonumber(subRest)
            if not itemID then
                API:Print(L.WM_INV_COMMAND_USAGE)
                return
            end
            if Inventory:RemoveShoppingItem(itemID) then
                API:Print(string.format(L.WM_INV_SHOP_REMOVED, tostring(itemID)))
            else
                API:Print(string.format(L.WM_INV_SHOP_NOT_FOUND, tostring(itemID)))
            end
            return
        end
        if sub == "clear" then
            Inventory:ClearShoppingList()
            API:Print(L.WM_INV_SHOP_CLEARED)
            return
        end
        if sub == "list" then
            local list = Inventory:GetShoppingList()
            if #list == 0 then
                API:Print(L.WM_INV_SHOP_EMPTY)
                return
            end
            API:Print(string.format(L.WM_INV_SHOP_LIST_HEADER, #list))
            for _, row in ipairs(list) do
                API:Print(string.format(L.WM_INV_SHOP_LIST_ROW,
                    tostring(row.name or row.itemID), tonumber(row.need) or 0,
                    tonumber(row.have) or 0, tonumber(row.target) or 0))
            end
            return
        end
        API:Print(L.WM_INV_COMMAND_USAGE)
        return
    end
    if commandLower == "find" then
        arg = Trim(arg)
        if arg == "" then
            API:Print(L.WM_INV_COMMAND_USAGE)
            return
        end
        local results = Inventory:Query({ search = arg, sort = "count", limit = 5 })
        if #results == 0 then
            API:Print(string.format(L.WM_INV_FIND_NONE, arg))
            return
        end
        API:Print(string.format(L.WM_INV_FIND_HEADER, #results, arg))
        for _, row in ipairs(results) do
            API:Print(string.format(L.WM_INV_FIND_RESULT,
                tostring(row.name or row.itemID), tonumber(row.total) or 0, tonumber(row.itemID) or 0))
        end
        return
    end
    if commandLower == "cur" or commandLower == "currency" then
        local currencyID = tonumber(Trim(arg))
        if currencyID then
            local summary = Inventory:GetCurrencySummary(currencyID)
            if not summary then
                API:Print(string.format(L.WM_INV_CURRENCY_NONE, tostring(currencyID)))
                return
            end
            API:Print(string.format(L.WM_INV_CURRENCY_TOTAL, summary.name or tostring(currencyID),
                tonumber(summary.total) or 0, #(summary.chars or {})))
        else
            local currencies = {}
            for _, row in ipairs(Inventory:GetCurrencies() or {}) do
                if (tonumber(row.total) or 0) > 0 then
                    currencies[#currencies + 1] = row
                end
            end
            table.sort(currencies, function(a, b)
                if (a.total or 0) ~= (b.total or 0) then
                    return (a.total or 0) > (b.total or 0)
                end
                return tostring(a.name or "") < tostring(b.name or "")
            end)
            if #currencies == 0 then
                API:Print(L.WM_INV_CURRENCY_EMPTY)
                return
            end
            local limit = math.min(#currencies, 10)
            API:Print(string.format(L.WM_INV_CURRENCY_HEADER, limit))
            for index = 1, limit do
                local row = currencies[index]
                API:Print(string.format(L.WM_INV_CURRENCY_TOP,
                    tostring(row.name or row.currencyID), tonumber(row.total) or 0))
            end
        end
        return
    end
    if commandLower == "guilds" or commandLower == "guild" then
        local itemID = tonumber(Trim(arg))
        if itemID then
            local summary = Inventory:GetGuildSummary(itemID)
            if not summary or summary.total <= 0 then
                API:Print(string.format(L.WM_INV_GUILD_ITEM_NONE, tostring(itemID)))
                return
            end
            API:Print(string.format(L.WM_INV_GUILD_ITEM_HEADER, tostring(itemID), summary.total))
            for _, guild in ipairs(summary.guilds or {}) do
                API:Print(string.format(L.WM_INV_GUILD_ITEM_LINE,
                    tostring(guild.name or guild.key), tonumber(guild.count) or 0))
            end
        else
            local guilds = Inventory:GetGuilds()
            if #guilds == 0 then
                API:Print(L.WM_INV_GUILD_EMPTY)
                return
            end
            API:Print(string.format(L.WM_INV_GUILD_HEADER, #guilds))
            for _, guild in ipairs(guilds) do
                local label = tostring(guild.name or guild.key)
                if guild.realm and guild.realm ~= "" then
                    label = label .. "-" .. guild.realm
                end
                API:Print(string.format(L.WM_INV_GUILD_LINE,
                    label, tonumber(guild.itemCount) or 0))
            end
        end
        return
    end
    OpenInventorySubtab("search")
end

local function TransferAction(direction)
    return function()
        RunTransfer(direction)
    end
end

local function Percent(value)
    return string.format("%d%%", math.floor((tonumber(value) or 0) + 0.5))
end

local function QuantitySize(value)
    return string.format("%d", math.floor(tonumber(value) or 12))
end

local manifest = {
    id = "inventory",
    addon = addonName,
    api = 1,
    title = L.TITLE,
    description = L.DESC,
    category = "interface",
    group = "gear",
    order = 20,
    keywords = { "背包", "物品", "库存", "银行", "bags", "inventory", "items", "bank", "warband" },
    savedVariable = "WarbandMate_InventoryDB",
    owns = { "ContainerFrame" },
    requires = { { id = "prices", min = 1, optional = true } },
    views = {
        {
            id = "inventory.search",
            title = L.SEARCH_TITLE,
            keywords = { "搜索", "物品", "背包", "search", "item", "items" },
            create = function(panel, ctx)
                Views.Search(panel, ctx)
            end,
            refresh = function(panel, ctx)
                Views.RefreshSearch(panel, ctx)
            end,
        },
        {
            id = "inventory.currency",
            title = L.CURRENCY_TITLE,
            keywords = { "货币", "金币", "currency", "currencies", "gold" },
            create = function(panel, ctx)
                Views.Currency(panel, ctx)
            end,
            refresh = function(panel, ctx)
                Views.RefreshCurrency(panel, ctx)
            end,
        },
        {
            id = "inventory.guild",
            title = L.GUILD_TITLE,
            keywords = { "公会", "银行", "guild", "bank" },
            create = function(panel, ctx)
                Views.Guild(panel, ctx)
            end,
            refresh = function(panel, ctx)
                Views.RefreshGuild(panel, ctx)
            end,
        },
        {
            id = "inventory.shop",
            title = L.SHOP_TITLE,
            keywords = { "采购", "清单", "购物", "shopping", "list", "shop" },
            create = function(panel, ctx)
                Views.Shop(panel, ctx)
            end,
            refresh = function(panel, ctx)
                Views.RefreshShop(panel, ctx)
            end,
        },
    },
    hasSettings = true,
    features = {
        {
            id = "inventory.autoScan",
            group = L.WM_INV_SETTINGS_SCAN,
            order = 10,
            name = L.FEATURE_AUTOSCAN_NAME,
            description = L.FEATURE_AUTOSCAN_DESC,
            default = true,
            keywords = { "扫描", "自动", "scan", "auto", "autoscan" },
            options = {
                {
                    key = "includeBank",
                    type = "boolean",
                    default = true,
                    name = L.WM_INV_OPT_INCLUDE_BANK,
                    description = L.WM_INV_OPT_INCLUDE_BANK_DESC,
                    keywords = { "银行", "bank", "角色" },
                },
                {
                    key = "includeWarband",
                    type = "boolean",
                    default = true,
                    name = L.WM_INV_OPT_INCLUDE_WARBAND,
                    description = L.WM_INV_OPT_INCLUDE_WARBAND_DESC,
                    keywords = { "战团", "银行", "warband", "bank" },
                },
                {
                    key = "includeEquipped",
                    type = "boolean",
                    default = true,
                    name = L.WM_INV_OPT_INCLUDE_EQUIPPED,
                    description = L.WM_INV_OPT_INCLUDE_EQUIPPED_DESC,
                    keywords = { "装备", "equipped", "gear" },
                },
            },
            activate = function()
                if ns.InventoryRuntime then
                    ns.InventoryRuntime:SetAutoScan(true)
                    ns.InventoryRuntime:RequestScan(0.2)
                end
            end,
            deactivate = function()
                if ns.InventoryRuntime then
                    ns.InventoryRuntime:SetAutoScan(false)
                end
            end,
            applyOption = function(ctx, key, value)
                if ns.InventoryRuntime then
                    ns.InventoryRuntime:RequestScan(0.2)
                end
            end,
        },
        {
            id = "inventory.bagSkin",
            group = L.WM_INV_SETTINGS_BAG_SKIN,
            order = 20,
            name = L.FEATURE_BAGSKIN_NAME,
            description = L.FEATURE_BAGSKIN_DESC,
            default = false,
            keywords = { "背包", "皮肤", "外观", "bag", "skin", "style" },
            options = {
                {
                    key = "skinBackgroundTone",
                    type = "slider",
                    default = 12,
                    min = 0,
                    max = 100,
                    step = 1,
                    name = L.WM_INV_OPT_SKIN_BG_TONE,
                    description = L.WM_INV_OPT_SKIN_BG_TONE_DESC,
                    formatter = Percent,
                },
                {
                    key = "skinBackgroundAlpha",
                    type = "slider",
                    default = 85,
                    min = 0,
                    max = 100,
                    step = 5,
                    name = L.WM_INV_OPT_SKIN_BG_ALPHA,
                    description = L.WM_INV_OPT_SKIN_BG_ALPHA_DESC,
                    formatter = Percent,
                },
                {
                    key = "skinBorderTone",
                    type = "slider",
                    default = 45,
                    min = 0,
                    max = 100,
                    step = 1,
                    name = L.WM_INV_OPT_SKIN_BORDER_TONE,
                    description = L.WM_INV_OPT_SKIN_BORDER_TONE_DESC,
                    formatter = Percent,
                },
                {
                    key = "skinBorderAlpha",
                    type = "slider",
                    default = 70,
                    min = 0,
                    max = 100,
                    step = 5,
                    name = L.WM_INV_OPT_SKIN_BORDER_ALPHA,
                    description = L.WM_INV_OPT_SKIN_BORDER_ALPHA_DESC,
                    formatter = Percent,
                },
                {
                    key = "skinItemBackground",
                    type = "boolean",
                    default = true,
                    name = L.WM_INV_OPT_SKIN_ITEM_BG,
                    description = L.WM_INV_OPT_SKIN_ITEM_BG_DESC,
                },
                {
                    key = "skinQuantitySize",
                    type = "slider",
                    default = 12,
                    min = 8,
                    max = 20,
                    step = 1,
                    name = L.WM_INV_OPT_SKIN_QTY_SIZE,
                    description = L.WM_INV_OPT_SKIN_QTY_SIZE_DESC,
                    formatter = QuantitySize,
                },
                {
                    key = "skinQuantityQualityColor",
                    type = "boolean",
                    default = false,
                    name = L.WM_INV_OPT_SKIN_QTY_QUALITY,
                    description = L.WM_INV_OPT_SKIN_QTY_QUALITY_DESC,
                },
            },
            activate = function()
                if ns.BagSkin then
                    ns.BagSkin:Apply()
                end
            end,
            deactivate = function()
                if ns.BagSkin then
                    ns.BagSkin:Apply()
                end
            end,
            applyOption = function()
                if ns.BagSkin then
                    ns.BagSkin:Apply()
                end
            end,
        },
    },
    controls = {
        { type = "header", name = L.WM_INV_SETTINGS_TRANSFER },
        {
            type = "button",
            key = "inventory.action.transferToBank",
            name = L.WM_INV_TRANSFER_TO_BANK,
            label = L.WM_INV_TRANSFER_TO_BANK,
            description = L.WM_INV_TRANSFER_TO_BANK_DESC,
            onClick = TransferAction("tobank"),
        },
        {
            type = "button",
            key = "inventory.action.transferFromBank",
            name = L.WM_INV_TRANSFER_FROM_BANK,
            label = L.WM_INV_TRANSFER_FROM_BANK,
            description = L.WM_INV_TRANSFER_FROM_BANK_DESC,
            onClick = TransferAction("frombank"),
        },
        {
            type = "button",
            key = "inventory.action.transferToWarband",
            name = L.WM_INV_TRANSFER_TO_WARBAND,
            label = L.WM_INV_TRANSFER_TO_WARBAND,
            description = L.WM_INV_TRANSFER_TO_WARBAND_DESC,
            onClick = TransferAction("towarband"),
        },
        {
            type = "button",
            key = "inventory.action.transferFromWarband",
            name = L.WM_INV_TRANSFER_FROM_WARBAND,
            label = L.WM_INV_TRANSFER_FROM_WARBAND,
            description = L.WM_INV_TRANSFER_FROM_WARBAND_DESC,
            onClick = TransferAction("fromwarband"),
        },
        {
            type = "button",
            key = "inventory.action.transferToGuild",
            name = L.WM_INV_TRANSFER_TO_GUILD,
            label = L.WM_INV_TRANSFER_TO_GUILD,
            description = L.WM_INV_TRANSFER_TO_GUILD_DESC,
            onClick = TransferAction("toguild"),
        },
        {
            type = "button",
            key = "inventory.action.transferFromGuild",
            name = L.WM_INV_TRANSFER_FROM_GUILD,
            label = L.WM_INV_TRANSFER_FROM_GUILD,
            description = L.WM_INV_TRANSFER_FROM_GUILD_DESC,
            onClick = TransferAction("fromguild"),
        },
        { type = "header", name = L.WM_INV_SETTINGS_SORT },
        {
            type = "button",
            key = "inventory.action.sortBags",
            name = L.WM_INV_SORT_BAGS,
            label = L.WM_INV_SORT_BAGS,
            description = L.WM_INV_SORT_BAGS_DESC,
            onClick = function()
                RunSort("bags")
            end,
        },
        {
            type = "button",
            key = "inventory.action.sortBank",
            name = L.WM_INV_SORT_BANK,
            label = L.WM_INV_SORT_BANK,
            description = L.WM_INV_SORT_BANK_DESC,
            onClick = function()
                RunSort("bank")
            end,
        },
        {
            type = "button",
            key = "inventory.action.sortWarband",
            name = L.WM_INV_SORT_WARBAND,
            label = L.WM_INV_SORT_WARBAND,
            description = L.WM_INV_SORT_WARBAND_DESC,
            onClick = function()
                RunSort("warband")
            end,
        },
    },
    commands = {
        {
            id = "inventory",
            aliases = { "inv", "bags" },
            usage = L.WM_INV_COMMAND_USAGE,
            help = L.WM_INV_COMMAND_HELP,
            run = RunCommand,
        },
    },
    OnEnable = function(module)
        if ns.InventoryRuntime then
            ns.InventoryRuntime:Enable(module)
        end
        if ns.BagSkin then
            pcall(ns.BagSkin.Apply, ns.BagSkin)
        end
    end,
    OnDisable = function(module)
        if ns.InventoryRuntime then
            ns.InventoryRuntime:Disable(module)
        end
    end,
}

local ok, err = API:DefineModule(manifest)
if not ok then
    if API.LogError then
        API:LogError("inventory", tostring(err))
    end
end
