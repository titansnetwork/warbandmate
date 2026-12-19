local addonName, ns = ...

local UI = ns.UI

local function InCombatBlocked()
    return type(InCombatLockdown) == "function" and InCombatLockdown() and true or false
end

local function SafeSetVerticalScroll(scroll, value)
    if not scroll or InCombatBlocked() then
        return false
    end
    if type(scroll.SetVerticalScroll) ~= "function" then
        return false
    end
    return pcall(scroll.SetVerticalScroll, scroll, value)
end

-- Standard GUI component library. All signatures use `(parent, opts)` tables
-- and return native WoW frames/handles so business modules stay declarative.
-- Visual tokens come exclusively from UI/Style.lua.

local function Trim(text)
    return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end
UI.Trim = Trim

local function AlignJustify(align)
    if align == "right" then
        return "RIGHT"
    elseif align == "center" then
        return "CENTER"
    end
    return "LEFT"
end

local function SetFrameEnabled(control, enabled, alpha)
    if not control then
        return
    end
    enabled = enabled and true or false
    if control.Enable and control.Disable then
        if enabled then
            control:Enable()
        else
            control:Disable()
        end
    elseif control.SetEnabled then
        control:SetEnabled(enabled)
    end
    if control.SetAlpha then
        control:SetAlpha(enabled and 1 or (alpha or UI.Style.disabledAlpha))
    end
end
UI.SetEnabled = SetFrameEnabled

-- Library-wide focus / popup coordination -------------------------------------
function UI:SetFocus(control)
    if self.focusedControl and self.focusedControl ~= control then
        local previous = self.focusedControl
        self.focusedControl = nil
        if previous and previous.ClearFocus then
            pcall(previous.ClearFocus, previous)
        end
    end
    self.focusedControl = control
end

function UI:ClearFocus()
    local previous = self.focusedControl
    self.focusedControl = nil
    if previous and previous.ClearFocus then
        pcall(previous.ClearFocus, previous)
    end
end

function UI:SetActivePopup(popup)
    if self.activePopup and self.activePopup ~= popup then
        local previous = self.activePopup
        self.activePopup = nil
        if previous and previous.Close then
            pcall(previous.Close, previous)
        end
    end
    self.activePopup = popup
end

function UI:ClearActivePopup(popup)
    if self.activePopup and (not popup or self.activePopup == popup) then
        self.activePopup = nil
    end
end

function UI:CloseActivePopup()
    local previous = self.activePopup
    self.activePopup = nil
    if previous and previous.Close then
        pcall(previous.Close, previous)
    end
end

-- Cursor links (item / spell / macro drag into text inputs) -------------------
function UI:GetCursorLinkText()
    if type(GetCursorInfo) ~= "function" then
        return nil
    end
    local ok, cursorType, id, info = pcall(GetCursorInfo)
    if not ok then
        return nil
    end
    if cursorType == "item" then
        if type(info) == "string" and info ~= "" then
            return info
        end
        if C_Item and type(C_Item.GetItemLink) == "function" then
            local okLink, link = pcall(C_Item.GetItemLink, id)
            if okLink and type(link) == "string" and link ~= "" then
                return link
            end
        end
        if type(id) == "number" then
            return "item:" .. tostring(id)
        end
    elseif cursorType == "spell" then
        if C_Spell and type(C_Spell.GetSpellName) == "function" then
            local okName, name = pcall(C_Spell.GetSpellName, id)
            if okName and type(name) == "string" and name ~= "" then
                return name
            end
        end
        if type(info) == "string" and info ~= "" then
            return info
        end
    elseif cursorType == "macro" then
        if type(GetMacroInfo) == "function" then
            local okMacro, name = pcall(GetMacroInfo, id)
            if okMacro and type(name) == "string" and name ~= "" then
                return name
            end
        end
        if type(info) == "string" and info ~= "" then
            return info
        end
    end
    return nil
end

local function NormalizeMoveModifier(modifier)
    modifier = string.lower(tostring(modifier or "shift"))
    if modifier == "control" then
        return "ctrl"
    end
    if modifier == "shift" or modifier == "ctrl" or modifier == "alt" or modifier == "none" then
        return modifier
    end
    return "shift"
end

function UI:IsMoveModifierDown(modifier)
    modifier = NormalizeMoveModifier(modifier)
    if modifier == "none" then
        return true
    end
    local keyFunc = modifier == "ctrl" and IsControlKeyDown
        or modifier == "alt" and IsAltKeyDown
        or IsShiftKeyDown
    if type(keyFunc) ~= "function" then
        return false
    end
    local ok, down = pcall(keyFunc)
    return ok and down and true or false
end

-- Shared movable floating-panel setup: lock switch, configurable modifier key
-- and clamped drag callbacks. Callbacks are evaluated at drag time so option
-- changes apply without recreating the panel.
function UI:EnablePanelDrag(frame, opts)
    if not frame then
        return nil
    end
    opts = opts or {}
    if frame.SetMovable then
        pcall(frame.SetMovable, frame, true)
    end
    if frame.SetClampedToScreen then
        pcall(frame.SetClampedToScreen, frame, true)
    end
    if frame.EnableMouse then
        pcall(frame.EnableMouse, frame, true)
    end
    if frame.RegisterForDrag then
        pcall(frame.RegisterForDrag, frame, "LeftButton")
    end
    if type(frame.SetScript) == "function" then
        pcall(frame.SetScript, frame, "OnDragStart", function(self)
            if opts.canMove then
                local ok, allowed = pcall(opts.canMove, self)
                if not ok or not allowed then
                    return
                end
            end
            if opts.getModifier then
                local ok, modifier = pcall(opts.getModifier, self)
                if not ok or not UI:IsMoveModifierDown(modifier) then
                    return
                end
            elseif opts.modifier and not UI:IsMoveModifierDown(opts.modifier) then
                return
            end
            if type(self.StartMoving) == "function" then
                pcall(self.StartMoving, self)
            end
        end)
        pcall(frame.SetScript, frame, "OnDragStop", function(self)
            if type(self.StopMovingOrSizing) == "function" then
                pcall(self.StopMovingOrSizing, self)
            end
            if opts.onDragStop then
                pcall(opts.onDragStop, self)
            end
        end)
    end
    return frame
end

-- Transparent overlay used by the window-move feature to capture drag, wheel and
-- reset gestures on Blizzard frames without editing the native frame scripts.
function UI:CreateMoveHandle(parent, opts)
    if not parent then
        return nil
    end
    if type(InCombatLockdown) == "function" then
        local okCombat, inCombat = pcall(InCombatLockdown)
        if okCombat and inCombat then
            return nil
        end
    end
    opts = opts or {}
    local ok, handle = pcall(CreateFrame, "Frame", nil, parent, "PanelDragBarTemplate")
    if not ok or not handle then
        ok, handle = pcall(CreateFrame, "Frame", nil, parent)
    end
    if not ok or not handle then
        return nil
    end
    if handle.SetAllPoints then
        pcall(handle.SetAllPoints, handle)
    end
    local level = 1
    if type(parent.GetFrameLevel) == "function" then
        local okLevel, value = pcall(parent.GetFrameLevel, parent)
        if okLevel and tonumber(value) then
            level = tonumber(value)
        end
    end
    if handle.SetFrameLevel then
        pcall(handle.SetFrameLevel, handle, level + (tonumber(opts.levelOffset) or 1))
    end
    if handle.EnableMouse then
        pcall(handle.EnableMouse, handle, true)
    end
    if handle.SetPropagateMouseMotion then
        pcall(handle.SetPropagateMouseMotion, handle, true)
    end
    if handle.SetPropagateMouseClicks then
        pcall(handle.SetPropagateMouseClicks, handle, true)
    end
    if handle.Show then
        pcall(handle.Show, handle)
    end
    return handle
end

function UI:ReleaseMoveHandle(handle)
    if not handle then
        return
    end
    for _, script in ipairs({ "OnMouseDown", "OnMouseUp", "OnMouseWheel", "OnShow" }) do
        if type(handle.SetScript) == "function" then
            pcall(handle.SetScript, handle, script, nil)
        end
    end
    if handle.Hide then
        pcall(handle.Hide, handle)
    end
    if handle.ClearAllPoints then
        pcall(handle.ClearAllPoints, handle)
    end
    if handle.SetParent then
        pcall(handle.SetParent, handle, nil)
    end
end

function UI:InsertCursorLink(edit)
    if not edit then
        return false
    end
    local text = self:GetCursorLinkText()
    if not text or text == "" then
        return false
    end
    if edit.Insert then
        edit:Insert(text)
    else
        edit:SetText((edit:GetText() or "") .. text)
    end
    if type(ClearCursor) == "function" then
        pcall(ClearCursor)
    end
    return true
end

-- Text measurement helper (used by tab bars and compact layouts) --------------
local function CountUtf8Chars(text)
    local count = 0
    for index = 1, #text do
        local byte = text:byte(index)
        if byte < 128 or byte >= 192 then
            count = count + 1
        end
    end
    return count
end

function UI:MeasureText(text, fontKey)
    text = tostring(text or "")
    local font = self.Style.fonts[fontKey or "tab"] or self.Style.fonts.body or "GameFontNormal"
    local measure = self._measureFontString
    if not measure then
        measure = (UIParent or self.frame or self):CreateFontString(nil, "ARTWORK", font)
        measure:SetText("")
        self._measureFontString = measure
    end
    if measure.SetFontObject then
        measure:SetFontObject(font)
    end
    measure:SetText(text)
    if measure.GetStringWidth then
        local ok, width = pcall(measure.GetStringWidth, measure)
        if ok and type(width) == "number" and width > 0 then
            return width
        end
    end
    -- Fallback for headless tests / unmeasured fonts: approximate CJK vs Latin.
    local width = 0
    local index = 1
    while index <= #text do
        local byte = text:byte(index)
        if byte < 128 then
            width = width + 6.5
            index = index + 1
        elseif byte >= 228 then
            width = width + 12
            index = index + 3
        else
            width = width + 9
            index = index + 2
        end
    end
    if width <= 0 then
        width = CountUtf8Chars(text) * 7
    end
    return width
end


local tooltipOwner = nil
local tooltipTokens = setmetatable({}, { __mode = "k" })
local nativeTooltipOwner = nil
local nativePetGUIDCache = {}
local nativePetGUIDMissUntil = {}

local NATIVE_TOOLTIP_KINDS = {
    item = true,
    toy = true,
    mount = true,
    pet = true,
    spell = true,
    transmog = true,
    recipe = true,
}

