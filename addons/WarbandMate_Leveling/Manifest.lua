local addonName, ns = ...
local L = ns.L
local Views = ns.Views
local Features = ns.Features

-- One-time migration: the old HUD feature was opt-in (default false). Enable it
-- once so characters below max level get the floating bar automatically; an
-- explicit later disable is preserved because the migration marker is saved.
local function MigrateLegacyHudDefault(module)
    local settings = module and module.settings
    if type(settings) ~= "table" then
        return
    end
    if type(settings.migrations) ~= "table" then
        settings.migrations = {}
    end
    if settings.migrations.hudAutoDefault then
        return
    end
    settings.migrations.hudAutoDefault = true
    if type(settings.enabled) ~= "table" then
        settings.enabled = {}
    end
    if settings.enabled["leveling.hud"] == false then
        settings.enabled["leveling.hud"] = true
    end
end

local manifest = {
    id = "leveling",
    api = 1,
    addon = addonName,
    title = L.WM_LVL_TITLE,
    description = L.WM_LVL_DESC,
    category = "character",
    order = 60,
    keywords = { "升级", "leveling", "level", "xp", "experience", "history" },
    savedVariable = "WarbandMate_LevelingDB",
    hasSettings = true,
    OnEnable = MigrateLegacyHudDefault,
    views = {
        {
            id = "leveling.plan",
            title = L.WM_LVL_VIEW_PLAN,
            keywords = { "升级规划", "plan", "progress", "xp" },
            create = Views.CreatePlan,
            refresh = Views.RefreshPlan,
        },
        {
            id = "leveling.history",
            title = L.WM_LVL_VIEW_HISTORY,
            keywords = { "升级履历", "history", "level up" },
            create = Views.CreateHistory,
            refresh = Views.RefreshHistory,
        },
    },
    features = {
        {
            id = "leveling.track",
            name = L.WM_LVL_FEATURE_TRACK,
            description = L.WM_LVL_FEATURE_TRACK_DESC,
            default = true,
            order = 10,
            keywords = { "升级", "track", "progress", "xp" },
            activate = Features.ActivateTracking,
        },
        {
            id = "leveling.autoShout",
            name = L.WM_LVL_FEATURE_SHOUT,
            description = L.WM_LVL_FEATURE_SHOUT_DESC,
            default = false,
            order = 20,
            keywords = { "喊话", "shout", "yell", "level up" },
            options = {
                {
                    key = "message",
                    type = "input",
                    default = L.WM_LVL_SHOUT_DEFAULT,
                    name = L.WM_LVL_SHOUT_OPTION,
                    description = L.WM_LVL_SHOUT_OPTION_DESC,
                },
            },
            activate = Features.ActivateAutoShout,
        },
        {
            id = "leveling.hud",
            name = L.WM_LVL_FEATURE_HUD,
            description = L.WM_LVL_FEATURE_HUD_DESC,
            default = true,
            order = 15,
            keywords = { "升级", "leveling", "hud", "panel", "float", "xp", "xpbar", "经验条", "任务", "双倍", "面板" },
            options = {
                {
                    key = "showLevel",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_LEVEL,
                    description = L.WM_LVL_HUD_OPT_SHOW_LEVEL_DESC,
                },
                {
                    key = "showXp",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_XP,
                    description = L.WM_LVL_HUD_OPT_SHOW_XP_DESC,
                },
                {
                    key = "showCompleted",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_COMPLETED,
                    description = L.WM_LVL_HUD_OPT_SHOW_COMPLETED_DESC,
                },
                {
                    key = "showPending",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_PENDING,
                    description = L.WM_LVL_HUD_OPT_SHOW_PENDING_DESC,
                },
                {
                    key = "showRested",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_RESTED,
                    description = L.WM_LVL_HUD_OPT_SHOW_RESTED_DESC,
                },
                {
                    key = "showRate",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_SHOW_RATE,
                    description = L.WM_LVL_HUD_OPT_SHOW_RATE_DESC,
                },
                {
                    key = "allowMove",
                    type = "boolean",
                    default = true,
                    name = L.WM_LVL_HUD_OPT_ALLOW_MOVE,
                    description = L.WM_LVL_HUD_OPT_ALLOW_MOVE_DESC,
                },
                {
                    key = "moveModifier",
                    type = "select",
                    default = "shift",
                    name = L.WM_LVL_HUD_OPT_MOVE_MODIFIER,
                    description = L.WM_LVL_HUD_OPT_MOVE_MODIFIER_DESC,
                    choices = {
                        { value = "shift", label = L.WM_LVL_MOD_SHIFT },
                        { value = "ctrl", label = L.WM_LVL_MOD_CTRL },
                        { value = "alt", label = L.WM_LVL_MOD_ALT },
                    },
                },
            },
            activate = Features.ActivateHUD,
        },
        {
            id = "leveling.screenshot",
            name = L.WM_LVL_FEATURE_SHOT,
            description = L.WM_LVL_FEATURE_SHOT_DESC,
            default = false,
            order = 30,
            keywords = { "截图", "screenshot", "level up" },
            activate = Features.ActivateScreenshot,
        },
    },
}

local ok, err = WarbandMateAPI:DefineModule(manifest)
if not ok and WarbandMateAPI and WarbandMateAPI.Print then
    WarbandMateAPI:Print("WarbandMate_Leveling: " .. tostring(err))
end
