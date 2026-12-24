local addonName, ns = ...

local L = ns.L
local Views = ns.Views
local Pins = ns.Pins
local Minimap = ns.Minimap
local Catalog = ns.Catalog
local Actions = ns.Actions

local function RefreshAll()
    if Pins and type(Pins.Refresh) == "function" then
        pcall(Pins.Refresh)
    end
    if WarbandMateAPI and type(WarbandMateAPI.RequestRefresh) == "function" then
        pcall(WarbandMateAPI.RequestRefresh, WarbandMateAPI)
    end
end

local function CategoryFeature(id, category, name, description, default, order, keywords)
    return {
        id = id,
        name = name,
        description = description,
        default = default,
        order = order,
        keywords = keywords,
        activate = function(ctx)
            Catalog:SetCategoryEnabled(category, true)
            if category == "classHalls" and ctx and type(ctx.GetOption) == "function" then
                local ok, value = pcall(ctx.GetOption, ctx, "classFilter")
                if ok then
                    Catalog:SetClassFilter(value or "current")
                end
            end
            RefreshAll()
        end,
        applyOption = function(ctx, key, value)
            if category == "classHalls" and key == "classFilter" then
                Catalog:SetClassFilter(value)
                RefreshAll()
            end
        end,
        deactivate = function(ctx)
            Catalog:SetCategoryEnabled(category, false)
            RefreshAll()
        end,
    }
end

local manifest = {
    id = "mapnotes",
    api = 1,
    addon = addonName,
    title = L.WM_MN_TITLE,
    description = L.WM_MN_DESC,
    category = "adventure",
    group = "travel",
    order = 75,
    keywords = {
        "地图笔记", "地图标记", "标记", "小地图", "副本入口", "服务设施",
        "专业训练师", "职业大厅", "传送门", "去迷雾",
        "map notes", "map notes markers", "marker", "minimap", "entrance",
        "service", "profession trainer", "class hall", "portal", "fog of war",
    },
    savedVariable = "WarbandMate_MapNotesDB",
    requires = {
        { id = "mapPins", min = 1, optional = true },
        { id = "waypoint", min = 1, optional = true },
    },
    hasSettings = true,
    commands = {
        {
            id = "mapnotes",
            usage = "/wbm mapnotes [fog]",
            help = L.WM_MN_CMD_HELP,
            run = function(rest)
                local text = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
                if text == "fog" then
                    local mapPins = WarbandMateAPI and type(WarbandMateAPI.GetService) == "function"
                        and WarbandMateAPI:GetService("mapPins") or nil
                    if mapPins and type(mapPins.ToggleFogRemoval) == "function" then
                        local enabled = mapPins:ToggleFogRemoval()
                        if WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
                            pcall(WarbandMateAPI.Print, WarbandMateAPI,
                                enabled and L.WM_MN_CMD_FOG_ON or L.WM_MN_CMD_FOG_OFF)
                        end
                    end
                    return true
                elseif text ~= "" then
                    if WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
                        pcall(WarbandMateAPI.Print, WarbandMateAPI, L.WM_MN_CMD_HELP)
                    end
                    return false
                end
                local ui = WarbandMateAPI and type(WarbandMateAPI.GetUI) == "function"
                    and WarbandMateAPI:GetUI() or nil
                if ui and type(ui.OpenTab) == "function" then
                    pcall(ui.OpenTab, ui, "mapnotes")
                    return true
                end
                return false
            end,
        },
    },
    views = {
        {
            id = "mapnotes.search",
            title = L.WM_MN_VIEW_SEARCH,
            keywords = {
                "地图笔记", "标记", "搜索", "副本入口", "服务设施", "专业训练师",
                "职业大厅", "传送门", "map notes", "markers", "search", "entrance",
                "service", "profession trainer", "class hall", "portal",
            },
            create = Views.CreateSearch,
            refresh = Views.RefreshSearch,
        },
    },
    features = {
        CategoryFeature("mapnotes.instances", "instances",
            L.WM_MN_FEATURE_INSTANCES, L.WM_MN_FEATURE_INSTANCES_DESC, true, 10,
            { "instances", "entrance", "dungeon", "raid", "delve", "副本", "入口", "地下城", "团队副本", "地下堡" }),
        CategoryFeature("mapnotes.services", "services",
            L.WM_MN_FEATURE_SERVICES, L.WM_MN_FEATURE_SERVICES_DESC, true, 20,
            { "services", "mailbox", "innkeeper", "bank", "service", "服务设施", "邮箱", "旅店", "银行" }),
        CategoryFeature("mapnotes.professions", "professions",
            L.WM_MN_FEATURE_PROFESSIONS, L.WM_MN_FEATURE_PROFESSIONS_DESC, true, 30,
            { "professions", "trainer", "profession trainer", "专业", "训练师" }),
        CategoryFeature("mapnotes.classHalls", "classHalls",
            L.WM_MN_FEATURE_CLASSHALLS, L.WM_MN_FEATURE_CLASSHALLS_DESC, true, 40,
            { "class hall", "order hall", "职业大厅" }),
        CategoryFeature("mapnotes.transport", "transport",
            L.WM_MN_FEATURE_TRANSPORT, L.WM_MN_FEATURE_TRANSPORT_DESC, true, 50,
            { "transport", "portal", "ship", "zeppelin", "交通", "传送门", "船只", "飞艇" }),
        CategoryFeature("mapnotes.other", "other",
            L.WM_MN_FEATURE_OTHER, L.WM_MN_FEATURE_OTHER_DESC, false, 60,
            { "other", "pet battle", "other markers", "其他", "其他标记" }),
        {
            id = "mapnotes.showConditional",
            name = L.WM_MN_FEATURE_CONDITIONAL,
            description = L.WM_MN_FEATURE_CONDITIONAL_DESC,
            default = false,
            order = 70,
            keywords = { "timeline", "phase", "zidormi", "时间线", "相位", "位面" },
            activate = function(ctx)
                Catalog:SetShowConditional(true)
                RefreshAll()
            end,
            deactivate = function(ctx)
                Catalog:SetShowConditional(false)
                RefreshAll()
            end,
        },
        {
            id = "mapnotes.minimap",
            name = L.WM_MN_FEATURE_MINIMAP,
            description = L.WM_MN_FEATURE_MINIMAP_DESC,
            default = false,
            order = 80,
            keywords = { "minimap", "sync", "小地图", "同步" },
            options = {
                {
                    key = "scale",
                    type = "slider",
                    default = 1,
                    min = 0.6,
                    max = 1.4,
                    step = 0.05,
                    name = L.WM_MN_OPT_MINIMAP_SCALE,
                    description = L.WM_MN_OPT_MINIMAP_SCALE_DESC,
                    keywords = { "scale", "size", "缩放", "大小" },
                    formatter = function(value)
                        return string.format("%.2f", tonumber(value) or 1)
                    end,
                },
                {
                    key = "alpha",
                    type = "slider",
                    default = 0.9,
                    min = 0.2,
                    max = 1,
                    step = 0.05,
                    name = L.WM_MN_OPT_MINIMAP_ALPHA,
                    description = L.WM_MN_OPT_MINIMAP_ALPHA_DESC,
                    keywords = { "alpha", "opacity", "透明度", "不透明度" },
                    formatter = function(value)
                        return string.format("%.2f", tonumber(value) or 0.9)
                    end,
                },
                {
                    key = "maxPins",
                    type = "slider",
                    default = 24,
                    min = 4,
                    max = 60,
                    step = 4,
                    name = L.WM_MN_OPT_MINIMAP_MAX,
                    description = L.WM_MN_OPT_MINIMAP_MAX_DESC,
                    keywords = { "max", "limit", "上限", "数量" },
                    formatter = function(value)
                        return string.format("%d", math.floor((tonumber(value) or 24) + 0.5))
                    end,
                },
            },
            activate = function(ctx)
                if Minimap and type(Minimap.Activate) == "function" then
                    Minimap:Activate(ctx)
                end
            end,
            applyOption = function(ctx, key, value)
                if Minimap and type(Minimap.ApplyOption) == "function" then
                    Minimap:ApplyOption(ctx, key, value)
                end
            end,
            deactivate = function(ctx)
                if Minimap and type(Minimap.Deactivate) == "function" then
                    Minimap:Deactivate(ctx)
                end
            end,
        },
    },
    controls = {},
}

