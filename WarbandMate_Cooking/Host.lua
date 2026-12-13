local addonName, ns = ...
local L = ns.L

local LIST_WIDTH = 590
local ROW_HEIGHT = 32
local MAX_ROWS = 12
local MODES = { "all", "learned", "craftable" }
local MODE_LABELS = {
    all = L.WM_COOK_ALL,
    learned = L.WM_COOK_LEARNED,
    craftable = L.WM_COOK_CRAFTABLE,
}

local function CreateCookingTab(panel)
    local hostUI = WarbandMateAPI:GetUI()
    if not hostUI then
        return
    end

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_COOK_TITLE)

    panel.summary = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.summary:SetPoint("TOPLEFT", 0, -28)
    panel.summary:SetText("")

    local search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    search:SetSize(240, 20)
    search:SetPoint("TOPLEFT", 0, -52)
    search:SetAutoFocus(false)
    search:SetScript("OnTextChanged", function(self)
        panel.filter = string.lower(self:GetText() or "")
        panel:Refresh()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    panel.search = search

    local filterButton = hostUI:CreateButton(panel, "", 100, 22, function()
        local nextIndex = 1
        for index, mode in ipairs(MODES) do
            if mode == panel.filterMode then
                nextIndex = index + 1
                break
            end
        end
        if nextIndex > #MODES then
            nextIndex = 1
        end
        panel.filterMode = MODES[nextIndex]
        panel:Refresh()
    end)
    filterButton:SetPoint("LEFT", search, "RIGHT", 8, 0)
    panel.filterButton = filterButton

    local scanButton = hostUI:CreateButton(panel, L.WM_COOK_SCAN, 100, 22, function()
        local ok, count = ns.Cooking:Scan()
        if not ok then
            WarbandMateAPI:Print(tostring(count))
        else
            WarbandMateAPI:Print(string.format(L.WM_COOK_SCANNED, count or 0))
        end
        panel:Refresh()
    end)
    scanButton:SetPoint("TOPRIGHT", 0, -50)
    panel.scanButton = scanButton

    panel.lastScan = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    panel.lastScan:SetPoint("TOPLEFT", 0, -78)
    panel.lastScan:SetText("")

    panel.empty = panel:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    panel.empty:SetPoint("TOPLEFT", 0, -106)
    panel.empty:SetText(L.WM_COOK_NO_DATA)

    local listScroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 0, -100)
    listScroll:SetSize(LIST_WIDTH, 386)
    listScroll:EnableMouseWheel(true)
    listScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, self:GetVerticalScrollRange() or 0)
        local value = (self:GetVerticalScroll() or 0) - delta * (ROW_HEIGHT + 2) * 3
        self:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
    end)
    local listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(LIST_WIDTH, 1)
    listScroll:SetScrollChild(listContent)
    panel.listScroll = listScroll
    panel.listContent = listContent

    panel.rows = {}
    local function EnsureRows(count)
        while #panel.rows < count do
            local index = #panel.rows + 1
            local row = CreateFrame("Button", nil, listContent)
            row:SetSize(LIST_WIDTH, ROW_HEIGHT)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * (ROW_HEIGHT + 2))

            local bg = row:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0.06)
            row.bg = bg

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(20, 20)
            icon:SetPoint("LEFT", 4, 0)
            row.icon = icon

            local name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            name:SetPoint("LEFT", 30, 0)
            name:SetWidth(300)
            name:SetJustifyH("LEFT")
            row.name = name

            local info = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
            info:SetPoint("LEFT", 340, 0)
            info:SetWidth(240)
            info:SetJustifyH("LEFT")
            row.info = info

            row:SetScript("OnClick", function(self)
                if self.recipeID then
                    panel.selectedID = self.recipeID
                    panel:Refresh()
                end
            end)
            row:SetScript("OnMouseWheel", function(self, delta)
                local maxScroll = math.max(0, listScroll:GetVerticalScrollRange() or 0)
                local value = (listScroll:GetVerticalScroll() or 0) - delta * (ROW_HEIGHT + 2) * 3
                listScroll:SetVerticalScroll(math.min(maxScroll, math.max(0, value)))
            end)

            panel.rows[index] = row
        end
    end
    panel.EnsureRows = EnsureRows

    local detail = CreateFrame("Frame", nil, panel, "BackdropTemplate")
    detail:SetPoint("TOPLEFT", 620, -100)
    detail:SetSize(330, 400)
    detail:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    panel.detail = detail

    panel.detailName = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    panel.detailName:SetPoint("TOPLEFT", 12, -12)
    panel.detailName:SetWidth(300)
    panel.detailName:SetJustifyH("LEFT")

    panel.detailInfo = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailInfo:SetPoint("TOPLEFT", 12, -36)
    panel.detailInfo:SetWidth(300)
    panel.detailInfo:SetJustifyH("LEFT")

    panel.detailReagents = detail:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.detailReagents:SetPoint("TOPLEFT", 12, -72)
    panel.detailReagents:SetWidth(300)
    panel.detailReagents:SetJustifyH("LEFT")
    panel.detailReagents:SetSpacing(2)

    function panel:GetSelected(recipes)
        for _, recipe in ipairs(recipes) do
            if recipe.id == self.selectedID then
                return recipe
            end
        end
        return recipes[1]
    end

    function panel:Refresh()
        local recipes = ns.Cooking:Search(self.filter or "", self.filterMode or "all")
        local current = ns.Cooking:GetCurrent()
        local total = current and current.recipeCount or 0
        local skill = current and current.skill or 0
        local maxSkill = current and current.maxSkill or 0

        self.summary:SetText(string.format(L.WM_COOK_SUMMARY, L.WM_COOK_SKILL, skill, maxSkill, total))
        self.filterButton:SetText(MODE_LABELS[self.filterMode or "all"])
        self.empty:SetShown(#recipes == 0)
        if #recipes == 0 then
            self.empty:SetText(current and L.WM_COOK_EMPTY or L.WM_COOK_NO_DATA)
        end

        local lastScan = ns.Cooking:GetLastScan()
        if lastScan and lastScan > 0 then
            self.lastScan:SetText(string.format(L.WM_COOK_LAST_SCAN, date("%Y-%m-%d %H:%M", lastScan)))
        else
            self.lastScan:SetText("")
        end

        local selected = self:GetSelected(recipes)
        self.selectedID = selected and selected.id or nil

        local rowCount = math.min(#recipes, 120)
        self:EnsureRows(rowCount)
        self.listContent:SetHeight(math.max(1, rowCount * (ROW_HEIGHT + 2)))
        local maxScroll = math.max(0, self.listScroll:GetVerticalScrollRange() or 0)
        if (self.listScroll:GetVerticalScroll() or 0) > maxScroll then
            self.listScroll:SetVerticalScroll(maxScroll)
        end

        for index, row in ipairs(self.rows) do
            local recipe = recipes[index]
            if recipe then
                row.recipeID = recipe.id
                row.icon:SetTexture(recipe.icon or 134400)
                row.name:SetText(recipe.name or L.WM_COOK_UNKNOWN)
                row.name:SetTextColor(recipe.learned and 1 or 0.55, recipe.learned and 1 or 0.55, recipe.learned and 1 or 0.55)
                local info = string.format("%s %d", L.WM_COOK_CRAFTABLE, recipe.craftableCount or 0)
                if recipe.difficulty ~= nil then
                    info = info .. " · " .. tostring(recipe.difficulty)
                end
                row.info:SetText(info)
                row.bg:SetColorTexture(
                    recipe.id == (selected and selected.id) and 0.2 or 1,
                    recipe.id == (selected and selected.id) and 0.55 or 1,
                    recipe.id == (selected and selected.id) and 0.9 or 1,
                    recipe.id == (selected and selected.id) and 0.35 or 0.03
                )
                row:Show()
            else
                row.recipeID = nil
                row:Hide()
            end
        end

        if selected then
            self.detail:Show()
            self.detailName:SetText(selected.name or L.WM_COOK_UNKNOWN)
            self.detailInfo:SetText(string.format(
                "%s: %d\n%s: %d\n%s: %s",
                L.WM_COOK_SKILL, current and current.skill or 0,
                L.WM_COOK_CRAFTABLE, selected.craftableCount or 0,
                L.WM_COOK_LEARNED, selected.learned and L.WM_COOK_LEARNED or L.WM_COOK_UNLEARNED
            ))

            local lines = {}
            for _, reagent in ipairs(ns.Cooking:GetReagentStatus(selected)) do
                local name = reagent.name or tostring(reagent.itemID or "?")
                if reagent.have ~= nil then
                    lines[#lines + 1] = string.format(L.WM_COOK_HAVE, name, reagent.have, reagent.need)
                else
                    lines[#lines + 1] = string.format("%s x%d", name, reagent.need)
                end
            end
            if #lines == 0 then
                lines[1] = L.WM_COOK_REAGENTS .. ": -"
            end
            self.detailReagents:SetText(table.concat(lines, "\n"))
            self.detail:Show()
        else
            self.detail:Hide()
        end
    end

    panel.filter = ""
    panel.filterMode = "all"
    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    panel:Refresh()
end

local ok = WarbandMateAPI:RegisterPlugin({
    id = "cooking",
    pluginApi = 2,
    version = "1.0.0",
    name = L.WM_COOK_CORE_ADDON_NAME,
    tabs = {
        {
            id = "cooking",
            name = L.WM_COOK_TAB,
            group = "profession",
            subOf = "professions",
            create = CreateCookingTab,
        },
    },
})

if ok and WarbandMateAPI.RegisterCommand then
    WarbandMateAPI:RegisterCommand("cook", {
        usage = "/wm cook",
        help = L.WM_COOK_COMMANDS_OPEN,
        run = function()
            if WarbandMateAPI.OpenProfessionTab then
                WarbandMateAPI:OpenProfessionTab("cooking")
            else
                WarbandMateAPI:ToggleTab("cooking")
            end
        end,
    })
end
