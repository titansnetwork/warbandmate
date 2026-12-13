local addonName, ns = ...
local L = ns.L

local function CreateFeatureBlock(parent, module, feature)
    local block = CreateFrame("Frame", nil, parent)
    block:SetWidth(860)
    block.module = module
    block.feature = feature

    local background = block:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(1, 1, 1, 0.03)
    block.background = background

    block.checkbox = ns.UI:CreateCheckbox(block, feature.name or feature.id, false, function(_, checked)
        ns.FeatureModules:SetFeatureEnabled(module.id, feature.id, checked)
        if ns.UI.Modules then
            ns.UI.Modules:Refresh()
        end
    end)
    block.checkbox:SetPoint("TOPLEFT", 10, -8)

    block.description = block:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    block.description:SetPoint("TOPLEFT", 34, -32)
    block.description:SetWidth(800)
    block.description:SetJustifyH("LEFT")
    block.description:SetText(feature.description or "")

    block.options = {}
    local optionY = -56
    for _, option in ipairs(feature.options or {}) do
        if option.type == "boolean" then
            local checkbox = ns.UI:CreateCheckbox(block, option.name or option.key, false, function(_, checked)
                ns.FeatureModules:SetFeatureOption(module.id, feature.id, option.key, checked)
                if ns.UI.Modules then
                    ns.UI.Modules:Refresh()
                end
            end)
            checkbox:SetPoint("TOPLEFT", 34, optionY)

            local description = block:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            description:SetPoint("TOPLEFT", 64, optionY - 20)
            description:SetWidth(770)
            description:SetJustifyH("LEFT")
            description:SetText(option.description or "")

            block.options[#block.options + 1] = {
                frame = checkbox,
                option = option,
                description = description,
            }

            optionY = optionY - (option.description and option.description ~= "" and 48 or 30)
        end
    end

    local height = math.max(64, -optionY + 14)
    block:SetHeight(height)
    block.height = height
    return block
end

local function CreateModuleSection(parent, module)
    local section = CreateFrame("Frame", nil, parent)
    section:SetWidth(880)
    section.module = module

    section.title = section:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    section.title:SetPoint("TOPLEFT", 0, 0)
    section.title:SetText(module.name or module.id)

    section.description = section:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    section.description:SetPoint("TOPLEFT", 0, -28)
    section.description:SetWidth(860)
    section.description:SetJustifyH("LEFT")
    section.description:SetText(module.description or "")

    section.blocks = {}
    local y = -56
    for _, feature in ipairs(module.features or {}) do
        local block = CreateFeatureBlock(section, module, feature)
        block:SetPoint("TOPLEFT", 0, -y)
        section.blocks[#section.blocks + 1] = block
        y = y + block.height + 8
    end

    section:SetHeight(-y + 34)
    section.height = -y + 34
    return section
end

local function CreateModulesTab(panel)
    ns.UI.Modules = panel
    panel.sections = {}

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetText(L.WM_ENHANCE_TITLE)

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    subtitle:SetPoint("TOPLEFT", 0, -26)
    subtitle:SetWidth(920)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText(L.WM_ENHANCE_SUBTITLE)

    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -50)
    scroll:SetPoint("BOTTOMRIGHT", -28, -28)

    local child = CreateFrame("Frame")
    child:SetWidth(890)
    child:SetHeight(1)
    scroll:SetScrollChild(child)

    panel.scroll = scroll
    panel.child = child

    local function BuildSections()
        for _, section in ipairs(panel.sections) do
            section:Hide()
        end
        panel.sections = {}

        local y = 0
        for _, module in ipairs(ns.FeatureModules:GetModules()) do
            local section = CreateModuleSection(child, module)
            section:SetPoint("TOPLEFT", 0, -y)
            panel.sections[#panel.sections + 1] = section
            y = y + section.height + 16
        end

        if #panel.sections == 0 then
            local empty = child:CreateFontString(nil, "ARTWORK", "GameFontDisable")
            empty:SetPoint("TOPLEFT", 8, -8)
            empty:SetText(L.WM_ENHANCE_EMPTY)
            panel.empty = empty
        elseif panel.empty then
            panel.empty:Hide()
        end

        child:SetHeight(math.max(1, y + 10))
    end

    local status = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 0, 0)
    status:SetText("")
    panel.status = status

    function panel:Refresh()
        if #ns.FeatureModules:GetModules() ~= #self.sections then
            BuildSections()
        end

        for _, section in ipairs(self.sections) do
            local module = section.module
            for _, block in ipairs(section.blocks) do
                local enabled = ns.FeatureModules:IsFeatureEnabled(module.id, block.feature.id)
                block.checkbox:SetChecked(enabled)
                block.description:SetAlpha(enabled and 1 or 0.6)
                block.background:SetColorTexture(1, 1, 1, enabled and 0.055 or 0.025)

                for _, entry in ipairs(block.options) do
                    entry.frame:SetChecked(
                        ns.FeatureModules:GetFeatureOption(module.id, block.feature.id, entry.option.key)
                            and true
                            or false
                    )
                    entry.frame:SetEnabled(enabled)
                    entry.frame.label:SetAlpha(enabled and 1 or 0.4)
                    entry.description:SetAlpha(enabled and 0.85 or 0.35)
                end
            end
        end

        self.status:SetText(ns.FeatureModules:GetStatusText())
    end

    BuildSections()

    panel.refresh = panel.Refresh
    panel:SetScript("OnShow", function(self)
        self:Refresh()
    end)
    panel:Refresh()
end

ns.UI:RegisterTab("enhance", L.WM_UI_TAB_ENHANCE, CreateModulesTab)
