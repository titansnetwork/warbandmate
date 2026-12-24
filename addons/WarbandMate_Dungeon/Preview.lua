local addonName, ns = ...

local L = ns.L
local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI

local Preview = {}
ns.Preview = Preview

local SETTING_KEY = "collection.lootPreview"
local PANEL_WIDTH = 242
local PANEL_HEIGHT = 320
local MODEL_SIZE = 218
local SHOW_DELAY = 0.12
local LOAD_TIMEOUT = 4

Preview.SETTING_KEY = SETTING_KEY

local SLOT_INFO = {
    INVTYPE_HEAD = { label = "WM_DG_SLOT_HEAD", preview = true },
    INVTYPE_SHOULDER = { label = "WM_DG_SLOT_SHOULDER", preview = true },
    INVTYPE_CHEST = { label = "WM_DG_SLOT_CHEST", preview = true },
    INVTYPE_ROBE = { label = "WM_DG_SLOT_CHEST", preview = true },
    INVTYPE_WAIST = { label = "WM_DG_SLOT_WAIST", preview = true },
    INVTYPE_LEGS = { label = "WM_DG_SLOT_LEGS", preview = true },
    INVTYPE_FEET = { label = "WM_DG_SLOT_FEET", preview = true },
    INVTYPE_WRIST = { label = "WM_DG_SLOT_WRIST", preview = true },
    INVTYPE_HAND = { label = "WM_DG_SLOT_HAND", preview = true },
    INVTYPE_CLOAK = { label = "WM_DG_SLOT_CLOAK", preview = true },
    INVTYPE_TABARD = { label = "WM_DG_SLOT_TABARD", preview = true },
    INVTYPE_BODY = { label = "WM_DG_SLOT_SHIRT", preview = true },
    INVTYPE_WEAPON = { label = "WM_DG_SLOT_MAINHAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_WEAPONMAINHAND = { label = "WM_DG_SLOT_MAINHAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_2HWEAPON = { label = "WM_DG_SLOT_TWO_HAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_RANGED = { label = "WM_DG_SLOT_MAINHAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_RANGEDRIGHT = { label = "WM_DG_SLOT_MAINHAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_THROWN = { label = "WM_DG_SLOT_MAINHAND", hand = "MAINHANDSLOT", preview = true },
    INVTYPE_WEAPONOFFHAND = { label = "WM_DG_SLOT_OFFHAND", hand = "SECONDARYHANDSLOT", preview = true },
    INVTYPE_SHIELD = { label = "WM_DG_SLOT_SHIELD", hand = "SECONDARYHANDSLOT", preview = true },
    INVTYPE_HOLDABLE = { label = "WM_DG_SLOT_OFFHAND_ITEM", hand = "SECONDARYHANDSLOT", preview = true },
    INVTYPE_NECK = { label = "WM_DG_SLOT_NECK", preview = false },
    INVTYPE_FINGER = { label = "WM_DG_SLOT_RING", preview = false },
    INVTYPE_TRINKET = { label = "WM_DG_SLOT_TRINKET", preview = false },
}

local boundControllers = setmetatable({}, { __mode = "k" })
local providers = setmetatable({}, { __mode = "k" })

local function SetText(label, text)
    if label and type(label.SetText) == "function" then
        pcall(label.SetText, label, tostring(text or ""))
    end
end

local function SetShown(frame, shown)
    if not frame then
        return
    end
    if type(frame.SetShown) == "function" then
        pcall(frame.SetShown, frame, shown and true or false)
    elseif shown and type(frame.Show) == "function" then
        pcall(frame.Show, frame)
    elseif not shown and type(frame.Hide) == "function" then
        pcall(frame.Hide, frame)
    end
end

local function StyleText(label, kind)
    if UI and type(UI.StyleText) == "function" then
        pcall(UI.StyleText, UI, label, kind)
    end
end

local function SafeCall(obj, method, ...)
    if not obj or type(obj[method]) ~= "function" then
        return false, nil
    end
    return pcall(obj[method], obj, ...)
end

local function IsControlDown()
    local fn = rawget(_G, "IsControlKeyDown")
    if type(fn) ~= "function" then
        return false
    end
    local ok, down = pcall(fn)
    return ok and down == true
end

local function KindText(kind)
    if kind == "mount" then
        return L.WM_DG_KIND_MOUNT
    elseif kind == "pet" then
        return L.WM_DG_KIND_PET
    elseif kind == "toy" then
        return L.WM_DG_KIND_TOY
    elseif kind == "transmog" then
        return L.WM_DG_KIND_TRANSMOG
    elseif kind == "equipment" then
        return L.WM_DG_KIND_EQUIPMENT or L.WM_DG_KIND_ITEM
    end
    return L.WM_DG_KIND_ITEM
end

local function SlotForEquip(equipLoc)
    if type(equipLoc) ~= "string" or equipLoc == "" then
        return nil
    end
    return SLOT_INFO[equipLoc]
end

local function IsNonEquipmentKind(kind)
    return kind == "mount" or kind == "pet" or kind == "toy"
end

local function MetaText(info)
    if IsNonEquipmentKind(info.kind) then
        return KindText(info.kind)
    end
    local slot = SlotForEquip(info.equipLoc)
    if slot then
        return L[slot.label]
    end
    local dungeon = ns.Dungeon
    if dungeon and type(dungeon.GetItemTypeText) == "function" then
        return dungeon:GetItemTypeText(info)
    end
    return KindText(info.kind)
end

function Preview.IsEnabled(module)
    local api = rawget(_G, "WarbandMateAPI")
    local collection = api and type(api.GetModule) == "function"
        and api:GetModule("collection") or nil
    local collectionValues = collection and collection.settings and collection.settings.values
    if type(collectionValues) == "table" and collectionValues[SETTING_KEY] ~= nil then
        return collectionValues[SETTING_KEY] and true or false
    end
    return true
end

function Preview.GetHandSlot(equipLoc)
    local slot = SlotForEquip(equipLoc)
    return slot and slot.hand or nil
end

local function PositionPanel(panel)
    if not panel or type(panel.SetPoint) ~= "function" then
        return
    end
    if type(panel.ClearAllPoints) == "function" then
        pcall(panel.ClearAllPoints, panel)
    end
    local frame = UI and UI.frame
    local screenW = UIParent and type(UIParent.GetWidth) == "function"
        and tonumber(UIParent:GetWidth()) or nil
    local screenH = UIParent and type(UIParent.GetHeight) == "function"
        and tonumber(UIParent:GetHeight()) or nil
    local left, right, top
    if frame then
        if type(frame.GetLeft) == "function" then
            local ok, value = pcall(frame.GetLeft, frame)
            if ok then left = tonumber(value) end
        end
        if type(frame.GetRight) == "function" then
            local ok, value = pcall(frame.GetRight, frame)
            if ok then right = tonumber(value) end
        end
        if type(frame.GetTop) == "function" then
            local ok, value = pcall(frame.GetTop, frame)
            if ok then top = tonumber(value) end
        end
    end
    if left and right and top and screenW and screenH and screenW > 0 and screenH > 0 then
        local x = left - PANEL_WIDTH - 12
        if x < 8 then
            x = right + 12
        end
        if x + PANEL_WIDTH > screenW - 8 then
            x = screenW - PANEL_WIDTH - 8
        end
        if x < 8 then
            x = 8
        end
        local bottom = top - 130 - PANEL_HEIGHT
        if bottom < 24 then
            bottom = 24
        end
        if bottom + PANEL_HEIGHT > screenH - 24 then
            bottom = screenH - PANEL_HEIGHT - 24
        end
        if bottom < 8 then
            bottom = 8
        end
        pcall(panel.SetPoint, panel, "BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, bottom)
    else
        local anchor = frame or UIParent
        pcall(panel.SetPoint, panel, "TOPRIGHT", anchor, "TOPLEFT", -12, -130)
    end
end

local Controller = {}
Controller.__index = Controller

function Controller:IsEnabled()
    return Preview.IsEnabled(self.module)
end

function Controller:SetStatus(text, kind)
    SetText(self.statusLabel, text or "")
    StyleText(self.statusLabel, kind or "muted")
end

function Controller:PositionPanel()
    PositionPanel(self.panel)
end

function Controller:EnsureBaseModel(force)
    local model = self.model
    if not model then
        return false
    end
    if self.baseReady and not force and not self.baseDirty then
        if type(model.RefreshUnit) == "function" then
            pcall(model.RefreshUnit, model)
        end
        return true
    end
    if type(UnitExists) == "function" then
        local okExists, exists = pcall(UnitExists, "player")
        if okExists and exists == false then
            return false
        end
    end
    local ok, result = pcall(model.SetUnit, model, "player")
    if not ok or result == false then
        ok, result = pcall(model.SetUnit, model, "player", false, true)
    end
    if not ok or result == false then
        return false
    end
    self.baseReady = true
    self.baseDirty = false
    SafeCall(model, "SetAutoDress", true)
    SafeCall(model, "SetUseTransmogSkin", true)
    SafeCall(model, "SetUseTransmogChoices", true)
    SafeCall(model, "SetObeyHideInTransmogFlag", true)
    SafeCall(model, "SetSheathed", false)
    return true
end

function Controller:ClearCurrent()
    self.pendingToken = nil
    self.loadToken = nil
    self.currentItemID = nil
    self.currentInfo = nil
    self.currentState = nil
    if self.panel and self.panel:IsShown() then
        self.panel:Hide()
    end
    if self.model and self.baseReady then
        SafeCall(self.model, "Dress")
    end
end

function Controller:Cancel()
    self.hoverOwner = nil
    self:ClearCurrent()
end

function Controller:Hide()
    self:Cancel()
end

function Controller:ShowPanel()
    if not self.panel:IsShown() then
        self:PositionPanel()
        self.panel:Show()
    else
        self:PositionPanel()
    end
end

function Controller:SetLoadingTimeout(itemID)
    local token = {}
    self.loadToken = token
    if C_Timer and type(C_Timer.After) == "function" then
        C_Timer.After(LOAD_TIMEOUT, function()
            if self.loadToken == token and self.currentItemID == itemID
                and self.currentState == "loading" then
                self.currentState = "failed"
                self:SetStatus(L.WM_DG_PREVIEW_FAILED, "warn")
            end
        end)
    end
end

function Controller:ShowItem(info)
    if not self:IsEnabled() or type(info) ~= "table" then
        self:ClearCurrent()
        return
    end
    local itemID = tonumber(info.itemID)
    if not itemID or itemID <= 0 then
        self:ClearCurrent()
        return
    end
    if self.currentItemID == itemID and self.panel:IsShown() then
        return
    end
    self.loadToken = nil
    self.currentItemID = itemID
    self.currentInfo = info
    self.currentState = "shown"

    self.icon:SetIcon(info.icon)
    self.icon:SetItemQuality(info.quality)
    SetText(self.nameLabel, info.name or "")
    SetText(self.metaLabel, MetaText(info))

    local slot = nil
    if not IsNonEquipmentKind(info.kind) then
        local candidate = SlotForEquip(info.equipLoc)
        if candidate and candidate.preview then
            slot = candidate
        end
    end

    if not slot then
        local equipSlot = SlotForEquip(info.equipLoc)
        local statusText
        if not IsNonEquipmentKind(info.kind) and equipSlot and not equipSlot.preview then
            statusText = L.WM_DG_PREVIEW_NO_VISIBLE
        else
            statusText = L.WM_DG_PREVIEW_NO_WEARABLE
        end
        self.currentState = "no-preview"
        if self:EnsureBaseModel(false) then
            SafeCall(self.model, "Dress")
        end
        self:SetStatus(statusText, "muted")
        self:ShowPanel()
        return
    end

    if not self:EnsureBaseModel(false) then
        self.currentState = "no-model"
        self:SetStatus(L.WM_DG_PREVIEW_NO_MODEL, "warn")
        self:ShowPanel()
        return
    end
    SafeCall(self.model, "Dress")
    local source = info.transmogSourceID
    if type(source) ~= "number" or source <= 0 then
        source = "item:" .. tostring(itemID)
    end
    local ok, result = SafeCall(self.model, "TryOn", source, slot.hand)
    if not ok then
        self.currentState = "failed"
        self:SetStatus(L.WM_DG_PREVIEW_FAILED, "warn")
        self:ShowPanel()
        return
    end
    local reason = tonumber(result)
    if result == nil or reason == 0 then
        self.currentState = "ready"
        self:SetStatus(string.format(L.WM_DG_PREVIEW_TRYON_FMT, L[slot.label]), "good")
    elseif reason == 3 then
        self.currentState = "loading"
        self:SetStatus(L.WM_DG_PREVIEW_LOADING, "muted")
        if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
            pcall(C_Item.RequestLoadItemDataByID, itemID)
        end
        self:SetLoadingTimeout(itemID)
    elseif reason == 2 then
        self.currentState = "unsupported"
        self:SetStatus(L.WM_DG_PREVIEW_NO_WEARABLE, "warn")
    else
        self.currentState = "failed"
        self:SetStatus(L.WM_DG_PREVIEW_FAILED, "warn")
    end
    self:ShowPanel()
end

function Controller:OnItemDataArrived(itemID, success)
    if self.currentItemID ~= itemID or self.currentState ~= "loading" then
        return
    end
    if success == false then
        self.loadToken = nil
        self.currentState = "failed"
        self:SetStatus(L.WM_DG_PREVIEW_FAILED, "warn")
        return
    end
    local info = self.currentInfo
    if not info then
        return
    end
    self.currentItemID = nil
    self.currentState = nil
    self:ShowItem(info)
end

function Controller:RefreshRow(frame)
    if self.hoverOwner ~= frame or not self:IsEnabled() then
        return
    end
    local provider = providers[frame]
    if not provider then
        return
    end
    local ok, info = pcall(provider)
    if not ok or type(info) ~= "table" then
        self:ClearCurrent()
        return
    end
    if self.panel:IsShown() then
        self:ShowItem(info)
    end
end

function Controller:Refresh()
    if not self:IsEnabled() then
        self:Cancel()
        return
    end
    if self.hoverOwner then
        self:RefreshRow(self.hoverOwner)
    end
end

function Controller:ToggleFromOwner(owner, info)
    if not self:IsEnabled() or type(info) ~= "table" then
        if self.hoverOwner == owner then
            self:Cancel()
        end
        return
    end
    local itemID = tonumber(info.itemID)
    if not itemID or itemID <= 0 then
        if self.hoverOwner == owner then
            self:Cancel()
        end
        return
    end
    if self.hoverOwner == owner and self.panel:IsShown()
        and self.currentItemID == itemID then
        self:Cancel()
        return
    end
    self.hoverOwner = owner
    self:ShowItem(info)
end

function Controller:BindTrigger(frame, provider)
    if not frame or type(frame.HookScript) ~= "function" or type(provider) ~= "function" then
        return
    end
    if boundControllers[frame] == self then
        return
    end
    boundControllers[frame] = self
    providers[frame] = provider
    frame:HookScript("OnMouseUp", function(widget, button)
        if button and button ~= "LeftButton" then
            return
        end
        if not IsControlDown() then
            return
        end
        if not self:IsEnabled() then
            if self.hoverOwner == widget then
                self:Cancel()
            end
            return
        end
        local activeProvider = providers[widget]
        if type(activeProvider) ~= "function" then
            return
        end
        local ok, info = pcall(activeProvider)
        if not ok or type(info) ~= "table" then
            if self.hoverOwner == widget then
                self:Cancel()
            end
            return
        end
        self:ToggleFromOwner(widget, info)
    end)
    frame:HookScript("OnHide", function(widget)
        if self.hoverOwner == widget then
            self:Cancel()
        end
    end)
end

Controller.BindHover = Controller.BindTrigger

function Preview.Create(page, ctx, opts)
    opts = opts or {}
    local self = setmetatable({
        page = page,
        ctx = ctx,
        module = ctx and ctx.module or nil,
        pendingToken = nil,
        loadToken = nil,
        hoverOwner = nil,
        currentItemID = nil,
        currentInfo = nil,
        currentState = nil,
        baseReady = false,
        baseDirty = true,
    }, Controller)

    local parent = (UI and UI.frame) or UIParent
    local panel = UI:CreatePanel(parent, {
        variant = "panel",
        width = PANEL_WIDTH,
        height = PANEL_HEIGHT,
    })
    if panel.SetFrameStrata then
        pcall(panel.SetFrameStrata, panel, "DIALOG")
    end
    if panel.SetFrameLevel then
        pcall(panel.SetFrameLevel, panel, 100)
    end
    if panel.SetToplevel then
        pcall(panel.SetToplevel, panel, true)
    end
    if panel.EnableMouse then
        pcall(panel.EnableMouse, panel, false)
    end
    self.panel = panel
    PositionPanel(panel)

    self.icon = UI:CreateItemIcon(panel, {
        size = 44,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 12,
        y = -12,
    })
    self.nameLabel = UI:CreateLabel(panel, {
        kind = "value",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 64,
        y = -11,
        width = 166,
        wrap = false,
    })
    self.metaLabel = UI:CreateLabel(panel, {
        kind = "muted",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 64,
        y = -30,
        width = 166,
        wrap = false,
    })
    self.modelBg = UI:CreatePanel(panel, {
        variant = "inset",
        width = MODEL_SIZE,
        height = MODEL_SIZE,
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 12,
        y = -62,
    })
    if self.modelBg and self.modelBg.EnableMouse then
        pcall(self.modelBg.EnableMouse, self.modelBg, false)
    end
    if self.modelBg and self.modelBg.SetFrameLevel then
        pcall(self.modelBg.SetFrameLevel, self.modelBg, 101)
    end
    if self.modelBg and self.modelBg.SetFrameStrata then
        pcall(self.modelBg.SetFrameStrata, self.modelBg, "DIALOG")
    end
    local model
    if type(UI.CreateDressUpModel) == "function" then
        model = UI:CreateDressUpModel(panel, {
            width = MODEL_SIZE,
            height = MODEL_SIZE,
            point = "TOPLEFT",
            relativePoint = "TOPLEFT",
            x = 12,
            y = -62,
            mouse = false,
        })
    end
    if model then
        self.model = model
        if model.SetFrameStrata then
            pcall(model.SetFrameStrata, model, "DIALOG")
        end
        if model.SetFrameLevel then
            pcall(model.SetFrameLevel, model, 102)
        end
        SafeCall(model, "SetAutoDress", true)
        SafeCall(model, "SetUseTransmogSkin", true)
        SafeCall(model, "SetUseTransmogChoices", true)
        SafeCall(model, "SetObeyHideInTransmogFlag", true)
        SafeCall(model, "SetSheathed", false)
        SafeCall(model, "SetRotation", 0)
        SafeCall(model, "SetKeepModelOnHide", true)
    end
    self.statusLabel = UI:CreateLabel(panel, {
        kind = "muted",
        text = "",
        point = "TOPLEFT",
        relativePoint = "TOPLEFT",
        x = 12,
        y = -292,
        width = 218,
        align = "center",
        wrap = false,
    })
    SetShown(panel, false)

    local eventFrame = UI:CreatePanel(page or parent, {
        variant = "transparent",
        width = 1,
        height = 1,
    })
    self.eventFrame = eventFrame
    if type(eventFrame.RegisterEvent) == "function" then
        for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED",
            "PLAYER_ENTERING_WORLD", "UNIT_MODEL_CHANGED" }) do
            pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
    end
    if type(eventFrame.SetScript) == "function" then
        eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
            if event == "GET_ITEM_INFO_RECEIVED" then
                local itemID = tonumber(arg1)
                if itemID and self.currentItemID == itemID then
                    self:OnItemDataArrived(itemID, arg2)
                end
            elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
                self.baseDirty = true
                if self.panel:IsShown() and self.hoverOwner then
                    self.currentItemID = nil
                    self.currentState = nil
                    self:RefreshRow(self.hoverOwner)
                end
            elseif event == "UNIT_MODEL_CHANGED" then
                if arg1 == nil or arg1 == "player" then
                    self.baseDirty = true
                end
            end
        end)
    end
    if page and type(page.HookScript) == "function" then
        page:HookScript("OnHide", function()
            self:Cancel()
        end)
    end
    return self
end

return Preview
