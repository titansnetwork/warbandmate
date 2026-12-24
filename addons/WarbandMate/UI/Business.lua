local addonName, ns = ...

local UI = ns.UI
local Data = UI.Data

-- Business components built from the standard GUI library. They follow the
-- official WoW UI concepts (class icons/colors, item buttons with quality
-- borders and stack counts, spell/toy buttons, money frame, profession and
-- recipe rows) without overwriting Blizzard frames.

local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:0:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:0:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:0:0|t"

local function FormatCoinIcons(copper)
    copper = math.floor(tonumber(copper) or 0)
    local sign = copper < 0 and "-" or ""
    copper = math.abs(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local rest = copper % 100
    return string.format("%s%d%s %02d%s %02d%s", sign, gold, GOLD_ICON, silver, SILVER_ICON, rest, COPPER_ICON)
end

-- Quality border / icon button (aligned with the official ItemButton concept).
local function BuildIconButton(parent, opts)
    opts = opts or {}
    local size = opts.size or UI.Style.sizes.iconMd
    local button = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    button:SetSize(size, size)
    if opts.x or opts.y then
        button:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    UI:ApplySurface(button, {
        radius = UI.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    button.icon = icon
    local count = UI:CreateLabel(button, {
        kind = "value",
        point = "BOTTOMRIGHT",
        x = -2,
        y = 1,
        align = "right",
    })
    if count.SetDrawLayer then
        count:SetDrawLayer("OVERLAY", 2)
    end
    if count.SetWordWrap then count:SetWordWrap(false) end
    count:SetText("")
    button.count = count
    local currentTooltip = opts.tooltip
    UI:AttachTooltip(button, function()
        if type(currentTooltip) == "function" then
            return currentTooltip()
        end
        if currentTooltip ~= nil then
            return currentTooltip
        end
        if button._nativeTooltip then
            return { native = button._nativeTooltip }
        end
        return button._tooltipText
    end)
    local function updateHover(inside)
        button._hovered = inside and true or false
        local border = inside and UI.Style.colors.borderFocus or button._qualityColor or UI.Style.colors.border
        UI:SetBackdropColors(button, nil, border)
        if inside then
            UI:SetGlow(button, "accent", ((UI.Style.effects or {}).focusGlow or {})[4] or 0.32)
        elseif button._qualityColor then
            UI:SetGlow(button, button._qualityColor, 0.14)
        else
            UI:SetGlow(button, nil)
        end
    end
    button:HookScript("OnEnter", function() updateHover(true) end)
    button:HookScript("OnLeave", function() updateHover(false) end)
    if opts.onClick then
        button:SetScript("OnClick", function(clicked, ...)
            if clicked._disabled then return end
            opts.onClick(clicked, ...)
        end)
    end
    function button:SetControlEnabled(enabled)
        self._disabled = not enabled
        if self.Enable and self.Disable then
            if enabled then self:Enable() else self:Disable() end
        end
        if self.SetAlpha then
            self:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
    end
    button.currentTooltip = currentTooltip
    return button
end

function UI:CreateItemButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    local function applyQuality(color)
        button._qualityColor = color
        if color then
            UI:SetBackdropColors(button, nil, { color[1], color[2], color[3], 0.95 })
            if not button._hovered then
                UI:SetGlow(button, color, 0.14)
            end
        end
    end
    function button:SetItem(itemOrID, extra)
        local item
        if type(itemOrID) == "table" then
            if itemOrID.id or itemOrID.itemID then
                item = Data.Item(itemOrID.id or itemOrID.itemID, {
                    count = itemOrID.count or (extra and extra.count),
                    name = itemOrID.name,
                    icon = itemOrID.icon or itemOrID.texture,
                    quality = itemOrID.quality,
                })
            else
                item = itemOrID
            end
        else
            item = Data.Item(itemOrID, extra)
        end
        self._item = item
        self.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        applyQuality(item.qualityColor or Data.QualityColor(item.quality))
        local countValue = (extra and tonumber(extra.count)) or tonumber(item.count) or 0
        if opts.showCount ~= false then
            if countValue > 1 then
                self.count:SetText(tostring(countValue))
            elseif countValue == 1 and opts.showSingleCount then
                self.count:SetText("1")
            else
                self.count:SetText("")
            end
        end
        local itemID = tonumber(item.id or item.itemID)
        if itemID and itemID > 0 then
            self._nativeTooltip = {
                kind = "item",
                id = itemID,
                itemID = itemID,
                link = type(item.link) == "string" and item.link or nil,
                name = item.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = item.link or item.name
        if UI.ItemLevel then
            UI.ItemLevel.TrackCustomButton(self, item, extra)
        end
        return self
    end
    function button:SetCount(countValue)
        countValue = tonumber(countValue) or 0
        if opts.showCount ~= false and countValue > 1 then
            self.count:SetText(tostring(countValue))
        else
            self.count:SetText("")
        end
    end
    function button:GetItem()
        return self._item
    end
    if opts.itemID or opts.item then
        button:SetItem(opts.item or opts.itemID, opts)
    end
    return button
end

function UI:CreateSpellButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    function button:SetSpell(spellID)
        local spell = type(spellID) == "table" and spellID or Data.Spell(spellID)
        self._spell = spell or { id = spellID or 0, name = "", icon = "Interface\\Icons\\INV_Misc_QuestionMark" }
        self.icon:SetTexture(self._spell.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.count:SetText("")
        local spellID = tonumber(self._spell.id)
        if spellID and spellID > 0 then
            self._nativeTooltip = {
                kind = "spell",
                id = spellID,
                spellID = spellID,
                name = self._spell.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = self._spell.name
        return self
    end
    function button:GetSpell()
        return self._spell
    end
    if opts.spellID or opts.spell then
        button:SetSpell(opts.spell or opts.spellID)
    end
    return button
end

function UI:CreateToyButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    function button:SetToy(itemID, extra)
        local toy = Data.Toy(itemID, extra)
        self._toy = toy
        self._item = toy.item
        self.icon:SetTexture(toy.icon or toy.item.icon)
        self._qualityColor = toy.qualityColor or Data.QualityColor(toy.quality)
        if self._qualityColor then
            local c = self._qualityColor
            local alpha = toy.collected and 0.95 or 0.45
            UI:SetBackdropColors(self, nil, { c[1], c[2], c[3], alpha })
            UI:SetGlow(self, c, toy.collected and 0.16 or 0.08)
        end
        if opts.dimUncollected and not toy.collected then
            self.icon:SetAlpha(0.45)
        else
            self.icon:SetAlpha(1)
        end
        local toyID = tonumber(toy.id)
        if toyID and toyID > 0 then
            self._nativeTooltip = {
                kind = "toy",
                id = toyID,
                itemID = toyID,
                name = toy.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = toy.name
        local extraCount = extra and tonumber(extra.count) or nil
        if extraCount and opts.showCount ~= false and extraCount > 1 then
            self.count:SetText(tostring(extraCount))
        else
            self.count:SetText("")
        end
        return self
    end
    function button:GetToy()
        return self._toy
    end
    if opts.itemID or opts.toy then
        button:SetToy(opts.toy or opts.itemID, opts)
    end
    return button
end

local function ResolveCharacterClass(character)
    local info = Data.ClassInfo(character.classFile or character.classToken, character.classID)
    if info.token ~= "UNKNOWN" then
        return info
    end
    local candidates = { character.className, character.class }
    for _, name in ipairs(candidates) do
        if type(name) == "string" and name ~= "" then
            local byName = Data.ClassInfo(name)
            if byName.token ~= "UNKNOWN" then
                return byName
            end
        end
    end
    return info
end

local function BuildCollectionButton(parent, opts, kind)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    local dataKey = "_" .. kind
    function button:SetControlFromData(data)
        self[dataKey] = data
        self._item = data.item
        self.icon:SetTexture(data.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local qcolor = data.qualityColor or Data.QualityColor(data.quality)
        self._qualityColor = qcolor
        if qcolor then
            local c = qcolor
            local collected = data.collected
            local alpha = (collected == false and opts.dimUncollected ~= false) and 0.45 or 0.95
            UI:SetBackdropColors(self, nil, { c[1], c[2], c[3], alpha })
            UI:SetGlow(self, c, collected == false and 0.08 or 0.16)
        end
        if opts.dimUncollected and data.collected == false then
            self.icon:SetAlpha(0.45)
        else
            self.icon:SetAlpha(1)
        end
        local controlKind = kind or "item"
        local dataID = tonumber(data.id or data.itemID or data.spellID or data.mountID or data.speciesID)
        if dataID and dataID > 0 then
            self._nativeTooltip = {
                kind = controlKind,
                id = dataID,
                itemID = (controlKind == "item" or controlKind == "toy" or controlKind == "transmog")
                    and dataID or tonumber(data.itemID),
                spellID = controlKind == "spell" and dataID or tonumber(data.spellID),
                mountID = controlKind == "mount" and (tonumber(data.mountID) or dataID) or nil,
                speciesID = controlKind == "pet" and dataID or nil,
                name = data.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = data.name or ""
        return self
    end
    return button, dataKey
end

function UI:CreateMountButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    function button:SetMount(mountID, extra)
        local mount = Data.Mount(mountID, extra)
        self._mount = mount
        self.icon:SetTexture(mount.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self._qualityColor = nil
        if mount.collected then
            UI:SetBackdropColors(self, nil, { 0.45, 0.86, 0.55, 0.9 })
            UI:SetGlow(self, "good", 0.14)
        else
            UI:SetBackdropColors(self, nil, "border")
            UI:SetGlow(self, nil)
        end
        if opts.dimUncollected and not mount.collected then
            self.icon:SetAlpha(0.45)
        else
            self.icon:SetAlpha(1)
        end
        local mountIDValue = tonumber(mount.mountID or mount.id)
        local mountSpellID = tonumber(mount.spellID)
        local mountItemID = tonumber(mount.itemID)
        if (mountIDValue and mountIDValue > 0) or (mountSpellID and mountSpellID > 0)
            or (mountItemID and mountItemID > 0)
        then
            self._nativeTooltip = {
                kind = "mount",
                id = mountIDValue or 0,
                mountID = mountIDValue,
                spellID = mountSpellID,
                itemID = mountItemID,
                name = mount.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = mount.name or ""
        self.count:SetText("")
        return self
    end
    function button:GetMount()
        return self._mount
    end
    if opts.mountID or opts.mount then
        button:SetMount(opts.mount or opts.mountID, opts)
    end
    return button
end

function UI:CreatePetButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    function button:SetPet(speciesID, extra)
        local pet = Data.Pet(speciesID, extra)
        self._pet = pet
        self.icon:SetTexture(pet.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self._qualityColor = nil
        if pet.collected then
            UI:SetBackdropColors(self, nil, { 0.45, 0.86, 0.55, 0.9 })
            UI:SetGlow(self, "good", 0.14)
        else
            UI:SetBackdropColors(self, nil, "border")
            UI:SetGlow(self, nil)
        end
        if opts.dimUncollected and not pet.collected then
            self.icon:SetAlpha(0.45)
        else
            self.icon:SetAlpha(1)
        end
        local extraTable = type(extra) == "table" and extra or nil
        local petSpeciesID = tonumber(pet.speciesID or pet.id)
        local petGUID = extraTable and (extraTable.petID or extraTable.petGUID) or nil
        local petItemID = tonumber(pet.itemID or (extraTable and extraTable.itemID))
        if (petSpeciesID and petSpeciesID > 0) or (type(petGUID) == "string" and petGUID ~= "")
            or (petItemID and petItemID > 0)
        then
            self._nativeTooltip = {
                kind = "pet",
                id = petSpeciesID or 0,
                speciesID = petSpeciesID,
                petID = type(petGUID) == "string" and petGUID ~= "" and petGUID or nil,
                itemID = petItemID,
                name = pet.name,
                description = pet.description,
                sourceText = pet.sourceText,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = pet.name or ""
        self.count:SetText("")
        return self
    end
    function button:GetPet()
        return self._pet
    end
    if opts.speciesID or opts.pet then
        button:SetPet(opts.pet or opts.speciesID, opts)
    end
    return button
end

function UI:CreateTransmogButton(parent, opts)
    opts = opts or {}
    local button = BuildIconButton(parent, opts)
    function button:SetTransmog(itemID, extra)
        local app = Data.Transmog(itemID, extra)
        self._transmog = app
        self._item = app.item
        self.icon:SetTexture(app.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local qcolor = app.qualityColor or Data.QualityColor(app.quality)
        self._qualityColor = qcolor
        if qcolor then
            local c = qcolor
            local alpha = app.collected and 0.95 or 0.45
            UI:SetBackdropColors(self, nil, { c[1], c[2], c[3], alpha })
            UI:SetGlow(self, c, app.collected and 0.16 or 0.08)
        end
        if opts.dimUncollected and not app.collected then
            self.icon:SetAlpha(0.45)
        else
            self.icon:SetAlpha(1)
        end
        local transmogItemID = tonumber(app.itemID or app.id)
        if transmogItemID and transmogItemID > 0 then
            self._nativeTooltip = {
                kind = "transmog",
                id = transmogItemID,
                itemID = transmogItemID,
                link = type(app.item and app.item.link) == "string" and app.item.link or nil,
                name = app.name,
            }
        else
            self._nativeTooltip = nil
        end
        self._tooltipText = app.name or ""
        self.count:SetText("")
        return self
    end
    function button:GetTransmog()
        return self._transmog
    end
    if opts.itemID or opts.transmog then
        button:SetTransmog(opts.transmog or opts.itemID, opts)
    end
    return button
end

local COLLECTION_KIND_ALIASES = {
    item = "item",
    spell = "spell",
    toy = "toy",
    mount = "mount",
    pet = "pet",
    transmog = "transmog",
}

function UI:CreateCollectionRow(parent, opts)
    opts = opts or {}
    local kind = COLLECTION_KIND_ALIASES[opts.kind or "item"] or "item"
    local width = opts.width or 440
    local height = opts.height or UI.Style.sizes.rowHeightSingle or 32
    local rightWidth = opts.rightWidth or 96
    local nameWidth = math.min(opts.nameWidth or math.floor(width * 0.42),
        math.max(80, width - rightWidth - 120))
    local metaX = 34 + nameWidth + 8
    local metaAvailable = math.max(40, width - rightWidth - 10 - metaX)
    local metaWidth = math.max(40, math.min(opts.metaWidth or metaAvailable, metaAvailable))
    local row = UI:CreateCard(parent, {
        width = width,
        height = height,
        onClick = opts.onClick,
        tooltip = opts.tooltip,
        x = opts.x,
        y = opts.y,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
        selected = opts.selected,
    })
    local buttonOpts = {
        size = opts.iconSize or 18,
        showCount = false,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 8,
        y = 0,
        dimUncollected = opts.dimUncollected,
        onClick = opts.onIconClick,
    }
    local button
    local setterName
    if kind == "spell" then
        button = self:CreateSpellButton(row, buttonOpts)
        setterName = "SetSpell"
    elseif kind == "toy" then
        button = self:CreateToyButton(row, buttonOpts)
        setterName = "SetToy"
    elseif kind == "mount" then
        button = self:CreateMountButton(row, buttonOpts)
        setterName = "SetMount"
    elseif kind == "pet" then
        button = self:CreatePetButton(row, buttonOpts)
        setterName = "SetPet"
    elseif kind == "transmog" then
        button = self:CreateTransmogButton(row, buttonOpts)
        setterName = "SetTransmog"
    else
        button = self:CreateItemButton(row, buttonOpts)
        setterName = "SetItem"
    end
    if button.SetFrameLevel then
        local level = row.GetFrameLevel and row:GetFrameLevel() or 1
        button:SetFrameLevel(level + 2)
    end
    local nameLabel = UI:CreateLabel(row, {
        kind = "bodyStrong",
        point = "LEFT",
        x = 34,
        y = 0,
        width = nameWidth,
        wrap = false,
    })
    local metaLabel = UI:CreateLabel(row, {
        kind = "secondary",
        point = "LEFT",
        x = metaX,
        y = 0,
        width = metaWidth,
        wrap = false,
        color = "muted",
    })
    local rightLabel = UI:CreateLabel(row, {
        kind = "value",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -8,
        y = 0,
        width = rightWidth,
        align = "right",
        wrap = false,
    })
    row.iconButton = button
    row.nameLabel = nameLabel
    row.metaLabel = metaLabel
    row.rightLabel = rightLabel
    row.kind = kind
    local kindLabels = {
        item = ns.T("Item", "物品"),
        spell = ns.T("Spell", "技能"),
        toy = ns.T("Toy", "玩具"),
        mount = ns.T("Mount", "坐骑"),
        pet = ns.T("Pet", "宠物"),
        transmog = ns.T("Transmog", "幻化"),
    }
    function row:SetEntry(entry, extra)
        self._entry = entry or {}
        local e = self._entry
        local id
        local entryExtra = extra or {}
        if type(entry) == "table" then
            id = entry.id or entry.itemID or entry.spellID or entry.mountID or entry.speciesID
                or entry.petID or entry.mount or entry.pet or entry.toy or entry.item
            for key, value in pairs(entry) do
                if key ~= "id" and entryExtra[key] == nil then
                    entryExtra[key] = value
                end
            end
        else
            id = entry
        end
        local data
        if id and button[setterName] then
            button[setterName](button, id, entryExtra)
            data = button._item or button._spell or button._toy or button._mount
                or button._pet or button._transmog or button._entry
        else
            button._nativeTooltip = nil
            button._tooltipText = nil
            if button.Hide then button:Hide() end
        end
        local name = (type(e.name) == "string" and e.name ~= "" and e.name)
            or (data and data.name) or tostring(id or "")
        self.nameLabel:SetText(name)
        if data and data.qualityColor then
            local c = data.qualityColor
            if self.nameLabel.SetTextColor then
                self.nameLabel:SetTextColor(c[1], c[2], c[3])
            end
        elseif type(e.colorName) == "string" then
            UI:SetTextColor(self.nameLabel, e.colorName)
        else
            UI:SetTextColor(self.nameLabel, "value")
        end
        local metaText = e.meta or opts.meta
        if metaText == nil then
            if type(e.amount) == "number" then
                metaText = UI:FormatNumber(e.amount)
            elseif type(e.quantity) == "number" then
                metaText = "x" .. UI:FormatNumber(e.quantity)
            elseif type(e.count) == "number" and e.count > 1 then
                metaText = "x" .. UI:FormatNumber(e.count)
            elseif data and data.collected ~= nil then
                metaText = data.collected and ns.T("Collected", "已收集") or ns.T("Not collected", "未收集")
            else
                metaText = kindLabels[kind] or ""
            end
        end
        self.metaLabel:SetText(tostring(metaText or ""))
        local rightText = e.rightText
        if rightText == nil then
            rightText = opts.rightText or ""
        end
        self.rightLabel:SetText(tostring(rightText or ""))
        if type(e.rightColor) == "string" then
            UI:SetTextColor(self.rightLabel, e.rightColor)
        else
            UI:StyleText(self.rightLabel, "value")
        end
        if type(e.tooltip) == "string" and self.iconButton and self.iconButton.currentTooltip == nil then
            self.iconButton._tooltipText = name
        end
        return self
    end
    function row:SetData(entry, extra)
        return self:SetEntry(entry, extra)
    end
    function row:GetEntry()
        return self._entry
    end
    if opts.entry or opts.value ~= nil then
        row:SetEntry(opts.entry or opts.value, opts)
    end
    return row
end

function UI:CreateSpellRow(parent, opts)
    opts = opts or {}
    opts.kind = "spell"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreateItemRow(parent, opts)
    opts = opts or {}
    opts.kind = "item"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreateToyRow(parent, opts)
    opts = opts or {}
    opts.kind = "toy"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreateMountRow(parent, opts)
    opts = opts or {}
    opts.kind = "mount"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreatePetRow(parent, opts)
    opts = opts or {}
    opts.kind = "pet"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreateTransmogRow(parent, opts)
    opts = opts or {}
    opts.kind = "transmog"
    return self:CreateCollectionRow(parent, opts)
end

function UI:CreateSecureActionRow(parent, opts)
    opts = opts or {}
    local button = CreateFrame("Button", opts.name, parent, "SecureActionButtonTemplate")
    if opts.width and opts.height then
        button:SetSize(opts.width, opts.height)
    end
    if opts.attach ~= false and parent then
        button:SetAllPoints(parent)
    end
    if button.RegisterForClicks then
        -- Retail filters secure clicks by ActionButtonUseKeyDown; register both
        -- press and release so the button works regardless of that CVar.
        button:RegisterForClicks("AnyUp", "AnyDown")
    end
    local iconSize = opts.iconSize or 20
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(iconSize, iconSize)
    icon:SetPoint("LEFT", opts.iconX or 6, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    button.icon = icon
    function button:ClearAction()
        if self.SetAttribute then
            pcall(self.SetAttribute, self, "type", nil)
            pcall(self.SetAttribute, self, "spell", nil)
            pcall(self.SetAttribute, self, "macrotext", nil)
            pcall(self.SetAttribute, self, "unit", nil)
            pcall(self.SetAttribute, self, "checkselfcast", nil)
        end
        return self
    end
    function button:SetSpell(spellID, spellName)
        self._spellID = spellID
        self._spellName = spellName
        local spell = Data.Spell(spellID)
        self.icon:SetTexture((spell and spell.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
        if self.SetAttribute then
            pcall(self.SetAttribute, self, "macrotext", nil)
            pcall(self.SetAttribute, self, "type", "spell")
            local spellAttr = (type(spellName) == "string" and spellName ~= "") and spellName or spellID
            pcall(self.SetAttribute, self, "spell", spellAttr)
            pcall(self.SetAttribute, self, "unit", "player")
            pcall(self.SetAttribute, self, "checkselfcast", true)
        end
        return self
    end
    function button:SetItem(itemID)
        if self.SetAttribute then
            pcall(self.SetAttribute, self, "spell", nil)
            pcall(self.SetAttribute, self, "unit", nil)
            pcall(self.SetAttribute, self, "checkselfcast", nil)
            pcall(self.SetAttribute, self, "type", "macro")
            pcall(self.SetAttribute, self, "macrotext", "/use item:" .. tostring(itemID))
        end
        return self
    end
    function button:SetToy(toyID)
        return self:SetItem(toyID)
    end
    function button:ClearSpell()
        if self.SetAttribute then
            pcall(self.SetAttribute, self, "type", nil)
            pcall(self.SetAttribute, self, "spell", nil)
            pcall(self.SetAttribute, self, "macrotext", nil)
            pcall(self.SetAttribute, self, "unit", nil)
            pcall(self.SetAttribute, self, "checkselfcast", nil)
        end
        return self
    end
    if opts.tooltip then
        self:AttachTooltip(button, opts.tooltip)
    end
    return button
end

function UI:CreateCharacterRow(parent, opts)
    opts = opts or {}
    local twoLine = opts.twoLine and true or false
    local width = opts.width or 440
    local height = opts.height or (twoLine
        and (UI.Style.sizes.rowHeightDouble or 42)
        or (UI.Style.sizes.rowHeightSingle or 32))
    local rightWidth = opts.rightWidth or 90
    local nameWidth = math.min(opts.nameWidth or math.floor(width * 0.42),
        math.max(80, width - rightWidth - 100))
    local metaX = 30 + nameWidth + 8
    local metaAvailable = math.max(40, width - rightWidth - 10 - metaX)
    local metaWidth = math.max(40, math.min(opts.metaWidth or metaAvailable, metaAvailable))
    local row = UI:CreateCard(parent, {
        width = width,
        height = height,
        onClick = opts.onClick,
        tooltip = opts.tooltip,
        x = opts.x,
        y = opts.y,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
        selected = opts.selected,
    })
    local classIcon = row:CreateTexture(nil, "ARTWORK")
    classIcon:SetSize(opts.iconSize or UI.Style.sizes.iconSm, opts.iconSize or UI.Style.sizes.iconSm)
    classIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    classIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    if twoLine then
        classIcon:SetPoint("TOPLEFT", 8, -7)
    else
        classIcon:SetPoint("LEFT", 8, 0)
    end
    row.classIcon = classIcon
    local nameLabel
    local metaLabel
    local rightLabel
    if twoLine then
        local lineNameWidth = math.max(60, width - 30 - rightWidth - 10)
        nameLabel = UI:CreateLabel(row, {
            kind = "bodyStrong",
            point = "TOPLEFT",
            x = 30,
            y = -7,
            width = lineNameWidth,
            wrap = false,
        })
        metaLabel = UI:CreateLabel(row, {
            kind = "secondary",
            point = "TOPLEFT",
            x = 30,
            y = -23,
            width = math.max(60, width - 38),
            wrap = false,
            color = "muted",
        })
        rightLabel = UI:CreateLabel(row, {
            kind = "secondary",
            point = "TOPRIGHT",
            x = -8,
            y = -8,
            width = rightWidth,
            align = "right",
            wrap = false,
            color = "muted",
        })
    else
        nameLabel = UI:CreateLabel(row, {
            kind = "bodyStrong",
            point = "LEFT",
            x = 30,
            y = 0,
            width = nameWidth,
            wrap = false,
        })
        metaLabel = UI:CreateLabel(row, {
            kind = "secondary",
            point = "LEFT",
            x = metaX,
            y = 0,
            width = metaWidth,
            wrap = false,
            color = "muted",
        })
        rightLabel = UI:CreateLabel(row, {
            kind = "value",
            point = "RIGHT",
            relativePoint = "RIGHT",
            x = -8,
            y = 0,
            width = rightWidth,
            align = "right",
            wrap = false,
        })
    end
    row.twoLine = twoLine
    row.nameLabel = nameLabel
    row.metaLabel = metaLabel
    row.rightLabel = rightLabel
    row.rightLabel = rightLabel
    function row:SetCharacter(character)
        self._character = character or {}
        local char = self._character
        local class = ResolveCharacterClass(char)
        self.classIcon:SetTexture(class.icon)
        local color = class.color
        if self.nameLabel.SetTextColor then
            self.nameLabel:SetTextColor(color[1], color[2], color[3])
        end
        local name = char.name or char.charName or tostring(char.key or "?")
        self.nameLabel:SetText(name)
        local metaText
        if type(char.meta) == "string" then
            metaText = char.meta
        else
            local meta = {}
            if opts.showLevel ~= false and char.level then
                meta[#meta + 1] = string.format("%s %d", ns.T("Lv", "等级"), tonumber(char.level) or 0)
            end
            if opts.showRealm and char.realm and char.realm ~= "" then
                meta[#meta + 1] = tostring(char.realm)
            end
            metaText = table.concat(meta, " · ")
        end
        self.metaLabel:SetText(metaText or "")
        local rightText
        if char.rightText ~= nil then
            rightText = tostring(char.rightText)
        elseif opts.showItemLevel and char.ilvl then
            rightText = UI:FormatNumber(char.ilvl)
        elseif opts.showGold and char.gold then
            rightText = UI:FormatMoney(char.gold, { mode = "plain" })
        else
            rightText = char.zone or ""
        end
        self.rightLabel:SetText(rightText or "")
        UI:StyleText(self.rightLabel, "value")
        return self
    end
    function row:SetMeta(text)
        self.metaLabel:SetText(tostring(text or ""))
        return self
    end
    function row:SetRight(text)
        self.rightLabel:SetText(tostring(text or ""))
        return self
    end
    function row:GetCharacter()
        return self._character
    end
    function row:SetData(character)
        return self:SetCharacter(character)
    end
    if opts.character then
        row:SetCharacter(opts.character)
    end
    return row
end

function UI:CreateMoneyFrame(parent, opts)
    opts = opts or {}
    local width = opts.width or 150
    local height = opts.height or 20
    local frame = CreateFrame("Frame", opts.name, parent)
    frame:SetSize(width, height)
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    local label = UI:CreateLabel(frame, {
        kind = opts.kind or "value",
        text = "",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = 0,
        y = 0,
        width = width,
        align = opts.align or "right",
    })
    frame.label = label
    function frame:SetCopper(copper, plain)
        self._copper = tonumber(copper) or 0
        if plain or opts.mode == "plain" then
            self.label:SetText(UI:FormatMoney(self._copper, { mode = "plain" }))
        else
            self.label:SetText(FormatCoinIcons(self._copper))
        end
        return self
    end
    function frame:SetMoney(copper)
        return self:SetCopper(copper)
    end
    function frame:GetCopper()
        return self._copper or 0
    end
    if opts.copper then
        frame:SetCopper(opts.copper)
    end
    return frame
end

function UI:CreateProfessionRow(parent, opts)
    opts = opts or {}
    local width = opts.width or 300
    local height = opts.height or UI.Style.sizes.rowHeightSingle or 32
    local row = UI:CreateCard(parent, {
        width = width,
        height = height,
        x = opts.x,
        y = opts.y,
        onClick = opts.onClick,
        tooltip = opts.tooltip,
        selected = opts.selected,
    })
    local icon = UI:CreateIcon(row, {
        size = 18,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 8,
        y = 0,
    })
    local nameLabel = UI:CreateLabel(row, {
        kind = "bodyStrong",
        point = "LEFT",
        x = 30,
        y = 0,
        width = math.max(40, math.floor(width * 0.55) - 22),
        wrap = false,
    })
    local valueLabel = UI:CreateLabel(row, {
        kind = "value",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -8,
        y = 0,
        width = math.floor(width * 0.35),
        align = "right",
        wrap = false,
    })
    row.icon = icon
    row.nameLabel = nameLabel
    row.valueLabel = valueLabel
    function row:SetProfession(data)
        data = data or {}
        local profId = data.professionId or data.id
        local name = data.name or Data.ProfessionName(profId)
        self.nameLabel:SetText(tostring(name or ""))
        local iconSpec = data.icon
        if iconSpec == nil and profId and ns.Professions
            and type(ns.Professions.GetProfessionIcon) == "function" then
            local ok, value = pcall(ns.Professions.GetProfessionIcon, ns.Professions, profId)
            if ok then
                iconSpec = value
            end
        end
        if self.icon then
            self.icon:SetIcon(iconSpec)
        end
        local skill = tonumber(data.skill) or 0
        local maxSkill = tonumber(data.maxSkill) or 0
        if maxSkill > 0 then
            self.valueLabel:SetText(string.format("%d/%d", skill, maxSkill))
        else
            self.valueLabel:SetText(tostring(data.info or ""))
        end
        return self
    end
    if opts.profession or opts.name or opts.skill then
        row:SetProfession(opts)
    end
    return row
end

function UI:CreateRecipeRow(parent, opts)
    opts = opts or {}
    local width = opts.width or 456
    local height = opts.height or UI.Style.sizes.rowHeightSingle or 32
    local row = UI:CreateCard(parent, {
        width = width,
        height = height,
        x = opts.x,
        y = opts.y,
        onClick = opts.onClick,
        tooltip = opts.tooltip,
        selected = opts.selected,
    })
    if opts.tooltip == nil then
        self:AttachTooltip(row, function()
            if row._nativeTooltip then
                return { native = row._nativeTooltip }
            end
            return nil
        end)
    end
    local icon = UI:CreateIcon(row, {
        size = 18,
        point = "LEFT",
        relativePoint = "LEFT",
        x = 8,
        y = 0,
    })
    local nameLabel = UI:CreateLabel(row, {
        kind = "body",
        point = "LEFT",
        x = 30,
        y = 0,
        width = math.max(40, math.floor(width * 0.55) - 22),
        wrap = false,
    })
    local statusLabel = UI:CreateLabel(row, {
        kind = "secondary",
        point = "LEFT",
        x = math.floor(width * 0.58),
        y = 0,
        width = math.floor(width * 0.4),
        wrap = false,
    })
    local skillLabel = UI:CreateLabel(row, {
        kind = "value",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -8,
        y = 0,
        width = 60,
        align = "right",
        wrap = false,
    })
    row.icon = icon
    row.nameLabel = nameLabel
    row.statusLabel = statusLabel
    row.skillLabel = skillLabel
    function row:SetRecipe(recipe)
        recipe = recipe or {}
        local spellID = tonumber(recipe.spellID or recipe.spellId)
        local itemID = tonumber(recipe.itemID)
        local recipeID = tonumber(recipe.recipeID or recipe.id)
        local resolved = recipeID and recipeID > 0 and Data.Recipe and Data.Recipe(recipeID) or nil
        local name = recipe.name
        if not name and resolved then
            name = resolved.name
        end
        local iconSpec = recipe.icon or (resolved and resolved.icon) or nil
        if iconSpec == nil and itemID and itemID > 0 then
            local item = Data.Item and Data.Item(itemID) or nil
            iconSpec = item and item.icon or nil
        end
        if iconSpec == nil and spellID and spellID > 0 then
            local spell = Data.Spell and Data.Spell(spellID) or nil
            iconSpec = spell and spell.icon or nil
        end
        if self.icon then
            self.icon:SetIcon(iconSpec)
        end
        self.nameLabel:SetText(tostring(name or ns.T("Unknown Recipe", "未知配方")))
        local learned = recipe.learned
        if learned == nil then
            learned = recipe.known
        end
        local status = recipe.info or (learned and ns.T("Known", "已学") or ns.T("Unknown", "未学"))
        self.statusLabel:SetText(tostring(status or ""))
        self.skillLabel:SetText(recipe.skillUp and ("+" .. tostring(recipe.skillUp)) or "")
        local displayName = tostring(name or ns.T("Unknown Recipe", "未知配方"))
        if spellID and spellID > 0 then
            self._nativeTooltip = {
                kind = "spell",
                id = spellID,
                spellID = spellID,
                name = displayName,
            }
        elseif itemID and itemID > 0 then
            self._nativeTooltip = {
                kind = "item",
                id = itemID,
                itemID = itemID,
                link = type(recipe.link) == "string" and recipe.link or nil,
                name = displayName,
            }
        elseif recipeID and recipeID > 0 then
            self._nativeTooltip = {
                kind = "recipe",
                id = recipeID,
                recipeID = recipeID,
                name = displayName,
            }
        else
            self._nativeTooltip = nil
        end
        return self
    end
    function row:SetData(recipe)
        return self:SetRecipe(recipe)
    end
    if opts.recipe or opts.name then
        row:SetRecipe(opts.recipe or opts)
    end
    return row
end

-- Compact leveling progress bar + stats, modeled after the native-style
-- reference panel: a large level label, an eight-pixel layered XP bar with
-- outlined text and percentages over it, and a secondary stats row below.
function UI:CreateLevelingBar(parent, opts)
    opts = opts or {}
    local spacing = self.Style.spacing or {}
    local sizes = self.Style.sizes or {}
    local width = tonumber(opts.width) or sizes.levelingBarWidth or 450
    local height = tonumber(opts.height) or sizes.levelingHeight or 64
    local barHeight = tonumber(sizes.levelingBarHeight) or 12
    local barTop = tonumber(spacing.levelingBarTop) or 24
    local topOverlap = tonumber(spacing.levelingTopTextOverlap) or 3
    local topBottomY = -(barTop + topOverlap)
    local bottomY = -(barTop + barHeight + (tonumber(spacing.levelingBottomGap) or 8))

    local function ToNumber(value, fallback)
        if type(value) ~= "number" then
            return fallback or 0
        end
        if type(issecretvalue) == "function" then
            local ok, secret = pcall(issecretvalue, value)
            if ok and secret then
                return fallback or 0
            end
        end
        if value ~= value or value == math.huge or value == -math.huge then
            return fallback or 0
        end
        return value
    end

    local function Clamp01(value)
        value = ToNumber(value, 0)
        if value < 0 then
            return 0
        elseif value > 1 then
            return 1
        end
        return value
    end

    local frame = CreateFrame("Frame", opts.name, parent)
    frame:SetSize(width, height)
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent or UIParent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if frame.EnableMouse then
        frame:EnableMouse(true)
    end
    frame._options = {
        showLevel = true,
        showXp = true,
        showCompleted = true,
        showPending = true,
        showRested = true,
        showRate = true,
    }
    frame._data = {}

    local track = frame:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -barTop)
    track:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -barTop)
    track:SetHeight(barHeight)
    local trackColor = self:GetColor("progressTrack")
    track:SetColorTexture(trackColor[1], trackColor[2], trackColor[3], trackColor[4] or 1)

    local function CreateFill(sublevel, colorKey, gradientEndKey)
        local fill = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
        fill:SetHeight(barHeight)
        if gradientEndKey then
            fill:SetColorTexture(1, 1, 1, 1)
            self:SetTextureGradient(fill, "HORIZONTAL", colorKey, gradientEndKey)
        else
            local color = self:GetColor(colorKey)
            fill:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
        end
        fill:Hide()
        return fill
    end
    local restedFill = CreateFill(1, "levelingRestedStart", "levelingRestedEnd")
    local pendingFill = CreateFill(2, "levelingPending")
    local completedFill = CreateFill(3, "levelingCompletedStart", "levelingCompletedEnd")
    local currentFill = CreateFill(4, "levelingFillStart", "levelingFillEnd")
    local currentSheen = frame:CreateTexture(nil, "BACKGROUND", nil, 5)
    currentSheen:SetHeight(1)
    local sheenColor = self:GetColor("levelingSheen")
    currentSheen:SetColorTexture(sheenColor[1], sheenColor[2], sheenColor[3], sheenColor[4] or 1)
    currentSheen:Hide()

    local function CreateHudLabel(labelOpts)
        labelOpts.kind = labelOpts.kind or "levelingText"
        labelOpts.color = labelOpts.color or "text"
        labelOpts.layer = "OVERLAY"
        labelOpts.wrap = false
        local label = self:CreateLabel(frame, labelOpts)
        self:StyleOutlinedText(label, labelOpts.kind)
        self:SetTextColor(label, labelOpts.color)
        return label
    end
    local levelText = CreateHudLabel({
        kind = "levelingTitle",
        color = "value",
        point = "BOTTOMLEFT",
        relativeTo = frame,
        relativePoint = "TOPLEFT",
        x = spacing.levelingLeftInset or 4,
        y = topBottomY,
    })
    local xpText = CreateHudLabel({
        point = "BOTTOM",
        relativeTo = frame,
        relativePoint = "TOP",
        x = 0,
        y = topBottomY,
    })
    local percentText = CreateHudLabel({
        point = "BOTTOMRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -(spacing.levelingRightInset or 6),
        y = topBottomY,
    })
    local etaText = CreateHudLabel({
        kind = "levelingText",
        point = "TOPLEFT",
        relativeTo = frame,
        relativePoint = "TOPLEFT",
        x = spacing.levelingBottomInset or 6,
        y = bottomY,
    })
    local completedLabel = CreateHudLabel({
        kind = "levelingText",
        color = "label",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -(spacing.levelingBottomRightInset or 4),
        y = bottomY,
    })
    local completedValue = CreateHudLabel({
        kind = "levelingText",
        color = "levelingCompleted",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -(spacing.levelingBottomRightInset or 4),
        y = bottomY,
    })
    local restedLabel = CreateHudLabel({
        kind = "levelingText",
        color = "label",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -(spacing.levelingBottomRightInset or 4),
        y = bottomY,
    })
    local restedValue = CreateHudLabel({
        kind = "levelingText",
        color = "levelingRested",
        point = "TOPRIGHT",
        relativeTo = frame,
        relativePoint = "TOPRIGHT",
        x = -(spacing.levelingBottomRightInset or 4),
        y = bottomY,
    })

    frame.track = track
    frame.restedFill = restedFill
    frame.pendingFill = pendingFill
    frame.completedFill = completedFill
    frame.currentFill = currentFill
    frame.currentSheen = currentSheen
    frame.levelText = levelText
    frame.xpText = xpText
    frame.percentText = percentText
    frame.etaText = etaText
    frame.completedLabel = completedLabel
    frame.completedValue = completedValue
    frame.restedLabel = restedLabel
    frame.restedValue = restedValue

    local function PlaceSegment(texture, startFraction, endFraction, pixelHeight)
        if not texture then
            return
        end
        local a = Clamp01(startFraction)
        local b = Clamp01(endFraction)
        if b <= a then
            texture:Hide()
            return
        end
        local totalWidth = tonumber(frame:GetWidth()) or width
        local leftPx = math.floor(totalWidth * a + 0.5)
        local rightPx = math.floor(totalWidth * b + 0.5)
        if rightPx <= leftPx then
            texture:Hide()
            return
        end
        texture:ClearAllPoints()
        texture:SetPoint("TOPLEFT", frame, "TOPLEFT", leftPx, -barTop)
        texture:SetWidth(rightPx - leftPx)
        texture:SetHeight(pixelHeight or barHeight)
        texture:Show()
    end

    function frame:UpdateBar()
        local progress = Clamp01(self._progress or 0)
        local completed = math.max(0, ToNumber(self._completed, 0))
        local pending = math.max(0, ToNumber(self._pending, 0))
        local rested = math.max(0, ToNumber(self._rested, 0))
        local options = self._options or {}
        local showCompleted = options.showCompleted ~= false
        local showPending = options.showPending ~= false
        local showRested = options.showRested ~= false

        PlaceSegment(self.currentFill, 0, progress)
        PlaceSegment(self.currentSheen, 0, progress, 1)
        if showRested then
            PlaceSegment(self.restedFill, progress, progress + rested)
        else
            self.restedFill:Hide()
        end
        local questStart = progress
        if showCompleted then
            PlaceSegment(self.completedFill, questStart, questStart + completed)
        else
            self.completedFill:Hide()
        end
        if showPending then
            local pendingStart = showCompleted and (questStart + completed) or questStart
            PlaceSegment(self.pendingFill, pendingStart, pendingStart + pending)
        else
            self.pendingFill:Hide()
        end
    end

    function frame:_ApplyVisibility()
        local data = self._data or {}
        local options = self._options or {}
        local function HasText(value)
            return value ~= nil and tostring(value) ~= ""
        end
        local showLevel = options.showLevel ~= false and HasText(data.levelText)
        local showXp = options.showXp ~= false and HasText(data.xpText)
        local showPercent = options.showXp ~= false and HasText(data.percentText)
        local showRate = options.showRate ~= false and HasText(data.etaText)
        local showCompleted = options.showCompleted ~= false
            and HasText(data.completedLabel) and HasText(data.completedText)
        local showRested = options.showRested ~= false
            and HasText(data.restedLabel) and HasText(data.restedText)
        self._showCompleted = showCompleted
        self._showRested = showRested
        self.levelText:SetShown(showLevel)
        self.xpText:SetShown(showXp)
        self.percentText:SetShown(showPercent)
        self.etaText:SetShown(showRate)
        self.completedLabel:SetShown(showCompleted)
        self.completedValue:SetShown(showCompleted)
        self.restedLabel:SetShown(showRested)
        self.restedValue:SetShown(showRested)
    end

    function frame:_LayoutBottom()
        local gap = tonumber(spacing.levelingStatGap) or 10
        local labelGap = opts.labelGap
        if labelGap == nil then
            labelGap = ns.isZh and 0 or (tonumber(spacing.levelingLabelGap) or 5)
        else
            labelGap = tonumber(labelGap) or 0
        end
        local rightInset = tonumber(spacing.levelingBottomRightInset) or 4
        local leftInset = tonumber(spacing.levelingBottomInset) or 6
        local showCompleted = self._showCompleted
        local showRested = self._showRested
        if showRested then
            self.restedValue:ClearAllPoints()
            self.restedValue:SetPoint("TOPRIGHT", self, "TOPRIGHT", -rightInset, bottomY)
            self.restedLabel:ClearAllPoints()
            self.restedLabel:SetPoint("TOPRIGHT", self.restedValue, "TOPLEFT", -labelGap, 0)
        end
        if showCompleted then
            self.completedValue:ClearAllPoints()
            if showRested then
                self.completedValue:SetPoint("TOPRIGHT", self.restedLabel, "TOPLEFT", -gap, 0)
            else
                self.completedValue:SetPoint("TOPRIGHT", self, "TOPRIGHT", -rightInset, bottomY)
            end
            self.completedLabel:ClearAllPoints()
            self.completedLabel:SetPoint("TOPRIGHT", self.completedValue, "TOPLEFT", -labelGap, 0)
        end

        local function MeasureLabel(label)
            if not label then
                return 0
            end
            local text = label.GetText and label:GetText() or ""
            if text == "" then
                return 0
            end
            return math.ceil(UI:MeasureText(text, "levelingText"))
        end
        local reserved = rightInset
        if showRested then
            reserved = reserved + MeasureLabel(self.restedLabel) + labelGap
                + MeasureLabel(self.restedValue)
        end
        if showCompleted then
            if showRested then
                reserved = reserved + gap
            end
            reserved = reserved + MeasureLabel(self.completedLabel) + labelGap
                + MeasureLabel(self.completedValue)
        end
        local etaGap = math.max(4, math.min(gap, 8))
        local availableWidth = (tonumber(self:GetWidth()) or width) - leftInset - reserved - etaGap
        availableWidth = math.max(20, availableWidth)
        local data = self._data or {}
        local fullEta = data.etaText ~= nil and tostring(data.etaText) or ""
        local shortEta = data.etaShortText ~= nil and tostring(data.etaShortText) or fullEta
        local chosenEta = fullEta
        if shortEta ~= fullEta and fullEta ~= ""
            and UI:MeasureText(fullEta, "levelingText") > availableWidth
        then
            chosenEta = shortEta
        end
        self.etaText:SetText(chosenEta)
        self.etaText:SetWidth(availableWidth)
        if self.etaText.SetWordWrap then
            pcall(self.etaText.SetWordWrap, self.etaText, false)
        end
    end

    function frame:SetOptions(options)
        options = options or {}
        for _, key in ipairs({ "showLevel", "showXp", "showCompleted", "showPending", "showRested", "showRate" }) do
            if options[key] ~= nil then
                self._options[key] = options[key] and true or false
            end
        end
        self:UpdateBar()
        self:_ApplyVisibility()
        self:_LayoutBottom()
        return self
    end

    function frame:SetData(data)
        data = data or {}
        self._data = data
        local function Text(value)
            return value == nil and "" or tostring(value)
        end
        self.levelText:SetText(Text(data.levelText))
        self.xpText:SetText(Text(data.xpText))
        self.percentText:SetText(Text(data.percentText))
        self.etaText:SetText(Text(data.etaText))
        self.completedLabel:SetText(Text(data.completedLabel))
        self.completedValue:SetText(Text(data.completedText))
        self.restedLabel:SetText(Text(data.restedLabel))
        self.restedValue:SetText(Text(data.restedText))
        self._progress = Clamp01(data.progress)
        self._completed = math.max(0, ToNumber(data.completed, 0))
        self._pending = math.max(0, ToNumber(data.pending, 0))
        self._rested = math.max(0, ToNumber(data.rested, 0))
        self:UpdateBar()
        self:_ApplyVisibility()
        self:_LayoutBottom()
        return self
    end

    if opts.movable ~= false then
        if frame.SetMovable then
            frame:SetMovable(true)
        end
        if frame.SetClampedToScreen then
            frame:SetClampedToScreen(true)
        end
        if frame.RegisterForDrag then
            frame:RegisterForDrag("LeftButton")
        end
        frame:SetScript("OnDragStart", function(self)
            if opts.onDragStart then
                opts.onDragStart(self)
            elseif self.StartMoving then
                self:StartMoving()
            end
        end)
        frame:SetScript("OnDragStop", function(self)
            if self.StopMovingOrSizing then
                self:StopMovingOrSizing()
            end
            if opts.onDragStop then
                opts.onDragStop(self)
            end
        end)
    end
    if opts.onRightClick then
        frame:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" then
                opts.onRightClick(self)
            end
        end)
    end
    if opts.tooltip then
        self:AttachTooltip(frame, opts.tooltip)
    end

    frame:SetOptions(opts)
    frame:SetData(opts.data or {})
    return frame
end

-- Character / inspect gear preview panel -------------------------------------
-- Host-owned visual shell for the character preview panel: portrait + header
-- (name, spec/class subtitle and numeric average item level, plus level badge
-- on the portrait) and 16 pooled slot rows (slot badge, item level,
-- quality-colored item name, enchant/gem status buttons and optional inspect
-- comparison). Callers provide localized data and hover callbacks; all
-- frames, textures, fonts and style tokens stay here.
function UI:CreateGearPreviewPanel(parent, opts)
    local UI = self
    opts = opts or {}
    local ROW_START_X = 14
    local ROW_START_Y = 80
    local BOTTOM_PADDING = 16
    local MIN_PANEL_WIDTH = 200
    local MAX_PANEL_WIDTH = 520
    local MIN_PANEL_HEIGHT = 280
    local DEFAULT_PANEL_HEIGHT = 424
    local HORIZONTAL_PADDING = 30
    local ROW_LEVEL_WIDTH = 30
    local ROW_LEVEL_GAP = 8
    local STATUS_SIZE = 14
    local MIN_ROW_HEIGHT = 10
    local MAX_ROW_HEIGHT = 28
    local ROW_COUNT = opts.rowCount or 16

    local frame = CreateFrame("Frame", opts.name or "WarbandMateGearPreviewPanel",
        parent or UIParent, "BackdropTemplate")
    frame:SetSize(opts.width or 340, opts.height or DEFAULT_PANEL_HEIGHT)
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent or UIParent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(frame, {
        radius = self.Style.radii.lg or 3,
        bg = "surfacePanel",
        border = "borderStrong",
        highlight = 1,
        shadow = 0.18,
    })
    if frame.SetToplevel then
        pcall(frame.SetToplevel, frame, true)
    end
    frame:Hide()

    local headerBg = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    headerBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    headerBg:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -2, -2)
    headerBg:SetHeight(66)
    local headerBgColor = self:GetColor("surfaceInset")
    headerBg:SetColorTexture(headerBgColor[1], headerBgColor[2], headerBgColor[3], 0.65)
    frame.headerBg = headerBg

    local function ApplyCircularMask(texture, ownerFrame)
        if not texture then
            return false
        end
        local maskPath = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
        if ownerFrame and type(ownerFrame.CreateMaskTexture) == "function"
            and type(texture.AddMaskTexture) == "function"
        then
            local ok, mask = pcall(ownerFrame.CreateMaskTexture, ownerFrame, nil, "ARTWORK")
            if ok and mask and type(mask.SetTexture) == "function" then
                pcall(mask.SetTexture, mask, maskPath)
                if type(mask.SetAllPoints) == "function" then
                    pcall(mask.SetAllPoints, mask, texture)
                end
                local okAdd = pcall(texture.AddMaskTexture, texture, mask)
                if okAdd then
                    return mask
                end
            end
        end
        if type(texture.SetMaskTexture) == "function" then
            if pcall(texture.SetMaskTexture, texture, maskPath) then
                return true
            end
        end
        if type(texture.SetMask) == "function" then
            if pcall(texture.SetMask, texture, maskPath) then
                return true
            end
        end
        return false
    end

    local portrait = self:CreatePanel(frame, {
        width = 48,
        height = 48,
        x = 12,
        y = -8,
        variant = "transparent",
    })
    portrait.ring = portrait:CreateTexture(nil, "BACKGROUND")
    portrait.ring:SetAllPoints(portrait)
    local ringColor = self:GetColor("borderStrong")
    portrait.ring:SetColorTexture(ringColor[1], ringColor[2], ringColor[3], ringColor[4] or 1)
    portrait.bg = portrait:CreateTexture(nil, "BORDER")
    portrait.bg:SetSize(44, 44)
    portrait.bg:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    local bgColor = self:GetColor("surfaceInset")
    portrait.bg:SetColorTexture(bgColor[1], bgColor[2], bgColor[3], bgColor[4] or 1)
    portrait.texture = portrait:CreateTexture(nil, "ARTWORK")
    portrait.texture:SetSize(42, 42)
    portrait.texture:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    if portrait.texture.SetTexCoord then
        portrait.texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    portrait.texture:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    portrait.ringMask = ApplyCircularMask(portrait.ring, portrait)
    portrait.bgMask = ApplyCircularMask(portrait.bg, portrait)
    portrait.textureMask = ApplyCircularMask(portrait.texture, portrait)
    portrait.circular = portrait.textureMask ~= false and portrait.textureMask ~= nil
    frame.portrait = portrait
    frame.portraitTexture = portrait.texture

    local levelBadge = self:CreatePanel(portrait, {
        width = 48,
        height = 14,
        point = "CENTER",
        relativeTo = portrait,
        relativePoint = "BOTTOM",
        x = 0,
        y = 1,
        variant = "inset",
    })
    if levelBadge.SetFrameLevel then
        local level = portrait.GetFrameLevel and portrait:GetFrameLevel() or 1
        pcall(levelBadge.SetFrameLevel, levelBadge, level + 3)
    end
    frame.levelBadge = levelBadge
    frame.levelText = self:CreateLabel(levelBadge, {
        kind = "value",
        text = "",
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = 44,
        align = "center",
        wrap = false,
    })

    frame.titleText = self:CreateLabel(frame, {
        kind = "bodyStrong",
        text = "",
        x = 68,
        y = -10,
        width = 150,
        wrap = false,
    })
    frame.subtitleText = self:CreateLabel(frame, {
        kind = "secondary",
        text = "",
        x = 68,
        y = -28,
        width = 190,
        wrap = false,
    })
    frame.itemLevelText = self:CreateLabel(frame, {
        kind = "value",
        text = "",
        point = "TOPRIGHT",
        relativePoint = "TOPRIGHT",
        x = -14,
        y = -11,
        width = 80,
        align = "right",
        wrap = false,
    })
    frame.headerDivider = self:CreateDivider(frame, {
        x = 12,
        y = -70,
        width = 100,
        alpha = 0.10,
    })

    frame.rows = {}
    frame._rowHeight = 20
    frame._panelWidth = opts.width or 340
    frame._entries = {}

    local function EnsureStatusButton(row, index)
        row.statusButtons = row.statusButtons or {}
        local button = row.statusButtons[index]
        if button then
            return button
        end
        button = CreateFrame("Button", nil, row)
        button:SetSize(STATUS_SIZE, STATUS_SIZE)
        if button.EnableMouse then
            pcall(button.EnableMouse, button, true)
        end
        button.iconTexture = button:CreateTexture(nil, "ARTWORK")
        button.iconTexture:SetAllPoints(button)
        if button.iconTexture.SetTexCoord then
            button.iconTexture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        button:Hide()
        button:HookScript("OnEnter", function(clicked)
            local owner = clicked.row
            if owner then
                owner._hovered = true
                if owner.hoverBg then
                    owner.hoverBg:Show()
                end
            end
        end)
        button:HookScript("OnLeave", function(clicked)
            local owner = clicked.row
            if owner then
                owner._hovered = false
                if owner.hoverBg then
                    owner.hoverBg:Hide()
                end
            end
        end)
        if self.AttachTooltip then
            self:AttachTooltip(button, function()
                local status = button._status
                if status and status.tooltip and status.tooltip ~= "" then
                    return { title = status.tooltip }
                end
                return nil
            end)
        end
        row.statusButtons[index] = button
        return button
    end

    frame._EnsureStatusButton = EnsureStatusButton

    for index = 1, ROW_COUNT do
        local row = CreateFrame("Button", nil, frame)
        row.index = index
        row:SetHeight(20)
        if row.EnableMouse then
            pcall(row.EnableMouse, row, false)
        end
        row.hoverBg = row:CreateTexture(nil, "BACKGROUND")
        row.hoverBg:SetAllPoints(row)
        local hoverColor = self:GetColor("rowHover")
        row.hoverBg:SetColorTexture(hoverColor[1], hoverColor[2], hoverColor[3], hoverColor[4] or 1)
        row.hoverBg:Hide()

        row.labelBg = row:CreateTexture(nil, "BORDER")
        local labelBgColor = self:GetColor("surfaceInset")
        row.labelBg:SetColorTexture(labelBgColor[1], labelBgColor[2], labelBgColor[3], labelBgColor[4] or 1)
        row.slotText = self:CreateLabel(row, {
            kind = "label",
            text = "",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 0,
            y = 0,
            width = 42,
            align = "center",
            wrap = false,
        })
        row.levelText = self:CreateLabel(row, {
            kind = "value",
            text = "",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 0,
            y = 0,
            width = ROW_LEVEL_WIDTH,
            align = "right",
            wrap = false,
        })
        row.itemText = self:CreateLabel(row, {
            kind = "body",
            text = "",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 0,
            y = 0,
            wrap = false,
        })
        row.compareText = self:CreateLabel(row, {
            kind = "secondary",
            text = "",
            point = "LEFT",
            relativePoint = "LEFT",
            x = 0,
            y = 0,
            width = 60,
            align = "left",
            wrap = false,
        })
        row.compareText:Hide()
        row.statusButtons = {}
        row.entry = nil
        row._hovered = false
        row:SetScript("OnEnter", function(clicked)
            local entry = clicked.entry
            if not entry or not entry.itemLink then
                return
            end
            clicked._hovered = true
            if clicked.hoverBg then
                clicked.hoverBg:Show()
            end
            if frame.onRowEnter then
                frame.onRowEnter(clicked, entry, frame)
            end
        end)
        row:SetScript("OnLeave", function(clicked)
            local wasHovered = clicked._hovered
            clicked._hovered = false
            if clicked.hoverBg then
                clicked.hoverBg:Hide()
            end
            if wasHovered and frame.onRowLeave then
                frame.onRowLeave(clicked, clicked.entry, frame)
            end
        end)
        frame.rows[index] = row
    end

    function frame:_ApplyStatus(statusButton, status)
        local texture = statusButton.iconTexture
        statusButton._status = status
        statusButton.statusKind = status and status.kind or nil
        statusButton.active = status and status.active and true or false
        statusButton.atlas = status and status.atlas or nil
        if not texture or not status then
            return
        end
        local usedAtlas = false
        if status.atlas and texture.SetAtlas then
            usedAtlas = pcall(texture.SetAtlas, texture, status.atlas)
        end
        if not usedAtlas then
            local colorKey = status.color or (status.active and "good" or "bad")
            local color = UI:GetColor(colorKey)
            texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
        end
    end

    function frame:SetData(header, entries, availableHeight)
        header = header or {}
        entries = entries or {}
        frame._header = header
        frame._entries = entries

        local function Text(value)
            if value == nil then
                return ""
            end
            return tostring(value)
        end

        local title = Text(header.name)
        frame.titleText:SetText(title)
        local nameColor = UI:GetColor(header.nameColor or "text")
        frame.titleText:SetTextColor(nameColor[1], nameColor[2], nameColor[3])

        local subtitle = Text(header.subtitle)
        frame.subtitleText:SetText(subtitle)
        local subtitleColor = UI:GetColor(header.subtitleColor or "label")
        frame.subtitleText:SetTextColor(subtitleColor[1], subtitleColor[2], subtitleColor[3])

        local levelText = Text(header.levelText)
        frame.levelText:SetText(levelText)
        local levelColor = UI:GetColor(header.levelColor or "accent")
        frame.levelText:SetTextColor(levelColor[1], levelColor[2], levelColor[3])
        if frame.levelBadge then
            frame.levelBadge:SetShown(levelText ~= "")
        end

        local itemLevelText = Text(header.itemLevelText)
        frame.itemLevelText:SetText(itemLevelText)
        local itemLevelColor = UI:GetColor(header.itemLevelColor or "accent")
        frame.itemLevelText:SetTextColor(itemLevelColor[1], itemLevelColor[2], itemLevelColor[3])
        local itemLevelTextWidth = math.ceil(UI:MeasureText(itemLevelText, "value") + 2)
        frame.itemLevelText:SetWidth(math.max(0, itemLevelTextWidth))
        if itemLevelText ~= "" then
            frame.itemLevelText:Show()
        else
            frame.itemLevelText:Hide()
        end

        local fallbackIcon = header.portraitIcon or "Interface\\Icons\\INV_Misc_QuestionMark"
        frame.portraitTexture:SetTexture(fallbackIcon)
        if frame.portraitTexture.SetTexCoord then
            frame.portraitTexture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        if header.portraitUnit and type(SetPortraitTexture) == "function" then
            local ok = pcall(SetPortraitTexture, frame.portraitTexture, header.portraitUnit)
            if ok and frame.portraitTexture.SetTexCoord then
                frame.portraitTexture:SetTexCoord(0, 1, 0, 1)
            end
        end
        local ringColor = header.accentColor or "borderStrong"
        if type(ringColor) == "string" then
            ringColor = UI:GetColor(ringColor)
        end
        if type(ringColor) ~= "table" or not ringColor[1] then
            ringColor = UI:GetColor("borderStrong")
        end
        local ringAlpha = tonumber(ringColor[4]) or 0.9
        if frame.portrait.ring then
            frame.portrait.ring:SetColorTexture(ringColor[1], ringColor[2], ringColor[3], ringAlpha)
        end
        if frame.portrait.bg then
            local portraitBg = UI:GetColor("surfaceInset")
            frame.portrait.bg:SetColorTexture(portraitBg[1], portraitBg[2], portraitBg[3], portraitBg[4] or 1)
        end

        local labelWidth = 42
        for _, entry in ipairs(entries) do
            local slotLabel = Text(entry and entry.slotLabel)
            local width = math.ceil(UI:MeasureText(slotLabel, "label") + 12)
            if width > labelWidth then
                labelWidth = width
            end
        end
        labelWidth = math.min(104, labelWidth)

        local count = #frame.rows
        local height = math.max(tonumber(availableHeight) or DEFAULT_PANEL_HEIGHT, MIN_PANEL_HEIGHT)
        local rowHeight = (height - ROW_START_Y - BOTTOM_PADDING) / count
        rowHeight = math.max(MIN_ROW_HEIGHT, math.min(MAX_ROW_HEIGHT, rowHeight))
        height = math.max(height, ROW_START_Y + count * rowHeight + BOTTOM_PADDING)
        local badgeHeight = math.max(10, math.min(16, rowHeight - 4))
        local emptyRowWidth = labelWidth + 4 + ROW_LEVEL_WIDTH + ROW_LEVEL_GAP
        local maxRowWidth = emptyRowWidth

        for index, row in ipairs(frame.rows) do
            local entry = entries[index]
            row.entry = entry
            row.itemLink = entry and entry.itemLink
            row.slotID = entry and entry.slotID
            row.unit = entry and entry.unit
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", ROW_START_X, -(ROW_START_Y + (index - 1) * rowHeight))
            row:SetHeight(rowHeight)
            row._hovered = false
            row.hoverBg:Hide()
            row.slotText:SetText(entry and Text(entry.slotLabel) or "")
            row.labelBg:ClearAllPoints()
            row.labelBg:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.labelBg:SetSize(labelWidth, badgeHeight)
            row.slotText:ClearAllPoints()
            row.slotText:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.slotText:SetWidth(labelWidth)
            row.slotText:SetHeight(badgeHeight)
            row.slotText:SetJustifyH("CENTER")
            if row.slotText.SetJustifyV then
                pcall(row.slotText.SetJustifyV, row.slotText, "MIDDLE")
            end
            row.slotText:Show()
            row.levelText:ClearAllPoints()
            row.levelText:SetPoint("LEFT", row, "LEFT", labelWidth + 4, 0)
            row.levelText:SetWidth(ROW_LEVEL_WIDTH)
            row.levelText:SetJustifyH("RIGHT")
            if not entry or entry.empty or not entry.itemLink then
                row:SetAlpha(0.45)
                if row.EnableMouse then
                    pcall(row.EnableMouse, row, false)
                end
                row.levelText:SetText("")
                row.itemText:SetText("")
                row.itemText:SetWidth(0)
                row.compareText:SetText("")
                row.compareText:Hide()
                for statusIndex = 1, #(row.statusButtons or {}) do
                    local button = row.statusButtons[statusIndex]
                    button._status = nil
                    button:Hide()
                end
                row:SetWidth(emptyRowWidth)
            else
                row:SetAlpha(1)
                if row.EnableMouse then
                    pcall(row.EnableMouse, row, true)
                end
                row.levelText:SetText(Text(entry.levelText))
                local rowLevelColor = UI:GetColor(entry.levelColor or "value")
                row.levelText:SetTextColor(rowLevelColor[1], rowLevelColor[2], rowLevelColor[3])
                local itemName = Text(entry.itemName)
                row.itemText:SetText(itemName)
                local itemColor = UI:GetColor(entry.itemColor or "text")
                row.itemText:SetTextColor(itemColor[1], itemColor[2], itemColor[3])
                local itemWidth = math.min(320, math.ceil(UI:MeasureText(itemName, "body") + 2))
                row.itemText:SetWidth(itemWidth)
                row.itemText:ClearAllPoints()
                row.itemText:SetPoint("LEFT", row, "LEFT",
                    labelWidth + 4 + ROW_LEVEL_WIDTH + ROW_LEVEL_GAP, 0)
                row.itemText:SetJustifyH("LEFT")
                local itemEndX = labelWidth + 4 + ROW_LEVEL_WIDTH + ROW_LEVEL_GAP + itemWidth
                local iconX = itemEndX + 6
                local statusSize = math.min(STATUS_SIZE, math.max(10, rowHeight - 4))
                local statusStep = math.max(statusSize + 2, 14)
                local statuses = entry.statuses or {}
                for statusIndex, status in ipairs(statuses) do
                    local button = EnsureStatusButton(row, statusIndex)
                    button.row = row
                    button:SetSize(statusSize, statusSize)
                    button:ClearAllPoints()
                    button:SetPoint("LEFT", row, "LEFT", iconX, 0)
                    frame:_ApplyStatus(button, status)
                    button:Show()
                    iconX = iconX + statusStep
                end
                for statusIndex = #statuses + 1, #(row.statusButtons or {}) do
                    local button = row.statusButtons[statusIndex]
                    button._status = nil
                    button:Hide()
                end
                local cursorX = #statuses > 0 and (iconX - statusStep + statusSize) or itemEndX
                local compare = entry.compare
                if compare and compare.text and compare.text ~= "" then
                    local compareText = Text(compare.text)
                    row.compareText:SetText(compareText)
                    local compareColor = UI:GetColor(compare.color or "value")
                    row.compareText:SetTextColor(compareColor[1], compareColor[2], compareColor[3])
                    row.compareText:ClearAllPoints()
                    row.compareText:SetPoint("LEFT", row, "LEFT", cursorX + 8, 0)
                    local compareWidth = math.max(30, math.ceil(UI:MeasureText(compareText, "secondary") + 2))
                    row.compareText:SetWidth(compareWidth)
                    row.compareText:Show()
                    cursorX = cursorX + 8 + compareWidth
                else
                    row.compareText:SetText("")
                    row.compareText:Hide()
                end
                local rowWidth = math.max(emptyRowWidth, cursorX) + 2
                row:SetWidth(rowWidth)
                if rowWidth > maxRowWidth then
                    maxRowWidth = rowWidth
                end
            end
        end

        local nameWidth = math.ceil(UI:MeasureText(title, "bodyStrong"))
        local subtitleWidth = math.ceil(UI:MeasureText(subtitle, "secondary"))
        local headerWidth = 68 + math.max(nameWidth, subtitleWidth) + 14
        if itemLevelTextWidth > 0 then
            headerWidth = math.max(headerWidth, 68 + nameWidth + 12 + itemLevelTextWidth + 14)
        end
        maxRowWidth = math.max(maxRowWidth, headerWidth - HORIZONTAL_PADDING)
        local panelWidth = math.max(MIN_PANEL_WIDTH, math.min(MAX_PANEL_WIDTH,
            math.floor(maxRowWidth + HORIZONTAL_PADDING + 0.5)))
        frame._rowHeight = rowHeight
        frame._panelWidth = panelWidth
        frame:SetSize(panelWidth, height)
        local titleAvailable = panelWidth - 68 - 14
            - (itemLevelTextWidth > 0 and (itemLevelTextWidth + 12) or 0)
        frame.titleText:SetWidth(math.max(80, titleAvailable))
        frame.subtitleText:SetWidth(math.max(80, panelWidth - 68 - 14))
        frame.headerDivider:ClearAllPoints()
        frame.headerDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -70)
        frame.headerDivider:SetWidth(math.max(10, panelWidth - 24))
        return frame
    end

    return frame
end

-- Shared recipe resolver used by CreateRecipeRow and profession views.
function Data.Recipe(recipeID)
    recipeID = tonumber(recipeID)
    if not recipeID then return nil end
    local name, icon, skillUp
    if C_TradeSkillUI then
        if type(C_TradeSkillUI.GetRecipeInfo) == "function" then
            local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
            if ok and type(info) == "table" then
                name = info.name
                skillUp = info.skillUp or info.numSkillUps
            elseif ok and type(info) == "string" then
                name = info
            end
        end
        if type(C_TradeSkillUI.GetRecipeIcon) == "function" then
            local ok, value = pcall(C_TradeSkillUI.GetRecipeIcon, recipeID)
            if ok and type(value) == "string" then
                icon = value
            end
        end
    end
    if not name and GetRecipeInfo then
        local ok, rName = pcall(GetRecipeInfo, recipeID)
        if ok then name = rName end
    end
    return {
        id = recipeID,
        name = (type(name) == "string" and name ~= "") and name or (ns.isZh and ("配方 #" .. recipeID) or ("Recipe #" .. recipeID)),
        icon = icon,
        skillUp = skillUp,
    }
end
