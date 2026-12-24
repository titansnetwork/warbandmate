local addonName, ns = ...
local L = ns.L
local Dungeon = ns.Dungeon
local Views = ns.Views
local Delves = ns.Delves
local DelvesView = ns.DelvesView

local manifest = {
    id = "dungeon",
    api = 1,
    addon = addonName,
    title = L.WM_DG_TITLE,
    description = L.WM_DG_DESC,
    category = "adventure",
    order = 10,
    keywords = { "地下城", "团队副本", "地下堡", "副本", "路线", "导航", "CD", "锁定", "战利品", "首领", "难度", "丰裕", "宝匣钥匙", "同伴", "宏伟宝库", "dungeon", "raid", "delve", "bountiful", "companion", "vault", "route", "instance", "boss", "lockout", "loot", "difficulty" },
    savedVariable = "WarbandMate_DungeonDB",
    hasSettings = true,
    commands = {
        {
            id = "dungeon",
            usage = "/wbm dungeon [diff [next|prev]|reset]",
            help = L.WM_DG_CMD_HELP,
            run = function(rest)
                if ns.Toolbar and type(ns.Toolbar.HandleCommand) == "function" then
                    return ns.Toolbar.HandleCommand(rest)
                end
                if ns.UI and type(ns.UI.OpenTab) == "function" then
                    ns.UI:OpenTab("dungeon")
                end
            end,
        },
    },
    views = {
        {
            id = "dungeon.catalog",
            title = L.WM_DG_VIEW_CATALOG,
            keywords = { "副本列表", "副本总览", "地下城", "团队副本", "资料片", "dungeon list", "instances", "raids", "expansion" },
            create = Views.CreateCatalog,
            refresh = Views.RefreshCatalog,
        },
        {
            id = "dungeon.route",
            title = L.WM_DG_VIEW_ROUTE,
            keywords = { "副本详情", "CD", "锁定", "击杀", "战利品", "路线导航", "副本地图", "首领顺序", "route map", "boss order", "navigation", "lockout", "difficulty", "loot" },
            create = Views.CreateRoute,
            refresh = Views.RefreshRoute,
        },
        {
            id = "dungeon.navigation",
            title = L.WM_DG_VIEW_NAVIGATION,
            keywords = { "导航规划", "世界地图导航", "路线规划", "自定义坐标", "传送点", "导航", "navigation planner", "world map navigation", "route planner", "custom coordinates", "waypoint" },
            create = Views.CreateNavigation,
            refresh = Views.RefreshNavigation,
        },
        {
            id = "dungeon.loot",
            hidden = true,
            title = L.WM_DG_VIEW_LOOT,
            keywords = { "战利品与幻化", "战利品", "刷幻化", "未收集", "来源", "首领战利品", "副本战利品", "loot", "transmog", "drops", "item", "sources", "collection" },
            create = Views.CreateLoot,
            refresh = Views.RefreshLoot,
        },
        {
            id = "dungeon.progress",
            title = L.WM_DG_VIEW_PROGRESS,
            keywords = { "进度", "统计", "成就", "声望", "锁定", "角色", "货币", "周常", "SavedInstances", "progress", "stats", "achievements", "reputation", "lockout", "lockouts", "currencies", "weekly" },
            create = Views.CreateProgress,
            refresh = Views.RefreshProgress,
        },
        {
            id = "dungeon.delves",
            title = L.WM_DG_VIEW_DELVES,
            keywords = { "地下堡", "列表", "丰裕", "宝匣钥匙", "同伴", "宏伟宝库", "delve", "delves", "bountiful", "companion", "vault", "list" },
            create = DelvesView.Create,
            refresh = DelvesView.Refresh,
        },
    },
    features = {
        {
            id = "dungeon.mapControls",
            name = L.WM_DG_FEATURE_MAP_CONTROLS,
            description = L.WM_DG_FEATURE_MAP_CONTROLS_DESC,
            default = true,
            order = 4,
            keywords = { "地图设置", "地图显示", "设置按钮", "过滤菜单", "map settings", "map display", "filter menu", "gear" },
            activate = function(ctx)
                Views.ActivateMapControls(ctx)
            end,
            deactivate = function(ctx)
                Views.DeactivateMapControls(ctx)
            end,
        },
        {
            id = "dungeon.worldMap",
            name = L.WM_DG_FEATURE_WORLD_MAP,
            description = L.WM_DG_FEATURE_WORLD_MAP_DESC,
            default = false,
            order = 5,
            keywords = { "世界地图", "大地图", "副本入口", "入口", "标记", "world map", "entrance", "marker", "dungeon" },
            activate = function(ctx)
                Views.ActivateWorldMapPins(ctx)
            end,
            deactivate = function(ctx)
                Views.DeactivateWorldMapPins(ctx)
            end,
        },
        {
            id = "dungeon.navigation",
            name = L.WM_DG_FEATURE_NAVIGATION,
            description = L.WM_DG_FEATURE_NAVIGATION_DESC,
            default = false,
            order = 7,
            keywords = { "导航", "导航规划", "世界地图", "路线", "路径点", "小地图", "navigation", "planner", "world map", "route", "waypoint", "minimap" },
            options = {
                {
                    key = "showWorldRoute",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_NAV_OPT_SHOW_WORLD_ROUTE,
                    description = L.WM_DG_NAV_OPT_SHOW_WORLD_ROUTE_DESC,
                    keywords = { "世界地图", "路线", "覆盖层", "world map", "route", "overlay" },
                },
                {
                    key = "useWaypoint",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_NAV_OPT_USE_WAYPOINT,
                    description = L.WM_DG_NAV_OPT_USE_WAYPOINT_DESC,
                    keywords = { "路径点", "小地图", "箭头", "原生", "waypoint", "minimap", "arrow", "native" },
                },
                {
                    key = "autoRecalculate",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_NAV_OPT_AUTO_RECALCULATE,
                    description = L.WM_DG_NAV_OPT_AUTO_RECALCULATE_DESC,
                    keywords = { "重新规划", "区域", "地图", "recalculate", "zone", "map" },
                },
            },
            activate = function(ctx)
                ns.Navigation:Activate(ctx)
            end,
            applyOption = function(ctx, key, value)
                ns.Navigation:OnOptionChanged(ctx, key, value)
            end,
            deactivate = function(ctx)
                ns.Navigation:Deactivate(ctx)
            end,
        },
        {
            id = "dungeon.track",
            name = L.WM_DG_FEATURE_TRACK,
            description = L.WM_DG_FEATURE_TRACK_DESC,
            default = true,
            order = 10,
            keywords = { "副本进度", "追踪", "boss", "track", "progress", "encounter" },
            options = {
                {
                    key = "autoAdvance",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_OPT_AUTO_ADVANCE,
                    description = L.WM_DG_OPT_AUTO_ADVANCE_DESC,
                    keywords = { "自动推进", "下一个", "advance", "auto", "next" },
                },
                {
                    key = "nameMatch",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_OPT_NAME_MATCH,
                    description = L.WM_DG_OPT_NAME_MATCH_DESC,
                    keywords = { "名称匹配", "boss", "match", "name" },
                },
            },
            activate = function(ctx)
                Dungeon:ActivateTracker(ctx)
            end,
            deactivate = function(ctx)
                Dungeon:DeactivateTracker(ctx)
            end,
        },
        {
            id = "dungeon.delveHelper",
            name = L.WM_DG_FEATURE_DELVE_HELPER,
            description = L.WM_DG_FEATURE_DELVE_HELPER_DESC,
            default = false,
            panel = true,
            order = 20,
            keywords = { "地下堡", "助手", "同伴", "提醒", "宝匣钥匙", "赏金", "死敌诱饵", "宏伟宝库", "delve", "helper", "hud", "companion", "reminder", "coffer", "bounty", "nemesis", "vault" },
            options = {
                {
                    key = "delveCompanion",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_OPT_DELVE_COMPANION,
                    description = L.WM_DG_OPT_DELVE_COMPANION_DESC,
                    keywords = { "同伴", "等级", "经验", "companion", "level", "experience", "xp" },
                },
                {
                    key = "delveReminders",
                    type = "boolean",
                    default = true,
                    name = L.WM_DG_OPT_DELVE_REMINDERS,
                    description = L.WM_DG_OPT_DELVE_REMINDERS_DESC,
                    keywords = { "提醒", "警告", "宝匣钥匙", "赏金", "reminder", "warning", "coffer", "bounty" },
                },
                {
                    key = "delveFastEnter",
                    type = "boolean",
                    default = false,
                    name = L.WM_DG_OPT_DELVE_FAST,
                    description = L.WM_DG_OPT_DELVE_FAST_DESC,
                    keywords = { "快刷", "层级", "入口", "speed", "tier", "entrance", "fast" },
                },
                {
                    key = "delveFastTier",
                    parent = "dungeon.delveHelper",
                    dependsOn = "delveFastEnter",
                    type = "slider",
                    default = 11,
                    min = 1,
                    max = 11,
                    step = 1,
                    name = L.WM_DG_OPT_DELVE_FAST_TIER,
                    description = L.WM_DG_OPT_DELVE_FAST_TIER_DESC,
                    keywords = { "快刷", "层级", "tier", "speed" },
                    formatter = function(value)
                        return string.format(L.WM_DG_OPT_DELVE_FAST_TIER_FMT,
                            math.floor((tonumber(value) or 11) + 0.5))
                    end,
                },
            },
            activate = function(ctx)
                Delves:ActivateHelper(ctx)
            end,
            deactivate = function(ctx)
                Delves:DeactivateHelper()
            end,
            applyOption = function(ctx, key, value)
                Delves:OnOptionChanged()
            end,
        },
    },
    controls = {
        {
            type = "boolean",
            key = "dungeon.showToolbar",
            name = L.WM_DG_SETTING_TOOLBAR,
            description = L.WM_DG_SETTING_TOOLBAR_DESC,
            default = true,
            keywords = { "toolbar", "difficulty", "reset", "工具条", "难度", "重置" },
        },
        {
            type = "boolean",
            key = "dungeon.tracker.showExpired",
            parent = "dungeon.track",
            name = L.WM_DG_SETTING_SHOW_EXPIRED,
            description = L.WM_DG_SETTING_SHOW_EXPIRED_DESC,
            default = false,
            keywords = { "expired", "lockout", "tracker", "过期", "锁定", "追踪" },
        },
        {
            type = "boolean",
            key = "dungeon.tracker.showBonusRolls",
            parent = "dungeon.track",
            name = L.WM_DG_SETTING_SHOW_BONUS_ROLLS,
            description = L.WM_DG_SETTING_SHOW_BONUS_ROLLS_DESC,
            default = false,
            keywords = { "bonus", "roll", "extra loot", "额外拾取", "骰子" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.dungeons",
            parent = "dungeon.worldMap",
            name = L.WM_DG_SETTING_MAP_DUNGEONS,
            description = L.WM_DG_SETTING_MAP_DUNGEONS_DESC,
            default = true,
            keywords = { "map", "dungeon", "entrance", "pin", "地图", "副本入口", "标记" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.raids",
            parent = "dungeon.worldMap",
            name = L.WM_DG_SETTING_MAP_RAIDS,
            description = L.WM_DG_SETTING_MAP_RAIDS_DESC,
            default = true,
            keywords = { "map", "raid", "entrance", "pin", "地图", "团队副本入口", "标记" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.delves",
            parent = "dungeon.worldMap",
            name = L.WM_DG_SETTING_MAP_DELVES,
            description = L.WM_DG_SETTING_MAP_DELVES_DESC,
            default = true,
            keywords = { "map", "delve", "entrance", "pin", "地图", "地下堡入口", "标记" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.bountifulOnly",
            parent = "dungeon.worldMap",
            dependsOn = "dungeon.mapPins.delves",
            name = L.WM_DG_SETTING_MAP_BOUNTIFUL,
            description = L.WM_DG_SETTING_MAP_BOUNTIFUL_DESC,
            default = false,
            keywords = { "map", "delve", "bountiful", "pin", "地图", "地下堡", "丰裕", "标记" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.bosses",
            parent = "dungeon.worldMap",
            name = L.WM_DG_SETTING_MAP_BOSSES,
            description = L.WM_DG_SETTING_MAP_BOSSES_DESC,
            default = true,
            keywords = { "map", "boss", "floor", "pin", "route", "地图", "副本楼层", "首领", "图钉" },
        },
        {
            type = "boolean",
            key = "dungeon.mapPins.route",
            parent = "dungeon.worldMap",
            name = L.WM_DG_SETTING_MAP_ROUTE,
            description = L.WM_DG_SETTING_MAP_ROUTE_DESC,
            default = true,
            keywords = { "map", "route", "overlay", "line", "地图", "路线", "导航" },
        },
        {
            type = "boolean",
            key = "dungeon.routeMap.pins",
            name = L.WM_DG_SETTING_ROUTE_PINS,
            description = L.WM_DG_SETTING_ROUTE_PINS_DESC,
            default = true,
            keywords = { "route map", "boss", "pin", "副本地图", "首领", "图钉" },
        },
        {
            type = "boolean",
            key = "dungeon.routeMap.numbers",
            name = L.WM_DG_SETTING_ROUTE_NUMBERS,
            description = L.WM_DG_SETTING_ROUTE_NUMBERS_DESC,
            default = true,
            keywords = { "route map", "boss", "number", "副本地图", "首领", "编号" },
        },
        {
            type = "boolean",
            key = "dungeon.routeMap.route",
            name = L.WM_DG_SETTING_ROUTE_ROUTE,
            description = L.WM_DG_SETTING_ROUTE_ROUTE_DESC,
            default = true,
            keywords = { "route map", "route", "line", "副本地图", "路线" },
        },
        {
            type = "boolean",
            key = "dungeon.routeMap.animation",
            name = L.WM_DG_SETTING_ROUTE_ANIMATION,
            description = L.WM_DG_SETTING_ROUTE_ANIMATION_DESC,
            default = true,
            keywords = { "route map", "animation", "navigation arrow", "副本地图", "路线动画" },
        },
    },
    OnSettingsChanged = function(module, feature, key, value)
        if Views and type(Views.RefreshWorldMapPins) == "function" then
            pcall(Views.RefreshWorldMapPins)
        end
        if feature and feature.id == "dungeon.navigation" and ns.Navigation then
            pcall(ns.Navigation.OnOptionChanged, ns.Navigation, module, key, value)
        end
    end,
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and type(WarbandMateAPI.Print) == "function" then
    WarbandMateAPI:Print("WarbandMate_Dungeon: " .. tostring(err))
end
Dungeon:RegisterService()
