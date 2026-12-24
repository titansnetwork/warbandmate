local addonName, ns = ...

local mailAssistState = {
    ctx = nil,
    attachedCtx = nil,
    editBox = nil,
    popup = nil,
    rows = {},
    suggestions = {},
    selected = 1,
    visible = false,
    suppress = false,
}

local function GetRosterService()
    local api = _G.WarbandMateAPI
    if type(api) ~= "table" or type(api.GetService) ~= "function" then
        return nil
    end
    local ok, service = pcall(api.GetService, api, "roster")
    if ok and type(service) == "table" then
        return service
    end
    return nil
end

local function TrimText(value)
    if type(value) ~= "string" then
        return ""
    end
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function RealmKey(value)
    if type(value) ~= "string" then
        return ""
    end
    return string.lower((value:gsub("^%s+", ""):gsub("%s+$", "")
        :gsub("%s+", ""):gsub("'", ""):gsub("-", "")))
end

local function CurrentMailRealm()
    local api = _G.WarbandMateAPI
    if type(api) == "table" and type(api.GetCurrentCharacter) == "function" then
        local ok, char = pcall(api.GetCurrentCharacter, api)
        if ok and type(char) == "table" and type(char.realm) == "string"
            and char.realm ~= "" then
            return char.realm
        end
    end
    if type(UnitFullName) == "function" then
        local ok, _, realm = pcall(UnitFullName, "player")
        if ok and type(realm) == "string" and realm ~= "" then
            return realm
        end
    end
    if type(GetRealmName) == "function" then
        local ok, realm = pcall(GetRealmName)
        if ok and type(realm) == "string" and realm ~= "" then
            return realm
        end
    end
    return ""
end

local function GetMailEditBox()
    local box = rawget(_G, "SendMailNameEditBox")
    if box then
        return box
    end
    local frame = rawget(_G, "SendMailFrame")
    if type(frame) == "table" then
        box = rawget(frame, "SendMailNameEditBox")
        if box then
            return box
        end
    end
    return nil
end

local function MailAssistActive()
    local ctx = mailAssistState.ctx
    return ctx ~= nil and type(ctx.IsActive) == "function" and ctx:IsActive()
end

local function HideMailPopup()
    mailAssistState.visible = false
    mailAssistState.selected = 1
    mailAssistState.suggestions = {}
    if mailAssistState.popup then
        mailAssistState.popup:Hide()
    end
end

