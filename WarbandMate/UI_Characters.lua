local addonName, ns = ...
local L = ns.L

StaticPopupDialogs["WARBANDMATE_DELETE_CHAR"] = {
    text = L.WM_CHARACTERS_CONFIWM_DELETE,
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        if data then
            ns.Roster:DeleteCharacter(data)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

local DETAIL_BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local FACTION_ORDER = { "All", "Alliance", "Horde" }
local ROLE_ORDER = { "All", "TANK", "HEALER", "DAMAGER" }
local SORT_ORDER = { "default", "ilvl", "gold", "seen", "level", "name", "vault" }
local SORT_LABELS = {
    default = L.WM_CHARACTERS_SORT_DEFAULT,
    ilvl = L.WM_CHARACTERS_SORT_ILVL,
    gold = L.WM_CHARACTERS_SORT_GOLD,
    seen = L.WM_CHARACTERS_SORT_SEEN,
    level = L.WM_CHARACTERS_SORT_LEVEL,
    name = L.WM_CHARACTERS_SORT_NAME,
    vault = L.WM_CHARACTERS_SORT_VAULT,
}
-- Enum.WeeklyRewardChestThresholdType
local VAULT_LABELS = {
    [1] = L.WM_CHARACTERS_VAULT_ACTIVITIES,
    [2] = L.WM_CHARACTERS_VAULT_PVP,
    [3] = L.WM_CHARACTERS_VAULT_RAID,
    [6] = L.WM_CHARACTERS_VAULT_WORLD,
}

local function GetMaxLevel()
    local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or nil
    if not maxLevel or maxLevel <= 0 then
        maxLevel = MAX_LEVEL
    end
    if not maxLevel or maxLevel <= 0 then
        maxLevel = 90
    end
    return maxLevel
end

local function DefaultLess(a, b)
    if (a.level or 0) ~= (b.level or 0) then
        return (a.level or 0) > (b.level or 0)
    end
    if (a.ilvl or 0) ~= (b.ilvl or 0) then
        return (a.ilvl or 0) > (b.ilvl or 0)
    end
    if (a.lastSeen or 0) ~= (b.lastSeen or 0) then
        return (a.lastSeen or 0) > (b.lastSeen or 0)
    end
    return (a.name or "") < (b.name or "")
end

local function CharRole(char)
    return char.role or ns.Data:GetSpecRole(char.specID)
end

local function CharSpecName(char)
    if char.specName and char.specName ~= "" then
        return char.specName
    end
    if char.specID and ns.Data.specByID[char.specID] then
        return ns.Data:GetSpecName(char.specID)
    end
    return nil
end

local function HasVaultRewards(char)
    return char.snapshot and char.snapshot.vault and char.snapshot.vault.hasRewards
end

local function CreateCharacterRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    -- Two text lines need the same 34px rhythm as the Macros/Names rows:
    -- GameFontHighlight occupies about 15px, so the info line at -16 used to
    -- sit on top of the name line's lower half.
    row:SetSize(430, 32)
    row:SetPoint("TOPLEFT", 0, -124 - (index - 1) * 34)

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.03)
    row.bg = bg

    local star = CreateFrame("Button", nil, row)
    star:SetSize(18, 18)
    star:SetPoint("TOPLEFT", 4, -3)
    local starText = star:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    starText:SetPoint("CENTER")
    star.text = starText
    star:SetScript("OnClick", function()
        local char = row.charKey and ns.Roster:GetCharacter(row.charKey)
        if char then
            char.favorite = not char.favorite
            if ns.UI.Characters then
                ns.UI.Characters:Refresh()
            end
        end
    end)
    row.star = star

    local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 24, -4)
    name:SetWidth(120)
    name:SetWordWrap(false)
    name:SetJustifyH("LEFT")
    row.name = name

    local info = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", 24, -19)
    info:SetWidth(300)
    info:SetJustifyH("LEFT")
    row.info = info

    local level = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    level:SetPoint("TOPLEFT", 148, -5)
    level:SetWidth(30)
    level:SetJustifyH("RIGHT")
    row.level = level

    local ilvl = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    ilvl:SetPoint("TOPLEFT", 182, -5)
    ilvl:SetWidth(34)
    ilvl:SetJustifyH("RIGHT")
    row.ilvl = ilvl

    local gold = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    gold:SetPoint("TOPLEFT", 220, -5)
    gold:SetWidth(76)
    gold:SetJustifyH("RIGHT")
    row.gold = gold

    local seen = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    seen:SetPoint("TOPLEFT", 300, -5)
    seen:SetWidth(64)
    seen:SetJustifyH("RIGHT")
    row.seen = seen

    local zone = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    zone:SetPoint("TOPLEFT", 368, -5)
    zone:SetWidth(58)
    zone:SetWordWrap(false)
    zone:SetJustifyH("RIGHT")
    row.zone = zone

    row:SetScript("OnClick", function(self)
        if self.charKey then
            ns.UI.selectedCharKey = self.charKey
            ns.UI.Characters:Refresh()
        end
    end)

    return row
