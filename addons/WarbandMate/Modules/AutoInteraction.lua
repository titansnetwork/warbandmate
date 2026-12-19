local addonName, ns = ...

WarbandMateAPI:DefineModule({
    id = "autointeraction",
    api = 1,
    title = ns.T("Auto Interaction", "自动交互"),
    description = ns.T("Automatic confirmations for summons, resurrections, PvP release and party invites.", "召唤、复活、PvP 释放与队伍邀请的自动确认设置。"),
    category = "gameplay",
    group = "autointeraction",
    order = 30,
    keywords = { "auto", "interaction", "summon", "resurrect", "invite", "release", "confirm", "自动", "交互", "召唤", "复活", "邀请", "释放", "确认" },
    owns = {},
    features = {
        {
            id = "auto.summon",
            group = ns.T("Interaction", "交互"),
            order = 10,
            name = ns.T("Accept Summons", "自动接受召唤"),
            description = ns.T("Automatically accept summon requests while not in combat.", "不在战斗中时自动接受召唤请求。"),
            default = false,
            keywords = { "summon", "accept", "auto", "召唤", "接受" },
            activate = function(ctx)
                ctx:RegisterEvent("CONFIRM_SUMMON", function()
                    if ctx:IsCombat() then
                        return
                    end
                    if PlayerCanTeleport then
                        local ok, can = pcall(PlayerCanTeleport)
                        if ok and not can then
                            return
                        end
                    end
                    if C_SummonInfo and type(C_SummonInfo.ConfirmSummon) == "function" then
                        pcall(C_SummonInfo.ConfirmSummon)
                    end
                    if type(StaticPopup_Hide) == "function" then
                        pcall(StaticPopup_Hide, "CONFIRM_SUMMON")
                    end
                end)
            end,
        },
        {
            id = "auto.resurrect",
            group = ns.T("Interaction", "交互"),
            order = 20,
            name = ns.T("Accept Resurrections", "自动接受复活"),
            description = ns.T("Automatically accept resurrection requests while not in combat.", "不在战斗中时自动接受复活请求。"),
            default = false,
            keywords = { "resurrect", "accept", "auto", "复活", "接受" },
            options = {
                {
                    key = "skipCombat",
                    type = "boolean",
                    default = true,
                    name = ns.T("Skip combat resurrections", "跳过战斗中的复活"),
                    description = ns.T("Do not auto-accept if the player offering resurrection is in combat.", "提供复活的玩家处于战斗状态时不自动接受。"),
                },
                {
                    key = "skipAfterlife",
                    type = "boolean",
                    default = false,
                    name = ns.T("Skip afterlife resurrections", "跳过灵魂状态的复活"),
                    description = ns.T("Do not auto-accept if the player offering resurrection is dead.", "提供复活的玩家死亡时不自动接受。"),
                },
            },
            activate = function(ctx)
                ctx:RegisterEvent("RESURRECT_REQUEST", function(_, unit)
                    if ctx:IsCombat() then
                        return
                    end
                    if ctx:GetOption("skipCombat") and unit and UnitAffectingCombat then
                        local ok, inCombat = pcall(UnitAffectingCombat, unit)
                        if ok and inCombat then
                            return
                        end
                    end
                    if ctx:GetOption("skipAfterlife") and unit and UnitIsDead then
                        local ok, dead = pcall(UnitIsDead, unit)
                        if ok and dead then
                            return
                        end
                    end
                    if type(AcceptResurrect) == "function" then
                        pcall(AcceptResurrect)
                    elseif _G.StaticPopup_Visible and _G.StaticPopup_OnClick then
                        local popup = _G.StaticPopup_Visible("RESURRECT")
                        if popup then
                            pcall(_G.StaticPopup_OnClick, popup, 1)
                        end
                    end
                    if type(StaticPopup_Hide) == "function" then
                        pcall(StaticPopup_Hide, "RESURRECT")
                        pcall(StaticPopup_Hide, "RESURRECT_NO_TIMER")
                    end
                end)
            end,
        },
        {
            id = "auto.releasePvP",
            group = ns.T("Interaction", "交互"),
            order = 25,
            name = ns.T("Auto Release in PvP", "PvP 自动释放灵魂"),
            description = ns.T("Release your spirit automatically when you die inside a PvP battleground. Hold Shift to cancel.", "在 PvP 战场中死亡时自动释放灵魂；按住 Shift 可取消。"),
            default = false,
            keywords = { "release", "pvp", "spirit", "死亡", "释放", "灵魂", "战场" },
            activate = function(ctx)
                local function HasSelfResurrectOption()
                    if not (C_DeathInfo and type(C_DeathInfo.GetSelfResurrectOptions) == "function") then
                        return false
                    end
                    local ok, options = pcall(C_DeathInfo.GetSelfResurrectOptions)
                    return ok and type(options) == "table" and #options > 0
                end
                local function IsPvPInstance()
                    if type(IsInInstance) ~= "function" then
                        return false
                    end
                    local ok, inInstance, instanceType = pcall(IsInInstance)
                    return ok and inInstance and instanceType == "pvp" and true or false
                end
                local function ClickDeathRelease()
                    if not ctx:IsActive() then
                        return
                    end
                    if type(IsShiftKeyDown) == "function" and IsShiftKeyDown() then
                        return
                    end
                    if not (type(UnitIsDeadOrGhost) == "function" and UnitIsDeadOrGhost("player")) then
                        return
                    end
                    if not IsPvPInstance() or HasSelfResurrectOption() then
                        return
                    end
                    local popup = type(StaticPopup_Visible) == "function" and StaticPopup_Visible("DEATH") or nil
                    if type(popup) == "string" then
                        popup = _G[popup]
                    end
                    if not popup then
                        return
                    end
                    if type(StaticPopup_OnClick) == "function" then
                        pcall(StaticPopup_OnClick, popup, 1)
                    elseif popup.Button1 and popup.Button1.Click then
                        pcall(popup.Button1.Click, popup.Button1)
                    end
                end
                ctx:RegisterEvent("PLAYER_DEAD", function()
                    ctx:NewTimer(0.5, ClickDeathRelease)
                end)
            end,
        },
        {
            id = "auto.confirm",
            group = ns.T("Interaction", "交互"),
            order = 27,
            name = ns.T("Skip Confirmation Prompts", "自动确认提示"),
            description = ns.T("Automatically confirm selected loot, merchant and mail warnings.", "自动确认所选的拾取、商人与邮件警告提示。"),
            default = false,
            keywords = { "confirm", "loot", "vendor", "mail", "确认", "拾取", "商人", "邮件" },
            options = {
                {
                    key = "lootWarnings",
                    type = "boolean",
                    default = true,
                    name = ns.T("Loot warnings", "拾取确认"),
                    description = ns.T("Skip Need/Greed warnings and Bind on Pickup confirmations.", "跳过需求/贪婪确认与拾取绑定确认。"),
                },
                {
                    key = "tradeWarnings",
                    type = "boolean",
                    default = true,
                    name = ns.T("Refund warnings", "退款确认"),
                    description = ns.T("Skip the warning when selling or mailing items that can still be refunded.", "出售或邮寄仍可退款物品时跳过警告提示。"),
                },
            },
            activate = function(ctx)
                local function OnConfirm(event, arg1, arg2)
                    if event == "CONFIRM_LOOT_ROLL" or event == "CONFIRM_DISENCHANT_ROLL" then
                        if not ctx:GetOption("lootWarnings") then
                            return
                        end
                        if type(ConfirmLootRoll) == "function" then
                            pcall(ConfirmLootRoll, arg1, arg2)
                        end
                        if type(StaticPopup_Hide) == "function" then
                            pcall(StaticPopup_Hide, "CONFIRM_LOOT_ROLL")
                            pcall(StaticPopup_Hide, "CONFIRM_DISENCHANT_ROLL")
                        end
                    elseif event == "LOOT_BIND_CONFIRM" then
                        if not ctx:GetOption("lootWarnings") then
                            return
                        end
                        if type(ConfirmLootSlot) == "function" then
                            pcall(ConfirmLootSlot, arg1, arg2)
                        end
                        if type(StaticPopup_Hide) == "function" then
                            pcall(StaticPopup_Hide, "LOOT_BIND")
                        end
                    elseif event == "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL" then
                        if not ctx:GetOption("tradeWarnings") then
                            return
                        end
                        if type(SellCursorItem) == "function" then
                            pcall(SellCursorItem)
                        end
                    elseif event == "MAIL_LOCK_SEND_ITEMS" then
                        if not ctx:GetOption("tradeWarnings") then
                            return
                        end
                        if type(RespondMailLockSendItem) == "function" then
                            pcall(RespondMailLockSendItem, arg1, true)
                        end
                    end
                end
                for _, event in ipairs({
                    "CONFIRM_LOOT_ROLL",
                    "CONFIRM_DISENCHANT_ROLL",
                    "LOOT_BIND_CONFIRM",
                    "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL",
                    "MAIL_LOCK_SEND_ITEMS",
                }) do
                    ctx:RegisterEvent(event, OnConfirm)
                end
            end,
        },
        {
            id = "auto.invite",
            group = ns.T("Interaction", "交互"),
            order = 30,
            name = ns.T("Accept Party Invites", "自动接受队伍邀请"),
            description = ns.T("Automatically accept party invites while not in combat.", "不在战斗中时自动接受队伍邀请。"),
            default = false,
            keywords = { "invite", "party", "group", "accept", "邀请", "队伍", "接受" },
            activate = function(ctx)
                ctx:RegisterEvent("PARTY_INVITE_REQUEST", function()
                    if ctx:IsCombat() then
                        return
                    end
                    if type(AcceptGroup) == "function" then
                        pcall(AcceptGroup)
                    end
                    if type(StaticPopup_Hide) == "function" then
                        pcall(StaticPopup_Hide, "PARTY_INVITE")
                        pcall(StaticPopup_Hide, "PARTY_INVITE_XREALM")
                    end
                end)
            end,
        },
    },
})