local function ApplyMailSuggestion(editBox, name)
    if not editBox or type(name) ~= "string" or name == "" then
        return
    end
    mailAssistState.suppress = true
    if type(editBox.SetText) == "function" then
        pcall(editBox.SetText, editBox, name)
    end
    mailAssistState.suppress = false
    if type(editBox.HighlightText) == "function" then
        pcall(editBox.HighlightText, editBox, 0, 0)
    end
    if type(editBox.SetCursorPosition) == "function" then
        pcall(editBox.SetCursorPosition, editBox, #name + 1)
    end
    HideMailPopup()
end

local function EnsureMailPopup(editBox)
    if mailAssistState.popup then
        return mailAssistState.popup
    end
    local UI = ns.UI
    if not UI or type(UI.CreatePanel) ~= "function" then
        return nil
    end
    local width = math.max(220, math.min(340, tonumber(editBox:GetWidth()) or 240))
    local popup = UI:CreatePanel(_G.UIParent, {
        variant = "panel",
        width = width,
        height = 28,
    })
    if popup.SetFrameStrata then
        pcall(popup.SetFrameStrata, popup, "DIALOG")
    end
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", 0, -2)
    popup:Hide()
    mailAssistState.popup = popup
    return popup
end

local function EnsureMailSuggestionRow(popup, index, width)
    local UI = ns.UI
    if not UI or type(UI.CreateButton) ~= "function" then
        return nil
    end
    local row = mailAssistState.rows[index]
    if row then
        return row
    end
    row = UI:CreateButton(popup, {
        width = math.max(80, width - 8),
        height = 22,
        x = 4,
        y = -4 - (index - 1) * 24,
        variant = "link",
        text = "",
        onClick = function()
            local suggestion = mailAssistState.suggestions[index]
            if suggestion and MailAssistActive() then
                mailAssistState.selected = index
                ApplyMailSuggestion(mailAssistState.editBox, suggestion.name)
            end
        end,
    })
    if row.label and type(row.label.SetJustifyH) == "function" then
        pcall(row.label.SetJustifyH, row.label, "LEFT")
    end
    mailAssistState.rows[index] = row
    return row
end

local function RenderMailPopup(editBox, suggestions)
    local popup = EnsureMailPopup(editBox)
    if not popup then
        return
    end
    local width = math.max(220, math.min(340, tonumber(editBox:GetWidth()) or 240))
    popup:SetWidth(width)
    popup:SetHeight(8 + #suggestions * 24)
    for index = 1, #suggestions do
        local row = EnsureMailSuggestionRow(popup, index, width)
        if row then
            row:SetWidth(math.max(80, width - 8))
            row:SetLabel(suggestions[index].name)
            row:SetSelected(index == mailAssistState.selected)
            row:Show()
        end
    end
    for index = #suggestions + 1, #mailAssistState.rows do
        mailAssistState.rows[index]:Hide()
    end
    popup:Show()
    mailAssistState.visible = true
end

local function UpdateMailSuggestions(editBox)
    if not MailAssistActive() or mailAssistState.suppress then
        return
    end
    local query = type(editBox.GetText) == "function" and editBox:GetText() or ""
    query = TrimText(query)
    if query == "" then
        HideMailPopup()
        return
    end
    local roster = GetRosterService()
    if not roster or type(roster.GetEntries) ~= "function" then
        HideMailPopup()
        return
    end
    local ok, entries = pcall(roster.GetEntries, roster)
    if not ok or type(entries) ~= "table" then
        HideMailPopup()
        return
    end
    local queryLower = string.lower(query)
    local currentRealm = RealmKey(CurrentMailRealm())
    local seen = {}
    local candidates = {}
    for _, entry in ipairs(entries) do
        if type(entry) == "table" then
            local name = TrimText(entry.name)
            local realmKey = RealmKey(entry.realm)
            if name ~= "" and (currentRealm == "" or realmKey == currentRealm) then
                local lower = string.lower(name)
                local position = lower:find(queryLower, 1, true)
                if position and not seen[lower] then
                    seen[lower] = true
                    candidates[#candidates + 1] = {
                        name = name,
                        lower = lower,
                        prefix = position == 1 and 0 or 1,
                    }
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        if a.prefix ~= b.prefix then
            return a.prefix < b.prefix
        end
        return a.lower < b.lower
    end)
    if #candidates == 1 and candidates[1].lower == queryLower then
        HideMailPopup()
        return
    end
    local suggestions = {}
    for index = 1, math.min(#candidates, 8) do
        suggestions[index] = candidates[index]
    end
    if #suggestions == 0 then
        HideMailPopup()
        return
    end
    mailAssistState.editBox = editBox
    mailAssistState.suggestions = suggestions
    mailAssistState.selected = 1
    RenderMailPopup(editBox, suggestions)
end

local function OnMailRecipientKeyDown(editBox, key)
    if not MailAssistActive() or not mailAssistState.visible then
        return
    end
    local suggestions = mailAssistState.suggestions
    local count = #suggestions
    if count == 0 then
        return
    end
    if key == "DOWN" then
        mailAssistState.selected = mailAssistState.selected % count + 1
        RenderMailPopup(editBox, suggestions)
    elseif key == "UP" then
        mailAssistState.selected = mailAssistState.selected > 1
            and mailAssistState.selected - 1 or count
        RenderMailPopup(editBox, suggestions)
    elseif key == "TAB" or key == "ENTER" then
        local suggestion = suggestions[mailAssistState.selected]
        if suggestion then
            ApplyMailSuggestion(editBox, suggestion.name)
        end
    end
end

local function AttachMailAssist(ctx)
    local editBox = GetMailEditBox()
    if not editBox then
        return false
    end
    if mailAssistState.editBox == editBox and mailAssistState.attachedCtx == ctx then
        return true
    end
    mailAssistState.editBox = editBox
    mailAssistState.attachedCtx = ctx
    ctx:HookScript(editBox, "OnTextChanged", function(self)
        UpdateMailSuggestions(self)
    end)
    ctx:HookScript(editBox, "OnKeyDown", function(self, key)
        OnMailRecipientKeyDown(self, key)
    end)
    ctx:HookScript(editBox, "OnEditFocusLost", function(self)
        if not MailAssistActive() then
            return
        end
        local activeCtx = mailAssistState.ctx
        if activeCtx and type(activeCtx.NewTimer) == "function" then
            activeCtx:NewTimer(0.12, function()
                if not MailAssistActive() then
                    return
                end
                local focused = false
                if type(self.HasFocus) == "function" then
                    local ok, value = pcall(self.HasFocus, self)
                    focused = ok and value == true
                end
                if not focused then
                    HideMailPopup()
                end
            end)
        end
    end)
    ctx:HookScript(editBox, "OnHide", function()
        HideMailPopup()
    end)
    return true
end

WarbandMateAPI:DefineModule({
    id = "autointeraction",
    api = 1,
    title = ns.T("Auto Interaction", "自动交互"),
    description = ns.T("Automatic confirmations for summons, resurrections, PvP release and party invites, plus optional mail recipient suggestions.",
        "召唤、复活、PvP 释放与队伍邀请的自动确认，以及可选的邮件收件人补全。"),
    category = "interface",
    order = 65,
    keywords = { "auto", "interaction", "summon", "resurrect", "invite", "release", "confirm",
        "mail", "recipient", "autocomplete", "自动", "交互", "召唤", "复活", "邀请", "释放", "确认",
        "邮件", "收件人", "补全" },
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
            id = "auto.mailRecipients",
            group = ns.T("Mail", "邮件"),
            order = 35,
            name = ns.T("Mail Recipient Suggestions", "邮件收件人补全"),
            description = ns.T(
                "Suggest warband character names from the current realm while typing a mail recipient. Click a suggestion or press Tab/Enter to complete it.",
                "输入邮件收件人时，根据当前服务器的战团角色名显示补全建议；可点击建议或按 Tab/Enter 补全。"),
            default = false,
            keywords = {
                "mail", "recipient", "autocomplete", "suggest", "warband", "character",
                "邮件", "收件人", "补全", "自动完成", "战团", "角色",
            },
            activate = function(ctx)
                mailAssistState.ctx = ctx
                AttachMailAssist(ctx)
                ctx:RegisterEvent("ADDON_LOADED", function(_, loadedAddon)
                    if loadedAddon == nil or loadedAddon == "Blizzard_MailFrame"
                        or loadedAddon == "Blizzard_Mail" then
                        AttachMailAssist(ctx)
                    end
                end)
                ctx:RegisterEvent("MAIL_SHOW", function()
                    AttachMailAssist(ctx)
                end)
                ctx:RegisterEvent("MAIL_CLOSED", function()
                    HideMailPopup()
                end)
                ctx:RegisterEvent("MAIL_SEND_SUCCESS", function()
                    HideMailPopup()
                end)
                if type(ctx.AddCleanup) == "function" then
                    ctx:AddCleanup(function()
                        if mailAssistState.ctx == ctx then
                            mailAssistState.ctx = nil
                        end
                        HideMailPopup()
                    end)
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