end

local function CreateCharacters(panel)
    ns.UI.Characters = panel

    local view = ns.db and ns.db.settings and ns.db.settings.characterView or {}
    panel.factionFilter = view.faction or "All"
    panel.classFilter = tonumber(view.classID) or 0
    panel.roleFilter = view.role or "All"
    panel.sortMode = SORT_LABELS[view.sort] and view.sort or "default"
    panel.onlyFavorites = view.onlyFavorites and true or false
    panel.onlyMax = view.onlyMax and true or false
    panel.searchFilter = ""
    panel.detailTab = "info"

    local list = CreateFrame("Frame", nil, panel)
    list:SetPoint("TOPLEFT", 0, 0)
    list:SetSize(430, 479)
    panel.list = list

    local title = list:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_UI_TAB_CHARACTERS)

    local search = CreateFrame("EditBox", nil, list, "InputBoxTemplate")
    search:SetSize(220, 20)
    search:SetPoint("TOPLEFT", 0, -30)
    search:SetAutoFocus(false)
    search:SetText("")
    search:SetScript("OnTextChanged", function(self)
        panel.searchFilter = string.lower(self:GetText() or "")
        panel.page = 1
        panel:Refresh()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    panel.search = search

    local searchHint = list:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    searchHint:SetPoint("LEFT", search, "RIGHT", 8, 0)
    searchHint:SetText(L.WM_SHARED_SEARCH)

    panel.factionButton = ns.UI:CreateDropdown(list, 138, function()
        local items = {}
        for _, value in ipairs(FACTION_ORDER) do
            items[#items + 1] = {
                value = value,
                text = value == "All" and L.WM_CHARACTERS_FACTION_ALL or ns.Data:GetFactionName(value),
                selected = value == panel.factionFilter,
            }
        end
        return items
    end, function(value)
        panel.factionFilter = value
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    panel.factionButton:SetPoint("TOPLEFT", 0, -56)

    panel.classButton = ns.UI:CreateDropdown(list, 138, function()
        local items = {
            { value = 0, text = L.WM_CHARACTERS_CLASS_ALL, selected = panel.classFilter == 0 },
        }
        for _, class in ipairs(ns.Data.classes) do
            items[#items + 1] = {
                value = class.id,
                text = ns.Data:GetClassName(class.id),
                selected = class.id == panel.classFilter,
            }
        end
        return items
    end, function(value)
        panel.classFilter = tonumber(value) or 0
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    panel.classButton:SetPoint("LEFT", panel.factionButton, "RIGHT", 6, 0)

    panel.roleButton = ns.UI:CreateDropdown(list, 138, function()
        local items = {}
        for _, value in ipairs(ROLE_ORDER) do
            items[#items + 1] = {
                value = value,
                text = value == "All" and L.WM_CHARACTERS_ROLE_ALL or ns.Data:GetRoleName(value),
                selected = value == panel.roleFilter,
            }
        end
        return items
    end, function(value)
        panel.roleFilter = value
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    panel.roleButton:SetPoint("LEFT", panel.classButton, "RIGHT", 6, 0)

    local favoriteCheck = ns.UI:CreateCheckbox(list, L.WM_CHARACTERS_ONLY_FAVORITES, panel.onlyFavorites, function(_, checked)
        panel.onlyFavorites = checked
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    favoriteCheck:SetPoint("TOPLEFT", 0, -84)
    panel.favoriteCheck = favoriteCheck

    local maxCheck = ns.UI:CreateCheckbox(list, L.WM_CHARACTERS_ONLY_MAX, panel.onlyMax, function(_, checked)
        panel.onlyMax = checked
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    maxCheck:SetPoint("TOPLEFT", 150, -84)
    panel.maxCheck = maxCheck

    panel.sortButton = ns.UI:CreateDropdown(list, 150, function()
        local items = {}
        for _, value in ipairs(SORT_ORDER) do
            items[#items + 1] = {
                value = value,
                text = SORT_LABELS[value] or L.WM_CHARACTERS_SORT_DEFAULT,
                selected = value == panel.sortMode,
            }
        end
        return items
    end, function(value)
        panel.sortMode = value
        panel.page = 1
        panel:SaveView()
        panel:Refresh()
    end)
    panel.sortButton:SetPoint("TOPRIGHT", 0, -84)

    local headerY = -108
    local columns = {
        { text = L.WM_CHARACTERS_COL_NAME, x = 24, width = 120, justify = "LEFT" },
        { text = L.WM_SHARED_LEVEL, x = 148, width = 30, justify = "RIGHT" },
        { text = L.WM_SHARED_ITEM_LEVEL, x = 182, width = 34, justify = "RIGHT" },
        { text = L.WM_SHARED_GOLD, x = 220, width = 76, justify = "RIGHT" },
        { text = L.WM_CHARACTERS_COL_SEEN, x = 300, width = 64, justify = "RIGHT" },
        { text = L.WM_CHARACTERS_COL_ZONE, x = 368, width = 58, justify = "RIGHT" },
    }
    for _, column in ipairs(columns) do
        local header = list:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        header:SetPoint("TOPLEFT", column.x, headerY)
        header:SetWidth(column.width)
        header:SetJustifyH(column.justify)
        header:SetText(column.text)
        header:SetTextColor(0.75, 0.68, 0.5)
    end

    panel.rows = {}
    for index = 1, 9 do
        panel.rows[index] = CreateCharacterRow(list, index)
    end

    panel.showing = list:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.showing:SetPoint("BOTTOMLEFT", 0, 32)
    panel.showing:SetText("")

    panel.prev = ns.UI:CreateButton(list, L.WM_SHARED_PREV, 70, 22, function()
        if panel.page > 1 then
            panel.page = panel.page - 1
            panel:Refresh()
        end
    end)
    panel.prev:SetPoint("BOTTOMLEFT", 0, 0)

    panel.next = ns.UI:CreateButton(list, L.WM_SHARED_NEXT, 70, 22, function()
        panel.page = panel.page + 1
        panel:Refresh()
    end)
    panel.next:SetPoint("BOTTOMLEFT", 78, 0)

    panel.pageText = list:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.pageText:SetPoint("BOTTOMLEFT", 160, 6)
    panel.pageText:SetText("")

    local detail = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 450, 0)
    detail:SetSize(490, 479)
    detail:SetBackdrop(DETAIL_BACKDROP)
    panel.detail = detail

    local detailTitle = detail:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    detailTitle:SetPoint("TOPLEFT", 14, -14)
    detailTitle:SetText(L.WM_CHARACTERS_CHARACTER_DETAILS)

    panel.empty = detail:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("CENTER", 0, 40)
    panel.empty:SetText(L.WM_CHARACTERS_SELECT_CHAR)

    panel.detailName = detail:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    panel.detailName:SetPoint("TOPLEFT", 14, -40)
    panel.detailName:SetWidth(340)
    panel.detailName:SetJustifyH("LEFT")

    panel.detailSub = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailSub:SetPoint("TOPLEFT", 14, -64)
    panel.detailSub:SetWidth(340)
    panel.detailSub:SetJustifyH("LEFT")

    panel.favoriteButton = ns.UI:CreateButton(detail, "", 100, 22, function()
        local key = ns.UI.selectedCharKey
        local char = key and ns.Roster:GetCharacter(key)
        if char then
            char.favorite = not char.favorite
            panel:Refresh()
        end
    end)
    panel.favoriteButton:SetPoint("TOPRIGHT", -14, -38)
    panel.favoriteButton:Hide()

    local infoButton = ns.UI:CreateButton(detail, L.WM_CHARACTERS_TAB_INFO, 84, 22, function()
        panel:SelectDetailTab("info")
    end)
    infoButton:SetPoint("TOPLEFT", 14, -88)
    panel.infoButton = infoButton

    local snapshotButton = ns.UI:CreateButton(detail, L.WM_CHARACTERS_TAB_SNAPSHOT, 84, 22, function()
        panel:SelectDetailTab("snapshot")
    end)
    snapshotButton:SetPoint("LEFT", infoButton, "RIGHT", 6, 0)
    panel.snapshotButton = snapshotButton

    -- The detail info is a set of modules (overview grid, professions, notes,
    -- lockouts, weekly tasks). It outgrows the fixed detail box, so it lives
    -- in a scroll frame with one aligned block per module.
    local function CreateDetailScroll(contentHeight)
        local scroll = CreateFrame("ScrollFrame", nil, detail, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -118)
        scroll:SetSize(462, 352)
        scroll:EnableMouseWheel(true)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(440, contentHeight)
        scroll:SetScrollChild(content)
        scroll.content = content
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
            local value = (self:GetVerticalScroll() or 0) - delta * 40
            self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
        end)
        return scroll, content
    end

    local function AddSectionTitle(parent, y, text)
        local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        title:SetPoint("TOPLEFT", 0, y)
        title:SetText(text)
        title:SetTextColor(0.85, 0.7, 0.35)
        local line = parent:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(1, 1, 1, 0.14)
        line:SetSize(440, 1)
        line:SetPoint("TOPLEFT", 0, y - 16)
        return title
    end

    local infoScroll, infoPage = CreateDetailScroll(500)
    infoScroll:Hide()
    panel.infoPage = infoScroll

    AddSectionTitle(infoPage, 0, L.WM_CHARACTERS_OVERVIEW)

    panel.statValues = {}
    local function AddStat(parent, x, y, key, label)
        local labelText = parent:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        labelText:SetPoint("TOPLEFT", x, y)
        labelText:SetWidth(64)
        labelText:SetJustifyH("LEFT")
        labelText:SetText(label)
        local value = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        value:SetPoint("TOPLEFT", x + 68, y)
        value:SetWidth(146)
        value:SetWordWrap(false)
        value:SetJustifyH("LEFT")
        value:SetText("--")
        panel.statValues[key] = value
        return value
    end

    AddStat(infoPage, 0, -22, "level", L.WM_SHARED_LEVEL)
    AddStat(infoPage, 220, -22, "ilvl", L.WM_SHARED_ITEM_LEVEL)
    AddStat(infoPage, 0, -40, "gold", L.WM_SHARED_GOLD)
    AddStat(infoPage, 220, -40, "lastSeen", L.WM_SHARED_LAST_SEEN)
    local zoneValue = AddStat(infoPage, 0, -58, "lastZone", L.WM_SHARED_LAST_ZONE)
    zoneValue:SetWidth(360)

    AddSectionTitle(infoPage, -86, L.WM_SHARED_PROFESSIONS)

    -- One row per profession: the skill value starts at the same x on every
    -- row, so 2 primary + secondary professions line up in a column.
    panel.professionRows = {}
    for index = 1, 6 do
        local y = -106 - (index - 1) * 16
        local name = infoPage:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        name:SetPoint("TOPLEFT", 0, y)
        name:SetWidth(186)
        name:SetWordWrap(false)
        name:SetJustifyH("LEFT")
        local value = infoPage:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        value:SetPoint("TOPLEFT", 194, y)
        value:SetWidth(180)
        value:SetJustifyH("LEFT")
        name:Hide()
        value:Hide()
        panel.professionRows[index] = { name = name, value = value }
    end

    AddSectionTitle(infoPage, -212, L.WM_SHARED_NOTES)

    local notes = CreateFrame("EditBox", nil, infoPage, "BackdropTemplate")
    notes:SetSize(440, 44)
    notes:SetPoint("TOPLEFT", 0, -232)
    notes:SetMultiLine(true)
    notes:SetAutoFocus(false)
    notes:SetFontObject("ChatFontNormal")
    notes:SetTextInsets(6, 6, 6, 6)
    notes:SetBackdrop(DETAIL_BACKDROP)
    notes:SetScript("OnTextChanged", function(self)
        local key = ns.UI.selectedCharKey
        if key and not panel.refreshing then
            ns.Roster:UpdateNotes(key, self:GetText() or "")
        end
    end)
    notes:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    panel.notes = notes

    AddSectionTitle(infoPage, -290, L.WM_CHARACTERS_LOCKOUTS)

    panel.lockRows = {}
    for index = 1, 5 do
        local row = infoPage:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row:SetPoint("TOPLEFT", 0, -310 - (index - 1) * 15)
        row:SetWidth(440)
        row:SetJustifyH("LEFT")
        row:Hide()
        panel.lockRows[index] = row
    end

    AddSectionTitle(infoPage, -399, L.WM_ACTIVITIES_WEEKLY_TASKS)

    panel.taskBoxes = {}
    for index, task in ipairs(ns.Data.tasks) do
        local column = (index - 1) % 2
        local rowIndex = math.floor((index - 1) / 2)
        local checkbox = ns.UI:CreateCheckbox(infoPage, ns.Data:GetTaskName(task.key), false, function(_, checked)
            local key = ns.UI.selectedCharKey
            if key then
                ns.Roster:SetTask(key, task.key, checked)
            end
        end)
        checkbox:SetPoint("TOPLEFT", column * 219, -419 - rowIndex * 22)
        panel.taskBoxes[task.key] = checkbox
    end

    local snapshotScroll, snapshotPage = CreateDetailScroll(800)
    snapshotScroll:Hide()
    panel.snapshotPage = snapshotScroll

    panel.snapshotText = snapshotPage:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.snapshotText:SetPoint("TOPLEFT", 0, 0)
    panel.snapshotText:SetWidth(440)
    panel.snapshotText:SetJustifyH("LEFT")
    panel.snapshotText:SetSpacing(2)

    local deleteButton = ns.UI:CreateButton(detail, L.WM_CHARACTERS_DELETE_CHAR, 100, 22, function()
        local key = ns.UI.selectedCharKey
        local char = key and ns.Roster:GetCharacter(key)
        if char then
            StaticPopup_Show("WARBANDMATE_DELETE_CHAR", char.name or key, nil, key)
        end
    end)
    deleteButton:SetPoint("BOTTOMRIGHT", -14, 14)
    panel.deleteButton = deleteButton

    panel.page = 1
    panel.pageSize = 9

    function panel:SaveView()
        local settings = ns.db and ns.db.settings
        if not settings then
            return
        end
        settings.characterView = settings.characterView or {}
        local saved = settings.characterView
        saved.sort = self.sortMode
        saved.faction = self.factionFilter
        saved.classID = self.classFilter
        saved.role = self.roleFilter
        saved.onlyFavorites = self.onlyFavorites
        saved.onlyMax = self.onlyMax
    end

    function panel:MatchesSearch(char)
        if not self.searchFilter or self.searchFilter == "" then
            return true
        end
        local haystack = string.lower(string.format(
            "%s %s %s %s %s %s",
            char.name or "",
            char.realm or "",
            char.className or "",
            char.raceName or "",
            CharSpecName(char) or "",
            CharRole(char) or ""
        ))
        return haystack:find(self.searchFilter, 1, true) ~= nil
    end

    function panel:GetFilteredCharacters()
        local all = ns.Roster:GetAllCharacters()
        local maxLevel = GetMaxLevel()
        local filtered = {}

        for _, char in ipairs(all) do
            local include = true
            if self.factionFilter ~= "All" and char.faction ~= self.factionFilter then
                include = false
            end
            if include and self.classFilter ~= 0 and char.classID ~= self.classFilter then
                include = false
            end
            if include and self.roleFilter ~= "All" and CharRole(char) ~= self.roleFilter then
                include = false
            end
            if include and self.onlyFavorites and not char.favorite then
                include = false
            end
            if include and self.onlyMax and (char.level or 0) < maxLevel then
                include = false
            end
            if include and not self:MatchesSearch(char) then
                include = false
            end
            if include then
                filtered[#filtered + 1] = char
            end
        end

        local mode = self.sortMode
        table.sort(filtered, function(a, b)
            if mode == "ilvl" then
                if (a.ilvl or 0) ~= (b.ilvl or 0) then
                    return (a.ilvl or 0) > (b.ilvl or 0)
                end
                return DefaultLess(a, b)
            elseif mode == "gold" then
                if (a.gold or 0) ~= (b.gold or 0) then
                    return (a.gold or 0) > (b.gold or 0)
                end
                return DefaultLess(a, b)
            elseif mode == "seen" then
                if (a.lastSeen or 0) ~= (b.lastSeen or 0) then
                    return (a.lastSeen or 0) > (b.lastSeen or 0)
                end
                return DefaultLess(a, b)
            elseif mode == "level" then
                if (a.level or 0) ~= (b.level or 0) then
                    return (a.level or 0) > (b.level or 0)
                end
                return DefaultLess(a, b)
            elseif mode == "name" then
                local aName = string.lower(a.name or "")
                local bName = string.lower(b.name or "")
                if aName ~= bName then
                    return aName < bName
                end
                return (a.realm or "") < (b.realm or "")
            elseif mode == "vault" then
                local aReady = HasVaultRewards(a) and 1 or 0
                local bReady = HasVaultRewards(b) and 1 or 0
                if aReady ~= bReady then
                    return aReady > bReady
                end
                return DefaultLess(a, b)
            end
            return DefaultLess(a, b)
        end)

        return filtered
    end

    function panel:SelectDetailTab(tab)
        self.detailTab = tab
        self.infoButton:SetButtonState(tab == "info" and "PUSHED" or "NORMAL")
        self.snapshotButton:SetButtonState(tab == "snapshot" and "PUSHED" or "NORMAL")
        local key = ns.UI.selectedCharKey
        self:UpdateDetail(key and ns.Roster:GetCharacter(key) or nil)
    end

    function panel:BuildSnapshotText(char)
        local snapshot = char.snapshot
        if not snapshot then
            return L.WM_CHARACTERS_NO_SNAPSHOT
        end

        local lines = {}
        local function Add(line)
            if line and line ~= "" then
                lines[#lines + 1] = line
            end
        end

        Add(string.format(L.WM_CHARACTERS_SNAPSHOT_AT, date("%Y-%m-%d %H:%M", snapshot.at or 0)))

        local gear = snapshot.gear
        if gear then
            Add(string.format(
                "%s: %s",
                L.WM_CHARACTERS_GEAR,
                string.format(L.WM_CHARACTERS_GEAR_SUMMARY, gear.equippedIlvl or char.ilvl or 0, gear.tierPieces or 0)
            ))

            local lowest = {}
            for _, entry in ipairs(gear.lowestSlots or {}) do
                lowest[#lowest + 1] = string.format("%s %.0f", ns.Data:GetSlotName(entry.slot), entry.ilvl or 0)
            end
            if #lowest > 0 then
                Add(string.format(L.WM_CHARACTERS_LOWEST_SLOTS, table.concat(lowest, ", ")))
            end

            if gear.missingGems and #gear.missingGems > 0 then
                local names = {}
                for index = 1, math.min(#gear.missingGems, 4) do
                    names[#names + 1] = ns.Data:GetSlotName(gear.missingGems[index])
                end
                Add(string.format(L.WM_CHARACTERS_MISSING_GEMS, table.concat(names, ", ")))
            end
        end

        if snapshot.currencies and #snapshot.currencies > 0 then
            Add("")
            Add("|cffffd100" .. L.WM_CHARACTERS_CURRENCIES .. "|r")
            for index = 1, math.min(#snapshot.currencies, 5) do
                local currency = snapshot.currencies[index]
                local line = string.format("%s: %s", currency.name or "?", tostring(currency.quantity or 0))
                if currency.weekly and currency.weekly > 0 then
                    if currency.weeklyMax and currency.weeklyMax > 0 then
                        line = line .. string.format(" (%d/%d)", currency.weekly, currency.weeklyMax)
                    else
                        line = line .. string.format(" (+%d)", currency.weekly)
                    end
                end
                Add(line)
            end
        end

        if snapshot.vault then
            Add("")
            Add("|cffffd100" .. L.WM_CHARACTERS_VAULT .. "|r")
            if snapshot.vault.hasRewards then
                Add("|cff40ff40" .. L.WM_CHARACTERS_VAULT_READY .. "|r")
            end
            for index = 1, math.min(#(snapshot.vault.activities or {}), 4) do
                local activity = snapshot.vault.activities[index]
                local label = activity.label or VAULT_LABELS[activity.type] or tostring(activity.type or index)
                Add(string.format(
                    L.WM_CHARACTERS_VAULT_PROGRESS,
                    label,
                    activity.progress or 0,
                    activity.threshold or 0
                ))
            end
        end

        if snapshot.renown and #snapshot.renown > 0 then
            Add("")
            Add("|cffffd100" .. L.WM_CHARACTERS_RENOWN .. "|r")
            for index = 1, math.min(#snapshot.renown, 3) do
                local renown = snapshot.renown[index]
                Add(string.format(
                    L.WM_CHARACTERS_RENOWN_FORMAT,
                    renown.name or "?",
                    renown.level or 0,
                    renown.maxLevel or 0
                ))
            end
        end

        if snapshot.mythicPlus and snapshot.mythicPlus.score then
            Add("")
            Add(string.format("%s: %.0f", L.WM_CHARACTERS_MYTHIC_PLUS, snapshot.mythicPlus.score))
        end

        if snapshot.pvp and #snapshot.pvp > 0 then
            Add("")
            for _, entry in ipairs(snapshot.pvp) do
                Add(string.format("%s: %s %d", L.WM_CHARACTERS_PVP, entry.bracket or "?", entry.rating or 0))
            end
        end

        return table.concat(lines, "\n")
    end

    function panel:UpdateDetail(char)
        self.refreshing = true

        if not char then
            self.empty:Show()
            self.detailName:SetText("")
            self.detailSub:SetText("")
            self.favoriteButton:Hide()
            self.infoButton:Hide()
            self.snapshotButton:Hide()
            self.infoPage:Hide()
            self.snapshotPage:Hide()
            self.notes:SetText("")
            for _, row in ipairs(self.lockRows) do
                row:Hide()
            end
            for _, checkbox in pairs(self.taskBoxes) do
                checkbox:Hide()
            end
            self.deleteButton:Hide()
            self.refreshing = false
            return
        end

        self.empty:Hide()
        self.detailName:SetText(string.format("%s - %s", char.name or "?", char.realm or ""))
        local classColor = ns.Data:GetClassColor(char.classID, char.classFile)
        self.detailName:SetTextColor(classColor[1], classColor[2], classColor[3])

        local subParts = {
            ns.Data:GetFactionName(char.faction),
            ns.Data:GetRaceName(char.raceFile),
            ns.Data:GetClassName(char.classID, char.classFile),
        }
        local specName = CharSpecName(char)
        if specName then
            subParts[#subParts + 1] = specName
        end
        local role = CharRole(char)
        if role then
            subParts[#subParts + 1] = ns.Data:GetRoleName(role)
        end
        self.detailSub:SetText(table.concat(subParts, " | "))

        local stats = self.statValues
        stats.level:SetText(tostring(char.level or 0))
        stats.ilvl:SetText(string.format("%.1f", char.ilvl or 0))
        stats.gold:SetText(ns:FormatMoney(char.gold or 0))
        stats.lastSeen:SetText(ns:FormatRelativeTime(char.lastSeen))
        stats.lastZone:SetText(char.lastZone or L.WM_SHARED_UNKNOWN)

        local professions = char.professions or {}
        for index, row in ipairs(self.professionRows) do
            local profession = professions[index]
            if profession then
                row.name:SetText(profession.name or "?")
                row.value:SetText(string.format("%d/%d", profession.skill or 0, profession.maxSkill or 0))
                row.name:Show()
                row.value:Show()
            elseif index == 1 and #professions == 0 then
                row.name:SetText(L.WM_SHARED_NONE)
                row.value:SetText("")
                row.name:Show()
                row.value:Hide()
            else
                row.name:Hide()
                row.value:Hide()
            end
        end

        if not self.notes:HasFocus() then
            self.notes:SetText(char.notes or "")
        end

        for index, row in ipairs(self.lockRows) do
            local lockout = char.lockouts and char.lockouts[index]
            if lockout then
                row:SetText(string.format(
                    "%s | %s | %d/%d | %s",
                    lockout.name or "?",
                    lockout.difficulty or "",
                    lockout.progress or 0,
                    lockout.total or 0,
                    ns:FormatReset(lockout.reset or 0)
                ))
                row:Show()
            else
                row:Hide()
            end
        end
        if not char.lockouts or #char.lockouts == 0 then
            self.lockRows[1]:SetText(L.WM_CHARACTERS_NO_LOCKOUTS)
            self.lockRows[1]:Show()
        end

        for taskKey, checkbox in pairs(self.taskBoxes) do
            checkbox:Show()
            checkbox:SetChecked(ns.Roster:IsTaskDone(char, taskKey))
        end

        self.favoriteButton:SetText(char.favorite
            and ("★ " .. L.WM_CHARACTERS_FAVORITE_ON)
            or ("☆ " .. L.WM_CHARACTERS_FAVORITE))
        self.favoriteButton:Show()
        self.infoButton:Show()
        self.snapshotButton:Show()
        self.infoButton:SetButtonState(self.detailTab == "info" and "PUSHED" or "NORMAL")
        self.snapshotButton:SetButtonState(self.detailTab == "snapshot" and "PUSHED" or "NORMAL")
        self.infoPage:SetShown(self.detailTab == "info")
        self.snapshotPage:SetShown(self.detailTab == "snapshot")
        self.snapshotText:SetText(self:BuildSnapshotText(char))
        self.deleteButton:Show()

        self.refreshing = false
    end

    function panel:Refresh()
        if not self.frame then
            return
        end

        local chars = self:GetFilteredCharacters()
        local total = ns.Roster:GetCharacterCount()
        local pageCount = math.max(1, math.ceil(#chars / self.pageSize))
        if self.page > pageCount then
            self.page = pageCount
        end
        if self.page < 1 then
            self.page = 1
        end

        self.pageText:SetText(string.format(L.WM_SHARED_PAGE_OF, self.page, pageCount))
        self.prev:SetEnabled(self.page > 1)
        self.next:SetEnabled(self.page < pageCount)
        self.showing:SetText(string.format(L.WM_CHARACTERS_SHOWING, #chars, total))

        local factionLabel = self.factionFilter == "All" and L.WM_CHARACTERS_FACTION_ALL or ns.Data:GetFactionName(self.factionFilter)
        self.factionButton:SetText(string.format("%s: %s", L.WM_CHARACTERS_FILTER_FACTION, factionLabel))

        if self.classFilter == 0 then
            self.classButton:SetText(string.format("%s: %s", L.WM_CHARACTERS_FILTER_CLASS, L.WM_CHARACTERS_CLASS_ALL))
        else
            self.classButton:SetText(string.format("%s: %s", L.WM_CHARACTERS_FILTER_CLASS, ns.Data:GetClassName(self.classFilter)))
        end

        local roleLabel = self.roleFilter == "All" and L.WM_CHARACTERS_ROLE_ALL or ns.Data:GetRoleName(self.roleFilter)
        self.roleButton:SetText(string.format("%s: %s", L.WM_CHARACTERS_FILTER_ROLE, roleLabel))
        self.sortButton:SetText(string.format("%s: %s", L.WM_CHARACTERS_SORT, SORT_LABELS[self.sortMode] or L.WM_CHARACTERS_SORT_DEFAULT))

        local selected = ns.UI.selectedCharKey
        local startIndex = (self.page - 1) * self.pageSize + 1

        for index, row in ipairs(self.rows) do
            local char = chars[startIndex + index - 1]
            if char then
                row.charKey = char.key
                row.name:SetText(char.name or "?")
                local color = ns.Data:GetClassColor(char.classID, char.classFile)
                row.name:SetTextColor(color[1], color[2], color[3])

                local infoParts = {
                    ns.Data:GetRaceName(char.raceFile),
                    ns.Data:GetClassName(char.classID, char.classFile),
                }
                local specName = CharSpecName(char)
                if specName then
                    infoParts[#infoParts + 1] = specName
                end
                local role = CharRole(char)
                if role then
                    infoParts[#infoParts + 1] = ns.Data:GetRoleName(role)
                end
                row.info:SetText(table.concat(infoParts, " | "))

                local levelText = tostring(char.level or 0)
                if HasVaultRewards(char) then
                    levelText = levelText .. " |cffffd100◆|r"
                end
                row.level:SetText(levelText)
                row.ilvl:SetText(string.format("%.0f", char.ilvl or 0))
                row.gold:SetText(string.format("%d", math.floor((char.gold or 0) / 10000)))
                row.seen:SetText(ns:FormatRelativeTime(char.lastSeen))
                row.zone:SetText(char.lastZone or L.WM_SHARED_NONE)

                row.star.text:SetText(char.favorite and "★" or "☆")
                row.star.text:SetTextColor(char.favorite and 1 or 0.45, char.favorite and 0.82 or 0.45, char.favorite and 0.2 or 0.45)

                row:Show()

                if selected == char.key then
                    row.bg:SetColorTexture(0.2, 0.55, 0.9, 0.35)
                else
                    row.bg:SetColorTexture(1, 1, 1, 0.03)
                end
            else
                row.charKey = nil
                row:Hide()
            end
        end

        local selectedInList = false
        if selected then
            for _, char in ipairs(chars) do
                if char.key == selected then
                    selectedInList = true
                    break
                end
            end
        end
        if not selectedInList then
            selected = chars[1] and chars[1].key or nil
            ns.UI.selectedCharKey = selected
        end
        if selected and not ns.Roster:GetCharacter(selected) then
            ns.UI.selectedCharKey = chars[1] and chars[1].key or nil
            selected = ns.UI.selectedCharKey
        end

        self:UpdateDetail(selected and ns.Roster:GetCharacter(selected) or nil)
    end

    panel.frame = list
    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)

    panel:Refresh()
end

-- Characters hub: Overview, character list and name recommendations used to
-- be three top-level tabs; they are now sub-tabs of the Character module,
-- defaulting to the overview. The sub-pages keep their own builders and
-- refresh through their frames' OnShow handlers.
local function CreateCharactersHub(panel)
    ns.UI.CharactersHub = panel

    local subTabs = {
        { key = "overview", label = L.WM_HUB_TAB_OVERVIEW, create = function(frame)
            if ns.UI.CreateOverviewPanel then
                ns.UI.CreateOverviewPanel(frame)
            end
        end },
        { key = "characters", label = L.WM_HUB_TAB_LIST, create = CreateCharacters },
        { key = "names", label = L.WM_HUB_TAB_NAMES, create = function(frame)
            if ns.UI.CreateNamesPanel then
                ns.UI.CreateNamesPanel(frame)
            end
        end },
    }

    panel.subFrames = {}
    panel.subButtons = {}

    local previous
    for _, sub in ipairs(subTabs) do
        local button = ns.UI:CreateButton(panel, sub.label, 110, 22, function()
            panel:SelectSubTab(sub.key)
        end)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            button:SetPoint("TOPLEFT", 0, 0)
        end
        panel.subButtons[sub.key] = button
        previous = button

        local frame = CreateFrame("Frame", nil, panel)
        frame:SetPoint("TOPLEFT", 0, -28)
        frame:SetSize(948, 486)
        frame:Hide()
        sub.create(frame)
        panel.subFrames[sub.key] = frame
    end

    function panel:SelectSubTab(key)
        self.activeSubTab = key
        for subKey, frame in pairs(self.subFrames) do
            frame:SetShown(subKey == key)
        end
        for subKey, button in pairs(self.subButtons) do
            button:SetButtonState(subKey == key and "PUSHED" or "NORMAL")
        end
        local frame = self.subFrames[key]
        if frame and frame.refresh then
            ns:SafeCall("characters:subtab:" .. key, frame.refresh, frame)
        end
    end

    panel.refresh = function(self)
        local frame = self.subFrames and self.subFrames[self.activeSubTab or "overview"]
        if frame and frame.refresh then
            frame.refresh(frame)
        end
    end

    panel:SetScript("OnShow", function(self)
        self:SelectSubTab(self.activeSubTab or "overview")
    end)

    panel:SelectSubTab("overview")
end

function ns.UI:SelectCharactersSubTab(key)
    local hub = ns.UI.CharactersHub
    if hub and hub.SelectSubTab then
        hub:SelectSubTab(key)
    end
end

ns.UI:RegisterTab("characters", L.WM_UI_TAB_CHARACTERS, CreateCharactersHub)
