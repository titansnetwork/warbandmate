-- Luacheck configuration for WarbandMate v2 (Retail WoW = Lua 5.1).
std = "lua51"
max_line_length = 160
unused_args = false
allow_defined_top = true
ignore = {
    "212", -- unused argument
    "213", -- unused loop variable
    "631", -- line is too long (kept as a warning target by max_line_length)
}

globals = {
    "WarbandMateDB",
    "WarbandMate_InventoryDB",
    "WarbandMate_FishingDB",
    "WarbandMate_CookingDB",
    "WarbandMate_ArchaeologyDB",
    "WarbandMate_LevelingDB",
    "WarbandMate_MacrosDB",
    "WarbandMate_TeleportDB",
    "WarbandMate_WaypointDB",
}

read_globals = {
    -- Core widgets / templates / UI globals
    "CreateFrame", "UIParent", "WorldFrame", "GameTooltip", "Minimap",
    "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "WorldMapFrame",
    "GameTooltip_SetDefaultAnchor", "GameTooltip_Hide", "GameTooltip_AddErrorLine",
    "UISpecialFrames", "SlashCmdList", "DEFAULT_CHAT_FRAME", "ChatFrame1",
    "StaticPopupDialogs", "StaticPopup_Show", "StaticPopup_Hide", "StaticPopup_Visible",
    "UIDropDownMenu_Initialize", "UIDropDownMenu_AddButton", "UIDropDownMenu_SetWidth",
    "UIDropDownMenu_SetText", "UIDropDownMenu_EnableDropDown", "UIDropDownMenu_DisableDropDown",
    "UIDropDownMenu_ToggleDropDown", "UIDropDownMenu_SetSelectedValue",
    "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_TabResize",
    "hooksecurefunc", "EasyMenu", "RAID_CLASS_COLORS", "Enum",
    -- Addon API
    "WarbandMateAPI",
    -- General Lua/WoW vendor helpers
    "GetLocale", "GetRealmName", "GetNormalizedRealmName", "GetBuildInfo", "GetTime",
    "GetServerTime", "time", "date", "GetMoneyString", "strsplit", "strjoin", "strtrim",
    "strmatch", "strfind", "strsub", "strlower", "strupper", "strlen", "strrep", "strrev",
    "tinsert", "tremove", "wipe", "CopyTable", "format", "unpack", "debugstack",
    "GetAddOnMetadata", "GetAddOnInfo", "GetNumAddOns", "IsAddOnLoaded",
    -- Unit / character
    "UnitFullName", "UnitName", "GetUnitName", "UnitExists", "UnitIsPlayer", "UnitIsFriend",
    "UnitIsEnemy", "UnitIsUnit", "UnitIsDeadOrGhost", "UnitIsConnected", "UnitAffectingCombat",
    "InCombatLockdown", "UnitLevel", "UnitClass", "UnitRace", "UnitSex", "UnitFactionGroup",
    "UnitGUID", "UnitCastingInfo", "UnitChannelInfo", "UnitAura", "UnitBuff", "UnitDebuff",
    "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitStat", "UnitArmor",
    "UnitAttackPower", "UnitRangedAttackPower", "UnitSpellHaste", "UnitCreatureType",
    "UnitClassification", "GetAverageItemLevel", "GetMoney", "GetPlayerInfoByGUID",
    "IsInGroup", "IsInRaid", "GetNumGroupMembers", "GetNumPartyMembers", "GetNumRaidMembers",
    "GetNumSubgroupMembers", "UnitInParty", "UnitInRaid", "UnitGroupRolesAssigned",
    "UnitIsGroupLeader", "UnitIsGroupAssistant", "GetSpecialization", "GetActiveSpecGroup",
    "GetSpecializationInfo", "GetSpecializationRole", "GetProfessions", "GetProfessionInfo",
    "GetNumSkillLines", "GetSkillLineInfo", "GetGuildInfo", "IsInGuild", "GetNumGuildMembers",
    "GetGuildRosterInfo", "GetRaidRosterInfo", "GetLootMethod", "IsInInstance", "GetInstanceInfo",
    "GetDifficultyInfo", "GetCurrentDifficulty", "GetDungeonDifficultyID", "GetRaidDifficultyID",
    -- World / map / containers / items / spells / cvars
    "GetZoneText", "GetSubZoneText", "GetRealZoneText", "GetMinimapZoneText",
    "GetCurrentMapAreaID", "GetMapInfo", "GetContainerNumSlots", "GetContainerNumFreeSlots",
    "GetContainerItemInfo", "GetContainerItemLink", "GetContainerItemID",
    "GetContainerItemCooldown", "GetContainerItemQuestInfo", "GetBagName", "GetNumLootItems",
    "GetLootSlotInfo", "GetLootSlotLink", "LootSlot", "CloseLoot", "IsFishingLoot",
    "GetCursorInfo", "GetCursorPosition", "GetMouseFocus", "GetScreenWidth", "GetScreenHeight",
    "GetItemInfo", "GetItemInfoInstant", "GetItemCount", "GetItemQualityColor", "GetItemIconByID",
    "GetItemNameByID", "GetItemSpell", "GetItemStats", "GetInventoryItemLink",
    "GetInventoryItemID", "GetInventoryItemQuality", "GetInventoryItemDurability",
    "GetInventoryItemTexture", "GetInventorySlotInfo", "GetSpellInfo", "GetSpellName",
    "GetSpellTexture", "GetSpellLink", "GetSpellCooldown", "GetSpellCharges", "IsSpellKnown",
    "GetCVar", "SetCVar", "GetCVarDefault", "GetCVarBool", "CopyToClipboard",
    "ChatEdit_InsertLink", "ChatEdit_GetActiveWindow", "GetNumFrames", "EnumerateFrames",
    "GetErrorOutput", "geterrorhandler", "message", "GetClassColor", "GetActionInfo",
    "GetActionCooldown", "GetActionTexture", "HasAction", "GetBonusBarOffset", "GetActionCount",
    "GetBindingKey", "GetBindingAction", "GetNumBindings", "GetBinding", "SetBindingClick",
    "SaveBindings", "GetChannelName", "SendChatMessage", "GetNumFriends", "GetFriendInfo",
    "BNGetNumFriends", "GetMerchantNumItems", "GetMerchantItemInfo", "GetMerchantItemLink",
    "GetMerchantItemCostInfo", "GetMerchantItemMaxStack", "GetNumTradeSkills", "GetTradeSkillInfo",
    "GetTradeSkillLine", "GetTradeSkillNumMade", "GetTradeSkillRecipeLink", "GetTradeSkillCooldown",
    "GetTradeSkillTools", "GetTradeSkillReagentInfo", "GetTradeSkillReagentItemLink",
    "GetCraftInfo", "GetCraftNumMade", "GetCraftDisplaySkillLine", "GetCraftDescription",
    "GetCraftItemLink", "GetCraftReagentInfo", "GetCraftReagentItemLink", "GetCraftSkillLine",
    "GetCraftName", "GetNumCrafts", "GetFishingSkill", "CanFish", "HasFishingBobber",
    "GetLiquidInfo", "GetProfessionName", "GetArchaeologyInfo", "GetNumArchaeologyRaces",
    "GetArchaeologyRaceInfo", "GetNumFossils", "GetFossilInfo",
    -- C_* namespaces used by WoW addons
    "C_AddOns", "C_Timer", "C_EventUtils", "C_Container", "C_Item", "C_ItemInteraction",
    "C_Spell", "C_SpellBook", "C_CVar", "C_Map", "C_TooltipInfo", "C_ChatInfo", "C_GossipInfo",
    "C_QuestLog", "C_TradeSkillUI", "C_Professions", "C_NamePlate", "C_ActionBar",
    "C_UnitAuras", "C_System", "C_Social", "C_PartyInfo", "C_FriendList", "C_MountJournal",
    "C_PetJournal", "C_CurrencyInfo", "C_EncounterJournal", "C_Calendar", "C_Mail", "C_Bank",
    "C_AuctionHouse", "C_SpecializationInfo", "C_PvP", "C_ClassColor", "C_Seasons",
    "C_AddOnProfiler", "C_WarbandScene", "C_Reputation", "C_MajorFactions", "C_DelvesUI",
    "C_Traits", "C_MerchantFrame", "C_MerchantInfo", "C_PlayerInfo", "C_AccountInfo",
    "C_ChallengeMode", "C_ScenarioInfo", "C_Garrison", "C_Covenant", "C_LFGInfo", "C_LFGList",
    "C_CombatLog", "C_DeathInfo", "C_MailInfo", "C_TradeInfo", "C_VoiceChat", "C_Club",
    "C_Commentator", "C_ItemInfo", "C_ArchaeologyInfo",
    -- Event names referenced as globals in a few places
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
}