-- The class hall filter is a feature option, not a separate control; keep the
-- option on the class hall feature itself (manifest options below are built
-- before DefineModule).
for _, feature in ipairs(manifest.features) do
    if feature.id == "mapnotes.classHalls" then
        feature.options = {
            {
                key = "classFilter",
                type = "select",
                default = "current",
                name = L.WM_MN_OPT_CLASS_FILTER,
                description = L.WM_MN_OPT_CLASS_FILTER_DESC,
                keywords = { "class hall", "filter", "职业大厅", "筛选" },
                choices = {
                    { value = "current", label = L.WM_MN_OPT_CLASS_CURRENT },
                    { value = "all", label = L.WM_MN_OPT_CLASS_ALL },
                },
            },
        }
    end
end

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
    WarbandMateAPI:Print("WarbandMate_MapNotes: " .. tostring(err))
end

if WarbandMateAPI and type(WarbandMateAPI.RegisterService) == "function" then
    pcall(WarbandMateAPI.RegisterService, WarbandMateAPI, "mapnotes", 1, {
        GetCategories = function(_, ...) return Catalog:GetCategories() end,
        GetNotesForMap = function(_, mapID, layer, options)
            return Catalog:GetVisibleNodes(mapID, layer or "map", options)
        end,
        Search = function(_, query, options) return Catalog:Search(query, options) end,
        GetNodeByKey = function(_, key) return Catalog:GetNodeByKey(key) end,
        GetNodeName = function(_, node) return Catalog:GetNodeName(node) end,
        OpenMarker = function(_, node, ctx)
            if not node then
                return false
            end
            return Actions.OpenNode(node, ctx)
        end,
        GetState = function(_, ...)
            return {
                revision = Catalog:GetRevision(),
                categories = Catalog.state.categories,
                showConditional = Catalog.state.showConditional,
                classFilter = Catalog.state.classFilter,
            }
        end,
        Refresh = function(_, ...)
            RefreshAll()
            return true
        end,
    })
end