local function IsSecretValueSafe(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if ok and secret then
            return true
        end
    end
    return false
end

local function ToNativeNumber(value)
    if value == nil or IsSecretValueSafe(value) then
        return nil
    end
    local ok, number = pcall(tonumber, value)
    if ok then
        return number
    end
    return nil
end

local function HasNativeTooltipID(spec)
    return spec.id ~= nil or spec.itemID ~= nil or spec.spellID ~= nil
        or spec.mountID ~= nil or spec.speciesID ~= nil or spec.petID ~= nil
        or spec.petGUID ~= nil or spec.recipeID ~= nil or spec.link ~= nil
end

local function ResolveNativeTooltipSpec(spec)
    if type(spec) ~= "table" then
        return nil
    end
    local native = spec.native
    if type(native) == "function" then
        local ok, value = pcall(native)
        native = ok and value or nil
    end
    if native == false then
        return nil
    end
    if type(native) == "table" then
        local nativeKind = type(native.kind) == "string" and string.lower(native.kind) or nil
        if (nativeKind and NATIVE_TOOLTIP_KINDS[nativeKind]) or HasNativeTooltipID(native) then
            return native
        end
        return nil
    end
    local kind = type(spec.kind) == "string" and string.lower(spec.kind) or nil
    if kind and NATIVE_TOOLTIP_KINDS[kind] and HasNativeTooltipID(spec) then
        return spec
    end
    return nil
end

local function GetGameTooltip()
    local tooltip = rawget(_G, "GameTooltip")
    if tooltip and type(tooltip.SetOwner) == "function" then
        return tooltip
    end
    return nil
end

local function ResetNativeTooltipLines(tooltip)
    if type(tooltip.ClearLines) == "function" then
        pcall(tooltip.ClearLines, tooltip)
    end
end

local function CountNativeTooltipLines(tooltip)
    if type(tooltip.NumLines) ~= "function" then
        return 0
    end
    local ok, count = pcall(tooltip.NumLines, tooltip)
    if not ok then
        return 0
    end
    return ToNativeNumber(count) or 0
end

local function ResolveNativeItemLink(descriptor, itemID)
    local explicit = descriptor.link or descriptor.itemLink or descriptor.hyperlink
    if type(explicit) == "string" and explicit ~= "" and not IsSecretValueSafe(explicit) then
        return explicit
    end
    if not itemID or itemID <= 0 then
        return nil
    end
    local Data = UI.Data
    if Data and type(Data.Item) == "function" then
        local ok, item = pcall(Data.Item, itemID)
        if ok and type(item) == "table" and type(item.link) == "string" and item.link ~= "" then
            return item.link
        end
    end
    local cItem = rawget(_G, "C_Item")
    if type(cItem) == "table" then
        if type(cItem.GetItemLink) == "function" then
            local ok, link = pcall(cItem.GetItemLink, itemID)
            if ok and type(link) == "string" and link ~= "" then
                return link
            end
        end
        if type(cItem.GetItemInfo) == "function" then
            local ok, _, link = pcall(cItem.GetItemInfo, itemID)
            if ok and type(link) == "string" and link ~= "" then
                return link
            end
        end
    end
    if type(_G.GetItemLink) == "function" then
        local ok, link = pcall(_G.GetItemLink, itemID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if type(_G.GetItemInfo) == "function" then
        local ok, _, link = pcall(_G.GetItemInfo, itemID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

local function ResolveNativeSpellLink(descriptor, spellID)
    local explicit = descriptor.link or descriptor.spellLink
    if type(explicit) == "string" and explicit ~= "" and not IsSecretValueSafe(explicit) then
        return explicit
    end
    if not spellID or spellID <= 0 then
        return nil
    end
    local cSpell = rawget(_G, "C_Spell")
    if type(cSpell) == "table" and type(cSpell.GetSpellLink) == "function" then
        local ok, link = pcall(cSpell.GetSpellLink, spellID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    if type(_G.GetSpellLink) == "function" then
        local ok, link = pcall(_G.GetSpellLink, spellID)
        if ok and type(link) == "string" and link ~= "" then
            return link
        end
    end
    return nil
end

local function ResolveNativeMountSpellID(descriptor)
    local spellID = ToNativeNumber(descriptor.spellID or descriptor.mountSpellID or descriptor.spellId)
    if spellID and spellID > 0 then
        return spellID
    end
    local journal = rawget(_G, "C_MountJournal")
    local mountID = ToNativeNumber(descriptor.mountID or descriptor.id)
    local itemID = ToNativeNumber(descriptor.itemID)
    if type(journal) == "table" then
        if (not mountID or mountID <= 0) and itemID and itemID > 0
            and type(journal.GetMountFromItem) == "function"
        then
            local ok, value = pcall(journal.GetMountFromItem, itemID)
            if ok then
                mountID = ToNativeNumber(value)
            end
        end
        if mountID and mountID > 0 and type(journal.GetMountInfoByID) == "function" then
            local results = { pcall(journal.GetMountInfoByID, mountID) }
            if results[1] then
                local first = results[2]
                if type(first) == "table" then
                    spellID = ToNativeNumber(first.spellID)
                elseif results[3] ~= nil then
                    spellID = ToNativeNumber(results[3])
                end
            end
        end
    end
    if (not spellID or spellID <= 0) and mountID and mountID > 0 then
        local Data = UI.Data
        if Data and type(Data.Mount) == "function" then
            local ok, mount = pcall(Data.Mount, mountID)
            if ok and type(mount) == "table" then
                spellID = ToNativeNumber(mount.spellID)
            end
        end
    end
    if spellID and spellID > 0 then
        return spellID
    end
    return nil
end

local function ResolveNativePetGUID(descriptor)
    local petID = descriptor.petID or descriptor.petGUID or descriptor.petGuid
    if type(petID) == "string" and petID ~= "" and not IsSecretValueSafe(petID) then
        return petID
    end
    local journal = rawget(_G, "C_PetJournal")
    local speciesID = ToNativeNumber(descriptor.speciesID or descriptor.id)
    if (not speciesID or speciesID <= 0) and type(journal) == "table" then
        local itemID = ToNativeNumber(descriptor.itemID)
        if itemID and itemID > 0 and type(journal.GetPetInfoByItemID) == "function" then
            local ok, value = pcall(journal.GetPetInfoByItemID, itemID)
            if ok then
                if type(value) == "table" then
                    speciesID = ToNativeNumber(value.speciesID)
                else
                    speciesID = ToNativeNumber(value)
                end
            end
        end
    end
    if not speciesID or speciesID <= 0 then
        return nil
    end
    local cached = nativePetGUIDCache[speciesID]
    if cached then
        return cached
    end
    local now = 0
    if type(GetTime) == "function" then
        local okTime, timeValue = pcall(GetTime)
        if okTime then
            now = ToNativeNumber(timeValue) or 0
        end
    end
    local missUntil = nativePetGUIDMissUntil[speciesID]
    if missUntil and now > 0 and now < missUntil then
        return nil
    end
    if type(journal) == "table"
        and type(journal.GetNumPets) == "function"
        and type(journal.GetPetInfoByIndex) == "function"
    then
        local okCount, count = pcall(journal.GetNumPets)
        local numPets = okCount and ToNativeNumber(count) or 0
        if numPets and numPets > 0 then
            for index = 1, math.min(numPets, 5000) do
                local ok, first, second = pcall(journal.GetPetInfoByIndex, index)
                if not ok then
                    break
                end
                local candidateID, candidateSpecies
                if type(first) == "table" then
                    candidateID = first.petID
                    candidateSpecies = first.speciesID
                else
                    candidateID = first
                    candidateSpecies = second
                end
                if ToNativeNumber(candidateSpecies) == speciesID
                    and type(candidateID) == "string" and candidateID ~= ""
                    and not IsSecretValueSafe(candidateID)
                then
                    nativePetGUIDCache[speciesID] = candidateID
                    nativePetGUIDMissUntil[speciesID] = nil
                    return candidateID
                end
            end
        end
    end
    if now > 0 then
        nativePetGUIDMissUntil[speciesID] = now + 30
    end
    return nil
end

local function ResolveNativePetInfo(descriptor)
    local speciesID = ToNativeNumber(descriptor.speciesID or descriptor.id)
    if not speciesID or speciesID <= 0 then
        return nil
    end
    local journal = rawget(_G, "C_PetJournal")
    if type(journal) ~= "table" then
        return nil
    end
    if type(journal.GetPetInfoTableBySpeciesID) == "function" then
        local ok, info = pcall(journal.GetPetInfoTableBySpeciesID, speciesID)
        if ok and type(info) == "table" then
            return info.name, info.sourceText, info.description
        end
    end
    if type(journal.GetPetInfoBySpeciesID) == "function" then
        local results = { pcall(journal.GetPetInfoBySpeciesID, speciesID) }
        if results[1] then
            local first = results[2]
            if type(first) == "table" then
                return first.name, first.sourceText, first.description
            end
            local sourceText = type(results[6]) == "string" and results[6] or nil
            local description = type(results[7]) == "string" and results[7] or nil
            return first, sourceText, description
        end
    end
    return nil
end

local function PopulateNativeTextFallback(tooltip, native, spec, kind)
    local name = type(native.name) == "string" and native.name or nil
    if (not name or name == "") and type(spec) == "table" and type(spec.title) == "string" then
        name = spec.title
    end
    local sourceText = type(native.sourceText) == "string" and native.sourceText or nil
    local description = type(native.description) == "string" and native.description or nil
    if kind == "pet" and (not name or not sourceText or not description) then
        local petName, petSource, petDescription = ResolveNativePetInfo(native)
        name = name or petName
        sourceText = sourceText or petSource
        description = description or petDescription
    end
    if (kind == "item" or kind == "toy" or kind == "transmog") and (not name or name == "") then
        local itemID = ToNativeNumber(native.itemID or native.id)
        if itemID and itemID > 0 then
            local Data = UI.Data
            if Data and type(Data.Item) == "function" then
                local ok, item = pcall(Data.Item, itemID)
                if ok and type(item) == "table" and type(item.name) == "string" then
                    name = item.name
                end
            end
        end
    end
    if not name or name == "" or type(tooltip.SetText) ~= "function" then
        return false
    end
    ResetNativeTooltipLines(tooltip)
    local ok = pcall(tooltip.SetText, tooltip, tostring(name), 1, 1, 1, 1, true)
    if not ok then
        return false
    end
    if type(tooltip.AddLine) == "function" then
        if sourceText and sourceText ~= "" then
            pcall(tooltip.AddLine, tooltip, tostring(sourceText), 1, 1, 1, true)
        end
        if description and description ~= "" then
            pcall(tooltip.AddLine, tooltip, tostring(description), 1, 1, 1, true)
        end
    end
    return true
end

local function NormalizeTooltipSpec(spec)
    if type(spec) == "string" then
        if spec == "" then
            return nil
        end
        return { title = spec }
    end
    if type(spec) == "table" then
        return spec
    end
    return nil
end

local function HasTooltipContent(spec)
    if not spec then
        return false
    end
    if ResolveNativeTooltipSpec(spec) then
        return true
    end
    return (spec.title ~= nil and spec.title ~= "")
        or (spec.description ~= nil and spec.description ~= "")
        or (spec.text ~= nil and spec.text ~= "")
        or (spec.status ~= nil)
        or (type(spec.fields) == "table" and #spec.fields > 0)
        or (spec.cost ~= nil)
        or (spec.preview ~= nil and spec.preview.icon ~= nil)
        or (spec.footer ~= nil and spec.footer ~= "")
end

local function MeasuredTextHeight(self, label, text, width, lineHeight)
    if label and type(label.GetStringHeight) == "function" then
        local ok, height = pcall(label.GetStringHeight, label)
        if ok and tonumber(height) and tonumber(height) > 0 then
            return tonumber(height)
        end
    end
    if label and type(label.GetNumLines) == "function" then
        local ok, lines = pcall(label.GetNumLines, label)
        if ok and tonumber(lines) and tonumber(lines) > 0 then
            return tonumber(lines) * lineHeight
        end
    end
    return self:EstimateTextLines(text or "", width) * lineHeight
end

function UI:EnsureTooltipPanel()
    if self.tooltipPanel then
        return self.tooltipPanel
    end
    local panel = CreateFrame("Frame", "WarbandMateTooltip", UIParent, "BackdropTemplate")
    if panel.SetFrameStrata then
        panel:SetFrameStrata("TOOLTIP")
    end
    if panel.SetToplevel then
        panel:SetToplevel(true)
    end
    if panel.EnableMouse then
        panel:EnableMouse(false)
    end
    if panel.SetClampedToScreen then
        panel:SetClampedToScreen(true)
    end
    if panel.EnableMouseWheel then
        panel:EnableMouseWheel(true)
    end
    self:ApplySurface(panel, {
        radius = self.Style.radii.lg or 3,
        bg = "surfaceInset",
        border = "borderStrong",
        highlight = 1,
    })
    panel:SetSize(220, 80)
    panel:Hide()

    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    if scroll.EnableMouseWheel then
        scroll:EnableMouseWheel(true)
    end
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(218, 80)
    scroll:SetScrollChild(content)
    panel.scroll = scroll
    panel.content = content

    if self.AttachSlimScrollBar then
        self.AttachSlimScrollBar(scroll, panel, {
            width = 4,
            rightOffset = 4,
            topOffset = 4,
            bottomOffset = 4,
        })
    end
    scroll:SetScript("OnMouseWheel", function(self, delta)
        if InCombatBlocked() then
            return
        end
        local current = self:GetVerticalScroll() or 0
        local maxScroll = self:GetVerticalScrollRange() or 0
        SafeSetVerticalScroll(self, math.max(0, math.min(maxScroll, current - delta * 36)))
        if self.UpdateScrollBar then
            self.UpdateScrollBar()
        end
    end)

    content.preview = content:CreateTexture(nil, "ARTWORK")
    content.preview:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    content.preview:Hide()

    content.title = self:CreateLabel(content, {
        kind = "bodyStrong",
        color = "value",
        point = "TOPLEFT",
        x = 10,
        y = -8,
        wrap = true,
    })
    content.description = self:CreateLabel(content, {
        kind = "label",
        color = "label",
        point = "TOPLEFT",
        x = 10,
        y = -8,
        width = 200,
        wrap = true,
    })
    content.description:Hide()
    content.status = self:CreateLabel(content, {
        kind = "secondary",
        point = "TOPLEFT",
        x = 10,
        y = -8,
    })
    content.status:Hide()

    content.costIcon = content:CreateTexture(nil, "ARTWORK")
    content.costIcon:SetSize(16, 16)
    content.costIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    content.costIcon:Hide()
    content.costText = self:CreateLabel(content, {
        kind = "value",
        point = "TOPLEFT",
        x = 10,
        y = -8,
    })
    content.costText:Hide()

    content.badgeText = self:CreateLabel(content, {
        kind = "secondary",
        point = "TOPLEFT",
        x = 10,
        y = -8,
    })
    content.badgeText:Hide()

    content.divider = self:CreateDivider(content, { alpha = 0.08 })
    content.divider:Hide()
    content.footer = self:CreateLabel(content, {
        kind = "secondary",
        point = "TOPLEFT",
        x = 10,
        y = -8,
        wrap = true,
    })
    content.footer:Hide()
    content.fieldPool = {}
    self.tooltipPanel = panel
    return panel
end

function UI:HideStructuredTooltip(owner)
    local panel = self.tooltipPanel
    if not panel then
        return
    end
    if not owner or tooltipOwner == owner then
        panel:Hide()
        if panel.scroll then
            SafeSetVerticalScroll(panel.scroll, 0)
        end
        tooltipOwner = nil
    end
end

function UI:HideNativeTooltip(owner)
    local tooltip = GetGameTooltip()
    if not tooltip then
        if not owner or nativeTooltipOwner == owner then
            nativeTooltipOwner = nil
        end
        return
    end
    if owner and type(tooltip.IsOwned) == "function" then
        local ok, owned = pcall(tooltip.IsOwned, tooltip, owner)
        if ok and not owned then
            return
        end
    elseif owner and nativeTooltipOwner and nativeTooltipOwner ~= owner then
        return
    end
    if type(tooltip.Hide) == "function" then
        pcall(tooltip.Hide, tooltip)
    end
    if not owner or nativeTooltipOwner == owner then
        nativeTooltipOwner = nil
    end
end

function UI:ShowNativeTooltip(owner, rawSpec)
    local spec = NormalizeTooltipSpec(rawSpec)
    local native = ResolveNativeTooltipSpec(spec)
    if not native then
        self:HideNativeTooltip(owner)
        return false
    end
    local tooltip = GetGameTooltip()
    if not tooltip then
        return false
    end
    local anchor = type(native.anchor) == "string" and native.anchor ~= "" and native.anchor or "ANCHOR_RIGHT"
    pcall(tooltip.SetOwner, tooltip, owner, anchor)
    local function attempt(methodName, ...)
        if type(tooltip[methodName]) ~= "function" then
            return false
        end
        ResetNativeTooltipLines(tooltip)
        local ok, result = pcall(tooltip[methodName], tooltip, ...)
        if not ok or result == false then
            return false
        end
        if CountNativeTooltipLines(tooltip) > 0 then
            return true
        end
        if result == true or (type(result) == "number" and result > 0) then
            return true
        end
        return false
    end
    local kind = type(native.kind) == "string" and string.lower(native.kind) or ""
    local shown = false
    if kind == "item" or kind == "transmog" then
        local itemID = ToNativeNumber(native.itemID or native.id)
        if itemID and itemID > 0 then
            shown = attempt("SetItemByID", itemID)
        end
        if not shown then
            local link = ResolveNativeItemLink(native, itemID)
            if link then
                shown = attempt("SetHyperlink", link)
            end
        end
    elseif kind == "toy" then
        local itemID = ToNativeNumber(native.itemID or native.toyID or native.id)
        if itemID and itemID > 0 then
            shown = attempt("SetToyByItemID", itemID)
            if not shown then
                shown = attempt("SetItemByID", itemID)
            end
            if not shown then
                local link = ResolveNativeItemLink(native, itemID)
                if link then
                    shown = attempt("SetHyperlink", link)
                end
            end
        end
    elseif kind == "spell" then
        local spellID = ToNativeNumber(native.spellID or native.id)
        if spellID and spellID > 0 then
            shown = attempt("SetSpellByID", spellID)
            if not shown then
                local link = ResolveNativeSpellLink(native, spellID)
                if link then
                    shown = attempt("SetHyperlink", link)
                end
            end
        end
    elseif kind == "mount" then
        local spellID = ResolveNativeMountSpellID(native)
        local itemID = ToNativeNumber(native.itemID)
        if spellID and spellID > 0 then
            shown = attempt("SetMountBySpellID", spellID)
            if not shown then
                shown = attempt("SetSpellByID", spellID)
            end
        end
        if not shown and itemID and itemID > 0 then
            shown = attempt("SetItemByID", itemID)
            if not shown then
                local link = ResolveNativeItemLink(native, itemID)
                if link then
                    shown = attempt("SetHyperlink", link)
                end
            end
        end
    elseif kind == "pet" then
        local petGUID = ResolveNativePetGUID(native)
        if petGUID then
            shown = attempt("SetCompanionPet", petGUID)
        end
        if not shown then
            local itemID = ToNativeNumber(native.itemID)
            if itemID and itemID > 0 then
                shown = attempt("SetItemByID", itemID)
                if not shown then
                    local link = ResolveNativeItemLink(native, itemID)
                    if link then
                        shown = attempt("SetHyperlink", link)
                    end
                end
            end
        end
    elseif kind == "recipe" then
        local recipeID = ToNativeNumber(native.recipeID or native.spellID or native.id)
        local spellID = ToNativeNumber(native.spellID) or recipeID
        local itemID = ToNativeNumber(native.itemID)
        if recipeID and recipeID > 0 then
            shown = attempt("SetRecipeResultItem", recipeID)
        end
        if not shown and spellID and spellID > 0 then
            shown = attempt("SetSpellByID", spellID)
        end
        if not shown and itemID and itemID > 0 then
            shown = attempt("SetItemByID", itemID)
        end
    else
        local itemID = ToNativeNumber(native.itemID or native.id)
        local spellID = ToNativeNumber(native.spellID)
        if itemID and itemID > 0 then
            shown = attempt("SetItemByID", itemID)
        end
        if not shown and spellID and spellID > 0 then
            shown = attempt("SetSpellByID", spellID)
        end
    end
    if not shown then
        shown = PopulateNativeTextFallback(tooltip, native, spec, kind)
    end
    if not shown then
        self:HideNativeTooltip(owner)
        return false
    end
    if type(tooltip.Show) == "function" then
        pcall(tooltip.Show, tooltip)
    end
    nativeTooltipOwner = owner
    return true
end

local function AnchorTooltipPanel(panel, owner, width, height)
    panel:ClearAllPoints()
    local screenWidth = 1920
    local screenHeight = 1080
    if UIParent and UIParent.GetWidth then
        local okW, w = pcall(UIParent.GetWidth, UIParent)
        if okW and tonumber(w) and tonumber(w) > 0 then
            screenWidth = tonumber(w)
        end
    end
    if UIParent and UIParent.GetHeight then
        local okH, h = pcall(UIParent.GetHeight, UIParent)
        if okH and tonumber(h) and tonumber(h) > 0 then
            screenHeight = tonumber(h)
        end
    end
    local left, right, top, bottom
    if owner and owner.GetLeft and owner.GetRight and owner.GetTop and owner.GetBottom then
        pcall(function()
            left = owner:GetLeft()
            right = owner:GetRight()
            top = owner:GetTop()
            bottom = owner:GetBottom()
        end)
    end
    local placeLeft = false
    if right and right + width + 8 > screenWidth and left and left - width - 8 >= 0 then
        placeLeft = true
    end
    local placeBelow = false
    if top and top + height + 8 > screenHeight and bottom and bottom - height - 8 >= 0 then
        placeBelow = true
    end
    if not owner or not right or not top then
        panel:SetPoint("BOTTOMLEFT", owner or UIParent, "TOPRIGHT", 6, 4)
        return
    end
    if placeLeft then
        if placeBelow then
            panel:SetPoint("TOPRIGHT", owner, "BOTTOMLEFT", -6, -4)
        else
            panel:SetPoint("BOTTOMRIGHT", owner, "TOPLEFT", -6, 4)
        end
    else
        if placeBelow then
            panel:SetPoint("TOPLEFT", owner, "BOTTOMRIGHT", 6, -4)
        else
            panel:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 6, 4)
        end
    end
end

function UI:ShowStructuredTooltip(owner, rawSpec)
    local spec = NormalizeTooltipSpec(rawSpec)
    if not HasTooltipContent(spec) then
        self:HideStructuredTooltip(owner)
        return
    end
    local panel = self:EnsureTooltipPanel()
    local content = panel.content
    local scroll = panel.scroll
    local padX = 10
    local padRight = 12
    local padY = 8
    local titleText = spec.title or (spec.description and "" or spec.text) or ""
    local descriptionText = spec.description
    if (descriptionText == nil or descriptionText == "")
        and spec.title and spec.text and spec.text ~= spec.title then
        descriptionText = spec.text
    end
    local hasFields = type(spec.fields) == "table" and #spec.fields > 0
    local hasBadges = type(spec.badges) == "table" and #spec.badges > 0
    local hasExtra = spec.preview ~= nil or spec.status ~= nil or spec.cost ~= nil
        or hasFields or hasBadges or (spec.footer ~= nil and spec.footer ~= "")
    local width = tonumber(spec.width)
    if not width then
        if not hasExtra then
            local titleW = self:MeasureText(tostring(titleText or ""), "bodyStrong")
            local descW = self:MeasureText(tostring(descriptionText or ""), "label")
            local natural = math.max(titleW, descW)
            local textWidth = math.min(300, math.max(140, natural))
            width = math.ceil(textWidth) + padX + padRight + 2
            width = math.max(160, math.min(322, width))
        else
            width = 320
        end
    end
    local innerWidth = math.max(80, width - padX - padRight)
    local y = -padY

    -- Preview image (left side of the title block).
    local titleX = padX
    local preview = spec.preview
    if type(preview) == "string" then
        preview = { icon = preview }
    end
    local previewSize = 0
    if preview and preview.icon then
        local size = tonumber(preview.size) or 40
        previewSize = size
        content.preview:ClearAllPoints()
        content.preview:SetTexture(preview.icon)
        content.preview:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
        content.preview:SetSize(size, size)
        content.preview:Show()
        titleX = padX + size + 8
    else
        content.preview:Hide()
    end

    -- Title.
    local titleWidth = math.max(80, width - titleX - padRight)
    content.title:ClearAllPoints()
    content.title:SetPoint("TOPLEFT", content, "TOPLEFT", titleX, y)
    content.title:SetWidth(titleWidth)
    content.title:SetText(tostring(titleText))
    if titleText ~= "" then
        content.title:Show()
        local titleHeight = MeasuredTextHeight(self, content.title, titleText, titleWidth, 16)
        y = y - math.max(16, titleHeight) - 2
    else
        content.title:Hide()
    end
    if previewSize > 0 then
        local previewBottom = -previewSize - padY
        if y > previewBottom then
            y = previewBottom - 2
        end
    end

    -- Description body (used by settings hover tooltips).
    if descriptionText ~= nil and descriptionText ~= "" then
        content.description:ClearAllPoints()
        content.description:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
        content.description:SetWidth(innerWidth)
        content.description:SetText(tostring(descriptionText))
        content.description:Show()
        local descHeight = MeasuredTextHeight(self, content.description, descriptionText, innerWidth, 14)
        y = y - math.max(14, descHeight) - 5
    else
        content.description:Hide()
    end

    -- Status line (optional semantic color).
    if spec.status then
        local status = spec.status
        local statusText
        local kind = "warn"
        if type(status) == "table" then
            statusText = status.text
            kind = status.kind or "warn"
        else
            statusText = tostring(status)
        end
        if statusText and statusText ~= "" then
            content.status:ClearAllPoints()
            content.status:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
            content.status:SetWidth(innerWidth)
            content.status:SetText(tostring(statusText))
            self:SetTextColor(content.status, kind)
            content.status:Show()
            y = y - 16
        else
            content.status:Hide()
        end
    else
        content.status:Hide()
    end

    -- Key/value field rows. Hide the whole recycled pool first so empty or
    -- removed fields can never leave stale rows overlapping new content.
    local fields = spec.fields or {}
    for _, pair in ipairs(content.fieldPool or {}) do
        pair[1]:Hide()
        pair[2]:Hide()
    end
    local labelWidth = tonumber(spec.labelWidth) or 78
    labelWidth = math.max(40, math.min(labelWidth, math.max(40, innerWidth - 72)))
    local valueWidth = math.max(40, innerWidth - labelWidth - 8)
    for index, field in ipairs(fields) do
        local labelText = field[1] or field.label or ""
        local valueText = field[2] or field.value or ""
        if valueText ~= "" then
            local pair = content.fieldPool[index]
            local label, value
            if not pair then
                label = self:CreateLabel(content, {
                    kind = "muted",
                    point = "TOPLEFT",
                    x = padX,
                    y = y,
                    width = labelWidth,
                    wrap = true,
                })
                value = self:CreateLabel(content, {
                    kind = "value",
                    point = "TOPLEFT",
                    x = padX + labelWidth + 8,
                    y = y,
                    width = valueWidth,
                    wrap = true,
                })
                content.fieldPool[index] = { label, value }
            else
                label, value = pair[1], pair[2]
            end
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
            label:SetWidth(labelWidth)
            label:SetText(tostring(labelText))
            label:Show()
            value:ClearAllPoints()
            value:SetPoint("TOPLEFT", content, "TOPLEFT", padX + labelWidth + 8, y)
            value:SetWidth(valueWidth)
            value:SetText(tostring(valueText))
            value:Show()
            local labelHeight = MeasuredTextHeight(self, label, labelText, labelWidth, 14)
            local valueHeight = MeasuredTextHeight(self, value, valueText, valueWidth, 14)
            y = y - math.max(16, labelHeight, valueHeight) - 3
        end
    end

    -- Cost row (icon + amount).
    if spec.cost then
        local cost = spec.cost
        local costText = type(cost) == "table" and (cost.text or cost.amount) or tostring(cost)
        if costText and costText ~= "" then
            content.costIcon:ClearAllPoints()
            if type(cost) == "table" and cost.icon then
                content.costIcon:SetTexture(cost.icon)
                content.costIcon:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
                content.costIcon:Show()
                content.costText:ClearAllPoints()
                content.costText:SetPoint("TOPLEFT", content, "TOPLEFT", padX + 22, y + 2)
                content.costText:SetText(tostring(costText))
            else
                content.costIcon:Hide()
                content.costText:ClearAllPoints()
                content.costText:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
                content.costText:SetText(tostring(costText))
            end
            content.costText:Show()
            y = y - 20
        else
            content.costIcon:Hide()
            content.costText:Hide()
        end
    else
        content.costIcon:Hide()
        content.costText:Hide()
    end

    -- Badges (faction / ownership hints).
    if hasBadges then
        local parts = {}
        for _, badge in ipairs(spec.badges) do
            if type(badge) == "table" then
                parts[#parts + 1] = tostring(badge.text or badge.label or "")
            else
                parts[#parts + 1] = tostring(badge)
            end
        end
        local badgeLine = table.concat(parts, "  ·  ")
        content.badgeText:ClearAllPoints()
        content.badgeText:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
        content.badgeText:SetWidth(innerWidth)
        content.badgeText:SetText(badgeLine)
        content.badgeText:Show()
        y = y - 16
    else
        content.badgeText:Hide()
    end

    -- Footer hint.
    if spec.footer and spec.footer ~= "" then
        content.divider:ClearAllPoints()
        content.divider:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y - 2)
        content.divider:SetWidth(innerWidth)
        content.divider:Show()
        y = y - 6
        content.footer:ClearAllPoints()
        content.footer:SetPoint("TOPLEFT", content, "TOPLEFT", padX, y)
        content.footer:SetWidth(innerWidth)
        content.footer:SetText(tostring(spec.footer))
        content.footer:Show()
        local footerHeight = MeasuredTextHeight(self, content.footer, spec.footer, innerWidth, 14)
        y = y - math.max(14, footerHeight)
    else
        content.divider:Hide()
        content.footer:Hide()
    end

    local contentHeight = math.max(28, -y + padY)
    local maxHeight = tonumber(spec.maxHeight) or 340
    local visibleHeight = math.min(contentHeight, maxHeight)
    scroll._hideScrollBar = contentHeight <= visibleHeight + 0.5
    content:SetSize(math.max(80, width - 2), contentHeight)
    panel:SetSize(width, visibleHeight)
    SafeSetVerticalScroll(scroll, 0)
    AnchorTooltipPanel(panel, owner, width, visibleHeight)
    panel:Show()
    if scroll.UpdateScrollBar then
        scroll.UpdateScrollBar(true)
    end
    if scroll.ScheduleScrollBarUpdate then
        scroll.ScheduleScrollBarUpdate()
    end
    tooltipOwner = owner
end

function UI:AttachTooltip(frame, tooltip)
    if not frame or not tooltip then
        return frame
    end
    local function readSpec()
        local spec = tooltip
        if type(spec) == "function" then
            local ok, value = pcall(spec)
            if ok then
                spec = value
            else
                spec = nil
            end
        end
        return NormalizeTooltipSpec(spec)
    end
    frame:HookScript("OnEnter", function(self)
        local spec = readSpec()
        local native = ResolveNativeTooltipSpec(spec)
        if not native and not HasTooltipContent(spec) then
            UI:HideStructuredTooltip(self)
            UI:HideNativeTooltip(self)
            return
        end
        local delay = spec and tonumber(spec.delay) or nil
        if delay == nil then
            delay = native and 0 or 0.08
        end
        local token = {}
        tooltipTokens[self] = token
        local function show()
            if tooltipTokens[self] ~= token then
                return
            end
            local fresh = readSpec()
            if ResolveNativeTooltipSpec(fresh) then
                UI:HideStructuredTooltip(self)
                UI:ShowNativeTooltip(self, fresh)
            elseif HasTooltipContent(fresh) then
                UI:HideNativeTooltip(self)
                UI:ShowStructuredTooltip(self, fresh)
            else
                UI:HideStructuredTooltip(self)
                UI:HideNativeTooltip(self)
            end
        end
        if delay > 0 and C_Timer and C_Timer.After then
            C_Timer.After(delay, show)
        else
            show()
        end
    end)
    frame:HookScript("OnLeave", function(self)
        tooltipTokens[self] = nil
        UI:HideStructuredTooltip(self)
        UI:HideNativeTooltip(self)
    end)
    frame:HookScript("OnHide", function(self)
        tooltipTokens[self] = nil
        UI:HideStructuredTooltip(self)
        UI:HideNativeTooltip(self)
    end)
    return frame
end

-- Layout primitives ------------------------------------------------------------
function UI:CreatePanel(parent, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", opts.name, parent or UIParent, "BackdropTemplate")
    if frame.SetSize then
        frame:SetSize(opts.width or 100, opts.height or 100)
    elseif frame.SetWidth then
        frame:SetWidth(opts.width or 100)
    end
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent or UIParent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if opts.anchor then
        for _, anchor in ipairs(opts.anchor) do
            frame:SetPoint(anchor[1], anchor[2] or parent, anchor[3] or anchor[1], anchor[4] or 0, anchor[5] or 0)
        end
    end
    local variant = opts.variant or "panel"
    if variant == "panel" then
        self:ApplySurface(frame, {
            radius = self.Style.radii.lg or 6,
            bg = "surfacePanel",
            border = "border",
            highlight = 1,
            shadow = 0.20,
        })
    elseif variant == "inset" then
        self:ApplySurface(frame, {
            radius = self.Style.radii.inset or 4,
            bg = "surfaceInset",
            border = "border",
            innerShadow = 1,
        })
    elseif variant == "card" then
        self:ApplySurface(frame, {
            radius = self.Style.radii.card or 6,
            bg = "surfacePanel",
            border = "border",
            highlight = 1,
            shadow = 0.16,
        })
    elseif variant == "flat" then
        self:ApplySurface(frame, {
            radius = self.Style.radii.md or 4,
            bg = "surface",
            border = "border",
            highlight = 1,
        })
    elseif variant == "transparent" then
        -- no backdrop
    end
    frame.variant = variant
    return frame
end

function UI:CreateSettingRow(parent, opts)
    opts = opts or {}
    local row = CreateFrame("Frame", opts.name, parent)
    local width = opts.width or self.Style.spacing.contentWidth or 900
    local height = opts.height or self.Style.sizes.settingRowHeight or 30
    row:SetSize(width, height)
    if opts.x or opts.y then
        row:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if row.EnableMouse then
        row:EnableMouse(opts.mouse ~= false)
    end
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(row)
    -- Native WoW settings rows have no persistent fill: the panel shows through
    -- and only a subtle hover highlight appears while interacting with the row.
    local baseKey = opts.background
    local hoverKey = opts.hoverBackground or "rowHover"
    local function setBackground(key)
        if not key then
            bg:Hide()
            return
        end
        local color = UI:GetColor(key)
        local alpha = color[4] or 1
        if row._dimmed then
            alpha = alpha * (UI.Style.disabledAlpha or 0.45)
        end
        bg:SetColorTexture(color[1], color[2], color[3], alpha)
        bg:Show()
    end
    bg:Hide()
    row.background = bg
    row.backgroundBaseKey = baseKey
    row._dimmed = false
    local divider = self:CreateSettingDivider(row)
    divider:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    divider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    row.divider = divider
    row._wmHoverSources = {}
    local function refreshHover()
        if next(row._wmHoverSources) ~= nil then
            setBackground(hoverKey)
        else
            setBackground(baseKey)
        end
    end
    setBackground(baseKey)
    local function setHoverSource(source, active)
        if active then
            row._wmHoverSources[source] = true
        else
            row._wmHoverSources[source] = nil
        end
        refreshHover()
    end
    function row:SetDimmed(dimmed)
        self._dimmed = dimmed and true or false
        refreshHover()
        return self
    end
    function row:IsDimmed()
        return self._dimmed and true or false
    end
    if row.HookScript then
        pcall(row.HookScript, row, "OnEnter", function()
            setHoverSource("row", true)
        end)
        pcall(row.HookScript, row, "OnLeave", function()
            setHoverSource("row", false)
        end)
    end
    function row:AddHoverLabel(x, width, tooltip)
        local area = self._wmHoverArea
        if not area then
            area = CreateFrame("Frame", nil, self)
            if area.EnableMouse then
                area:EnableMouse(true)
            end
            self._wmHoverArea = area
            if area.HookScript then
                pcall(area.HookScript, area, "OnEnter", function()
                    setHoverSource("label", true)
                end)
                pcall(area.HookScript, area, "OnLeave", function()
                    setHoverSource("label", false)
                end)
            end
        end
        area:ClearAllPoints()
        area:SetPoint("TOPLEFT", self, "TOPLEFT", x or 0, 0)
        area:SetSize(math.max(20, width or 100), self:GetHeight())
        if tooltip then
            UI:AttachTooltip(area, tooltip)
        end
        return area
    end
    function row:AddHoverTarget(control, tooltip)
        if not control then
            return nil
        end
        if control.HookScript then
            pcall(control.HookScript, control, "OnEnter", function()
                setHoverSource(control, true)
            end)
            pcall(control.HookScript, control, "OnLeave", function()
                setHoverSource(control, false)
            end)
        end
        if tooltip then
            UI:AttachTooltip(control, tooltip)
        end
        return control
    end
    function row:SetHoverTooltip(tooltip)
        self._wmTooltip = tooltip
        if tooltip then
            UI:AttachTooltip(self, tooltip)
        end
        return self
    end
    if opts.tooltip then
        row:SetHoverTooltip(opts.tooltip)
    end
    return row
end

function UI:CreateDivider(parent, opts)
    opts = opts or {}
    local line = (parent or UIParent):CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, opts.alpha or 0.08)
    line:SetHeight(opts.height or 1)
    if opts.width then
        line:SetWidth(opts.width)
    end
    if opts.x or opts.y then
        line:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent, opts.relativePoint or (opts.point or "TOPLEFT"),
            opts.x or 0, opts.y or 0)
    end
    return line
end

-- Shared 1 px setting hairline: setting rows anchor it to their bottom edge,
-- and settings group headers use the same treatment at their bottom boundary
-- so following rows read as bracketed top and bottom.
function UI:CreateSettingDivider(parent, opts)
    opts = opts or {}
    local line = (parent or UIParent):CreateTexture(nil, "ARTWORK")
    local border = self:GetColor("border")
    local alpha = (border[4] or 0.16) * (tonumber(opts.alphaScale) or 0.55)
    line:SetColorTexture(border[1], border[2], border[3], alpha)
    line:SetHeight(opts.height or 1)
    if opts.width then
        line:SetWidth(opts.width)
    end
    if opts.x or opts.y or opts.point then
        line:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    return line
end

function UI:CreateLabel(parent, opts)
    if type(opts) == "string" then
        opts = { text = opts }
    end
    opts = opts or {}
    local kind = opts.kind or "body"
    local fontString = (parent or UIParent):CreateFontString(opts.name, opts.layer or "ARTWORK",
        self.Style.fonts[kind] or self.Style.fonts.body)
    fontString:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent or UIParent,
        opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    if opts.width then
        fontString:SetWidth(opts.width)
    end
    if opts.height then
        fontString:SetHeight(opts.height)
    end
    fontString:SetJustifyH(AlignJustify(opts.align))
    if opts.wrap ~= nil then
        if fontString.SetWordWrap then
            fontString:SetWordWrap(opts.wrap and true or false)
        end
    end
    if fontString.SetSpacing then
        fontString:SetSpacing(opts.spacing or 2)
    end
    if opts.text ~= nil then
        fontString:SetText(tostring(opts.text))
    end
    if opts.color then
        self:SetTextColor(fontString, opts.color)
    else
        self:StyleText(fontString, kind)
    end
    if opts.tooltip then
        local holder = CreateFrame("Frame", nil, parent)
        holder:SetAllPoints(fontString)
        self:AttachTooltip(holder, opts.tooltip)
    end
    return fontString
end

function UI:CreateWorldMarker(parent, opts)
    opts = opts or {}
    parent = parent or UIParent
    local WAYPOINT_SIZE = 46
    local WHITE = "Interface\\Buttons\\WHITE8X8"
    local BEAM_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_beam.tga"
    local BEAM_CORE_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_core.tga"
    local FLARE_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_flare.tga"
    local PLATE_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_plate.tga"
    local DEFAULT_CONTEXT_TEXTURE = "Interface\\AddOns\\WarbandMate\\media\\waypoint_marker.tga"
    local DEFAULT_ICON_SIZE = 20
    local color = self:GetColor("waypoint")
    local surface = self:GetColor("surfacePanel")
    local BEAM_GLOW_WIDTH = 128
    local BEAM_OUTER_WIDTH = 80
    local BEAM_CORE_WIDTH = 30
    local BEAM_GLOW_ALPHA = 0.36
    local BEAM_OUTER_ALPHA = 0.30
    local BEAM_CORE_ALPHA = 0.18
    local BEAM_FLARE_WIDTH = 78
    local BEAM_FLARE_HEIGHT = 36
    local BEAM_FLARE_OFFSET = 21
    local BEAM_FLARE_ALPHA = 0.07
    local function LightenColor(r, g, b, amount)
        return math.min(1, r + amount), math.min(1, g + amount), math.min(1, b + amount)
    end
    local function ParseBeamColor(value)
        if type(value) == "table" then
            local r = tonumber(value[1] or value.r)
            local g = tonumber(value[2] or value.g)
            local b = tonumber(value[3] or value.b)
            if r and g and b then
                return math.max(0, math.min(1, r)),
                    math.max(0, math.min(1, g)),
                    math.max(0, math.min(1, b))
            end
            return nil
        end
        if type(value) ~= "string" then
            return nil
        end
        local hex = value:match("^%s*#?(%x%x%x%x%x%x)%s*$")
        if not hex then
            return nil
        end
        return tonumber(hex:sub(1, 2), 16) / 255,
            tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255
    end
    local function TintTexture(texture, r, g, b, a)
        if texture and texture.SetVertexColor then
            pcall(texture.SetVertexColor, texture, r, g, b, a)
        end
    end
    local function WithAlpha(c, alpha)
        return { c[1], c[2], c[3], alpha }
    end
    local function StyleSolid(texture, r, g, b, a, blendMode)
        if not texture then
            return
        end
        if texture.SetTexture then
            pcall(texture.SetTexture, texture, WHITE)
        end
        if texture.SetVertexColor then
            pcall(texture.SetVertexColor, texture, r, g, b, a or 1)
        end
        if blendMode and texture.SetBlendMode then
            pcall(texture.SetBlendMode, texture, blendMode)
        end
    end
    local function StyleGradient(texture, bottomColor, topColor, blendMode)
        if not texture then
            return
        end
        if texture.SetTexture then
            pcall(texture.SetTexture, texture, WHITE)
        end
        if blendMode and texture.SetBlendMode then
            pcall(texture.SetBlendMode, texture, blendMode)
        end
        self:SetTextureGradient(texture, "VERTICAL", bottomColor, topColor)
    end
    local function StyleGlowTexture(texture, path, r, g, b, a, blendMode)
        if not texture then
            return
        end
        if texture.SetTexture then
            pcall(texture.SetTexture, texture, path)
        end
        if texture.SetVertexColor then
            pcall(texture.SetVertexColor, texture, r, g, b, a or 1)
        end
        if blendMode and texture.SetBlendMode then
            pcall(texture.SetBlendMode, texture, blendMode)
        end
    end
    local frame = CreateFrame("Frame", opts.name, parent)
    frame:SetSize(WAYPOINT_SIZE, WAYPOINT_SIZE)
    if frame.SetFrameStrata then
        pcall(frame.SetFrameStrata, frame, opts.strata or "BACKGROUND")
    end
    if frame.EnableMouse then
        pcall(frame.EnableMouse, frame, false)
    end
    if opts.point then
        frame:SetPoint(opts.point, opts.relativeTo or parent, opts.relativePoint or opts.point,
            opts.x or 0, opts.y or 0)
    end
    local baseLevel = 1
    if frame.GetFrameLevel then
        local ok, value = pcall(frame.GetFrameLevel, frame)
        if ok and tonumber(value) then
            baseLevel = tonumber(value)
        end
    end
    local function SetLevel(object, level)
        if object and object.SetFrameLevel then
            pcall(object.SetFrameLevel, object, level)
        end
    end

    local container = CreateFrame("Frame", nil, frame)
    container:SetAllPoints(frame)
    SetLevel(container, baseLevel)

    local animation = CreateFrame("Frame", nil, container)
    animation:SetAllPoints(container)
    SetLevel(animation, baseLevel)

    -- Soft self-drawn light pillar: broad feathered gradient glow + narrow
    -- warm core (both fade smoothly to alpha 0 at the top) and a modest
    -- elliptical ground bloom around the diamond base. Intentionally avoids
    -- full-height non-fading texture layers (they caused a bright rectangular
    -- column with a hard top edge in game).
    local beam = CreateFrame("Frame", nil, animation)
    beam:SetSize(50, 500)
    beam:SetPoint("BOTTOM", animation, "CENTER", 0, -25)
    SetLevel(beam, baseLevel + 1)

    local beamBackground = CreateFrame("Frame", nil, beam)
    beamBackground:SetAllPoints(beam)
    SetLevel(beamBackground, baseLevel + 1)
    local coreR, coreG, coreB = LightenColor(color[1], color[2], color[3], 0.14)
    local coreColor = { coreR, coreG, coreB, 1 }
    local function CreateBeamLayer(parentFrame, texturePath, width, height, r, g, b, alpha)
        local texture = parentFrame:CreateTexture(nil, "ARTWORK")
        texture:SetSize(width, height)
        texture:SetPoint("BOTTOM", parentFrame, "BOTTOM", 0, 0)
        StyleGlowTexture(texture, texturePath, r, g, b, alpha, "ADD")
        return texture
    end
    local beamGlow = CreateBeamLayer(beamBackground, BEAM_TEXTURE, BEAM_GLOW_WIDTH, 500,
        color[1], color[2], color[3], BEAM_GLOW_ALPHA)
    local beamOuter = CreateBeamLayer(beamBackground, BEAM_TEXTURE, BEAM_OUTER_WIDTH, 500,
        color[1], color[2], color[3], BEAM_OUTER_ALPHA)
    local beamCore = CreateBeamLayer(beamBackground, BEAM_CORE_TEXTURE, BEAM_CORE_WIDTH, 500,
        coreColor[1], coreColor[2], coreColor[3], BEAM_CORE_ALPHA)
    local beamFlare = beamBackground:CreateTexture(nil, "ARTWORK")
    beamFlare:SetSize(BEAM_FLARE_WIDTH, BEAM_FLARE_HEIGHT)
    -- Center the bloom just under the diamond (beam bottom is -25 from the
    -- marker center) instead of hanging below it into the footer text.
    beamFlare:SetPoint("CENTER", beamBackground, "BOTTOM", 0, BEAM_FLARE_OFFSET)
    StyleGlowTexture(beamFlare, FLARE_TEXTURE,
        color[1], color[2], color[3], BEAM_FLARE_ALPHA, "ADD")

    local beamFX = CreateFrame("Frame", nil, beam)
    beamFX:SetAllPoints(beam)
    SetLevel(beamFX, baseLevel + 2)
    -- Soft wide warm wisps (flare texture, not the bright center glow) that
    -- travel inside the visible part of the pillar and fade to zero at both
    -- ends so they blend into the beam instead of reading as white orbs.
    local beamPulse = beamFX:CreateTexture(nil, "ARTWORK")
    beamPulse:SetSize(32, 32)
    if beamPulse.SetPoint then
        pcall(beamPulse.SetPoint, beamPulse, "CENTER", beamFX, "BOTTOM", 0, 12)
    end
    StyleGlowTexture(beamPulse, FLARE_TEXTURE, color[1], color[2], color[3], 0.14, "ADD")
    local beamSpark = beamFX:CreateTexture(nil, "ARTWORK")
    beamSpark:SetSize(18, 18)
    if beamSpark.SetPoint then
        pcall(beamSpark.SetPoint, beamSpark, "CENTER", beamFX, "BOTTOM", 0, 8)
    end
    StyleGlowTexture(beamSpark, FLARE_TEXTURE, color[1], color[2], color[3], 0.09, "ADD")

    -- Self-drawn context icon: elliptical flare halo + compact dark diamond
    -- with a beveled additive plate rim + native-sized built-in atlas icon.
    local icon = CreateFrame("Frame", nil, animation)
    icon:SetAllPoints(animation)
    SetLevel(icon, baseLevel + 5)
    local iconGlowLayers = {}
    local glowSpecs = {
        { size = 52, alpha = 0.03 },
        { size = 34, alpha = 0.04 },
    }
    for _, spec in ipairs(glowSpecs) do
        -- BACKGROUND draw layer guarantees the additive halo stays behind the
        -- opaque dark diamond fill instead of washing it out.
        local layer = icon:CreateTexture(nil, "BACKGROUND")
        layer:SetSize(spec.size, spec.size)
        layer:SetPoint("CENTER", icon, "CENTER", 0, 0)
        StyleGlowTexture(layer, FLARE_TEXTURE,
            coreColor[1], coreColor[2], coreColor[3], spec.alpha, "ADD")
        iconGlowLayers[#iconGlowLayers + 1] = layer
    end

    local fillColor = self:GetColor("surfaceInset") or surface
    local borderColor = {
        fillColor[1] * 0.45,
        fillColor[2] * 0.45,
        fillColor[3] * 0.45,
        0.98,
    }
    local iconBorder = icon:CreateTexture(nil, "ARTWORK")
    iconBorder:SetSize(26, 26)
    iconBorder:SetPoint("CENTER", icon, "CENTER", 0, 0)
    StyleSolid(iconBorder, borderColor[1], borderColor[2], borderColor[3], borderColor[4])
    if iconBorder.SetRotation then
        pcall(iconBorder.SetRotation, iconBorder, math.rad(45))
    end
    local iconBackground = icon:CreateTexture(nil, "ARTWORK")
    iconBackground:SetSize(24, 24)
    iconBackground:SetPoint("CENTER", icon, "CENTER", 0, 0)
    StyleSolid(iconBackground, fillColor[1], fillColor[2], fillColor[3], 0.98)
    if iconBackground.SetRotation then
        pcall(iconBackground.SetRotation, iconBackground, math.rad(45))
    end
    local iconFill = iconBackground
    local iconPlate = icon:CreateTexture(nil, "ARTWORK")
    iconPlate:SetSize(40, 40)
    iconPlate:SetPoint("CENTER", icon, "CENTER", 0, 0)
    StyleGlowTexture(iconPlate, PLATE_TEXTURE,
        coreColor[1], coreColor[2], coreColor[3], 0.32, "ADD")
    local iconImage = icon:CreateTexture(nil, "OVERLAY")
    iconImage:SetSize(DEFAULT_ICON_SIZE, DEFAULT_ICON_SIZE)
    iconImage:SetPoint("CENTER", icon, "CENTER", 0, 0)

    -- Footer: compact standard-small UI text (10 px title/distance, 9 px
    -- detail) with 1,-1 shadow and no panel. WaypointUI uses an 8 px footer;
    -- 10 px matches the host's small UI font without the oversized 12 px look.
    -- Like WaypointUI, the footer ignores parent scale so markerScale does not
    -- shrink the text, and its width follows the longest measured line.
    local FOOTER_MIN_WIDTH = 100
    local FOOTER_MAX_WIDTH = 360
    local footer = CreateFrame("Frame", nil, animation)
    footer:SetSize(FOOTER_MIN_WIDTH, 32)
    footer:SetPoint("TOP", icon, "BOTTOM", 0, -4)
    SetLevel(footer, baseLevel + 4)
    if footer.SetAlpha then
        pcall(footer.SetAlpha, footer, 0.9)
    end
    if footer.SetIgnoreParentScale then
        pcall(footer.SetIgnoreParentScale, footer, true)
    end
    local title = self:CreateLabel(footer, {
        kind = "value",
        text = opts.title or "",
        point = "TOP",
        relativePoint = "TOP",
        x = 0,
        y = 0,
        width = FOOTER_MIN_WIDTH,
        align = "center",
        wrap = false,
    })
    local distance = self:CreateLabel(footer, {
        kind = "secondary",
        text = "",
        point = "TOP",
        relativePoint = "TOP",
        x = 0,
        y = -12,
        width = FOOTER_MIN_WIDTH,
        align = "center",
        wrap = false,
    })
    local detail = self:CreateLabel(footer, {
        kind = "muted",
        text = "",
        point = "TOP",
        relativePoint = "TOP",
        x = 0,
        y = -24,
        width = FOOTER_MIN_WIDTH,
        align = "center",
        wrap = false,
    })
    for _, label in ipairs({ title, distance, detail }) do
        if label and label.SetIgnoreParentScale then
            pcall(label.SetIgnoreParentScale, label, true)
        end
    end
    local function StyleFooterText(fontString, fontSize)
        if not fontString then
            return
        end
        if fontString.SetFont and fontString.GetFont then
            local ok, path = pcall(fontString.GetFont, fontString)
            if ok and type(path) == "string" and path ~= "" then
                pcall(fontString.SetFont, fontString, path, fontSize or 12, "")
            end
        end
        if fontString.SetShadowColor then
            pcall(fontString.SetShadowColor, fontString, 0, 0, 0, 1)
        end
        if fontString.SetShadowOffset then
            pcall(fontString.SetShadowOffset, fontString, 1, -1)
        end
        if fontString.SetTextColor then
            pcall(fontString.SetTextColor, fontString, color[1], color[2], color[3], 1)
        end
    end
    StyleFooterText(title, 10)
    StyleFooterText(distance, 10)
    StyleFooterText(detail, 9)
    if detail.SetShown then
        pcall(detail.SetShown, detail, false)
    elseif detail.Hide then
        pcall(detail.Hide, detail)
    end
    local function MeasureLabelWidth(label)
        if not label then
            return 0
        end
        if type(label.GetStringWidth) == "function" then
            local ok, width = pcall(label.GetStringWidth, label)
            if ok and type(width) == "number" and width == width and width > 0 then
                return width
            end
        end
        local text = type(label.GetText) == "function" and label:GetText() or ""
        return #tostring(text or "") * 10 * 0.6
    end
    local function UpdateFooterLayout()
        local width = FOOTER_MIN_WIDTH
        for _, label in ipairs({ title, distance, detail }) do
            local measured = MeasureLabelWidth(label)
            if measured > FOOTER_MIN_WIDTH then
                width = math.max(width, measured + 16)
            end
        end
        if width > FOOTER_MAX_WIDTH then
            width = FOOTER_MAX_WIDTH
        end
        width = math.ceil(width)
        local visibleDetail = detail and type(detail.GetText) == "function"
            and tostring(detail:GetText() or "") ~= ""
        local height = visibleDetail and 44 or 32
        if footer.SetWidth then
            pcall(footer.SetWidth, footer, width)
        end
        if footer.SetHeight then
            pcall(footer.SetHeight, footer, height)
        end
        for _, label in ipairs({ title, distance, detail }) do
            if label and label.SetWidth then
                pcall(label.SetWidth, label, width)
            end
        end
    end
    UpdateFooterLayout()

    frame.container = container
    frame.animation = animation
    frame.beam = beam
    frame.beamBackground = beamBackground
    frame.beamGlow = beamGlow
    frame.beamOuter = beamOuter
    frame.beamCore = beamCore
    frame.beamFX = beamFX
    frame.beamFlare = beamFlare
    frame.beamPulse = beamPulse
    frame.beamSpark = beamSpark
    frame.pulse = beamFX
    frame.icon = icon
    frame.iconGlow = iconGlowLayers[1]
    frame.iconGlowLayers = iconGlowLayers
    frame.iconPlate = iconPlate
    frame.iconBorder = iconBorder
    frame.iconBackground = iconBackground
    frame.iconFill = iconFill
    frame.iconImage = iconImage
    frame.glow = icon
    frame.info = footer
    frame.title = title
    frame.distance = distance
    frame.detail = detail
    frame.beamVisible = opts.showBeam ~= false
    frame.iconVisible = opts.showIcon ~= false
    frame.nativeArrowMode = false
    frame._titleText = tostring(opts.title or "")
    frame._distanceText = ""
    frame._detailText = ""

    local normalLevelFrames = {
        { frame, baseLevel },
        { container, baseLevel },
        { animation, baseLevel },
        { beam, baseLevel + 1 },
        { beamBackground, baseLevel + 1 },
        { beamFX, baseLevel + 2 },
        { icon, baseLevel + 5 },
        { footer, baseLevel + 4 },
    }

    local introActive = true
    local introTime = 0
    local motionTime = 0
    local function ResetIntro()
        introActive = true
        introTime = 0
        motionTime = 0
        if container.SetAlpha then
            pcall(container.SetAlpha, container, 0)
        end
        if beam.SetAlpha then
            pcall(beam.SetAlpha, beam, 0)
        end
        if icon.SetScale then
            pcall(icon.SetScale, icon, 2.25)
        end
        if beamPulse.ClearAllPoints then
            pcall(beamPulse.ClearAllPoints, beamPulse)
        end
        if beamPulse.SetPoint then
            pcall(beamPulse.SetPoint, beamPulse, "CENTER", beamFX, "BOTTOM", 0, 12)
        end
        if beamSpark.ClearAllPoints then
            pcall(beamSpark.ClearAllPoints, beamSpark)
        end
        if beamSpark.SetPoint then
            pcall(beamSpark.SetPoint, beamSpark, "CENTER", beamFX, "BOTTOM", 0, 8)
        end
    end
    local function UpdateMotion(elapsed)
        motionTime = motionTime + elapsed
        if frame.beamVisible then
            local beamColor = frame.beamColor or color
            local br, bg, bb = beamColor[1], beamColor[2], beamColor[3]
            local cr, cg, cb = LightenColor(br, bg, bb, 0.14)
            -- Modulate vertex alpha directly: Texture:SetAlpha overrides the
            -- tint alpha in the client and made the wisps/halos far brighter
            -- than their configured values.
            local function UpdatePulse(texture, phase, baseAlpha)
                local p = phase % 1
                local y = 12 + p * 360
                if texture.ClearAllPoints then
                    pcall(texture.ClearAllPoints, texture)
                end
                if texture.SetPoint then
                    pcall(texture.SetPoint, texture, "CENTER", beamFX, "BOTTOM", 0, y)
                end
                if texture.SetVertexColor then
                    local fade = math.max(0.0, math.sin(math.pi * p)) ^ 1.6
                    pcall(texture.SetVertexColor, texture, br, bg, bb, baseAlpha * fade)
                end
            end
            local phase = motionTime / 4.2
            UpdatePulse(beamPulse, phase, 0.14)
            local sparkPhase = phase - 0.045
            if sparkPhase < 0 then
                sparkPhase = sparkPhase + 1
            end
            UpdatePulse(beamSpark, sparkPhase, 0.09)
            if beamFlare and beamFlare.SetVertexColor then
                local pulse = 0.88 + 0.12 * math.sin(motionTime * 2.6 + 1.1)
                pcall(beamFlare.SetVertexColor, beamFlare, br, bg, bb, BEAM_FLARE_ALPHA * pulse)
            end
            for index, layer in ipairs(iconGlowLayers) do
                local spec = glowSpecs[index]
                if layer.SetVertexColor then
                    local pulse = 0.88 + 0.12 * math.sin(motionTime * 2.0 + 0.5 + index * 0.4)
                    pcall(layer.SetVertexColor, layer, cr, cg, cb,
                        (spec and spec.alpha or 0.03) * pulse)
                end
            end
        end
        if introActive then
            introTime = introTime + elapsed
            local fade = math.min(1, introTime / 0.175)
            if container.SetAlpha then
                pcall(container.SetAlpha, container, fade)
            end
            if beam.SetAlpha then
                pcall(beam.SetAlpha, beam, math.min(1, introTime / 0.35))
            end
            if icon.SetScale then
                local progress = math.min(1, introTime / 0.5)
                local scale = 1 + 1.25 * ((1 - progress) * (1 - progress))
                pcall(icon.SetScale, icon, scale)
            end
            if introTime >= 0.675 then
                introActive = false
                if icon.SetScale then
                    pcall(icon.SetScale, icon, 1)
                end
                if beam.SetAlpha then
                    pcall(beam.SetAlpha, beam, 1)
                end
                if container.SetAlpha then
                    pcall(container.SetAlpha, container, 1)
                end
            end
        end
    end
    ResetIntro()
    if frame.SetScript then
        pcall(frame.SetScript, frame, "OnShow", ResetIntro)
        pcall(frame.SetScript, frame, "OnUpdate", function(_, elapsed)
            UpdateMotion(tonumber(elapsed) or 0)
        end)
    end

    function frame:SetContextIcon(spec)
        spec = spec or {}
        local kind = spec.kind == "texture" and "texture" or "atlas"
        local path = type(spec.path) == "string" and spec.path ~= "" and spec.path or DEFAULT_CONTEXT_TEXTURE
        local atlasInfo = nil
        if kind == "atlas" and type(C_Texture) == "table"
            and type(C_Texture.GetAtlasInfo) == "function" then
            local ok, info = pcall(C_Texture.GetAtlasInfo, path)
            if ok and type(info) == "table" and tonumber(info.width) and tonumber(info.height)
                and tonumber(info.width) > 0 and tonumber(info.height) > 0 then
                atlasInfo = info
            else
                kind = "texture"
                path = DEFAULT_CONTEXT_TEXTURE
            end
        end
        local recolor = spec.recolor and true or false
        local key = kind .. "|" .. path .. "|" .. (recolor and "1" or "0")
        if self.contextIconKey == key then
            return self
        end
        self.contextIconKey = key
        self.contextIcon = { kind = kind, path = path, recolor = recolor }
        local texture = self.iconImage
        if texture then
            local width, height = DEFAULT_ICON_SIZE, DEFAULT_ICON_SIZE
            if kind == "atlas" then
                if texture.SetAtlas then
                    pcall(texture.SetAtlas, texture, path, true)
                end
                local atlasWidth, atlasHeight = tonumber(atlasInfo and atlasInfo.width),
                    tonumber(atlasInfo and atlasInfo.height)
                if atlasWidth and atlasHeight and atlasWidth > 0 and atlasHeight > 0 then
                    width, height = atlasWidth, atlasHeight
                end
            elseif texture.SetTexture then
                pcall(texture.SetTexture, texture, path)
            end
            if texture.SetSize then
                pcall(texture.SetSize, texture, width, height)
            end
            if texture.SetDesaturated then
                pcall(texture.SetDesaturated, texture, recolor)
            end
            if texture.SetVertexColor then
                if recolor then
                    pcall(texture.SetVertexColor, texture, color[1], color[2], color[3], 1)
                else
                    pcall(texture.SetVertexColor, texture, 1, 1, 1, 1)
                end
            end
        end
        return self
    end
    function frame:SetBeamColor(value)
        local r, g, b = ParseBeamColor(value)
        if not r then
            return self
        end
        local cr, cg, cb = LightenColor(r, g, b, 0.14)
        TintTexture(self.beamGlow, r, g, b, BEAM_GLOW_ALPHA)
        TintTexture(self.beamOuter, r, g, b, BEAM_OUTER_ALPHA)
        TintTexture(self.beamCore, cr, cg, cb, BEAM_CORE_ALPHA)
        TintTexture(self.beamFlare, r, g, b, BEAM_FLARE_ALPHA)
        TintTexture(self.beamPulse, r, g, b, 0.14)
        TintTexture(self.beamSpark, r, g, b, 0.09)
        for index, layer in ipairs(self.iconGlowLayers or {}) do
            local spec = glowSpecs[index]
            TintTexture(layer, cr, cg, cb, spec and spec.alpha or 0.03)
        end
        TintTexture(self.iconPlate, cr, cg, cb, 0.32)
        self.beamColor = { r, g, b }
        return self
    end
    function frame:SetTitle(text)
        local value = tostring(text or "")
        if self._titleText == value then
            return self
        end
        self._titleText = value
        self.title:SetText(value)
        UpdateFooterLayout()
        return self
    end
    function frame:SetDistance(text)
        local value = tostring(text or "")
        if self._distanceText == value then
            return self
        end
        self._distanceText = value
        self.distance:SetText(value)
        UpdateFooterLayout()
        return self
    end
    function frame:SetDetail(text)
        local value = tostring(text or "")
        if self._detailText == value then
            return self
        end
        self._detailText = value
        self.detail:SetText(value)
        local shown = value ~= ""
        if self.detail.SetShown then
            pcall(self.detail.SetShown, self.detail, shown)
        elseif shown then
            pcall(self.detail.Show, self.detail)
        else
            pcall(self.detail.Hide, self.detail)
        end
        UpdateFooterLayout()
        return self
    end
    function frame:SetBeamShown(shown)
        shown = shown and true or false
        self.beamVisible = shown
        for _, object in ipairs({ self.beam, self.beamFX }) do
            if object then
                if object.SetShown then
                    pcall(object.SetShown, object, shown)
                elseif shown then
                    pcall(object.Show, object)
                else
                    pcall(object.Hide, object)
                end
            end
        end
        return self
    end
    function frame:SetIconShown(shown)
        shown = shown and true or false
        self.iconVisible = shown
        if self.icon then
            if self.icon.SetShown then
                pcall(self.icon.SetShown, self.icon, shown)
            elseif shown then
                pcall(self.icon.Show, self.icon)
            else
                pcall(self.icon.Hide, self.icon)
            end
        end
        return self
    end
    function frame:SetInfoShown(shown)
        shown = shown and true or false
        if self.info.SetShown then
            pcall(self.info.SetShown, self.info, shown)
        elseif shown then
            pcall(self.info.Show, self.info)
        else
            pcall(self.info.Hide, self.info)
        end
        return self
    end
    function frame:SetNativeArrowMode(enabled, nativeFrame)
        enabled = enabled and true or false
        self.nativeArrowMode = enabled
        if enabled then
            local nativeLevel = 1
            if nativeFrame and type(nativeFrame.GetFrameLevel) == "function" then
                local ok, value = pcall(nativeFrame.GetFrameLevel, nativeFrame)
                if ok and tonumber(value) then
                    nativeLevel = tonumber(value)
                end
            end
            local underlayLevel = math.max(0, nativeLevel - 1)
            for _, item in ipairs(normalLevelFrames) do
                SetLevel(item[1], underlayLevel)
            end
        else
            for _, item in ipairs(normalLevelFrames) do
                SetLevel(item[1], item[2])
            end
        end
        return self
    end
    function frame:AnchorTo(region)
        if type(self.ClearAllPoints) == "function" then
            pcall(self.ClearAllPoints, self)
        end
        if region then
            if type(self.SetPoint) == "function" then
                pcall(self.SetPoint, self, "CENTER", region, "CENTER", 0, 0)
            end
        elseif type(self.Hide) == "function" then
            pcall(self.Hide, self)
        end
        return self
    end
    function frame:SetMarkerScale(scale)
        local value = tonumber(scale) or 1
        if value < 0.5 then
            value = 0.5
        elseif value > 2 then
            value = 2
        end
        if type(self.SetScale) == "function" then
            pcall(self.SetScale, self, value)
        end
        return self
    end
    function frame:SetMarkerAlpha(alpha)
        local value = tonumber(alpha) or 1
        if value < 0.2 then
            value = 0.2
        elseif value > 1 then
            value = 1
        end
        if type(self.SetAlpha) == "function" then
            pcall(self.SetAlpha, self, value)
        end
        return self
    end

    frame:SetContextIcon({ kind = "texture", path = DEFAULT_CONTEXT_TEXTURE, recolor = false })
    frame:SetBeamColor(opts.beamColor or { color[1], color[2], color[3] })
    frame:SetDetail("")
    frame:SetBeamShown(opts.showBeam ~= false)
    frame:SetIconShown(opts.showIcon ~= false)
    frame:SetInfoShown(opts.showInfo ~= false)
    if type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
    return frame
end

function UI:CreateColorCell(parent, opts)
    opts = opts or {}
    local width = opts.width or 24
    local height = opts.height or 20
    local cell = CreateFrame("Frame", opts.name, parent)
    cell:SetSize(width, height)
    if opts.x or opts.y then
        cell:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    local fill = cell:CreateTexture(nil, "BACKGROUND")
    fill:SetPoint("TOPLEFT", 0, 0)
    fill:SetPoint("BOTTOMRIGHT", 0, 0)
    cell.background = fill
    local initialColor = opts.color or "surfaceInset"
    local initial = self:GetColor(initialColor)
    local initialAlpha = opts.alpha or initial[4] or 1
    fill:SetColorTexture(initial[1], initial[2], initial[3], initialAlpha)
    cell._color = initialColor
    cell._alpha = initialAlpha
    cell.label = self:CreateLabel(cell, {
        kind = opts.kind or "body",
        text = opts.text or "",
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = width,
        align = "center",
        wrap = false,
    })
    function cell:SetColor(color, alpha)
        local key = color or "surfaceInset"
        local c = UI:GetColor(key)
        local a = tonumber(alpha) or c[4] or 1
        if a < 0 then
            a = 0
        elseif a > 1 then
            a = 1
        end
        self._color = key
        self._alpha = a
        self.background:SetColorTexture(c[1], c[2], c[3], a)
        return self
    end
    function cell:SetText(text, kind)
        local value = text == nil and "" or tostring(text)
        self._text = value
        self.label:SetText(value)
        if kind then
            UI:StyleText(self.label, kind)
        end
        return self
    end
    function cell:SetTextColor(color)
        UI:SetTextColor(self.label, color or "text")
        return self
    end
    return cell
end

function UI:CreateHeading(parent, opts)
    if type(opts) == "string" then
        opts = { title = opts }
    end
    opts = opts or {}
    local title = self:CreateLabel(parent, {
        kind = opts.kind or "sectionTitle",
        text = opts.title or opts.text or "",
        x = opts.x,
        y = opts.y,
        width = opts.width,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
        align = opts.align,
    })
    local desc
    local height = 24
    if opts.description and opts.description ~= "" then
        desc = self:CreateLabel(parent, {
            kind = "secondary",
            text = opts.description,
            x = opts.x,
            y = (opts.y or 0) - 18,
            width = opts.width,
            wrap = true,
        })
        height = 24 + (self:EstimateTextLines(opts.description, opts.width or 400) * 14)
    end
    return { title = title, description = desc, height = height, frame = title }
end

local function ApplyButtonVisual(button)
    local variant = button._variant or "default"
    local disabled = button._disabled or button._loading
    if variant == "link" then
        if button.SetBackdrop then
            pcall(button.SetBackdrop, button, nil)
        end
        if button.label and button.label.SetTextColor then
            UI:SetTextColor(button.label, button._hovered and "value" or "accent")
        end
        if button.SetAlpha then
            button:SetAlpha(button._disabled and UI.Style.disabledAlpha or 1)
        end
        return
    end
    -- One official-WoW-like main button face for all variants. Primary /
    -- destructive only tint the text; all visible differences come from
    -- interaction states on the same beveled face.
    local bgKey = "button"
    local borderKey = "buttonEdge"
    local semanticColor = "text"
    if variant == "primary" then
        semanticColor = "accent"
    elseif variant == "destructive" then
        semanticColor = "bad"
    end
    local colorKey = semanticColor
    local sheenStrength = 1.8
    if disabled then
        bgKey = "buttonDisabled"
        borderKey = "buttonEdgeDisabled"
        colorKey = "muted"
        sheenStrength = 0.35
    elseif button._pressed then
        bgKey = "buttonPressed"
        borderKey = "buttonEdgePressed"
        sheenStrength = 0.45
        if semanticColor == "text" then
            colorKey = "value"
        end
    elseif button._selected then
        bgKey = "buttonSelected"
        borderKey = button._hovered and "buttonEdgeHover" or "borderFocus"
        colorKey = variant == "destructive" and "bad" or "accent"
        sheenStrength = button._hovered and 2.3 or 1.9
    elseif button._hovered then
        bgKey = "buttonHover"
        borderKey = "buttonEdgeHover"
        sheenStrength = 2.6
        if semanticColor == "text" then
            colorKey = "value"
        end
    end
    UI:SetBackdropColors(button, bgKey, borderKey)
    UI:SetSurfaceSheen(button, "highlight", sheenStrength)
    if button.label and button.label.SetTextColor then
        UI:SetTextColor(button.label, colorKey)
    end
    if button._Layout then
        button:_Layout()
    end
    if button.SetAlpha then
        button:SetAlpha(button._disabled and UI.Style.disabledAlpha or 1)
    end
end

function UI:CreateButton(parent, opts)
    if type(opts) ~= "table" then
        error("UI:CreateButton(parent, opts) requires an options table", 2)
    end
    local variant = opts.variant or "default"
    local height = opts.height or (opts.size == "sm" and self.Style.sizes.buttonHeightSmall
        or opts.size == "lg" and self.Style.sizes.buttonHeightLarge
        or self.Style.sizes.buttonHeight)
    local width = opts.width or self.Style.sizes.controlWidthMd
    local button = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    button:SetSize(width, height)
    if opts.x or opts.y then
        button:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if variant ~= "link" then
        self:ApplySurface(button, {
            radius = self.Style.radii.control or 4,
            bg = "surfacePanel",
            border = "border",
            highlight = 1,
        })
    end
    if button.RegisterForClicks then
        button:RegisterForClicks("LeftButtonUp")
    end

    button.label = button:CreateFontString(nil, "OVERLAY", self.Style.fonts.button)
    button.label:SetJustifyH("CENTER")
    button.label:SetText("")
    button.label:Show()

    button._variant = variant
    button._text = tostring(opts.text or "")
    button._iconSize = opts.iconSize or self.Style.sizes.iconSm

    if opts.icon then
        local icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetSize(button._iconSize, button._iconSize)
        icon:SetTexture(opts.icon)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        button.icon = icon
    end

    function button:_Layout()
        local label = self.label
        local icon = self.icon
        if not label then
            return
        end
        -- Subtle 1 px press travel, like native WoW buttons.
        local pressY = (self._pressed and not self._disabled) and -1 or 0
        label:ClearAllPoints()
        if icon then
            local text = self._text or ""
            if text ~= "" then
                icon:ClearAllPoints()
                icon:SetPoint("LEFT", self, "LEFT", 9, pressY)
                label:SetPoint("LEFT", self, "LEFT", 9 + self._iconSize + 5, pressY)
                label:SetPoint("RIGHT", self, "RIGHT", -9, pressY)
                label:SetJustifyH("LEFT")
            else
                icon:ClearAllPoints()
                icon:SetPoint("CENTER", self, "CENTER", 0, pressY)
                label:SetPoint("CENTER", self, "CENTER", 0, pressY)
                label:SetText("")
            end
        else
            label:SetPoint("LEFT", self, "LEFT", 10, pressY)
            label:SetPoint("RIGHT", self, "RIGHT", -10, pressY)
            label:SetJustifyH("CENTER")
        end
    end

    function button:SetEnabled(enabled)
        self._disabled = not enabled
        if self.Enable and self.Disable then
            if enabled then
                self:Enable()
            else
                self:Disable()
            end
        end
        ApplyButtonVisual(self)
    end
    function button:SetLabel(text)
        self._text = tostring(text or "")
        if self.label then
            self.label:SetText(self._text)
        end
        self:_Layout()
        ApplyButtonVisual(self)
    end
    function button:SetLoading(loading)
        self._loading = loading and true or false
        ApplyButtonVisual(self)
    end
    function button:SetSelected(selected)
        self._selected = selected and true or false
        ApplyButtonVisual(self)
    end
    function button:GetLabel()
        return self._text or ""
    end

    button:HookScript("OnEnter", function(self)
        self._hovered = true
        ApplyButtonVisual(self)
    end)
    button:HookScript("OnLeave", function(self)
        self._hovered = false
        self._pressed = false
        ApplyButtonVisual(self)
    end)
    button:HookScript("OnMouseDown", function(self)
        self._pressed = true
        ApplyButtonVisual(self)
    end)
    button:HookScript("OnMouseUp", function(self)
        self._pressed = false
        ApplyButtonVisual(self)
    end)

    if opts.text ~= nil then
        button.label:SetText(button._text)
    end
    button:_Layout()
    if opts.onClick then
        button:SetScript("OnClick", function(clicked, ...)
            if clicked._disabled or clicked._loading then
                return
            end
            opts.onClick(clicked, ...)
        end)
    end
    if opts.tooltip then
        self:AttachTooltip(button, opts.tooltip)
    end
    button.variant = variant
    if opts.disabled then
        button:SetEnabled(false)
    else
        ApplyButtonVisual(button)
    end
    return button
end

function UI:CreateIconButton(parent, opts)
    opts = opts or {}
    local size = opts.size or 24
    local button = self:CreateButton(parent, {
        width = size,
        height = size,
        variant = "ghost",
        icon = opts.icon or "Interface\\Icons\\INV_Misc_QuestionMark",
        iconSize = opts.iconSize or self.Style.sizes.iconSm,
        tooltip = opts.tooltip,
        onClick = opts.onClick,
        x = opts.x,
        y = opts.y,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
    })
    return button
end

function UI:CreateMinimapButton(parent, opts)
    opts = opts or {}
    local size = opts.size or 32
    local button = CreateFrame("Button", opts.name, parent or Minimap)
    button:SetSize(size, size)
    if opts.point or opts.x or opts.y then
        button:SetPoint(opts.point or "CENTER", opts.relativeTo or parent or Minimap,
            opts.relativePoint or (opts.point or "CENTER"), opts.x or 0, opts.y or 0)
    end
    if button.SetFrameStrata then
        button:SetFrameStrata(opts.strata or "MEDIUM")
    end
    if button.SetFixedFrameStrata then
        pcall(button.SetFixedFrameStrata, button, true)
    end
    if button.SetFrameLevel then
        button:SetFrameLevel(8)
    end
    if button.SetFixedFrameLevel then
        pcall(button.SetFixedFrameLevel, button, true)
    end
    if button.SetClampedToScreen then
        pcall(button.SetClampedToScreen, button, true)
    end
    if button.RegisterForClicks then
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    end
    if opts.draggable ~= false and button.RegisterForDrag then
        pcall(button.RegisterForDrag, button, "LeftButton")
    end

    -- Standard minimap-button stacking: 24px circular disc behind an 18px
    -- circularly masked icon, with the 50px tracking border overlay.
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(opts.background or "Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(opts.backgroundSize or 24, opts.backgroundSize or 24)
    bg:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.bg = bg

    local iconSize = opts.iconSize or 18
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(iconSize, iconSize)
    icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    local texCoord = opts.iconTexCoord
    if type(texCoord) == "table" and #texCoord >= 4 then
        icon:SetTexCoord(texCoord[1], texCoord[2], texCoord[3], texCoord[4])
    elseif opts.cropIcon == false then
        icon:SetTexCoord(0, 1, 0, 1)
    else
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    icon:SetTexture(opts.icon or "Interface\\AddOns\\WarbandMate\\media\\icon.tga")
    local maskPath = opts.mask or "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local masked = false
    if type(icon.SetMask) == "function" then
        local ok = pcall(icon.SetMask, icon, maskPath)
        if ok then
            masked = true
        end
    end
    if not masked and type(icon.SetMaskTexture) == "function" then
        local ok = pcall(icon.SetMaskTexture, icon, maskPath)
        if ok then
            masked = true
        end
    end
    if not masked and type(button.CreateMaskTexture) == "function"
        and type(icon.AddMaskTexture) == "function" then
        local okMask, mask = pcall(button.CreateMaskTexture, button, nil, "ARTWORK")
        if okMask and mask and mask.SetTexture then
            pcall(mask.SetTexture, mask, maskPath)
            local okAdd = pcall(icon.AddMaskTexture, icon, mask)
            if okAdd then
                button.iconMask = mask
            end
        end
    end
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(opts.borderSize or 50, opts.borderSize or 50)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    border:SetTexture(opts.borderTexture or "Interface\\Minimap\\MiniMap-TrackingBorder")
    button.border = border

    if button.SetHighlightTexture then
        pcall(button.SetHighlightTexture, button,
            opts.highlight or "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    end
    if opts.onClick then
        button:SetScript("OnClick", function(self, mouseButton, ...)
            return opts.onClick(self, mouseButton, ...)
        end)
    end
    if opts.tooltip then
        self:AttachTooltip(button, opts.tooltip)
    end
    return button
end

function UI:CreateCheckbox(parent, opts)
    if type(opts) ~= "table" then
        opts = opts and { text = tostring(opts) } or {}
    end
    local size = opts.size or 20
    local checkbox = CreateFrame("CheckButton", opts.name, parent, "BackdropTemplate")
    checkbox:SetSize(size, size)
    if checkbox.RegisterForClicks then
        checkbox:RegisterForClicks("LeftButtonUp")
    end
    self:ApplySurface(checkbox, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })

    local fillInset = math.max(3, math.floor(size * 0.17))
    local fill = checkbox:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("TOPLEFT", fillInset, -fillInset)
    fill:SetPoint("BOTTOMRIGHT", -fillInset, fillInset)
    self:SetupRoundedTexture(fill, self.Style.radii.xs or 2)
    self:SetTextureGradient(fill, "VERTICAL", "accentBottom", "accentTop")
    fill:Hide()
    local markColor = self.Style.colors.accentText
    local mark1 = checkbox:CreateTexture(nil, "OVERLAY")
    mark1:SetColorTexture(markColor[1], markColor[2], markColor[3], 1)
    mark1:SetSize(2, math.max(5, math.floor(size * 0.32)))
    mark1:SetPoint("CENTER", -math.max(1, math.floor(size * 0.10)), -1)
    if mark1.SetRotation then mark1:SetRotation(0.7) end
    mark1:Hide()
    local mark2 = checkbox:CreateTexture(nil, "OVERLAY")
    mark2:SetColorTexture(markColor[1], markColor[2], markColor[3], 1)
    mark2:SetSize(2, math.max(7, math.floor(size * 0.50)))
    mark2:SetPoint("CENTER", math.max(1, math.floor(size * 0.10)), 0)
    if mark2.SetRotation then mark2:SetRotation(-0.8) end
    mark2:Hide()
    checkbox.fill = fill
    checkbox.mark1 = mark1
    checkbox.mark2 = mark2

    local baseSetChecked = checkbox.SetChecked
    local baseEnable = checkbox.Enable
    local baseDisable = checkbox.Disable

    function checkbox:RefreshVisual()
        local checked = self:GetChecked() and true or false
        fill:SetShown(checked)
        mark1:SetShown(checked)
        mark2:SetShown(checked)
        local border = "border"
        if self._disabled then
            border = "border"
        elseif self._focused then
            border = "borderFocus"
        elseif self._hovered or checked then
            border = "borderStrong"
        end
        UI:SetBackdropColors(self, "surfaceInset", border)
        local effects = UI.Style.effects or {}
        if self._disabled then
            UI:SetGlow(self, nil)
        elseif self._focused then
            UI:SetGlow(self, "accent", (effects.focusGlow or {})[4] or 0.32)
        elseif self._hovered then
            UI:SetGlow(self, "accent", (effects.hoverGlow or {})[4] or 0.16)
        elseif checked then
            UI:SetGlow(self, "accent", 0.10)
        else
            UI:SetGlow(self, nil)
        end
        if self.SetAlpha then
            self:SetAlpha(self._disabled and UI.Style.disabledAlpha or 1)
        end
    end
    function checkbox:SetChecked(value)
        baseSetChecked(self, value)
        self:RefreshVisual()
    end
    function checkbox:Enable()
        baseEnable(self)
        self._disabled = false
        self:RefreshVisual()
    end
    function checkbox:Disable()
        baseDisable(self)
        self._disabled = true
        self:RefreshVisual()
    end
    function checkbox:SetEnabled(enabled)
        if enabled then
            self:Enable()
        else
            self:Disable()
        end
    end

    if opts.x or opts.y then
        checkbox:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if opts.text then
        checkbox.label = self:CreateLabel(checkbox, {
            kind = "body",
            text = opts.text,
            point = "LEFT",
            relativePoint = "RIGHT",
            x = 6,
            y = -1,
            width = opts.labelWidth,
            wrap = false,
        })
    end
    checkbox:HookScript("OnEnter", function(self)
        self._hovered = true
        self:RefreshVisual()
    end)
    checkbox:HookScript("OnLeave", function(self)
        self._hovered = false
        self:RefreshVisual()
    end)
    checkbox:HookScript("OnMouseDown", function(self)
        self._pressed = true
    end)
    checkbox:HookScript("OnMouseUp", function(self)
        self._pressed = false
    end)
    checkbox:SetScript("OnClick", function(self)
        self:RefreshVisual()
        local value = self:GetChecked() and true or false
        if opts.onChange then
            opts.onChange(value, self)
        end
    end)
    if opts.tooltip then
        self:AttachTooltip(checkbox, opts.tooltip)
    end
    checkbox:SetChecked(opts.checked and true or false)
    if opts.disabled then
        checkbox:Disable()
    else
        checkbox:RefreshVisual()
    end
    return checkbox
end

function UI:CreateInput(parent, opts)
    if opts == nil then
        opts = {}
    end
    local width = opts.width or self.Style.sizes.searchWidth
    local height = opts.height or self.Style.sizes.inputHeight
    local edit = CreateFrame("EditBox", opts.name, parent, "BackdropTemplate")
    edit:SetSize(width, height)
    if opts.x or opts.y then
        edit:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(edit, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    edit:SetAutoFocus(opts.autoFocus and true or false)
    edit:SetTextInsets(8, 8, 0, 0)
    if edit.SetFontObject then
        edit:SetFontObject(self.Style.fonts.edit)
    end
    local textColor = self:GetColor("text")
    edit:SetTextColor(textColor[1], textColor[2], textColor[3])
    if opts.maxLetters then
        edit:SetMaxLetters(opts.maxLetters)
    end
    if opts.align then
        edit:SetJustifyH(AlignJustify(opts.align))
    end

    local baseSetText = edit.SetText
    edit._lastText = ""
    function edit:SetText(text)
        text = text == nil and "" or tostring(text)
        self._lastText = text
        self._suppressChange = true
        baseSetText(self, text)
        self._suppressChange = nil
        return self
    end
    function edit:SetTextSilent(text)
        return self:SetText(text or "")
    end

    local hint
    local function refreshHint()
        if hint then
            hint:SetShown((edit:GetText() or "") == "")
        end
    end
    if opts.placeholder and opts.placeholder ~= "" then
        hint = self:CreateLabel(edit, {
            kind = "secondary",
            text = opts.placeholder,
            point = "LEFT",
            relativePoint = "LEFT",
            x = 9,
            y = 0,
        })
        self:StyleText(hint, "muted")
        edit.hint = hint
    end
    if opts.value ~= nil and opts.value ~= "" then
        edit:SetText(tostring(opts.value))
    else
        edit._lastText = edit:GetText() or ""
    end
    refreshHint()

    edit:SetScript("OnTextChanged", function(self)
        refreshHint()
        if self._suppressChange then
            self._lastText = self:GetText() or ""
            return
        end
        local text = self:GetText() or ""
        if text == self._lastText then
            return
        end
        self._lastText = text
        if self._disabled then
            return
        end
        if opts.onChange then
            opts.onChange(text, self)
        end
    end)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        if opts.onEscape then
            opts.onEscape(self)
        end
    end)
    edit:SetScript("OnEnterPressed", function(self)
        if self._disabled then
            return
        end
        if opts.onEnter then
            opts.onEnter(self:GetText() or "", self)
        end
        if opts.clearFocusOnEnter ~= false then
            self:ClearFocus()
        end
    end)
    local function refreshInputVisual(self)
        local focused = self._focused and not self._disabled
        local border = focused and "borderFocus" or (self._hovered and not self._disabled and "borderStrong" or "border")
        UI:SetBackdropColors(self, "surfaceInset", border)
        local effects = UI.Style.effects or {}
        if focused then
            UI:SetGlow(self, "accent", (effects.focusGlow or {})[4] or 0.32)
        elseif self._hovered and not self._disabled then
            UI:SetGlow(self, "accent", (effects.hoverGlow or {})[4] or 0.16)
        else
            UI:SetGlow(self, nil)
        end
    end
    edit:SetScript("OnEditFocusGained", function(self)
        if self._disabled then
            return
        end
        self._focused = true
        UI:SetFocus(self)
        refreshInputVisual(self)
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        self._focused = false
        if UI.focusedControl == self then
            UI.focusedControl = nil
        end
        refreshInputVisual(self)
    end)
    edit:HookScript("OnEnter", function(self)
        self._hovered = true
        if not self._focused then refreshInputVisual(self) end
    end)
    edit:HookScript("OnLeave", function(self)
        self._hovered = false
        if not self._focused then refreshInputVisual(self) end
    end)
    if opts.acceptLinks then
        local function acceptLink(self)
            if self._disabled then
                return
            end
            UI:InsertCursorLink(self)
        end
        edit:SetScript("OnReceiveDrag", acceptLink)
        edit:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then
                acceptLink(self)
            end
        end)
    end
    if opts.tooltip then
        self:AttachTooltip(edit, opts.tooltip)
    end
    function edit:SetEnabled(enabled)
        enabled = enabled and true or false
        self._disabled = not enabled
        if enabled then
            if self.Enable then self:Enable() end
            if self.EnableMouse then self:EnableMouse(true) end
        else
            if self.ClearFocus then self:ClearFocus() end
            if self.Disable then self:Disable() end
            if self.EnableMouse then self:EnableMouse(false) end
        end
        if self.SetAlpha then
            self:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
        if self._focused and not enabled then
            self._focused = false
        end
        if enabled then
            refreshInputVisual(self)
        else
            UI:SetBackdropColors(self, "surfaceInset", "border")
            UI:SetGlow(self, nil)
        end
    end
    edit:SetEnabled(opts.disabled ~= true)
    return edit
end

function UI:CreateSearchBox(parent, opts)
    opts = opts or {}
    local width = opts.width or self.Style.sizes.searchWidth
    local height = opts.height or self.Style.sizes.inputHeight
    local holder = CreateFrame("Frame", opts.name, parent, "BackdropTemplate")
    holder:SetSize(width, height)
    if opts.x or opts.y then
        holder:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(holder, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    local edit = CreateFrame("EditBox", nil, holder)
    edit:SetAutoFocus(false)
    edit:SetTextInsets(8, 26, 0, 0)
    edit:SetPoint("TOPLEFT", 0, 0)
    edit:SetPoint("BOTTOMRIGHT", 0, 0)
    if edit.SetFontObject then
        edit:SetFontObject(self.Style.fonts.edit)
    end
    local textColor = self:GetColor("text")
    edit:SetTextColor(textColor[1], textColor[2], textColor[3])
    local baseSetText = edit.SetText
    edit._lastText = edit:GetText() or ""
    function edit:SetText(text)
        text = text == nil and "" or tostring(text)
        self._lastText = text
        self._suppressChange = true
        baseSetText(self, text)
        self._suppressChange = nil
        return self
    end
    local placeholder = self:CreateLabel(holder, {
        kind = "secondary",
        text = opts.placeholder or "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 9,
        y = 0,
    })
    self:StyleText(placeholder, "muted")
    edit.placeholder = placeholder
    local updateVisibility
    local clearButton = self:CreateButton(holder, {
        text = "×",
        variant = "link",
        width = 20,
        height = 18,
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = -2,
        y = 0,
        onClick = function()
            edit:SetText("")
            edit:ClearFocus()
            updateVisibility()
            if opts.onChange then
                opts.onChange("", edit)
            end
        end,
    })
    clearButton:Hide()
    updateVisibility = function()
        local text = edit:GetText() or ""
        placeholder:SetShown(text == "")
        clearButton:SetShown(text ~= "" and opts.clearable ~= false)
    end
    local function scheduleChange()
        if not opts.onChange then
            return
        end
        if opts.debounce and C_Timer and C_Timer.After then
            local token = {}
            holder._debounceToken = token
            C_Timer.After(opts.debounce, function()
                if holder._debounceToken == token then
                    opts.onChange(edit:GetText() or "", edit)
                end
            end)
        else
            opts.onChange(edit:GetText() or "", edit)
        end
    end
    edit:SetScript("OnTextChanged", function(self)
        updateVisibility()
        if self._suppressChange or self._disabled then
            self._lastText = self:GetText() or ""
            return
        end
        local text = self:GetText() or ""
        if text == self._lastText then
            return
        end
        self._lastText = text
        scheduleChange()
    end)
    local function refreshSearchVisual()
        local focused = holder._focused and not holder._disabled
        local hovered = holder._hovered and not holder._disabled
        local border = focused and "borderFocus" or (hovered and "borderStrong" or "border")
        UI:SetBackdropColors(holder, "surfaceInset", border)
        local effects = UI.Style.effects or {}
        if focused then
            UI:SetGlow(holder, "accent", (effects.focusGlow or {})[4] or 0.32)
        elseif hovered then
            UI:SetGlow(holder, "accent", (effects.hoverGlow or {})[4] or 0.16)
        else
            UI:SetGlow(holder, nil)
        end
    end
    edit:SetScript("OnEditFocusGained", function(self)
        if self._disabled then
            return
        end
        holder._focused = true
        UI:SetFocus(self)
        refreshSearchVisual()
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        holder._focused = false
        if UI.focusedControl == self then
            UI.focusedControl = nil
        end
        refreshSearchVisual()
    end)
    holder:HookScript("OnEnter", function(self)
        self._hovered = true
        if not self._focused then refreshSearchVisual() end
    end)
    holder:HookScript("OnLeave", function(self)
        self._hovered = false
        if not self._focused then refreshSearchVisual() end
    end)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    edit:SetScript("OnEnterPressed", function(self)
        if self._disabled then
            return
        end
        if opts.onEnter then
            opts.onEnter(self:GetText() or "", self)
        end
    end)
    holder.edit = edit
    function holder:GetText()
        return edit:GetText() or ""
    end
    function holder:SetText(text)
        edit:SetText(text or "")
        updateVisibility()
        if opts.onChange then
            opts.onChange(edit:GetText() or "", edit)
        end
    end
    function holder:Clear()
        self:SetText("")
        if edit.ClearFocus then
            edit:ClearFocus()
        end
    end
    function holder:Focus()
        if edit.SetFocus then
            edit:SetFocus()
        end
    end
    function holder:SetEnabled(enabled)
        enabled = enabled and true or false
        holder._disabled = not enabled
        if enabled then
            if edit.Enable then edit:Enable() end
            if edit.EnableMouse then edit:EnableMouse(true) end
        else
            if edit.ClearFocus then edit:ClearFocus() end
            if edit.Disable then edit:Disable() end
            if edit.EnableMouse then edit:EnableMouse(false) end
        end
        if holder.SetAlpha then
            holder:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
        if holder._focused and not enabled then
            holder._focused = false
        end
        refreshSearchVisual()
    end
    holder.button = clearButton
    updateVisibility()
    return holder
end

local function AttachSlimScrollBar(scroll, barParent, opts)
    opts = opts or {}
    local barWidth = opts.width or UI.Style.sizes.scrollBarWidth or 5
    local bar = CreateFrame("Frame", nil, barParent, "BackdropTemplate")
    bar:SetWidth(barWidth)
    local anchor = opts.anchorTo or barParent
    local rightOffset = opts.rightOffset or 8
    bar:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -rightOffset, -(opts.topOffset or 0))
    bar:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -rightOffset, opts.bottomOffset or 0)
    UI:ApplySurface(bar, {
        radius = UI.Style.radii.xs or 2,
        bg = "scrollTrack",
        border = false,
        innerShadow = 1,
    })
    local thumb = CreateFrame("Button", nil, bar, "BackdropTemplate")
    thumb:SetWidth(barWidth)
    thumb:SetHeight(UI.Style.sizes.scrollBarMinThumb or 24)
    UI:ApplySurface(thumb, {
        radius = UI.Style.radii.xs or 2,
        bg = "scrollThumb",
        border = false,
        highlight = 0.55,
    })
    thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    thumb:RegisterForDrag("LeftButton")
    bar.thumb = thumb
    scroll.customBar = bar
    scroll.scrollBar = bar
    scroll._status = opts.status or scroll._status
    local pendingToken

    local function refreshThumbVisual(hovered, dragging)
        local key = (dragging or hovered) and "scrollThumbHover" or "scrollThumb"
        UI:SetBackdropColors(thumb, key, false)
    end
    if thumb.HookScript then
        pcall(thumb.HookScript, thumb, "OnEnter", function()
            refreshThumbVisual(true, thumb._dragging)
        end)
        pcall(thumb.HookScript, thumb, "OnLeave", function()
            refreshThumbVisual(false, thumb._dragging)
        end)
    end

    local function saveStatus()
        local status = scroll._status
        if not status then
            return
        end
        local range = tonumber(scroll:GetVerticalScrollRange()) or 0
        local current = tonumber(scroll:GetVerticalScroll()) or 0
        status.scroll = range > 0 and (current / range) or 0
        scroll._statusRestored = true
    end

    local function update()
        local range = tonumber(scroll:GetVerticalScrollRange()) or 0
        if scroll._status and not scroll._statusRestored and range > 0 then
            local ratio = tonumber(scroll._status.scroll) or 0
            ratio = math.max(0, math.min(1, ratio))
            SafeSetVerticalScroll(scroll, range * ratio)
            scroll._statusRestored = true
        end
        local childHeight = 0
        if scroll.GetScrollChild then
            local okChild, child = pcall(scroll.GetScrollChild, scroll)
            if okChild and child and child.GetHeight then
                childHeight = tonumber(child:GetHeight()) or 0
            end
        end
        local viewHeight = tonumber(scroll:GetHeight()) or 0
        -- Hide on explicit fit override or when only a fractional/1 px range
        -- remains (WoW can report a tiny positive scroll range after SetSize).
        if scroll._hideScrollBar or range <= 1
            or (viewHeight > 0 and childHeight > 0 and childHeight <= viewHeight + 1) then
            if scroll.SetVerticalScroll then
                SafeSetVerticalScroll(scroll, 0)
            end
            bar:Hide()
            return
        end
        bar:Show()
        thumb:Show()
        local current = tonumber(scroll:GetVerticalScroll()) or 0
        local visible = tonumber(scroll:GetHeight()) or 0
        if visible <= 0 then
            visible = 200
        end
        local trackHeight = tonumber(bar:GetHeight()) or 0
        if trackHeight <= 0 then
            trackHeight = 100
        end
        local ratio = math.min(1, visible / (visible + range))
        local thumbHeight = math.max(UI.Style.sizes.scrollBarMinThumb or 24, trackHeight * ratio)
        thumb:SetHeight(thumbHeight)
        local maxOffset = math.max(0, trackHeight - thumbHeight)
        local offset = (range > 0) and (current / range) * maxOffset or 0
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -offset)
    end

    local function scheduleUpdate()
        if C_Timer and C_Timer.After then
            local token = {}
            pendingToken = token
            C_Timer.After(0, function()
                if pendingToken == token then
                    update()
                end
            end)
        else
            update()
        end
    end
    scroll.UpdateScrollBar = function(immediate)
        if immediate then
            update()
        else
            update()
            scheduleUpdate()
        end
    end
    scroll.ScheduleScrollBarUpdate = scheduleUpdate
    scroll.SaveScrollStatus = saveStatus
    function scroll:RestoreScrollStatus(status)
        self._status = status or self._status
        self._statusRestored = false
        local range = tonumber(self:GetVerticalScrollRange()) or 0
        if range > 0 then
            update()
        end
    end
    function scroll:SetScrollRatio(ratio)
        ratio = math.max(0, math.min(1, tonumber(ratio) or 0))
        local range = tonumber(self:GetVerticalScrollRange()) or 0
        SafeSetVerticalScroll(self, range * ratio)
        if self._status then
            self._status.scroll = ratio
        end
        self._statusRestored = true
        update()
    end
    function scroll:GetScrollRatio()
        local range = tonumber(self:GetVerticalScrollRange()) or 0
        if range <= 0 then
            return 0
        end
        return math.max(0, math.min(1, (tonumber(self:GetVerticalScroll()) or 0) / range))
    end

    local function stopDragging()
        thumb._dragging = false
        refreshThumbVisual(false, false)
        if thumb.SetScript then
            thumb:SetScript("OnUpdate", nil)
        end
    end

    local function dragToCursor()
        if type(IsMouseButtonDown) == "function" then
            local okDown, down = pcall(IsMouseButtonDown, "LeftButton")
            if okDown and not down then
                stopDragging()
                return
            end
        end
        if type(GetCursorPosition) ~= "function" or not bar.GetTop or not bar:GetTop() then
            return
        end
        local ok, _, cy = pcall(GetCursorPosition)
        if not ok then
            return
        end
        local scale = 1
        if UIParent and UIParent.GetEffectiveScale then
            scale = tonumber(UIParent:GetEffectiveScale()) or 1
        end
        if scale == 0 then
            scale = 1
        end
        local top = tonumber(bar:GetTop()) or 0
        local bottom = bar.GetBottom and tonumber(bar:GetBottom()) or 0
        local trackHeight = math.max(1, top - bottom)
        local thumbHeight = tonumber(thumb:GetHeight()) or 12
        local maxOffset = math.max(0, trackHeight - thumbHeight)
        if maxOffset <= 0 then
            return
        end
        local cursorY = (cy / scale) - (bar._dragOffset or 0)
        local offset = math.max(0, math.min(maxOffset, top - cursorY))
        local range = tonumber(scroll:GetVerticalScrollRange()) or 0
        SafeSetVerticalScroll(scroll, offset / maxOffset * range)
        saveStatus()
        update()
    end
    thumb:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then
            return
        end
        if type(GetCursorPosition) == "function" and bar.GetTop and bar:GetTop() then
            local scale = 1
            if UIParent and UIParent.GetEffectiveScale then
                scale = tonumber(UIParent:GetEffectiveScale()) or 1
            end
            if scale == 0 then
                scale = 1
            end
            local ok, _, cy = pcall(GetCursorPosition)
            if ok then
                local thumbTop = (thumb.GetTop and tonumber(thumb:GetTop())) or tonumber(bar:GetTop()) or 0
                bar._dragOffset = (cy / scale) - thumbTop
            end
        end
        thumb._dragging = true
        refreshThumbVisual(true, true)
        self:SetScript("OnUpdate", dragToCursor)
    end)
    thumb:SetScript("OnMouseUp", function()
        stopDragging()
    end)
    thumb:SetScript("OnHide", function()
        stopDragging()
    end)

    if scroll.EnableMouseWheel then
        scroll:EnableMouseWheel(true)
    end
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local maxScroll = self:GetVerticalScrollRange() or 0
        SafeSetVerticalScroll(self, math.max(0, math.min(maxScroll, current - delta * 48)))
        saveStatus()
        update()
    end)
    if scroll.HookScript then
        pcall(scroll.HookScript, scroll, "OnScrollRangeChanged", scheduleUpdate)
        pcall(scroll.HookScript, scroll, "OnShow", scheduleUpdate)
    end
    if scroll.SetScript then
        scroll:SetScript("OnSizeChanged", scheduleUpdate)
    end
    update()
    return bar
end
UI.AttachSlimScrollBar = AttachSlimScrollBar

function UI:CreateTextArea(parent, opts)
    opts = opts or {}
    local width = opts.width or 500
    local height = opts.height or 160
    local holder = CreateFrame("Frame", opts.name, parent, "BackdropTemplate")
    holder:SetSize(width, height)
    if opts.x or opts.y then
        holder:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(holder, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    local scroll = CreateFrame("ScrollFrame", nil, holder)
    scroll:SetPoint("TOPLEFT", 1, -1)
    scroll:SetPoint("BOTTOMRIGHT", -12, 1)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    if edit.SetFontObject then
        edit:SetFontObject(self.Style.fonts.edit)
    end
    local textColor = self:GetColor("text")
    edit:SetTextColor(textColor[1], textColor[2], textColor[3])
    edit:SetTextInsets(7, 7, 7, 7)
    edit:SetMaxLetters(opts.maxLetters or 0)
    edit:SetWidth(math.max(80, width - 26))
    edit:SetHeight(math.max(24, height - 12))
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    local baseSetText = edit.SetText
    edit._lastText = ""
    function edit:SetText(text)
        text = text == nil and "" or tostring(text)
        self._lastText = text
        self._suppressChange = true
        baseSetText(self, text)
        self._suppressChange = nil
        return self
    end
    function edit:SetTextSilent(text)
        return self:SetText(text or "")
    end
    scroll:SetScrollChild(edit)
    local bar = AttachSlimScrollBar(scroll, holder, {
        rightOffset = 4,
        topOffset = 2,
        bottomOffset = 2,
    })
    local hint
    local function refreshHint()
        if hint then
            hint:SetShown((edit:GetText() or "") == "")
        end
    end
    if opts.placeholder and opts.placeholder ~= "" then
        hint = self:CreateLabel(holder, {
            kind = "secondary",
            text = opts.placeholder,
            point = "TOPLEFT",
            x = 12,
            y = -10,
            width = width - 34,
            wrap = true,
        })
        self:StyleText(hint, "muted")
        edit.placeholder = hint
    end
    if opts.value then
        edit:SetText(opts.value)
    else
        edit._lastText = edit:GetText() or ""
    end
    refreshHint()
    edit:SetScript("OnTextChanged", function(self)
        refreshHint()
        if self._suppressChange or self._disabled then
            self._lastText = self:GetText() or ""
            if scroll.ScheduleScrollBarUpdate then scroll.ScheduleScrollBarUpdate() end
            return
        end
        local text = self:GetText() or ""
        if text == self._lastText then
            if scroll.ScheduleScrollBarUpdate then scroll.ScheduleScrollBarUpdate() end
            return
        end
        self._lastText = text
        if scroll.ScheduleScrollBarUpdate then
            scroll.ScheduleScrollBarUpdate()
        end
        if opts.onChange then
            opts.onChange(text, self)
        end
    end)
    local function refreshTextAreaVisual()
        local focused = holder._focused and not holder._disabled
        local hovered = holder._hovered and not holder._disabled
        local border = focused and "borderFocus" or (hovered and "borderStrong" or "border")
        UI:SetBackdropColors(holder, "surfaceInset", border)
        local effects = UI.Style.effects or {}
        if focused then
            UI:SetGlow(holder, "accent", (effects.focusGlow or {})[4] or 0.32)
        elseif hovered then
            UI:SetGlow(holder, "accent", (effects.hoverGlow or {})[4] or 0.16)
        else
            UI:SetGlow(holder, nil)
        end
    end
    edit:SetScript("OnEditFocusGained", function(self)
        if self._disabled then
            return
        end
        holder._focused = true
        UI:SetFocus(self)
        refreshTextAreaVisual()
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        holder._focused = false
        if UI.focusedControl == self then
            UI.focusedControl = nil
        end
        refreshTextAreaVisual()
    end)
    holder:HookScript("OnEnter", function(self)
        self._hovered = true
        if not self._focused then refreshTextAreaVisual() end
    end)
    holder:HookScript("OnLeave", function(self)
        self._hovered = false
        if not self._focused then refreshTextAreaVisual() end
    end)
    if opts.acceptLinks then
        local function acceptLink(self)
            if self._disabled then
                return
            end
            UI:InsertCursorLink(self)
        end
        edit:SetScript("OnReceiveDrag", acceptLink)
        edit:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then
                acceptLink(self)
            end
        end)
    end
    holder.edit = edit
    holder.scroll = scroll
    holder.scrollBar = bar
    function holder:GetText()
        return edit:GetText() or ""
    end
    function holder:SetText(text)
        edit:SetText(text or "")
        refreshHint()
        if scroll.ScheduleScrollBarUpdate then
            scroll.ScheduleScrollBarUpdate()
        end
    end
    function holder:Focus()
        if edit.SetFocus then edit:SetFocus() end
    end
    function holder:SetEnabled(enabled)
        enabled = enabled and true or false
        holder._disabled = not enabled
        edit._disabled = not enabled
        if enabled then
            if edit.Enable then edit:Enable() end
            if edit.EnableMouse then edit:EnableMouse(true) end
            if scroll.EnableMouseWheel then scroll:EnableMouseWheel(true) end
        else
            if edit.ClearFocus then edit:ClearFocus() end
            if edit.Disable then edit:Disable() end
            if edit.EnableMouse then edit:EnableMouse(false) end
            if scroll.EnableMouseWheel then scroll:EnableMouseWheel(false) end
        end
        if holder.SetAlpha then
            holder:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
        if holder._focused and not enabled then
            holder._focused = false
        end
        refreshTextAreaVisual()
    end
    if opts.disabled then
        holder:SetEnabled(false)
    end
    return holder
end

function UI:CreateSlider(parent, opts)
    opts = opts or {}
    local width = opts.width or 240
    local height = opts.height or self.Style.sizes.sliderHeight or 24
    local buttonSize = self.Style.sizes.sliderButtonSize or 20
    local valueWidth = self.Style.sizes.sliderValueWidth or 30
    local gap = self.Style.sizes.sliderGap or 4
    local minValue = tonumber(opts.min) or 0
    local maxValue = tonumber(opts.max) or 1
    if maxValue <= minValue then
        maxValue = minValue + 1
    end
    local step = tonumber(opts.step) or 0.05
    if step <= 0 then
        step = (maxValue - minValue) / 100
    end
    local formatter = opts.formatter

    local holder = CreateFrame("Frame", opts.name, parent)
    holder:SetSize(width, height)
    if opts.x or opts.y then
        holder:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end

    local function defaultFormat(value)
        local text = string.format("%.4f", tonumber(value) or 0)
        text = text:gsub("0+$", ""):gsub("%.$", "")
        if text == "" or text == "-" then
            text = "0"
        end
        return text
    end
    local function FormatValue(value)
        if type(formatter) == "function" then
            local ok, text = pcall(formatter, value)
            if ok and text ~= nil then
                return tostring(text)
            end
        end
        return defaultFormat(value)
    end
    -- Display only the current numeric value: formatter output is reduced to
    -- its number token so units such as %/?/?/messages/x are never shown.
    local function DisplayValue(value)
        local text = FormatValue(value)
        local number = text:match("[-+]?%d*%.?%d+")
        return number or text
    end
    local function Snap(value)
        value = tonumber(value) or minValue
        if value < minValue then
            value = minValue
        elseif value > maxValue then
            value = maxValue
        end
        if step > 0 then
            value = minValue + math.floor((value - minValue) / step + 0.5) * step
            if value > maxValue then
                value = maxValue
            elseif value < minValue then
                value = minValue
            end
        end
        return math.floor(value * 1e6 + 0.5) / 1e6
    end

    local sliderWidth = math.max(60, width - buttonSize * 2 - valueWidth - gap * 3)
    local sliderY = -math.floor((height - 20) / 2)
    local buttonY = -math.floor((height - buttonSize) / 2)
    local slider = CreateFrame("Slider", nil, holder)
    slider:SetSize(sliderWidth, 20)
    slider:SetPoint("TOPLEFT", holder, "TOPLEFT", buttonSize + gap, sliderY)
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end
    if slider.EnableMouseWheel then
        slider:EnableMouseWheel(true)
    end
    if slider.SetOrientation then
        slider:SetOrientation("Horizontal")
    end
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    track:SetHeight(4)
    self:SetupRoundedTexture(track, self.Style.radii.xs or 2)
    self:SetTextureGradient(track, "VERTICAL", "sliderTrackBottom", "sliderTrackTop")
    slider.track = track
    holder.track = track
    local fill = slider:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("LEFT", slider, "LEFT", 0, 0)
    fill:SetHeight(4)
    fill:SetWidth(1)
    self:SetupRoundedTexture(fill, self.Style.radii.xs or 2)
    self:SetTextureGradient(fill, "VERTICAL", "sliderFillBottom", "sliderFillTop")
    slider.fill = fill
    holder.fill = fill
    local thumb
    if slider.SetThumbTexture then
        pcall(slider.SetThumbTexture, slider, "Interface\\AddOns\\WarbandMate\\media\\ui_round_3.tga")
        local ok, result = pcall(function()
            return slider.GetThumbTexture and slider:GetThumbTexture()
        end)
        if ok and result then
            thumb = result
            if thumb.SetSize then pcall(thumb.SetSize, thumb, 10, 16) end
            self:SetupRoundedTexture(thumb, self.Style.radii.sm or 3)
            local accent = self:GetColor("sliderThumb")
            if thumb.SetVertexColor then
                pcall(thumb.SetVertexColor, thumb, accent[1], accent[2], accent[3], 1)
            end
        end
    end
    holder.thumb = thumb
    if slider.HookScript and thumb and thumb.SetVertexColor then
        pcall(slider.HookScript, slider, "OnEnter", function()
            if holder._disabled then return end
            local c = self:GetColor("sliderThumbHover")
            pcall(thumb.SetVertexColor, thumb, c[1], c[2], c[3], 1)
        end)
        pcall(slider.HookScript, slider, "OnLeave", function()
            if holder._disabled then return end
            local c = self:GetColor("sliderThumb")
            pcall(thumb.SetVertexColor, thumb, c[1], c[2], c[3], 1)
        end)
    end
    if slider.EnableMouse then
        slider:EnableMouse(true)
    end

    local function AddStepArrow(button, texturePath)
        button.label:SetText("")
        local arrowWidth = self.Style.sizes.sliderArrowWidth or 5
        local arrowHeight = self.Style.sizes.sliderArrowHeight or 8
        local arrow = button:CreateTexture(nil, "ARTWORK")
        arrow:SetTexture(texturePath)
        arrow:SetSize(arrowWidth, arrowHeight)
        local function placeArrow(offsetY)
            if arrow.ClearAllPoints then
                arrow:ClearAllPoints()
            end
            arrow:SetPoint("CENTER", button, "CENTER", 0, offsetY or 0)
        end
        placeArrow(0)
        self:SetTextureColor(arrow, "text")
        button.arrow = arrow
        button:HookScript("OnEnter", function()
            if not button._disabled then
                self:SetTextureColor(arrow, "value")
            end
        end)
        button:HookScript("OnLeave", function()
            self:SetTextureColor(arrow, "text")
            placeArrow(0)
        end)
        button:HookScript("OnMouseDown", function()
            if not button._disabled then
                placeArrow(-1)
            end
        end)
        button:HookScript("OnMouseUp", function()
            if not button._disabled then
                placeArrow(0)
            end
        end)
        return arrow
    end

    local decrementButton = self:CreateButton(holder, {
        text = "",
        width = buttonSize,
        height = buttonSize,
        variant = "default",
        point = "TOPLEFT",
        relativeTo = holder,
        relativePoint = "TOPLEFT",
        x = 0,
        y = buttonY,
        onClick = function()
            if holder.Step then holder:Step(-1) end
        end,
    })
    holder.decrementArrow = AddStepArrow(decrementButton,
        "Interface\\AddOns\\WarbandMate\\media\\ui_arrow_left.tga")
    local incrementButton = self:CreateButton(holder, {
        text = "",
        width = buttonSize,
        height = buttonSize,
        variant = "default",
        point = "TOPLEFT",
        relativeTo = holder,
        relativePoint = "TOPLEFT",
        x = buttonSize + gap + sliderWidth + gap,
        y = buttonY,
        onClick = function()
            if holder.Step then holder:Step(1) end
        end,
    })
    holder.incrementArrow = AddStepArrow(incrementButton,
        "Interface\\AddOns\\WarbandMate\\media\\ui_arrow_right.tga")
    holder.decrementButton = decrementButton
    holder.incrementButton = incrementButton

    local valueText = self:CreateLabel(holder, {
        kind = "value",
        text = "",
        point = "RIGHT",
        relativePoint = "RIGHT",
        x = 0,
        y = 0,
        width = valueWidth,
        align = "right",
        wrap = false,
    })
    holder.valueText = valueText

    holder._value = Snap(opts.value or minValue)
    holder._disabled = false
    holder._syncing = opts._syncing and true or false
    holder.slider = slider

    local function UpdateText()
        valueText:SetText(DisplayValue(holder._value))
        local range = maxValue - minValue
        local ratio = range > 0 and ((holder._value - minValue) / range) or 0
        ratio = math.max(0, math.min(1, ratio))
        local fillWidth = math.max(1, math.floor(sliderWidth * ratio + 0.5))
        fill:SetWidth(fillWidth)
        if fill.SetShown then
            fill:SetShown(ratio > 0)
        end
    end
    function holder:RefreshVisual()
        local enabled = not self._disabled
        if self.SetAlpha then
            self:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
    end

    local function SetValueInternal(value, fireEvent, fireCommit)
        value = Snap(value)
        local previous = holder._value
        holder._value = value
        slider._setting = true
        slider:SetValue(value)
        slider._setting = nil
        UpdateText()
        if fireEvent and value ~= previous and not holder._syncing and not holder._disabled then
            if opts.onChange then
                opts.onChange(value, holder)
            end
        end
        if fireCommit and not holder._disabled and opts.onCommit then
            opts.onCommit(value, holder)
        end
    end
    holder._setValueInternal = SetValueInternal

    function holder:SetValue(value)
        self._syncingOriginal = self._syncing
        self._programmatic = true
        value = Snap(value)
        self._value = value
        slider._setting = true
        slider:SetValue(value)
        slider._setting = nil
        UpdateText()
        self._programmatic = nil
        self._syncingOriginal = nil
        return self
    end
    function holder:GetValue()
        return self._value
    end
    function holder:GetSlider()
        return slider
    end
    function holder:Step(direction, fireCommit)
        if self._disabled then
            return
        end
        local delta = (tonumber(direction) or 0) * step
        local value = Snap(self._value + delta)
        if value ~= self._value then
            SetValueInternal(value, true, fireCommit ~= false)
        end
    end
    function holder:SetMinMaxValues(minValue2, maxValue2)
        local newMin = tonumber(minValue2) or minValue
        local newMax = tonumber(maxValue2) or maxValue
        if newMax <= newMin then
            newMax = newMin + 1
        end
        minValue, maxValue = newMin, newMax
        slider._setting = true
        slider:SetMinMaxValues(minValue, maxValue)
        slider._setting = nil
        holder:SetValue(holder._value)
        return self
    end
    function holder:SetValueStep(newStep)
        step = tonumber(newStep) or step
        if step <= 0 then
            step = (maxValue - minValue) / 100
        end
        slider:SetValueStep(step)
        return self
    end
    function holder:SetSliderValues(newMin, newMax, newStep)
        self:SetMinMaxValues(newMin, newMax)
        if newStep then
            self:SetValueStep(newStep)
        end
        return self
    end

    slider:SetScript("OnValueChanged", function(self, rawValue)
        if self._setting or holder._programmatic then
            return
        end
        local value = Snap(rawValue)
        if value ~= rawValue then
            SetValueInternal(value, true, false)
            return
        end
        if value ~= holder._value then
            holder._value = value
            UpdateText()
            if not holder._syncing and not holder._disabled and opts.onChange then
                opts.onChange(value, holder)
            end
        end
    end)
    slider:SetScript("OnMouseUp", function()
        if not holder._disabled and opts.onCommit then
            opts.onCommit(holder._value, holder)
        end
    end)
    local function wheelStep(_, delta)
        if holder._disabled then
            return
        end
        local direction = (tonumber(delta) or 0) > 0 and 1 or -1
        local value = Snap(holder._value + direction * step)
        if value ~= holder._value then
            SetValueInternal(value, true, false)
        end
    end
    slider:SetScript("OnMouseWheel", wheelStep)
    holder:SetScript("OnMouseWheel", wheelStep)

    function holder:SetEnabled(enabled)
        enabled = enabled and true or false
        self._disabled = not enabled
        if enabled then
            if slider.Enable then slider:Enable() end
            if slider.EnableMouse then slider:EnableMouse(true) end
        else
            if slider.Disable then slider:Disable() end
            if slider.EnableMouse then slider:EnableMouse(false) end
        end
        self:RefreshVisual()
    end
    function holder:Enable()
        self:SetEnabled(true)
    end
    function holder:Disable()
        self:SetEnabled(false)
    end
    if opts.tooltip then
        self:AttachTooltip(holder, opts.tooltip)
    end
    slider._setting = true
    slider:SetValue(holder._value)
    slider._setting = nil
    UpdateText()
    holder:RefreshVisual()
    if opts.disabled then
        holder:SetEnabled(false)
    end
    return holder
end

local dropdownCounter = 0
function UI:CreateDropdown(parent, opts)
    if opts == nil then opts = {} end
    dropdownCounter = dropdownCounter + 1
    local dropdown = CreateFrame("Button", opts.name or ("WarbandMateDropdown" .. dropdownCounter),
        parent, "BackdropTemplate")
    local width = opts.width or self.Style.sizes.controlWidthLg
    local height = opts.height or self.Style.sizes.inputHeight
    local maxHeight = tonumber(opts.maxHeight) or 240
    dropdown:SetSize(width, height)
    if opts.x or opts.y then
        dropdown:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if dropdown.RegisterForClicks then
        dropdown:RegisterForClicks("LeftButtonUp")
    end
    self:ApplySurface(dropdown, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    dropdown.label = self:CreateLabel(dropdown, {
        kind = "body",
        text = "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 10,
        y = 0,
        width = math.max(20, width - 32),
        wrap = false,
    })
    self:StyleText(dropdown.label, "text")
    -- Small antialiased triangle texture instead of a large font glyph; sized
    -- to stay legible and optically centered in the compact control height.
    local arrowWidth = self.Style.sizes.dropdownArrowWidth or 10
    local arrowHeight = self.Style.sizes.dropdownArrowHeight or 7
    local arrow = dropdown:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\AddOns\\WarbandMate\\media\\ui_dropdown_arrow.tga")
    arrow:SetSize(arrowWidth, arrowHeight)
    arrow:SetPoint("RIGHT", dropdown, "RIGHT", -9, 0)
    if arrow.SetTexCoord then
        arrow:SetTexCoord(0, 1, 0, 1)
    end
    UI:SetTextureColor(arrow, "muted")
    dropdown.arrow = arrow

    local function refreshDropdownChrome()
        local open = dropdown._open and true or false
        local hovered = dropdown._hovered and true or false
        if dropdown.arrow then
            if dropdown.arrow.SetTexCoord then
                if open then
                    dropdown.arrow:SetTexCoord(0, 1, 1, 0)
                else
                    dropdown.arrow:SetTexCoord(0, 1, 0, 1)
                end
            end
            UI:SetTextureColor(dropdown.arrow, open and "accent" or (hovered and "text" or "muted"))
        end
        local effects = UI.Style.effects or {}
        if dropdown._disabled then
            UI:SetBackdropColors(dropdown, "surfaceInset", "border")
            UI:SetGlow(dropdown, nil)
        elseif open then
            UI:SetBackdropColors(dropdown, "surfaceInset", "borderFocus")
            UI:SetGlow(dropdown, "accent", (effects.focusGlow or {})[4] or 0.32)
        elseif hovered then
            UI:SetBackdropColors(dropdown, "surfaceInset", "borderStrong")
            UI:SetGlow(dropdown, "accent", (effects.hoverGlow or {})[4] or 0.16)
        else
            UI:SetBackdropColors(dropdown, "surfaceInset", "border")
            UI:SetGlow(dropdown, nil)
        end
    end

    local itemsSource = opts.items or function() return {} end
    local function close(self)
        if self._blocker then self._blocker:Hide() end
        if self._menu then self._menu:Hide() end
        local wasOpen = self._open
        self._open = false
        UI:ClearActivePopup(self)
        self:SetAlpha(self._disabled and UI.Style.disabledAlpha or 1)
        refreshDropdownChrome()
        if wasOpen and opts.onClose then
            pcall(opts.onClose, self)
        end
    end
    function dropdown:Close()
        close(self)
    end

    local function ensureMenu(self)
        if self._menu then
            return self._menu
        end
        local blocker = CreateFrame("Button", nil, UIParent)
        blocker:SetAllPoints(UIParent)
        if blocker.SetFrameStrata then blocker:SetFrameStrata("FULLSCREEN") end
        if blocker.EnableMouse then blocker:EnableMouse(true) end
        if blocker.RegisterForClicks then blocker:RegisterForClicks("LeftButtonUp") end
        blocker:SetScript("OnClick", function()
            close(self)
        end)
        blocker:Hide()
        local menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        if menu.SetFrameStrata then menu:SetFrameStrata("FULLSCREEN_DIALOG") end
        local level = 1
        if blocker.GetFrameLevel then
            level = (tonumber(blocker:GetFrameLevel()) or 1) + 5
        end
        if menu.SetFrameLevel then menu:SetFrameLevel(level) end
        if menu.EnableMouse then menu:EnableMouse(true) end
        if menu.EnableKeyboard then menu:EnableKeyboard(true) end
        if menu.SetPropagateKeyboardInput then
            pcall(menu.SetPropagateKeyboardInput, menu, true)
        end
        menu:SetScript("OnKeyDown", function(menuFrame, key)
            if key == "ESCAPE" then
                close(self)
            end
        end)
        UI:ApplySurface(menu, {
            radius = UI.Style.radii.lg or 6,
            bg = "surfacePanel",
            border = "borderStrong",
            highlight = 1,
            shadow = 0.46,
            glow = "accent",
            glowAlpha = 0.12,
        })
        local scroll, content = UI:CreateScrollFrame(menu, {
            width = 180,
            height = 60,
            rightInset = 14,
        })
        menu.scroll = scroll
        menu.content = content
        menu.rows = {}
        self._blocker = blocker
        self._menu = menu
        return menu
    end

    local function openMenu(self)
        if self._disabled then
            return
        end
        local items = type(itemsSource) == "function" and itemsSource() or itemsSource
        items = items or {}
        if #items == 0 then
            return
        end
        if not self._open then
            UI:SetActivePopup(self)
        end
        local menu = ensureMenu(self)
        local menuWidth = tonumber(self:GetWidth()) or width
        if menuWidth <= 0 then
            menuWidth = width
        end
        local rowHeight = UI.Style.sizes.dropdownRowHeight or 28
        local menuPadding = 4
        local contentHeight = #items * rowHeight + menuPadding * 2
        local visibleHeight = math.min(contentHeight, maxHeight + menuPadding * 2)
        menu:SetWidth(menuWidth)
        menu:SetHeight(visibleHeight)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -3)
        local scroll = menu.scroll
        local content = menu.content
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, 0)
        scroll:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -14, 0)
        content:SetSize(math.max(80, menuWidth - 18), contentHeight)
        local columnWidth = math.max(60, menuWidth - 26)
        for index, item in ipairs(items) do
            local row = menu.rows[index]
            if not row then
                row = CreateFrame("Button", nil, content, "BackdropTemplate")
                row:SetHeight(rowHeight)
                UI:ApplySurface(row, {
                    radius = UI.Style.radii.md or 2,
                    bg = "surfacePanel",
                    border = false,
                    highlight = 0,
                })
                row.label = row:CreateFontString(nil, "OVERLAY", UI.Style.fonts.body)
                row.label:SetPoint("LEFT", 10, 0)
                row.label:SetPoint("RIGHT", -10, 0)
                row.label:SetJustifyH("LEFT")
                row:HookScript("OnEnter", function(clicked)
                    clicked._hovered = true
                    if clicked._disabled then
                        return
                    end
                    if clicked._selected then
                        UI:SetBackdropColors(clicked, "surfaceSelected", false)
                        UI:SetGlow(clicked, "accent", ((UI.Style.effects or {}).selectedGlow or {})[4] or 0.28)
                        return
                    end
                    UI:SetBackdropColors(clicked, "surfaceHover", false)
                    UI:SetGlow(clicked, "accent", ((UI.Style.effects or {}).hoverGlow or {})[4] or 0.16)
                end)
                row:HookScript("OnLeave", function(clicked)
                    clicked._hovered = false
                    if clicked._selected then
                        UI:SetBackdropColors(clicked, "surfaceSelected", false)
                        UI:SetGlow(clicked, "accent", ((UI.Style.effects or {}).selectedGlow or {})[4] or 0.28)
                    else
                        UI:SetBackdropColors(clicked, "surfacePanel", false)
                        UI:SetGlow(clicked, nil)
                    end
                end)
                row:SetScript("OnClick", function(clicked)
                    if clicked._disabled then
                        return
                    end
                    if clicked._onSelect then
                        clicked._onSelect()
                    end
                end)
                menu.rows[index] = row
            end
            local itemCopy = item
            local isDisabled = itemCopy.disabled and true or false
            row._disabled = isDisabled
            if isDisabled then
                row._onSelect = nil
            else
                row._onSelect = function()
                    self._value = itemCopy.value
                    self:SetText(itemCopy.text or tostring(itemCopy.value or ""))
                    close(self)
                    if opts.onChange then
                        opts.onChange(itemCopy.value, itemCopy)
                    end
                end
            end
            local selected = self._value ~= nil and self._value == itemCopy.value
            row._selected = selected
            row._entry = itemCopy
            row.label:SetText(itemCopy.text or tostring(itemCopy.value or ""))
            local colorKey = isDisabled and "muted" or (selected and "accent" or "text")
            UI:SetTextColor(row.label, colorKey)
            UI:SetBackdropColors(row, selected and "surfaceSelected" or "surfacePanel", false)
            if selected and not isDisabled then
                UI:SetGlow(row, "accent", ((UI.Style.effects or {}).selectedGlow or {})[4] or 0.28)
            else
                UI:SetGlow(row, nil)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -menuPadding - (index - 1) * rowHeight)
            row:SetWidth(columnWidth)
            row:Show()
        end
        for index = #items + 1, #menu.rows do
            local row = menu.rows[index]
            row:Hide()
            row._onSelect = nil
            row._entry = nil
            row._selected = false
            row._disabled = false
            row._hovered = false
        end
        menu:SetHeight(visibleHeight)
        SafeSetVerticalScroll(scroll, 0)
        self._blocker:Show()
        menu:Show()
        if scroll.UpdateScrollBar then
            scroll.UpdateScrollBar(true)
        end
        if scroll.ScheduleScrollBarUpdate then
            scroll.ScheduleScrollBarUpdate()
        end
        self._open = true
        refreshDropdownChrome()
        if self._blocker and self._blocker.Raise then
            pcall(self._blocker.Raise, self._blocker)
        end
        if menu.Raise then
            pcall(menu.Raise, menu)
        end
        if opts.onOpen then
            pcall(opts.onOpen, self)
        end
    end

    dropdown:HookScript("OnEnter", function(self)
        self._hovered = true
        refreshDropdownChrome()
    end)
    dropdown:HookScript("OnLeave", function(self)
        self._hovered = false
        refreshDropdownChrome()
    end)
    dropdown:HookScript("OnHide", function(self)
        if self._open then
            close(self)
        end
        UI:ClearActivePopup(self)
    end)
    dropdown:SetScript("OnClick", function(self)
        if self._disabled then
            return
        end
        if self._open then
            close(self)
        else
            openMenu(self)
        end
    end)

    function dropdown:SetText(text)
        self._displayText = tostring(text or "")
        if self.label then
            self.label:SetText(self._displayText)
        end
    end
    function dropdown:GetText()
        return self._displayText or ""
    end
    function dropdown:GetValue()
        return self._value
    end
    function dropdown:SetValue(value, displayText)
        self._value = value
        self:SetText(displayText or tostring(value or ""))
    end
    function dropdown:SetEnabled(enabled)
        enabled = enabled and true or false
        self._disabled = not enabled
        if enabled then
            if self.Enable then self:Enable() end
            if self.EnableMouse then self:EnableMouse(true) end
        else
            if self.Disable then self:Disable() end
            if self.EnableMouse then self:EnableMouse(false) end
            close(self)
        end
        if self.SetAlpha then
            self:SetAlpha(enabled and 1 or UI.Style.disabledAlpha)
        end
        refreshDropdownChrome()
    end
    if opts.tooltip then
        self:AttachTooltip(dropdown, opts.tooltip)
    end
    if opts.disabled then
        dropdown:SetEnabled(false)
    end
    return dropdown
