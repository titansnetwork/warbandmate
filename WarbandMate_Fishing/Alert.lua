local addonName, ns = ...
local L = ns.L

local Alert = {}
ns.Alert = Alert
ns:RegisterModule("Alert", Alert)

local SOUND_FILE = "Interface\\AddOns\\WarbandMate_Fishing\\sounds\\catch.mp3"
local ALERT_DURATION = 0.95
local FLASH_DURATION = 0.42
local ALERT_MIN_INTERVAL = 0.6
local BASE_Y = 110

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

Alert.frame = nil
Alert.flash = nil
Alert.lastPlayed = 0

local function GetFishingIcon()
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, texture = pcall(C_Spell.GetSpellTexture, 7620)
        if ok and texture then
            return texture
        end
    end
    return 134400
end

local function FormatBinding(key)
    if not key then
        return nil
    end
    if key == "BUTTON1" then
        return L.WM_FISH_ALERT_MOUSE_LEFT
    elseif key == "BUTTON2" then
        return L.WM_FISH_ALERT_MOUSE_RIGHT
    elseif key == "BUTTON3" then
        return L.WM_FISH_ALERT_MOUSE_MIDDLE
    end
    local ok, text = pcall(GetBindingText, key, "KEY_", true)
    if ok and type(text) == "string" and text ~= "" then
        return text
    end
    return key
end

local function GetCastHint()
    local key = GetBindingKey("WARBANDMATE_FISHING_CAST")
    local text = FormatBinding(key)
    if text then
        return string.format(L.WM_FISH_ALERT_KEY_HINT, text)
    end
    return L.WM_FISH_ALERT_HINT
end

function Alert:CreateAlertFrame()
    if self.frame then
        return self.frame
    end

    local frame = CreateFrame("Frame", "FishingMateBiteAlert", UIParent, "BackdropTemplate")
    frame:SetSize(300, 140)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, BASE_Y)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(100)
    frame:EnableMouse(false)
    frame:SetBackdrop(BACKDROP)
    frame:Hide()

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(64, 64)
    icon:SetPoint("CENTER", 0, 30)
    icon:SetTexture(GetFishingIcon())
    frame.icon = icon

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOP", icon, "BOTTOM", 0, -2)
    title:SetText(L.WM_FISH_ALERT_CATCH)
    title:SetTextColor(0.3, 1.0, 0.65)
    title:SetShadowColor(0, 0, 0, 1)
    title:SetShadowOffset(2, -2)
    frame.title = title

    local hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOP", title, "BOTTOM", 0, -2)
    hint:SetText(L.WM_FISH_ALERT_HINT)
    frame.hint = hint

    frame:SetScript("OnUpdate", function(self, elapsed)
        local t = (self.elapsed or 0) + elapsed
        self.elapsed = t

        local alpha
        if t < 0.08 then
            alpha = t / 0.08
        elseif t < 0.55 then
            alpha = 1
        elseif t < ALERT_DURATION then
            alpha = 1 - (t - 0.55) / (ALERT_DURATION - 0.55)
        else
            self:SetAlpha(0)
            self:Hide()
            self.elapsed = nil
            self:SetScale(1)
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", 0, BASE_Y)
            return
        end
        self:SetAlpha(alpha)

        local scale = 1
        if t < 0.12 then
            scale = 0.8 + 0.3 * (t / 0.12)
        elseif t < 0.22 then
            scale = 1.1 - 0.1 * ((t - 0.12) / 0.1)
        end
        self:SetScale(scale)

        local x, y = 0, 0
        if ns.settings.alertShake and t < 0.45 then
            local amplitude = 10 * (1 - t / 0.45) * (self.shakeScale or 1)
            x = math.sin(t * 75) * amplitude
            y = math.cos(t * 95) * amplitude * 0.5
        end
        self:SetPoint("CENTER", UIParent, "CENTER", x, BASE_Y + y)
    end)

    self.frame = frame
    return frame
end

function Alert:CreateFlash()
    if self.flash then
        return self.flash
    end

    local flash = CreateFrame("Frame", "FishingMateBiteFlash", UIParent)
    flash:SetAllPoints(UIParent)
    flash:SetFrameStrata("FULLSCREEN")
    flash:EnableMouse(false)
    flash:Hide()

    local texture = flash:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(0.2, 1.0, 0.6, 0.1)
    flash.texture = texture

    flash:SetScript("OnUpdate", function(self, elapsed)
        local t = (self.elapsed or 0) + elapsed
        self.elapsed = t

        local alpha
        if t < 0.05 then
            alpha = t / 0.05
        elseif t < FLASH_DURATION then
            alpha = 1 - (t - 0.05) / (FLASH_DURATION - 0.05)
        else
            self:SetAlpha(0)
            self:Hide()
            self.elapsed = nil
            return
        end
        self:SetAlpha(alpha)
    end)

    self.flash = flash
    return flash
end

function Alert:ShowVisual()
    local frame = self:CreateAlertFrame()
    frame.hint:SetText(GetCastHint())
    frame.elapsed = 0
    frame:SetAlpha(0)
    frame:SetScale(1)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, BASE_Y)
    frame.shakeScale = 1
    local ok, value = pcall(GetCVar, "ShakeStrengthUI")
    if ok and tonumber(value) then
        frame.shakeScale = math.max(0, tonumber(value))
    end
    frame:Show()

    if ns.settings.alertFlash then
        local flash = self:CreateFlash()
        flash.elapsed = 0
        flash:SetAlpha(0)
        flash:Show()
    end
end

function Alert:Play(force)
    if not force and not ns.settings.enabled then
        return
    end

    local settings = ns.settings
    if not (settings.alertSound or settings.alertFlash or settings.alertShake or settings.alertVibrate) then
        return
    end

    local now = GetTime()
    if not force and now - self.lastPlayed < ALERT_MIN_INTERVAL then
        return
    end
    self.lastPlayed = now

    if settings.alertSound then
        pcall(PlaySoundFile, SOUND_FILE, "Master")
    end

    if settings.alertVibrate and C_GamePad and C_GamePad.SetVibration then
        pcall(C_GamePad.SetVibration, "Low", 0.7)
    end

    if settings.alertFlash or settings.alertShake then
        self:ShowVisual()
    end
end

function Alert:Catch()
    self:Play(false)
end

function Alert:Preview()
    local settings = ns.settings
    if not (settings.alertSound or settings.alertFlash or settings.alertShake or settings.alertVibrate) then
        ns:Print(L.WM_FISH_ALERT_MSG_NONE)
        return
    end
    self.lastPlayed = 0
    self:Play(true)
end
