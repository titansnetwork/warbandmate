local _, ns = ...

local UI = WarbandMateAPI and WarbandMateAPI:GetUI() or ns.UI
local Dungeon = ns.Dungeon
local BossAvatar = {}
ns.BossAvatar = BossAvatar

local DEFAULT_ICON = UI and type(UI.GetStyleIcon) == "function"
    and UI:GetStyleIcon("official.defaultBossPortrait") or nil
if not DEFAULT_ICON then
    DEFAULT_ICON = { kind = "texture", path = "" }
end
local WHITE = UI and type(UI.GetStyleTexture) == "function"
    and UI:GetStyleTexture("official.white") or nil
local CIRCLE_MASK = UI and UI.Style and UI.Style.artwork
    and UI.Style.artwork.circleMask or nil
local KILL_ALPHA = 0.42
local KILL_ALPHA_ACTIVE = 0.64

BossAvatar.DEFAULT_ICON = DEFAULT_ICON

local function ShowTexture(texture, shown)
    if not texture then
        return
    end
    if type(texture.SetShown) == "function" then
        pcall(texture.SetShown, texture, shown and true or false)
    elseif shown and type(texture.Show) == "function" then
        pcall(texture.Show, texture)
    elseif not shown and type(texture.Hide) == "function" then
        pcall(texture.Hide, texture)
    end
end

local function ResolveStyleColor(name, fallback)
    if UI and type(UI.GetColor) == "function" then
        local ok, color = pcall(UI.GetColor, UI, name)
        if ok and type(color) == "table" and color[1] then
            return color
        end
    end
    return fallback or { 0.8, 0.8, 0.8, 1 }
end

local function SetTextureToken(texture, color)
    if not texture then
        return
    end
    if UI and type(UI.SetTextureColor) == "function" then
        local ok = pcall(UI.SetTextureColor, UI, texture, color)
        if ok then
            return
        end
    end
    local c = type(color) == "table" and color or ResolveStyleColor(color, nil)
    if type(texture.SetVertexColor) == "function" then
        pcall(texture.SetVertexColor, texture, c[1], c[2], c[3], c[4] or 1)
    elseif type(texture.SetColorTexture) == "function" then
        pcall(texture.SetColorTexture, texture, c[1], c[2], c[3], c[4] or 1)
    end
end

function BossAvatar.GetBossIconSpec(boss)
    local media = nil
    if type(boss) == "table" and Dungeon and type(Dungeon.GetBossMedia) == "function" then
        local ok, value = pcall(Dungeon.GetBossMedia, Dungeon, boss)
        if ok then
            media = value
        end
    end
    local icon = media and media.icon or nil
    if type(icon) == "number" and icon > 0 then
        return { kind = "texture", path = icon }
    elseif type(icon) == "string" and icon ~= "" then
        return { kind = "texture", path = icon }
    end
    return { kind = DEFAULT_ICON.kind, path = DEFAULT_ICON.path }
end