end

-- Containers -------------------------------------------------------------------
function UI:CreateScrollFrame(parent, opts)
    opts = opts or {}
    local rightInset = opts.rightInset or 24
    local scroll = CreateFrame("ScrollFrame", opts.name, parent)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -rightInset, 0)
    scroll._status = opts.status
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(opts.width or 900, opts.height or 400)
    scroll:SetScrollChild(child)
    scroll.child = child
    AttachSlimScrollBar(scroll, parent, {
        anchorTo = scroll,
        -- The scroll viewport ends `rightInset` px inside the parent; place the
        -- bar inside that reserved gutter, 4 px from the parent's right edge.
        rightOffset = 4 - rightInset,
        topOffset = 0,
        bottomOffset = 0,
        status = opts.status,
    })
    return scroll, child
end

local function EntryKey(entry, index)
    if type(entry) == "table" then
        local key = entry.key
        if key == nil then key = entry.id end
        if key == nil then key = entry.name end
        if key == nil then key = entry.value end
        if key ~= nil then
            return key
        end
    end
    return index
end

function UI:CreateList(parent, opts)
    opts = opts or {}
    local rowHeight = opts.rowHeight or self.Style.sizes.rowPitchSingle
    local virtual = opts.virtual == true
    local overscan = tonumber(opts.overscan) or 2
    local scroll, child = self:CreateScrollFrame(parent, {
        rightInset = opts.rightInset or 24,
        status = opts.status,
    })
    local list = {
        scroll = scroll,
        content = child,
        rowHeight = rowHeight,
        onBind = opts.onBind,
        onSelect = opts.onSelect,
        rows = {},
        entries = {},
        selectedIndex = nil,
        selectedKey = nil,
        status = opts.status,
        rowWidth = opts.rowWidth or 880,
        virtual = virtual,
        name = opts.name or "list",
    }
    local empty = nil
    if opts.emptyText then
        empty = self:CreateLabel(parent, {
            kind = "emptyState",
            text = opts.emptyText,
            point = "TOPLEFT",
            x = opts.emptyX or 6,
            y = opts.emptyY or -42,
            width = opts.emptyWidth or 440,
        })
        self:StyleText(empty, "muted")
        list.empty = empty
    end
    local function updateRowState(row, index)
        if not row.background then return end
        index = index or row.index or 0
        local selected = list.selectedIndex == index
        local hovered = row._hovered
        local color = selected and self.Style.colors.rowSelected
            or hovered and self.Style.colors.rowHover
            or (index % 2 == 0 and self.Style.colors.rowEven or self.Style.colors.rowOdd)
        row.background:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    end
    local function ensureRow(poolIndex)
        local row = list.rows[poolIndex]
        if row then
            return row
        end
        row = CreateFrame("Button", nil, list.content)
        row:SetSize(list.rowWidth, rowHeight)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -((poolIndex - 1) * rowHeight))
        if row.RegisterForClicks then
            row:RegisterForClicks("LeftButtonUp")
        end
        row.background = row:CreateTexture(nil, "BACKGROUND")
        row.background:SetPoint("TOPLEFT", 0, -1)
        row.background:SetPoint("BOTTOMRIGHT", 0, 1)
        row.index = poolIndex
        list.rows[poolIndex] = row
        row:SetScript("OnEnter", function(clicked)
            clicked._hovered = true
            updateRowState(clicked, clicked.index)
        end)
        row:SetScript("OnLeave", function(clicked)
            clicked._hovered = false
            updateRowState(clicked, clicked.index)
        end)
        row:SetScript("OnClick", function(clicked)
            local entry = list.entries[clicked.index]
            if list.onSelect then
                list.selectedIndex = clicked.index
                list.selectedKey = EntryKey(entry, clicked.index)
                if list.status then
                    list.status.selectedKey = list.selectedKey
                end
                for i = 1, #list.rows do
                    local candidate = list.rows[i]
                    updateRowState(candidate, candidate and candidate.index or i)
                end
                list.onSelect(entry, clicked.index, clicked)
            end
            if clicked.onClick then
                clicked.onClick(clicked, entry, clicked.index)
            end
        end)
        return row
    end
    local function bindRow(row, entryIndex)
        local entry = list.entries[entryIndex]
        row.index = entryIndex
        row._entry = entry
        row._hovered = false
        row:Show()
        updateRowState(row, entryIndex)
        row.onClick = nil
        local ok, err = pcall(list.onBind or function() end, row, entry, entryIndex)
        if not ok then
            ns:LogError("list:bind", tostring(err))
        end
    end
    local function hideRow(row)
        row:Hide()
        row.onClick = nil
        row._entry = nil
        row._hovered = false
    end
    function list:UpdateVirtualRows(force)
        if not self.virtual then
            return
        end
        local required = #self.entries
        local viewHeight = tonumber(scroll:GetHeight()) or 0
        local visibleRows
        if viewHeight > 0 then
            visibleRows = math.ceil(viewHeight / rowHeight) + 1
        else
            visibleRows = 6
        end
        local poolSize = math.max(4, visibleRows) + overscan * 2
        for poolIndex = 1, poolSize do
            ensureRow(poolIndex)
        end
        local offset = tonumber(scroll:GetVerticalScroll()) or 0
        local firstIndex = 1
        if required > 0 then
            firstIndex = math.floor(math.max(0, offset) / rowHeight) + 1
            local maxFirst = math.max(1, required - poolSize + 1)
            if firstIndex > maxFirst then
                firstIndex = maxFirst
            end
            if firstIndex < 1 then
                firstIndex = 1
            end
        end
        if not force and self._virtualFirst == firstIndex and self._virtualPool == poolSize then
            return
        end
        self._virtualFirst = firstIndex
        self._virtualPool = poolSize
        for poolIndex = 1, poolSize do
            local row = self.rows[poolIndex]
            local entryIndex = firstIndex + poolIndex - 1
            if entryIndex <= required then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -((entryIndex - 1) * rowHeight))
                bindRow(row, entryIndex)
            else
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", self.content, "TOPLEFT", 0, -((entryIndex - 1) * rowHeight))
                hideRow(row)
            end
        end
        for poolIndex = poolSize + 1, #self.rows do
            hideRow(self.rows[poolIndex])
        end
    end
    if virtual then
        if scroll.SetScript then
            scroll:SetScript("OnVerticalScroll", function()
                list:UpdateVirtualRows(false)
            end)
        end
        if scroll.HookScript then
            pcall(scroll.HookScript, scroll, "OnSizeChanged", function()
                list:UpdateVirtualRows(true)
            end)
        end
    end
    function list:SetData(entries)
        entries = entries or {}
        local diagnostics = ns.Diagnostics
        local started = diagnostics and diagnostics:Now() or nil
        local previousRatio = scroll.GetScrollRatio and scroll:GetScrollRatio() or 0
        local previousIndex = self.selectedIndex
        local previousKey = self.selectedKey
        if self.status and self.status.selectedKey ~= nil then
            previousKey = self.status.selectedKey
        end
        self.entries = entries
        local selectedIndex = nil
        local selectedKey = nil
        if previousKey ~= nil then
            for index, entry in ipairs(entries) do
                if EntryKey(entry, index) == previousKey then
                    selectedIndex = index
                    selectedKey = previousKey
                    break
                end
            end
        end
        if not selectedIndex and previousIndex and previousIndex <= #entries
            and not (self.status and self.status.selectedKey ~= nil) then
            selectedIndex = previousIndex
            selectedKey = EntryKey(entries[previousIndex], previousIndex)
        end
        self.selectedIndex = selectedIndex
        self.selectedKey = selectedKey
        if self.status then
            self.status.selectedKey = selectedKey
        end
        local required = #entries
        if not self.virtual then
            for index = 1, required do
                local row = ensureRow(index)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -((index - 1) * rowHeight))
                bindRow(row, index)
            end
            for index = required + 1, #self.rows do
                hideRow(self.rows[index])
            end
        end
        local height = math.max(1, required * rowHeight + 4)
        self.content:SetSize(self.rowWidth, height)
        if empty then
            empty:SetShown(required == 0)
        end
        local restoreRatio = self.status and tonumber(self.status.scroll) or previousRatio or 0
        if required == 0 then
            restoreRatio = 0
        end
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(restoreRatio)
        else
            SafeSetVerticalScroll(scroll, math.max(0, restoreRatio * (scroll:GetVerticalScrollRange() or 0)))
        end
        if self.status then
            self.status.scroll = restoreRatio
        end
        if self.virtual then
            if required == 0 then
                SafeSetVerticalScroll(scroll, 0)
            end
            self:UpdateVirtualRows(true)
        end
        if scroll.ScheduleScrollBarUpdate then
            scroll:ScheduleScrollBarUpdate()
        elseif scroll.UpdateScrollBar then
            scroll:UpdateScrollBar(true)
        end
        if diagnostics and started then
            diagnostics:AfterListSetData(self.name, required, self.virtual, diagnostics:Now() - started, #self.rows)
        end
        return self
    end
    function list:SetRowWidth(width)
        self.rowWidth = width
        for _, row in ipairs(self.rows) do
            row:SetWidth(width)
        end
        if self.virtual then
            self:SetData(self.entries)
        end
    end
    function list:GetSelectedIndex()
        return self.selectedIndex
    end
    function list:GetSelectedKey()
        return self.selectedKey
    end
    function list:ResetScroll()
        self.status = nil
        scroll._status = nil
        self._virtualFirst = nil
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(0)
        else
            SafeSetVerticalScroll(scroll, 0)
        end
        if self.virtual then
            self:UpdateVirtualRows(true)
        end
    end
    function list:Select(index)
        self.selectedIndex = index
        local entry = self.entries[index]
        self.selectedKey = entry ~= nil and EntryKey(entry, index) or nil
        if self.status then
            self.status.selectedKey = self.selectedKey
        end
        for i = 1, #self.rows do
            local row = self.rows[i]
            updateRowState(row, row.index or i)
        end
    end
    function list:GetEntryCount()
        return #self.entries
    end
    return list
end

local function CreateGroupedActionButton(grid, parent)
    local button = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    UI:ApplySurface(button, {
        radius = UI.Style.radii.sm or 2,
        bg = "rowEven",
        border = false,
        highlight = 0,
    })
    if button.RegisterForClicks then
        -- Match SecureActionButtonTemplate behavior across both
        -- ActionButtonUseKeyDown CVar states.
        button:RegisterForClicks("AnyUp", "AnyDown")
    end
    local iconSize = UI.Style.sizes.iconMd or 20
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(iconSize, iconSize)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    button.icon = icon
    local label = UI:CreateLabel(button, {
        kind = "body",
        text = "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 34,
        y = 0,
    })
    label:SetPoint("RIGHT", button, "RIGHT", -8, 0)
    button.label = label
    local favorite = button:CreateTexture(nil, "OVERLAY")
    favorite:SetSize(12, 12)
    favorite:SetPoint("TOPRIGHT", icon, "TOPRIGHT", 4, 4)
    if favorite.SetAtlas then
        favorite:SetAtlas("auctionhouse-icon-favorite")
    end
    favorite:Hide()
    button.favorite = favorite
    button._baseBg = "rowEven"
    button._hovered = false
    function button:RefreshHover()
        local key = self._hovered and "rowHover" or self._baseBg or "rowEven"
        UI:SetBackdropColors(self, key, false)
    end
    button:SetScript("OnEnter", function(self)
        self._hovered = true
        self:RefreshHover()
    end)
    button:SetScript("OnLeave", function(self)
        self._hovered = false
        self:RefreshHover()
    end)
    button:SetScript("PostClick", function(self, mouseButton, down)
        if mouseButton == "RightButton" and not down and grid.onRightClick then
            grid.onRightClick(self, self._entry)
        end
    end)
    function button:SetDisplay(text, texture)
        self.label:SetText(tostring(text or ""))
        self.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    end
    function button:SetFavorite(isFavorite)
        if isFavorite then
            self.favorite:Show()
        else
            self.favorite:Hide()
        end
    end
    button._available = true
    function button:SetAvailable(available)
        self._available = available ~= false
        if self.SetAlpha then
            self:SetAlpha(self._available and 1 or 0.55)
        end
        return self
    end
    function button:SetTooltip(spec)
        self._tooltip = spec
    end
    function button:GetTooltip()
        return self._tooltip
    end
    function button:SetEntry(entry)
        self._entry = entry
        if type(entry) ~= "table" then
            self:SetDisplay("", nil)
            self:SetFavorite(false)
            self:SetAvailable(true)
            self._tooltip = nil
            return
        end
        self:SetDisplay(entry.name or entry.label or "", entry.icon)
        self:SetFavorite(entry.favorite)
        self:SetAvailable(entry.available ~= false)
        self._tooltip = entry.tooltip
        if self.SetAttribute then
            if entry.available == false then
                pcall(self.SetAttribute, self, "type1", nil)
                pcall(self.SetAttribute, self, "spell1", nil)
                pcall(self.SetAttribute, self, "macrotext1", nil)
                pcall(self.SetAttribute, self, "unit", nil)
                pcall(self.SetAttribute, self, "checkselfcast", nil)
            elseif entry.kind == "spell" then
                pcall(self.SetAttribute, self, "type1", "spell")
                pcall(self.SetAttribute, self, "spell1", entry.id)
                pcall(self.SetAttribute, self, "macrotext1", nil)
                pcall(self.SetAttribute, self, "unit", "player")
                pcall(self.SetAttribute, self, "checkselfcast", true)
            else
                local itemID = entry.actionID or entry.id
                pcall(self.SetAttribute, self, "type1", "macro")
                pcall(self.SetAttribute, self, "macrotext1", "/use item:" .. tostring(itemID))
                pcall(self.SetAttribute, self, "spell1", nil)
                pcall(self.SetAttribute, self, "unit", nil)
                pcall(self.SetAttribute, self, "checkselfcast", nil)
            end
            -- Right-click is reserved for callers (favorite toggles) and must
            -- never inherit a protected action.
            pcall(self.SetAttribute, self, "type2", nil)
            pcall(self.SetAttribute, self, "spell2", nil)
            pcall(self.SetAttribute, self, "macrotext2", nil)
        end
    end
    UI:AttachTooltip(button, function()
        return button._tooltip
    end)
    return button
end

-- Card variant of the secure action button: native journal-style icon tile
-- with name, optional subtitle/status line, favorite star and availability state.
local function CreateCardActionButton(grid, parent)
    local card = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    if card.RegisterForClicks then
        card:RegisterForClicks("AnyUp", "AnyDown")
    end
    UI:ApplySurface(card, {
        radius = UI.Style.radii.card or 3,
        bg = "tile",
        border = "border",
        highlight = 1,
    })

    local iconFrame = CreateFrame("Frame", nil, card, "BackdropTemplate")
    iconFrame:SetSize(42, 42)
    iconFrame:SetPoint("LEFT", card, "LEFT", 8, 0)
    UI:ApplySurface(iconFrame, {
        radius = UI.Style.radii.control or 2,
        bg = "surfaceInset",
        border = "borderStrong",
        innerShadow = 1,
    })
    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", iconFrame, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", iconFrame, "BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    card.iconFrame = iconFrame
    card.icon = icon

    local label = UI:CreateLabel(card, {
        kind = "bodyStrong",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 58,
        y = -8,
        width = 214,
        height = 30,
        wrap = true,
    })
    card.label = label

    local subtitle = UI:CreateLabel(card, {
        kind = "secondary",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 58,
        y = -38,
        width = 230,
        height = 14,
        wrap = false,
    })
    card.subtitle = subtitle

    local favorite = card:CreateTexture(nil, "OVERLAY")
    favorite:SetSize(12, 12)
    favorite:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
    if favorite.SetAtlas then
        favorite:SetAtlas("auctionhouse-icon-favorite")
    end
    favorite:Hide()
    card.favorite = favorite

    card._available = true
    card._favorite = false
    card._hovered = false
    card._pressed = false
    card._subtitleKind = "good"
    card._iconDesaturated = false
    card._tooltip = nil

    function card:UpdateCardLayout(width)
        width = tonumber(width) or 300
        self.label:SetWidth(math.max(80, width - 58 - 28))
        self.subtitle:SetWidth(math.max(80, width - 58 - 12))
    end

    function card:RefreshCardVisual()
        local available = self._available ~= false
        local hovered = self._hovered and true or false
        local pressed = self._pressed and true or false
        local bgKey = hovered and (available and "tileHover" or "surfaceHover")
            or (available and "tile" or "surfaceInset")
        local borderKey = pressed and "borderFocus"
            or (hovered and (available and "borderFocus" or "borderStrong")
                or (available and "borderStrong" or "border"))
        UI:SetBackdropColors(self, bgKey, borderKey)
        if self.iconFrame then
            UI:SetBackdropColors(self.iconFrame, "surfaceInset",
                available and "borderStrong" or "border")
        end
        if self.icon then
            if type(self.icon.SetDesaturated) == "function" then
                pcall(self.icon.SetDesaturated, self.icon, not available)
            end
            self._iconDesaturated = not available
            if type(self.icon.SetAlpha) == "function" then
                self.icon:SetAlpha(hovered and (available and 1 or 0.62)
                    or (available and 1 or 0.34))
            end
        end
        UI:SetTextColor(self.label, available and "value" or "muted")
        UI:SetTextColor(self.subtitle,
            available and (self._subtitleKind or "good") or "muted")
        if self.label and type(self.label.SetAlpha) == "function" then
            self.label:SetAlpha(available and 1 or 0.78)
        end
        if self.subtitle and type(self.subtitle.SetAlpha) == "function" then
            self.subtitle:SetAlpha(available and 1 or 0.85)
        end
    end

    function card:RefreshHover()
        self:RefreshCardVisual()
    end

    function card:SetDisplay(text, texture)
        self.label:SetText(tostring(text or ""))
        self.icon:SetTexture(texture or "Interface\\Icons\\INV_Misc_QuestionMark")
    end

    function card:SetSubtitle(text, kind)
        self._subtitleKind = kind or "good"
        self.subtitle:SetText(tostring(text or ""))
        self:RefreshCardVisual()
    end

    function card:SetAvailable(available)
        self._available = available ~= false
        self:RefreshCardVisual()
        return self
    end

    function card:SetFavorite(isFavorite)
        self._favorite = isFavorite and true or false
        if self._favorite then
            self.favorite:Show()
        else
            self.favorite:Hide()
        end
    end

    function card:SetTooltip(spec)
        self._tooltip = spec
    end

    function card:GetTooltip()
        return self._tooltip
    end

    function card:SetEntry(entry)
        self._entry = entry
        if type(entry) ~= "table" then
            self:SetDisplay("", nil)
            self:SetSubtitle("")
            self:SetAvailable(true)
            self:SetFavorite(false)
            self._tooltip = nil
            return
        end
        self:SetDisplay(entry.name or entry.label or "", entry.icon)
        self:SetSubtitle(entry.subtitle or "",
            entry.subtitleKind or (entry.available == false and "muted" or "good"))
        self:SetAvailable(entry.available ~= false)
        self:SetFavorite(entry.favorite)
        self._tooltip = entry.tooltip
        if self.SetAttribute then
            if entry.available == false then
                pcall(self.SetAttribute, self, "type1", nil)
                pcall(self.SetAttribute, self, "spell1", nil)
                pcall(self.SetAttribute, self, "macrotext1", nil)
                pcall(self.SetAttribute, self, "unit", nil)
                pcall(self.SetAttribute, self, "checkselfcast", nil)
            elseif entry.kind == "spell" then
                pcall(self.SetAttribute, self, "type1", "spell")
                pcall(self.SetAttribute, self, "spell1", entry.id)
                pcall(self.SetAttribute, self, "macrotext1", nil)
                pcall(self.SetAttribute, self, "unit", "player")
                pcall(self.SetAttribute, self, "checkselfcast", true)
            else
                local itemID = entry.actionID or entry.id
                pcall(self.SetAttribute, self, "type1", "macro")
                pcall(self.SetAttribute, self, "macrotext1", "/use item:" .. tostring(itemID))
                pcall(self.SetAttribute, self, "spell1", nil)
                pcall(self.SetAttribute, self, "unit", nil)
                pcall(self.SetAttribute, self, "checkselfcast", nil)
            end
            pcall(self.SetAttribute, self, "type2", nil)
            pcall(self.SetAttribute, self, "spell2", nil)
            pcall(self.SetAttribute, self, "macrotext2", nil)
        end
    end

    card:SetScript("OnEnter", function(self)
        self._hovered = true
        self:RefreshCardVisual()
    end)
    card:SetScript("OnLeave", function(self)
        self._hovered = false
        self._pressed = false
        self:RefreshCardVisual()
    end)
    card:SetScript("OnMouseDown", function(self)
        self._pressed = true
        self:RefreshCardVisual()
    end)
    card:SetScript("OnMouseUp", function(self)
        self._pressed = false
        self:RefreshCardVisual()
    end)
    card:SetScript("OnClick", function(self, mouseButton)
        if self._available == false and mouseButton ~= "RightButton"
            and grid and type(grid.onUnavailableClick) == "function" then
            grid.onUnavailableClick(self, self._entry)
        end
    end)
    card:SetScript("PostClick", function(self, mouseButton, down)
        if mouseButton == "RightButton" and not down and grid.onRightClick then
            grid.onRightClick(self, self._entry)
        end
    end)
    UI:AttachTooltip(card, function()
        return card._tooltip
    end)
    card:RefreshCardVisual()
    return card
end

function UI:CreateGroupedActionGrid(parent, opts)
    opts = opts or {}
    local scroll, child = self:CreateScrollFrame(parent, {
        rightInset = opts.rightInset or 24,
        status = opts.status,
    })
    local grid = {
        scroll = scroll,
        content = child,
        variant = opts.variant or "row",
        columns = math.max(1, tonumber(opts.columns) or 2),
        rowHeight = tonumber(opts.rowHeight) or self.Style.sizes.rowHeightSingle or 32,
        gapX = tonumber(opts.gapX) or 8,
        gapY = tonumber(opts.gapY) or 6,
        headerHeight = tonumber(opts.headerHeight) or 28,
        sectionGap = tonumber(opts.sectionGap) or 12,
        leftPadding = tonumber(opts.leftPadding) or 0,
        rightPadding = tonumber(opts.rightPadding) or 0,
        topPadding = tonumber(opts.topPadding) or 4,
        width = tonumber(opts.width) or 900,
        status = opts.status,
        onBind = opts.onBind,
        onRightClick = opts.onRightClick,
        onUnavailableClick = opts.onUnavailableClick,
        headers = {},
        buttons = {},
        sections = {},
        totalEntries = 0,
    }
    local cardMode = grid.variant == "card"
    local empty = nil
    if opts.emptyText then
        empty = self:CreateLabel(parent, {
            kind = "emptyState",
            text = opts.emptyText,
            point = "TOPLEFT",
            x = opts.emptyX or 6,
            y = opts.emptyY or -42,
            width = opts.emptyWidth or 440,
        })
        self:StyleText(empty, "muted")
    end
    grid.empty = empty
    function grid:SetSections(sections)
        sections = sections or {}
        local previousRatio = scroll.GetScrollRatio and scroll:GetScrollRatio() or 0
        local columnWidth = math.max(80, math.floor(
            (self.width - self.leftPadding - self.rightPadding - self.gapX * (self.columns - 1)) / self.columns))
        local y = -self.topPadding
        local headerCount, buttonCount, totalEntries = 0, 0, 0
        for _, section in ipairs(sections) do
            local items = type(section.items) == "table" and section.items or {}
            if #items > 0 then
                headerCount = headerCount + 1
                local header = self.headers[headerCount]
                if not header then
                    header = UI:CreateLabel(self.content, {
                        kind = "sectionTitle",
                        text = "",
                        point = "TOPLEFT",
                        relativePoint = "TOPLEFT",
                        x = self.leftPadding,
                        y = 0,
                    })
                    self.headers[headerCount] = header
                end
                header:ClearAllPoints()
                header:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.leftPadding, y)
                header:SetText(section.title or "")
                header:Show()
                y = y - self.headerHeight
                local rows = math.ceil(#items / self.columns)
                for index, entry in ipairs(items) do
                    buttonCount = buttonCount + 1
                    local button = self.buttons[buttonCount]
                    if not button then
                        button = cardMode and CreateCardActionButton(self, self.content)
                            or CreateGroupedActionButton(self, self.content)
                        self.buttons[buttonCount] = button
                    end
                    local row = math.floor((index - 1) / self.columns)
                    local col = (index - 1) % self.columns
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", self.content, "TOPLEFT",
                        self.leftPadding + col * (columnWidth + self.gapX),
                        y - row * (self.rowHeight + self.gapY))
                    button:SetSize(columnWidth, self.rowHeight)
                    if cardMode then
                        button:UpdateCardLayout(columnWidth)
                        button._hovered = false
                        button._pressed = false
                        button:RefreshCardVisual()
                    else
                        button._baseBg = (row % 2 == 0) and "rowEven" or "rowOdd"
                        button._hovered = false
                        button:RefreshHover()
                    end
                    button:SetEntry(entry)
                    if self.onBind then
                        local ok, err = pcall(self.onBind, button, entry, index, section)
                        if not ok then
                            ns:LogError("groupedgrid:bind", tostring(err))
                        end
                    end
                    button:Show()
                end
                totalEntries = totalEntries + #items
                y = y - rows * self.rowHeight - math.max(0, rows - 1) * self.gapY - self.sectionGap
            end
        end
        for index = headerCount + 1, #self.headers do
            self.headers[index]:Hide()
        end
        for index = buttonCount + 1, #self.buttons do
            local button = self.buttons[index]
            button:Hide()
            button._entry = nil
        end
        self.sections = sections
        self.totalEntries = totalEntries
        self.content:SetSize(self.width, math.max(1, math.abs(y) + self.topPadding))
        if empty then
            empty:SetShown(totalEntries == 0)
        end
        local restoreRatio = self.status and tonumber(self.status.scroll) or previousRatio or 0
        if totalEntries == 0 then
            restoreRatio = 0
        end
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(restoreRatio)
        else
            SafeSetVerticalScroll(scroll, math.max(0, restoreRatio * (scroll:GetVerticalScrollRange() or 0)))
        end
        if self.status then
            self.status.scroll = restoreRatio
        end
        if scroll.ScheduleScrollBarUpdate then
            scroll:ScheduleScrollBarUpdate()
        elseif scroll.UpdateScrollBar then
            scroll:UpdateScrollBar(true)
        end
        return self
    end
    function grid:GetEntryCount()
        return self.totalEntries or 0
    end
    function grid:ResetScroll()
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(0)
        else
            SafeSetVerticalScroll(scroll, 0)
        end
        if self.status then
            self.status.scroll = 0
        end
    end
    return grid
