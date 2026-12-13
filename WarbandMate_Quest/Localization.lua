-- Localization key convention: WM_QUEST_<KEY>
local addonName, ns = ...

local locale = GetLocale()

local enUS = {
    WM_QUEST_MODULE_NAME = "Quest Automation",
    WM_QUEST_MODULE_DESC = "Automatically accept and turn in quests with conservative defaults.",
    WM_QUEST_FEATURE_GLOW = "Combat quest tracker glow",
    WM_QUEST_FEATURE_GLOW_DESC = "Adds a pulsing gold highlight around the quest tracker while you are in combat.",
    WM_QUEST_FEATURE_NAME = "Quest automation",
    WM_QUEST_FEATURE_DESC = "Accept and turn in quests automatically. Reward choices remain manual, and quests that cost money are never completed automatically.",
    WM_QUEST_OPT_ACCEPT = "Auto accept quests",
    WM_QUEST_OPT_ACCEPT_DESC = "Accept a quest as soon as its details appear. A single quest offered in a greeting window is selected automatically.",
    WM_QUEST_OPT_TURNIN = "Auto turn in quests",
    WM_QUEST_OPT_TURNIN_DESC = "Complete a quest when no reward choice is needed. Quests with more than one item reward or a gold cost are left to you.",
    WM_QUEST_OPT_GOSSIP = "Auto select single gossip options",
    WM_QUEST_OPT_GOSSIP_DESC = "Select a gossip option only when the NPC offers exactly one option and the game marks it as safe to auto-select.",
    WM_QUEST_OPT_MODIFIER = "Hold Shift for automation",
    WM_QUEST_OPT_MODIFIER_DESC = "Only run quest automation while Shift is held. Useful when you want to read quests normally.",
    WM_QUEST_OPT_SKIP_REPEATABLE = "Skip repeatable quests",
    WM_QUEST_OPT_SKIP_REPEATABLE_DESC = "Do not auto accept or turn in daily, weekly, and other repeatable quests.",
    WM_QUEST_OPT_SKIP_TRIVIAL = "Skip trivial quests",
    WM_QUEST_OPT_SKIP_TRIVIAL_DESC = "Do not auto accept or turn in low-level quests marked as trivial.",
    WM_QUEST_OPT_SKIP_ACCOUNT = "Skip account-completed quests",
    WM_QUEST_OPT_SKIP_ACCOUNT_DESC = "Do not auto accept non-repeatable quests that this account has already completed.",
    WM_QUEST_COMMAND = "Open the quest module",
}

local zhCN = {
    WM_QUEST_MODULE_NAME = "任务自动化",
    WM_QUEST_MODULE_DESC = "使用保守默认值自动接取和交付任务。",
    WM_QUEST_FEATURE_GLOW = "战斗中任务追踪发光",
    WM_QUEST_FEATURE_GLOW_DESC = "进入战斗时，在任务追踪框周围显示脉动的金色高亮。",
    WM_QUEST_FEATURE_NAME = "任务自动化",
    WM_QUEST_FEATURE_DESC = "自动接取和交付任务；需要选择奖励或支付金币的任务会留给你手动处理。",
    WM_QUEST_OPT_ACCEPT = "自动接取任务",
    WM_QUEST_OPT_ACCEPT_DESC = "任务详情一出现就自动接取；NPC 只提供一个任务时会自动选中它。",
    WM_QUEST_OPT_TURNIN = "自动交付任务",
    WM_QUEST_OPT_TURNIN_DESC = "不需要选择奖励时自动交付；有多个物品奖励或需要支付金币的任务不会自动完成。",
    WM_QUEST_OPT_GOSSIP = "自动选择单一番话选项",
    WM_QUEST_OPT_GOSSIP_DESC = "仅当 NPC 只提供一个选项，且游戏标记为可安全自动选择时才自动选择。",
    WM_QUEST_OPT_MODIFIER = "按住 Shift 才自动处理",
    WM_QUEST_OPT_MODIFIER_DESC = "只在按住 Shift 时执行任务自动化，方便平时正常阅读任务文本。",
    WM_QUEST_OPT_SKIP_REPEATABLE = "跳过可重复任务",
    WM_QUEST_OPT_SKIP_REPEATABLE_DESC = "不自动接取或交付日常、周常等可重复任务。",
    WM_QUEST_OPT_SKIP_TRIVIAL = "跳过低等级任务",
    WM_QUEST_OPT_SKIP_TRIVIAL_DESC = "不自动接取或交付标记为“低等级”的任务。",
    WM_QUEST_OPT_SKIP_ACCOUNT = "跳过账号已完成任务",
    WM_QUEST_OPT_SKIP_ACCOUNT_DESC = "不自动接取本账号已经完成过的非重复任务。",
    WM_QUEST_COMMAND = "打开任务模块",
}

ns.L = zhCN
if locale ~= "zhCN" and locale ~= "zhTW" then
    ns.L = enUS
end

setmetatable(ns.L, {
    __index = function(_, key)
        return enUS[key] or key
    end,
})