-- Shared circular boss portrait used by catalog rows, route map pins, the
-- detail boss list and the current target panel. Layer stack:
--   outer ring (size) -> dark plate (size-2) -> circular portrait (size-4)
--   -> optional kill slash overlay. Kill state is encoded by desaturating and
-- dimming the portrait, a dark red plate, a muted red rim and a crisp red slash,
-- never by color alone; hover/selection rings brighten without changing state.
function BossAvatar.Create(parent, opts)
    opts = opts or {}
    parent = parent or UIParent
    local size = math.max(16, math.floor(tonumber(opts.size) or 34))
    local plateSize = math.max(12, size - 2)
    local iconSize = math.max(10, size - 4)
    local avatar = UI:CreatePanel(parent, {
        variant = "transparent",
        plain = true,
        name = opts.name,
        width = size,
        height = size,
        point = opts.point,
        relativeTo = opts.relativeTo or parent,
        relativePoint = opts.relativePoint,
        x = opts.x,
        y = opts.y,
    })
    avatar:SetSize(size, size)
    if type(avatar.SetPoint) == "function" then
        if opts.point then
            pcall(avatar.SetPoint, avatar, opts.point, opts.relativeTo or parent,
                opts.relativePoint or opts.point, opts.x or 0, opts.y or 0)
        elseif opts.x == nil and opts.y == nil then
            pcall(avatar.SetPoint, avatar, "CENTER", parent, "CENTER", 0, 0)
        end
    end
    if avatar.EnableMouse and not opts.mouse then
        pcall(avatar.EnableMouse, avatar, false)
    end

    local ring = UI:CreateTextureRegion(avatar, nil, "BACKGROUND", nil, 1)
    ring:SetSize(size, size)
    ring:SetPoint("CENTER", avatar, "CENTER", 0, 0)
    ring:SetTexture(WHITE)
    local ringMask = UI and type(UI.ApplyTextureMask) == "function"
        and UI:ApplyTextureMask(avatar, ring, CIRCLE_MASK) or nil

    local background = UI:CreateTextureRegion(avatar, nil, "BACKGROUND", nil, 2)
    background:SetSize(plateSize, plateSize)
    background:SetPoint("CENTER", avatar, "CENTER", 0, 0)
    background:SetTexture(WHITE)
    local backgroundMask = UI and type(UI.ApplyTextureMask) == "function"
        and UI:ApplyTextureMask(avatar, background, CIRCLE_MASK,
            { sharedMask = ringMask }) or nil

    local iconTexture = UI:CreateTextureRegion(avatar, nil, "ARTWORK", nil, 3)
    iconTexture:SetSize(iconSize, iconSize)
    iconTexture:SetPoint("CENTER", avatar, "CENTER", 0, 0)
    iconTexture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local iconMask = UI and type(UI.ApplyTextureMask) == "function"
        and UI:ApplyTextureMask(avatar, iconTexture, CIRCLE_MASK,
            { sharedMask = ringMask }) or nil

    local killSlash = UI:CreateTextureRegion(avatar, nil, "OVERLAY", nil, 4)
    local slashWidth = math.max(2, math.floor(size * 0.07 + 0.5))
    local slashLength = math.max(12, math.floor(iconSize * 0.86 + 0.5))
    killSlash:SetSize(slashWidth, slashLength)
    killSlash:SetPoint("CENTER", avatar, "CENTER", 0, 0)
    if type(killSlash.SetRotation) == "function" then
        pcall(killSlash.SetRotation, killSlash, -0.78)
    end
    ShowTexture(killSlash, false)

    avatar:SetSize(size, size)
    avatar.ring = ring
    avatar.ringMask = ringMask
    avatar.background = background
    avatar.backgroundMask = backgroundMask
    avatar.iconTexture = iconTexture
    avatar.iconMask = iconMask
    avatar.killMark = killSlash
    avatar.killSlash = killSlash
    avatar.size = size
    avatar.iconSize = iconSize
    avatar._iconSpec = nil
    avatar._killed = false
    avatar._selected = false
    avatar._hovered = false

    function avatar:ApplyVisual()
        local killed = self._killed == true
        local selected = self._selected == true
        local hovered = self._hovered == true
        local active = selected or hovered
        local border = ResolveStyleColor("border", { 0.78, 0.72, 0.62, 0.18 })
        local borderStrong = ResolveStyleColor("borderStrong", { 0.88, 0.80, 0.66, 0.36 })
        local borderFocus = ResolveStyleColor("borderFocus", { 0.94, 0.74, 0.36, 0.92 })
        local bad = ResolveStyleColor("bad", { 0.95, 0.42, 0.42, 1 })
        local ringColor
        if selected then
            ringColor = borderFocus
        elseif hovered then
            ringColor = killed and { bad[1], bad[2], bad[3], 0.86 } or borderStrong
        elseif killed then
            ringColor = { bad[1], bad[2], bad[3], 0.55 }
        else
            ringColor = border
        end
        SetTextureToken(self.ring, ringColor)
        SetTextureToken(self.background, killed and "surfaceDangerPressed" or "surfaceInset")
        local VisualState = UI and UI.VisualState
        if VisualState and type(VisualState.SetDesaturated) == "function" then
            VisualState.SetDesaturated(self.iconTexture, killed)
        end
        if type(self.iconTexture.SetAlpha) == "function" then
            local alpha = killed and (active and KILL_ALPHA_ACTIVE or KILL_ALPHA) or 1
            pcall(self.iconTexture.SetAlpha, self.iconTexture, alpha)
        end
        ShowTexture(self.killMark, killed)
        if killed and self.killMark then
            if type(self.killMark.SetColorTexture) == "function" then
                pcall(self.killMark.SetColorTexture, self.killMark,
                    bad[1], bad[2], bad[3], active and 1 or 0.92)
            else
                SetTextureToken(self.killMark, bad)
            end
        end
        return self
    end

    function avatar:SetIcon(spec)
        local target = spec or self._iconSpec or DEFAULT_ICON
        local applied, normalized = false, nil
        if UI and type(UI.SetIconTexture) == "function" then
            applied, normalized = UI:SetIconTexture(self.iconTexture, target, {
                crop = true,
                clear = false,
            })
            if not applied and target ~= DEFAULT_ICON then
                applied, normalized = UI:SetIconTexture(self.iconTexture, DEFAULT_ICON, {
                    crop = true,
                    clear = false,
                })
            end
        end
        if applied then
            self._iconSpec = normalized or target
            ShowTexture(self.iconTexture, true)
        else
            self._iconSpec = nil
            ShowTexture(self.iconTexture, false)
        end
        return applied
    end

    function avatar:GetIconSpec()
        return self._iconSpec
    end

    function avatar:SetKilled(killed)
        self._killed = killed == true
        self:ApplyVisual()
        return self
    end

    function avatar:SetSelected(selected)
        self._selected = selected == true
        self:ApplyVisual()
        return self
    end

    function avatar:SetHovered(hovered)
        self._hovered = hovered == true
        self:ApplyVisual()
        return self
    end

    function avatar:SetState(state)
        state = state or {}
        self._killed = state.killed == true
        self._selected = state.selected == true
        self._hovered = state.hovered == true
        self:ApplyVisual()
        return self
    end

    function avatar:IsKilled()
        return self._killed == true
    end

    function avatar:IsSelected()
        return self._selected == true
    end

    if opts.icon ~= nil then
        avatar:SetIcon(opts.icon)
    else
        avatar:SetIcon(DEFAULT_ICON)
    end
    avatar:SetState({
        killed = opts.killed == true,
        selected = opts.selected == true,
        hovered = opts.hovered == true,
    })
    return avatar
end

return BossAvatar