end

function UI:CreateTable(parent, opts)
    opts = opts or {}
    local columns = opts.columns or {}
    local rowHeight = opts.rowHeight or self.Style.sizes.rowPitchSingle
    local header = CreateFrame("Frame", nil, parent)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", -self.Style.sizes.scrollGutter or -20, 0)
    header:SetHeight(26)
    local headerBg = self:CreatePanel(header, {
        variant = "inset", anchor = {
            { "TOPLEFT", header, "TOPLEFT", 0, 0 },
            { "BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0 },
        },
    })
    headerBg:SetFrameLevel((header:GetFrameLevel() or 1) - 1)
    local totalWidth = 0
    for _, column in ipairs(columns) do
        totalWidth = totalWidth + (column.width or 120)
    end
    local listHolder = CreateFrame("Frame", nil, parent)
    listHolder:SetPoint("TOPLEFT", 0, -30)
    listHolder:SetPoint("BOTTOMRIGHT", 0, 0)
    local list = self:CreateList(listHolder, {
        rowHeight = rowHeight,
        emptyText = opts.emptyText,
        onSelect = opts.onSelect,
        onBind = function(row, entry, index)
            for colIndex, column in ipairs(columns) do
                local cell = row._cells and row._cells[colIndex]
                if not cell then
                    if not row._cells then row._cells = {} end
                    cell = self:CreateLabel(row, {
                        kind = column.kind or "body",
                        x = column._x or 8,
                        y = (-rowHeight / 2) + 7,
                        width = (column.width or 120) - 16,
                        align = column.align or "left",
                    })
                    row._cells = row._cells or {}
                    row._cells[colIndex] = cell
                end
                local value
                if column.formatter then
                    value = column.formatter(entry[column.key], entry)
                else
                    value = entry[column.key]
                end
                cell:SetText(value == nil and "" or tostring(value))
                if column.colorKey then
                    self:SetTextColor(cell, column.colorKey)
                else
                    self:StyleText(cell, column.kind or "body")
                end
            end
        end,
    })
    -- absolute column layout
    local x = 0
    for _, column in ipairs(columns) do
        column._x = x + (column.padding or 8)
    end
    local sortRows = table.sort
    local table = {
        header = header,
        list = list,
        scroll = list.scroll,
        columns = columns,
        sortKey = opts.sortKey,
        sortAsc = opts.sortAsc ~= false,
        rows = opts.rows or {},
        onSort = opts.onSort,
    }
    function table:SetRows(rows)
        self.rows = rows or {}
        if not self.onSort and self.sortKey then
            local key = self.sortKey
            local asc = self.sortAsc ~= false
            sortRows(self.rows, function(a, b)
                local va, vb = a[key], b[key]
                if type(va) == "number" and type(vb) == "number" then
                    if asc then return va < vb end
                    return va > vb
                end
                va = tostring(va or "")
                vb = tostring(vb or "")
                if asc then return va < vb end
                return va > vb
            end)
        elseif not self.onSort then
            -- default: preserve caller order
        end
        self.list:SetData(self.rows)
    end
    function table:RebuildHeader()
        for _, child in pairs(header._headerButtons or {}) do
            child:Hide()
        end
        header._headerButtons = header._headerButtons or {}
        local xPos = 0
        for index, column in ipairs(columns) do
            local button = header._headerButtons[index]
            if not button then
                button = CreateFrame("Button", nil, header)
                button:SetHeight(26)
                button.label = button:CreateFontString(nil, "ARTWORK", UI.Style.fonts.columnHeader)
                button.label:SetPoint("LEFT", 8, 0)
                button.label:SetPoint("RIGHT", -8, 0)
                button.label:SetJustifyH(AlignJustify(column.align))
                UI:StyleText(button.label, "header")
                button:SetScript("OnClick", function()
                    if not column.sortable then return end
                    if self.sortKey == column.key then
                        self.sortAsc = not self.sortAsc
                    else
                        self.sortKey = column.key
                        self.sortAsc = true
                    end
                    if self.onSort then
                        self.onSort(self.sortKey, self.sortAsc)
                    else
                        table:SetRows(self.rows)
                    end
                    table:RebuildHeader()
                end)
                header._headerButtons[index] = button
            end
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", xPos, 0)
            button:SetWidth(column.width or 120)
            local marker = ""
            if column.sortable then
                if self.sortKey == column.key then
                    marker = self.sortAsc and " ↑" or " ↓"
                else
                    marker = " ↕"
                end
            end
            button.label:SetText((column.title or column.key or "") .. marker)
            button:Show()
            xPos = xPos + (column.width or 120)
        end
    end
    table:RebuildHeader()
    return table
end

function UI:CreateTabButton(parent, labelOrOpts, onClick, height)
    local opts
    if type(labelOrOpts) == "table" then
        opts = labelOrOpts
    else
        opts = { label = labelOrOpts, onClick = onClick, height = height }
    end
    local button = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    local h = opts.height or self.Style.sizes.tabHeight or 32
    local attached = opts.attached and true or false
    local overlap = tonumber(opts.overlap)
        or (attached and (self.Style.spacing.windowTabOverlap or 1) or 0)
    local tabRadius = opts.radius or self.Style.radii.tab or 3
    button:SetHeight(h)
    if button.RegisterForClicks then
        button:RegisterForClicks("LeftButtonUp")
    end
    -- Full-bleed state surfaces (idle/hover/active). Attached page tabs extend
    -- 1 px below the tab row to cover the page panel's top border and merge
    -- with its flat windowSurface fill. The top/left/right border uses the same
    -- 1 px windowEdge token as the content panel.
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetPoint("TOPLEFT", 0, 0)
    button.bg:SetPoint("BOTTOMRIGHT", 0, -overlap)
    UI:SetupRoundedTexture(button.bg, tabRadius, attached)
    button.border = button:CreateTexture(nil, "BORDER")
    button.border:SetPoint("TOPLEFT", 0, 0)
    button.border:SetPoint("BOTTOMRIGHT", 0, -overlap)
    UI:SetupRoundedBorderTexture(button.border, attached)
    UI:SetTextureColor(button.border, "windowEdge")
    button.sheen = button:CreateTexture(nil, "BORDER")
    button.sheen:SetPoint("TOPLEFT", 6, -1)
    button.sheen:SetPoint("TOPRIGHT", -6, -1)
    button.sheen:SetHeight(1)
    button.sheen:Hide()
    button.Text = button:CreateFontString(nil, "OVERLAY", self.Style.fonts.tab or "GameFontNormal")
    button.Text:SetPoint("CENTER", 0, 0)
    button.Text:SetJustifyH("CENTER")
    if button.Text.SetWordWrap then
        button.Text:SetWordWrap(false)
    end
    button.label = button.Text
    button._label = opts.label or ""

    function button:RefreshVisual()
        local active = self._active and true or false
        local hovered = self._hovered and true or false
        local enabled = not self._disabled
        local effects = UI.Style.effects or {}
        local sheen = effects.highlight or { 1, 0.95, 0.88, 0.05 }
        local function setSheen(mult)
            self.sheen:Show()
            self.sheen:SetColorTexture(sheen[1] or 1, sheen[2] or 0.95, sheen[3] or 0.88,
                (sheen[4] or 0.05) * mult)
        end
        if not enabled then
            self.bg:Show()
            UI:SetTextureGradient(self.bg, "VERTICAL", "tabIdleBottom", "tabIdleTop")
            self.border:Show()
            setSheen(0.4)
            UI:SetTextColor(self.Text, "muted")
            if self.SetAlpha then
                self:SetAlpha(UI.Style.disabledAlpha)
            end
            return
        end
        self.bg:Show()
        self.border:Show()
        if self.SetAlpha then
            self:SetAlpha(1)
        end
        if active then
            UI:SetTextureGradient(self.bg, "VERTICAL", "tabActiveBottom", "tabActiveTop")
            setSheen(1.5)
            UI:SetTextColor(self.Text, "accent")
        elseif hovered then
            UI:SetTextureGradient(self.bg, "VERTICAL", "tabHoverBottom", "tabHoverTop")
            setSheen(0.9)
            UI:SetTextColor(self.Text, "value")
        else
            UI:SetTextureGradient(self.bg, "VERTICAL", "tabIdleBottom", "tabIdleTop")
            setSheen(0.55)
            UI:SetTextColor(self.Text, "tabText")
        end
    end
    function button:SetLabel(text)
        self._label = tostring(text or "")
        self.Text:SetText(self._label)
    end
    function button:SetActive(active)
        self._active = active and true or false
        self:RefreshVisual()
    end
    function button:SetEnabled(enabled)
        enabled = enabled and true or false
        self._disabled = not enabled
        if self.Enable and self.Disable then
            if enabled then self:Enable() else self:Disable() end
        end
        self:RefreshVisual()
    end
    button:HookScript("OnEnter", function(self)
        self._hovered = true
        self:RefreshVisual()
    end)
    button:HookScript("OnLeave", function(self)
        self._hovered = false
        self:RefreshVisual()
    end)
    button:SetScript("OnClick", function(self)
        if self._disabled then
            return
        end
        if opts.onClick then
            opts.onClick(self)
        end
    end)
    button:SetLabel(button._label)
    button:RefreshVisual()
    return button
end

function UI:CreateTabs(parent, opts)
    opts = opts or {}
    local tabs = opts.tabs or {}
    local buttons = {}
    local previous
    local y = opts.y or 0
    local height = opts.height or self.Style.sizes.tabHeight
    for _, tab in ipairs(tabs) do
        local tabId = tab.id or tab.key
        local button = self:CreateTabButton(parent, {
            label = tab.label or tab.title or tabId or "",
            height = height,
            onClick = function()
                if opts.onSelect then
                    opts.onSelect(tabId, tab)
                end
            end,
        })
        local labelText = tab.label or tab.title or tabId or ""
        local width = math.max(self.Style.sizes.tabMinWidth or 76,
            math.min(self.Style.sizes.tabMaxWidth or 190,
                self:MeasureText(labelText, "tab") + 24))
        button:SetSize(width, height)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", opts.gap or 4, 0)
        else
            button:SetPoint("TOPLEFT", opts.x or 0, y)
        end
        if tab.disabled then
            button:SetEnabled(false)
        end
        buttons[tabId] = button
        previous = button
    end
    return buttons
end

function UI:CreateCard(parent, opts)
    opts = opts or {}
    local card = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    card:SetSize(opts.width or self.Style.sizes.cardWidth, opts.height or self.Style.sizes.cardHeight)
    if opts.x or opts.y then
        card:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(card, {
        radius = self.Style.radii.card or 6,
        bg = "surfacePanel",
        border = "border",
        highlight = 1,
        shadow = 0.14,
    })
    self:ApplyCardState(card, opts.selected and "selected" or opts.dim and "dim" or "normal")
    card._state = opts.selected and "selected" or opts.dim and "dim" or "normal"
    function card:SetState(state)
        self._state = state or "normal"
        UI:ApplyCardState(self, self._state)
    end
    function card:SetSelected(selected)
        self:SetState(selected and "selected" or "normal")
    end
    card:SetScript("OnEnter", function(self)
        if self._state ~= "selected" then
            UI:ApplyCardState(self, self._state == "dim" and "dimHover" or "hover")
        end
    end)
    card:SetScript("OnLeave", function(self)
        UI:ApplyCardState(self, self._state or "normal")
    end)
    if opts.onClick then
        card:SetScript("OnClick", opts.onClick)
    end
    if opts.tooltip then
        self:AttachTooltip(card, opts.tooltip)
    end
    return card
end

function UI:CreateProgressBar(parent, opts)
    opts = opts or {}
    local variant = opts.variant or "bar"
    local width = opts.width or 200
    local height = opts.height or (variant == "pill" and 6 or 14)
    local bar = self:CreatePanel(parent, {
        width = width,
        height = height,
        x = opts.x,
        y = opts.y,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
        variant = "transparent",
    })
    local barRadius = variant == "pill" and (self.Style.radii.xs or 2) or (self.Style.radii.inset or 4)
    if variant == "pill" then
        self:ApplySurface(bar, {
            radius = barRadius,
            bg = "progressTrack",
            border = "border",
            highlight = 0.45,
        })
    else
        self:ApplySurface(bar, {
            radius = barRadius,
            bg = "surfaceInset",
            border = "border",
            innerShadow = 1,
        })
    end
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    self:SetupRoundedTexture(fill, barRadius)
    local fillToken = opts.color
    if fillToken == nil or fillToken == "progressFill" then
        self:SetTextureGradient(fill, "VERTICAL", "progressFillBottom", "progressFillTop")
    else
        local c = self:GetColor(fillToken)
        self:SetTextureGradient(fill, "VERTICAL",
            { (c[1] or 0) * 0.75, (c[2] or 0) * 0.75, (c[3] or 0) * 0.75, c[4] or 1 },
            { c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 })
    end
    local label = self:CreateLabel(bar, {
        kind = "value",
        text = opts.text or "",
        point = "CENTER",
    })
    bar.fill = fill
    bar.label = label
    bar.variant = variant
    if variant == "pill" and opts.text == nil then
        label:Hide()
    end
    function bar:SetValue(value, text)
        value = math.max(0, math.min(1, tonumber(value) or 0))
        local barWidth = tonumber(self:GetWidth()) or width
        local inner = math.max(0, barWidth - 2)
        self.fill:SetWidth(inner * value)
        if text ~= nil then
            self.label:SetText(tostring(text))
            if variant == "pill" then
                self.label:SetShown(tostring(text) ~= "")
            end
        end
        return self
    end
    if opts.value then
        bar:SetValue(opts.value, opts.text)
    end
    return bar
end

function UI:CreateProgressStat(parent, opts)
    opts = opts or {}
    local width = opts.width or self.Style.sizes.progressPillWidth or 180
    local height = opts.height or self.Style.sizes.progressPillHeight or 18
    local frame = CreateFrame("Frame", opts.name, parent, "BackdropTemplate")
    frame:SetSize(width, height)
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    self:ApplySurface(frame, {
        radius = self.Style.radii.control or 4,
        bg = "surfaceInset",
        border = "border",
        innerShadow = 1,
    })
    local labelWidth = math.max(44, math.floor(width * 0.42))
    local label = self:CreateLabel(frame, {
        kind = "value",
        text = "",
        point = "LEFT",
        relativePoint = "LEFT",
        x = 8,
        y = 0,
        width = labelWidth,
    })
    local bar = self:CreateProgressBar(frame, {
        width = math.max(30, width - labelWidth - 18),
        height = opts.barHeight or 4,
        variant = "pill",
        color = opts.color,
    })
    bar:ClearAllPoints()
    bar:SetPoint("LEFT", frame, "LEFT", labelWidth + 6, 0)
    bar:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
    bar.label:Hide()
    frame.label = label
    frame.valueLabel = label
    frame.bar = bar
    frame.fill = bar.fill
    function frame:SetText(text)
        self.label:SetText(tostring(text or ""))
    end
    function frame:SetValue(value, total, text)
        value = tonumber(value) or 0
        local fraction
        if tonumber(total) then
            total = math.max(0, tonumber(total) or 0)
            fraction = total > 0 and (value / total) or 0
            if text == nil then
                text = string.format("%d/%d", math.floor(value), math.floor(total))
            end
        else
            fraction = math.max(0, math.min(1, value))
            if text == nil then
                text = tostring(value)
            end
        end
        self.bar:SetValue(fraction, "")
        self.label:SetText(tostring(text or ""))
        return self
    end
    if opts.value ~= nil or opts.total ~= nil then
        frame:SetValue(opts.value or 0, opts.total, opts.text)
    end
    return frame
end

function UI:RegisterVersionBackground(key, spec)
    if type(key) ~= "string" or key == "" then
        return false
    end
    if type(spec) ~= "table" or type(spec.texture) ~= "string" or spec.texture == "" then
        return false
    end
    local normalized = {
        texture = spec.texture,
        alpha = math.max(0, math.min(1, tonumber(spec.alpha) or 0.18)),
        width = math.max(16, tonumber(spec.width) or 320),
        align = spec.align == "left" and "left" or "right",
        tint = {
            tonumber(spec.tint and spec.tint[1]) or 1,
            tonumber(spec.tint and spec.tint[2]) or 1,
            tonumber(spec.tint and spec.tint[3]) or 1,
        },
    }
    self.Style.backgrounds = self.Style.backgrounds or {}
    self.Style.backgrounds[key] = normalized
    return true
end

function UI:GetVersionBackground(key)
    return (self.Style.backgrounds or {})[key]
end

function UI:ApplyVersionBackground(frame, key, opts)
    opts = opts or {}
    if not frame or not key or not frame.CreateTexture then
        return nil
    end
    local spec = (self.Style.backgrounds or {})[key]
    if type(spec) ~= "table" or not spec.texture then
        return nil
    end
    if frame._versionBackground then
        frame._versionBackground:Hide()
        frame._versionBackground = nil
    end
    local tex = frame:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(spec.texture)
    local width = tonumber(opts.width) or tonumber(frame:GetWidth()) or self.Style.spacing.contentWidth
    if spec.align == "right" then
        tex:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
        tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        tex:SetWidth(math.min(width, tonumber(spec.width) or 320))
    else
        tex:SetAllPoints(frame)
    end
    if tex.SetDesaturated then
        pcall(tex.SetDesaturated, tex, true)
    end
    local tint = spec.tint or { 1, 1, 1 }
    local alpha = tonumber(opts.alpha) or tonumber(spec.alpha) or 0.18
    tex:SetVertexColor(tint[1] or 1, tint[2] or 1, tint[3] or 1, alpha)
    frame._versionBackground = tex
    return tex
end

function UI:CreateSectionHeader(parent, opts)
    opts = opts or {}
    local hero = opts.variant == "hero" or opts.variant == "page"
    local width = opts.width or self.Style.spacing.contentWidth or 948
    local height = opts.height or (hero and self.Style.spacing.sectionHeroHeight or self.Style.spacing.sectionHeaderHeight)
    local frame = CreateFrame("Frame", opts.name, parent, "BackdropTemplate")
    frame:SetSize(width, height)
    if opts.x or opts.y then
        frame:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if opts.background then
        self:ApplyVersionBackground(frame, opts.background, { width = width, alpha = opts.backgroundAlpha })
    end
    local padX = tonumber(opts.padding) or 12
    local titleKind = (opts.titleKind) or (hero and "pageTitle" or "sectionTitle")
    local title = self:CreateLabel(frame, {
        kind = titleKind,
        text = opts.title or opts.text or "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = padX,
        y = hero and -12 or -9,
    })
    frame.title = title
    local divider = self:CreateDivider(frame, {
        width = math.max(10, width - padX * 2),
        x = padX,
        y = -height + 1,
        relativeTo = frame,
        point = "TOPLEFT",
        alpha = 0.10,
    })
    frame.divider = divider

    if opts.total ~= nil or opts.value ~= nil then
        local stat = self:CreateProgressStat(frame, {
            width = opts.progressWidth or 196,
            height = opts.progressHeight or self.Style.sizes.progressPillHeight or 18,
            color = opts.color,
        })
        stat:ClearAllPoints()
        stat:SetPoint("RIGHT", frame, "RIGHT", -padX, -1)
        stat:SetValue(opts.value or 0, opts.total, opts.progressText)
        frame.progressStat = stat
    elseif opts.rightText and opts.rightText ~= "" then
        local right = self:CreateLabel(frame, {
            kind = "secondary",
            text = tostring(opts.rightText),
            point = "RIGHT",
            relativePoint = "RIGHT",
            x = -padX,
            y = -1,
            align = "right",
        })
        self:StyleText(right, "muted")
        frame.rightTextLabel = right
    end

    function frame:SetTitle(text)
        self.title:SetText(tostring(text or ""))
    end
    function frame:SetProgress(value, total, text)
        if self.progressStat then
            self.progressStat:SetValue(value, total, text)
        end
    end
    return frame
end

function UI:CreateSubHeader(parent, opts)
    if type(opts) ~= "table" then
        opts = { title = tostring(opts or "") }
    end
    local label = self:CreateLabel(parent, {
        kind = "header",
        text = opts.title or opts.text or "",
        x = opts.x,
        y = opts.y,
        width = opts.width,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
    })
    return label
end

function UI:CreateIconTile(parent, opts)
    opts = opts or {}
    local size = opts.size or self.Style.sizes.tile or 40
    local tile = CreateFrame("Button", opts.name, parent, "BackdropTemplate")
    tile:SetSize(size, size)
    if tile.RegisterForClicks then
        tile:RegisterForClicks("LeftButtonUp")
    end
    self:ApplySurface(tile, {
        radius = self.Style.radii.lg or 6,
        bg = "tile",
        border = "border",
        highlight = 1,
        shadow = 0.12,
    })
    tile.icon = tile:CreateTexture(nil, "ARTWORK")
    tile.icon:SetPoint("TOPLEFT", 2, -2)
    tile.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tile.icon:SetTexture(opts.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    tile.count = self:CreateLabel(tile, {
        kind = "value",
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -2,
        y = 2,
        align = "right",
    })
    if tile.count.SetDrawLayer then
        tile.count:SetDrawLayer("OVERLAY", 2)
    end
    if tile.count.SetWordWrap then
        tile.count:SetWordWrap(false)
    end
    tile.count:SetText("")
    tile._state = opts.state or "normal"
    tile._selected = opts.selected and true or false
    tile._tooltip = opts.tooltip

    function tile:RefreshVisual()
        local state = self._state or "normal"
        local stateSpec = UI.Style.tileStates[state] or UI.Style.tileStates.normal
        local hovered = self._hovered and true or false
        local selected = self._selected or state == "selected"
        local borderKey = selected and "borderFocus"
            or (hovered and "borderStrong" or (stateSpec.border or "border"))
        local bgKey = hovered and "tileHover" or "tile"
        UI:SetBackdropColors(self, bgKey, borderKey)
        local effects = UI.Style.effects or {}
        if selected then
            UI:SetGlow(self, "accent", (effects.selectedGlow or {})[4] or 0.28)
        elseif hovered then
            UI:SetGlow(self, "accent", (effects.hoverGlow or {})[4] or 0.16)
        else
            UI:SetGlow(self, nil)
        end
        local alpha = stateSpec.iconAlpha or 1
        if hovered or selected then
            alpha = 1
        end
        if self.icon and self.icon.SetAlpha then
            self.icon:SetAlpha(alpha)
        end
        if self.count and self.count.SetAlpha then
            self.count:SetAlpha(math.max(0.55, alpha))
        end
    end
    function tile:SetIcon(texture)
        self._icon = texture or "Interface\\Icons\\INV_Misc_QuestionMark"
        self.icon:SetTexture(self._icon)
        return self
    end
    function tile:SetCount(value)
        value = tonumber(value) or 0
        if value > 1 then
            self.count:SetText(tostring(value))
        else
            self.count:SetText("")
        end
        return self
    end
    function tile:SetState(state)
        self._state = state or "normal"
        self:RefreshVisual()
        return self
    end
    function tile:SetSelected(selected)
        self._selected = selected and true or false
        self:RefreshVisual()
        return self
    end
    function tile:SetEntry(entry)
        self._entry = entry
        return self
    end
    function tile:GetEntry()
        return self._entry
    end
    function tile:SetTooltip(spec)
        self._tooltip = spec
    end
    function tile:GetTooltip()
        local spec = self._tooltip
        if type(spec) == "function" then
            local ok, value = pcall(spec)
            if ok then
                return value
            end
            return nil
        end
        return spec
    end
    tile:HookScript("OnEnter", function(self)
        self._hovered = true
        self:RefreshVisual()
    end)
    tile:HookScript("OnLeave", function(self)
        self._hovered = false
        self:RefreshVisual()
    end)
    self:AttachTooltip(tile, function()
        return tile:GetTooltip()
    end)
    tile:RefreshVisual()
    return tile
end

function UI:CreateIconGrid(parent, opts)
    opts = opts or {}
    local itemSize = opts.itemSize or self.Style.sizes.tile or 40
    local gapX = opts.gapX or self.Style.sizes.tileGapX or 25
    local gapY = opts.gapY or self.Style.sizes.tileGapY or 20
    local gridWidth = opts.width or opts.rowWidth or 900
    local scroll, child = self:CreateScrollFrame(parent, {
        rightInset = opts.rightInset or 24,
        status = opts.status,
    })
    local empty = nil
    if opts.emptyText then
        empty = self:CreateEmptyState(parent, {
            text = opts.emptyText,
            x = opts.emptyX or 6,
            y = opts.emptyY or -42,
            width = opts.emptyWidth or 440,
        })
    end
    local grid = {
        scroll = scroll,
        content = child,
        tiles = {},
        entries = {},
        selectedIndex = nil,
        selectedKey = nil,
        status = opts.status,
        itemSize = itemSize,
        gapX = gapX,
        gapY = gapY,
        width = gridWidth,
        onBind = opts.onBind,
        onSelect = opts.onSelect,
        empty = empty,
        tooltip = opts.tooltip,
    }

    local function GetColumns()
        local usable = math.max(1, tonumber(grid.width) or 900)
        local cols = math.floor((usable + grid.gapX) / (grid.itemSize + grid.gapX))
        return math.max(1, cols)
    end

    function grid:GetColumns()
        return GetColumns()
    end

    function grid:SetData(entries)
        entries = entries or {}
        local previousRatio = scroll.GetScrollRatio and scroll:GetScrollRatio() or 0
        local previousIndex = self.selectedIndex
        local previousKey = self.selectedKey
        if self.status and self.status.selectedKey ~= nil then
            previousKey = self.status.selectedKey
        end
        self.entries = entries
        local selectedIndex = nil
        local selectedKey = nil
        if previousKey ~= nil then
            for index, entry in ipairs(entries) do
                if EntryKey(entry, index) == previousKey then
                    selectedIndex = index
                    selectedKey = previousKey
                    break
                end
            end
        end
        if not selectedIndex and previousIndex and previousIndex <= #entries
            and not (self.status and self.status.selectedKey ~= nil) then
            selectedIndex = previousIndex
            selectedKey = EntryKey(entries[previousIndex], previousIndex)
        end
        self.selectedIndex = selectedIndex
        self.selectedKey = selectedKey
        if self.status then
            self.status.selectedKey = selectedKey
        end
        local cols = GetColumns()
        local count = #entries
        for index = 1, count do
            local tile = self.tiles[index]
            if not tile then
                tile = UI:CreateIconTile(self.content, { size = self.itemSize })
                tile:SetScript("OnClick", function(clicked)
                    local entry = self.entries[clicked.index]
                    if self.onSelect then
                        self.selectedIndex = clicked.index
                        self.selectedKey = EntryKey(entry, clicked.index)
                        if self.status then
                            self.status.selectedKey = self.selectedKey
                        end
                        for i = 1, #self.tiles do
                            local candidate = self.tiles[i]
                            if candidate then
                                candidate:SetSelected(i == self.selectedIndex)
                            end
                        end
                        self.onSelect(entry, clicked.index, clicked)
                    end
                    if clicked._onClick then
                        clicked._onClick(clicked, entry, clicked.index)
                    end
                end)
                self.tiles[index] = tile
            end
            tile.index = index
            tile._entry = entries[index]
            tile._onClick = nil
            tile._hovered = false
            tile:SetEntry(entries[index])
            tile:SetState("normal")
            tile:SetCount(nil)
            tile:SetIcon(opts.defaultIcon)
            tile:SetSelected(self.selectedIndex == index)
            tile:SetTooltip(nil)
            local row = math.floor((index - 1) / cols)
            local col = (index - 1) % cols
            tile:ClearAllPoints()
            tile:SetSize(self.itemSize, self.itemSize)
            tile:SetPoint("TOPLEFT", self.content, "TOPLEFT",
                col * (self.itemSize + self.gapX),
                -(row * (self.itemSize + self.gapY)))
            if self.onBind then
                local ok, err = pcall(self.onBind, tile, entries[index], index)
                if not ok then
                    ns:LogError("icongrid:bind", tostring(err))
                end
            end
            if self.tooltip then
                local ok, spec = pcall(self.tooltip, entries[index], index)
                if ok then
                    tile:SetTooltip(spec)
                end
            end
            tile:Show()
        end
        for index = count + 1, #self.tiles do
            local tile = self.tiles[index]
            tile:Hide()
            tile._entry = nil
            tile._onClick = nil
            tile._hovered = false
            tile:SetEntry(nil)
            tile:SetTooltip(nil)
            tile:SetSelected(false)
            tile:SetState("normal")
        end
        local rows = count > 0 and math.ceil(count / cols) or 1
        local contentWidth = math.max(100, self.width)
        local contentHeight = rows * self.itemSize + math.max(0, rows - 1) * self.gapY + 8
        self.content:SetSize(contentWidth, contentHeight)
        if self.empty then
            self.empty:SetShown(count == 0)
        end
        local restoreRatio = self.status and tonumber(self.status.scroll) or previousRatio or 0
        if count == 0 then
            restoreRatio = 0
        end
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(restoreRatio)
        else
            SafeSetVerticalScroll(scroll, math.max(0, restoreRatio * (scroll:GetVerticalScrollRange() or 0)))
        end
        if self.status then
            self.status.scroll = restoreRatio
        end
        if scroll.ScheduleScrollBarUpdate then
            scroll:ScheduleScrollBarUpdate()
        elseif scroll.UpdateScrollBar then
            scroll.UpdateScrollBar(true)
        end
        return self
    end

    function grid:SetWidth(width)
        self.width = tonumber(width) or self.width
        if #self.entries > 0 then
            self:SetData(self.entries)
        end
        return self
    end
    function grid:SetRowWidth(width)
        return self:SetWidth(width)
    end
    function grid:Select(index)
        self.selectedIndex = index
        local entry = self.entries[index]
        self.selectedKey = entry ~= nil and EntryKey(entry, index) or nil
        if self.status then
            self.status.selectedKey = self.selectedKey
        end
        for i = 1, #self.tiles do
            local tile = self.tiles[i]
            if tile then
                tile:SetSelected(i == index)
            end
        end
        return self
    end
    function grid:GetSelectedIndex()
        return self.selectedIndex
    end
    function grid:GetSelectedKey()
        return self.selectedKey
    end
    function grid:GetEntryCount()
        return #self.entries
    end
    function grid:ResetScroll()
        self.status = nil
        scroll._status = nil
        if scroll.SetScrollRatio then
            scroll:SetScrollRatio(0)
        else
            SafeSetVerticalScroll(scroll, 0)
        end
    end
    return grid
end

function UI:CreateBadge(parent, opts)
    opts = opts or {}
    local badge = self:CreatePanel(parent, {
        width = opts.width or 56,
        height = opts.height or 18,
        x = opts.x,
        y = opts.y,
        point = opts.point,
        relativeTo = opts.relativeTo,
        relativePoint = opts.relativePoint,
        variant = "transparent",
    })
    local badgeColor = opts.color or "accent"
    local c = self:GetColor(badgeColor)
    local border = { c[1], c[2], c[3], 0.62 }
    self:ApplySurface(badge, {
        radius = self.Style.radii.lg or 6,
        bg = "surfaceInset",
        border = border,
        highlight = 0.7,
        glow = border,
        glowAlpha = 0.12,
    })
    local label = self:CreateLabel(badge, {
        kind = "label",
        text = opts.text or "",
        point = "CENTER",
    })
    self:SetTextColor(label, badgeColor)
    badge.label = label
    function badge:SetText(text, color)
        self.label:SetText(tostring(text or ""))
        if color then
            UI:SetTextColor(self.label, color)
        end
    end
    return badge
end

function UI:CreateEmptyState(parent, opts)
    if type(opts) == "string" then
        opts = { text = opts }
    end
    opts = opts or {}
    local label = parent:CreateFontString(nil, "ARTWORK", self.Style.fonts.emptyState)
    label:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
        opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 6, opts.y or -42)
    label:SetWidth(opts.width or 440)
    label:SetJustifyH(AlignJustify(opts.align))
    if label.SetWordWrap then
        label:SetWordWrap(opts.wrap ~= false)
    end
    label:SetText(opts.text or "")
    self:StyleText(label, "muted")
    return label
end

function UI:AddPageHeader(parent, opts)
    if type(opts) == "string" then
        opts = { title = opts }
    end
    opts = opts or {}
    local title = self:CreateLabel(parent, {
        kind = "pageTitle",
        text = opts.title or "",
        x = 0,
        y = 0,
    })
    parent.titleText = title
    local headerWidth = opts.width or self.Style.spacing.contentWidth
    if opts.description and opts.description ~= "" then
        local desc = self:CreateLabel(parent, {
            kind = "secondary",
            text = opts.description,
            x = 0,
            y = -26,
            width = math.max(150, headerWidth),
        })
        self:StyleText(desc, "muted")
        parent.descriptionText = desc
    end
    local toolbar = CreateFrame("Frame", nil, parent)
    toolbar:SetPoint("TOPRIGHT", parent, "TOPLEFT", headerWidth, 3)
    -- Keep a real header-sized rect so right-anchored header actions
    -- (reset/reload buttons) render reliably in the live client.
    toolbar:SetSize(headerWidth, opts.toolbarHeight or 22)
    toolbar.controls = {}
    parent.toolbar = toolbar
    function toolbar:Add(control, gap)
        return self:AddControl(control, gap)
    end
    function toolbar:AddControl(control, gap)
        return UI:AddToolbarControl(self, control, gap)
    end
    return toolbar
end

function UI:AddToolbarControl(toolbar, control, gap)
    if not toolbar or not control then
        return control
    end
    gap = gap or 6
    if control.ClearAllPoints then
        control:ClearAllPoints()
    end
    local last = toolbar.last
    if last then
        control:SetPoint("RIGHT", last, "LEFT", -gap, 0)
    else
        control:SetPoint("RIGHT", toolbar, "RIGHT", 0, 0)
    end
    toolbar.last = control
    toolbar.controls[#toolbar.controls + 1] = control
    return control
end

function UI:CreateToolbar(parent, opts)
    opts = opts or {}
    local toolbar = CreateFrame("Frame", opts.name, parent)
    toolbar:SetHeight(opts.height or 22)
    if opts.anchor then
        for _, anchor in ipairs(opts.anchor) do
            toolbar:SetPoint(anchor[1], anchor[2] or parent, anchor[3] or anchor[1], anchor[4] or 0, anchor[5] or 0)
        end
    else
        toolbar:SetPoint(opts.point or "TOPLEFT", opts.relativeTo or parent,
            opts.relativePoint or (opts.point or "TOPLEFT"), opts.x or 0, opts.y or 0)
    end
    if opts.width then
        toolbar:SetWidth(opts.width)
    end
    toolbar.controls = {}
    function toolbar:Add(control, gap)
        return UI:AddToolbarControl(self, control, gap)
    end
    function toolbar:AddButton(buttonOpts)
        local button = UI:CreateButton(self, buttonOpts)
        self:Add(button, buttonOpts and buttonOpts.gap)
        return button
    end
    return toolbar
end

function UI:CreateSubTabButton(parent, label, onClick)
    local button = self:CreateTabButton(parent, {
        label = label,
        height = self.Style.sizes.tabHeight or 32,
        onClick = onClick,
    })
    return button
end

function UI:CreateSubTabBar(parent, tabs, onSelect, topOffset)
    local buttons = {}
    local previous
    local y = topOffset or -self.Style.spacing.subtabOffset
    for _, tab in ipairs(tabs) do
        local key = tab.key or tab.id
        local button = self:CreateSubTabButton(parent, tab.label or tab.title or key, function()
            if onSelect then
                onSelect(key)
            end
        end)
        local labelText = tab.label or tab.title or key or ""
        local width = math.max(self.Style.sizes.tabMinWidth or 76,
            math.min(self.Style.sizes.tabMaxWidth or 190,
                self:MeasureText(labelText, "tab") + 24))
        button:SetSize(width, self.Style.sizes.tabHeight or 32)
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", 8, 0)
        else
            button:SetPoint("TOPLEFT", 0, y)
        end
        buttons[key] = button
        previous = button
    end
    return buttons
end

function UI:HighlightSubTabButtons(buttons, activeKey)
    for key, button in pairs(buttons or {}) do
        if button.SetActive then
            button:SetActive(key == activeKey)
        else
            local label = button.Text or button.label or (button.GetFontString and button:GetFontString())
            if label and label.SetTextColor then
                UI:SetTextColor(label, key == activeKey and "accent" or "text")
            end
        end
    end
end

-- Dialogs / viewers ------------------------------------------------------------
local function FindTemplateChild(frame, key, suffix)
    local child = frame[key]
    if child then
        return child
    end
    local frameName = frame.GetName and frame:GetName()
    if frameName and _G then
        return _G[frameName .. suffix]
    end
    return nil
end

function UI:CreatePopupWindow(opts)
    if type(opts) == "string" then
        opts = { title = opts }
    end
    opts = opts or {}
    local frame = CreateFrame("Frame", opts.name, UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(opts.width or 680, opts.height or 460)
    frame:SetPoint(opts.point or "CENTER", UIParent, opts.point or "CENTER", opts.x or 0, opts.y or 0)
    if frame.SetFrameStrata then frame:SetFrameStrata("FULLSCREEN_DIALOG") end
    if frame.SetToplevel then frame:SetToplevel(true) end
    if frame.SetFrameLevel then frame:SetFrameLevel(100) end
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if frame.SetMovable then frame:SetMovable(true) end
    if frame.EnableMouse then frame:EnableMouse(true) end
    if frame.RegisterForDrag then frame:RegisterForDrag("LeftButton") end
    if frame.SetAlpha then frame:SetAlpha(self.Style.popupAlpha or 0.88) end
    local title = FindTemplateChild(frame, "TitleText", "TitleText")
    if not title then
        title = self:CreateLabel(frame, { kind = "pageTitle", text = opts.title or "", x = 16, y = -14 })
    else
        title:SetText(opts.title or "")
    end
    frame.title = title
    local close = FindTemplateChild(frame, "CloseButton", "CloseButton")
    if close and close.SetScript then
        close:SetScript("OnClick", function() frame:Hide() end)
    end
    frame:SetScript("OnDragStart", function(self)
        if self.StartMoving then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        if self.StopMovingOrSizing then self:StopMovingOrSizing() end
    end)
    if opts.name and UISpecialFrames then
        local exists = false
        for _, frameName in ipairs(UISpecialFrames) do
            if frameName == opts.name then exists = true break end
        end
        if not exists then table.insert(UISpecialFrames, opts.name) end
    end
    return frame
end

function UI:ShowConfirmDialog(opts)
    opts = opts or {}
    if self.confirmDialog then
        self.confirmDialog:Hide()
    end
    local frame = self:CreatePopupWindow({
        name = "WarbandMateConfirmDialog",
        title = opts.title or ns.T("Confirm", "确认"),
        width = 460,
        height = 190,
    })
    local message = self:CreateLabel(frame, {
        kind = "body",
        text = opts.message or "",
        x = 20,
        y = -48,
        width = 420,
        wrap = true,
    })
    local cancel = self:CreateButton(frame, {
        text = opts.cancelText or ns.T("Cancel", "取消"),
        width = 100,
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -130,
        y = 22,
        onClick = function()
            frame:Hide()
            if opts.onCancel then opts.onCancel() end
        end,
    })
    local confirm = self:CreateButton(frame, {
        text = opts.confirmText or ns.T("Confirm", "确认"),
        variant = opts.danger and "destructive" or "primary",
        width = 110,
        point = "BOTTOMRIGHT",
        relativePoint = "BOTTOMRIGHT",
        x = -16,
        y = 22,
        onClick = function()
            frame:Hide()
            if opts.onConfirm then opts.onConfirm() end
        end,
    })
    frame.message = message
    frame.cancel = cancel
    frame.confirm = confirm
    self.confirmDialog = frame
    frame:Show()
    if frame.Raise then
        pcall(frame.Raise, frame)
    end
    return frame
end

function UI:ShowViewerWindow(titleText, text)
    if self.viewer then
        if self.viewer.title then self.viewer.title:SetText(titleText or "") end
        if self.viewer.edit then self.viewer.edit:SetText(text or "") end
        self.viewer:Show()
        return true
    end
    local frame = self:CreatePopupWindow({
        name = "WarbandMateViewer",
        title = titleText or "",
        width = 720,
        height = 520,
    })
    local holder = CreateFrame("Frame", nil, frame)
    holder:SetPoint("TOPLEFT", 18, -44)
    holder:SetPoint("BOTTOMRIGHT", -24, 18)
    local scroll = CreateFrame("ScrollFrame", "WarbandMateViewerScroll", holder)
    scroll:SetPoint("TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", -10, 0)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    if edit.SetFontObject then
        edit:SetFontObject(self.Style.fonts.edit)
    end
    local textColor = self:GetColor("text")
    edit:SetTextColor(textColor[1], textColor[2], textColor[3])
    edit:SetTextInsets(6, 6, 6, 6)
    edit:SetMaxLetters(0)
    edit:SetWidth(640)
    edit:SetHeight(420)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(edit)
    AttachSlimScrollBar(scroll, holder, { rightOffset = 4, topOffset = 2, bottomOffset = 2 })
    frame.edit = edit
    frame.scroll = scroll
    self.viewer = frame
    edit:SetText(text or "")
    frame:Show()
    return true
end

function UI:ShowCopyDialog(text)
    return self:ShowViewerWindow(ns.T("Copy Text (Ctrl+C)", "复制文本（Ctrl+C）"), tostring(text or ""))
end

function UI:CopyText(text)
    return self:ShowCopyDialog(text)
end

function UI:CreateCloseButton(parent, opts)
    opts = opts or {}
    local button = self:CreateButton(parent, {
        text = opts.text or "×",
        variant = "link",
        width = 22,
        height = 20,
        x = opts.x,
        y = opts.y,
    })
    return button
end

-- Error log viewer integration
ns.ErrorLog.ShowWindow = function(err)
    if ns.UI and ns.UI.ShowViewerWindow then
        return ns.UI:ShowViewerWindow(ns.T("WarbandMate Errors", "WarbandMate 错误日志"), err:GetText())
    end
    ns:Print(err:GetText())
    return true
end
