local addonName, ns = ...

local T = ns.T

local MIN_SCALE = 0.3
local MAX_SCALE = 2.5
local DEFAULT_SCALE_STEP = 0.1
local SCALE_EPSILON = 0.001

-- Weak-key per-frame state. Blizzard frames are never given custom fields.
local hookedFrames = setmetatable({}, { __mode = "k" })
local directDragHooked = setmetatable({}, { __mode = "k" })
local activeStates = setmetatable({}, { __mode = "k" })
local originalPoints = setmetatable({}, { __mode = "k" })
local originalScales = setmetatable({}, { __mode = "k" })
local contexts = setmetatable({}, { __mode = "k" })

-- Session-only layout storage (lost on /reload like BlizzMove "session").
local sessionPositions = {}
local sessionScales = {}

-- Curated list of common top-level Blizzard windows inspired by BlizzMove.
-- Group options let users scope movement to main panels, interaction windows
-- or bag frames.
local WINDOW_FRAMES = {
    -- Main panels
    { name = "CharacterFrame", group = "panels" },
    { name = "SpellBookFrame", group = "panels" },
    { name = "ProfessionsFrame", group = "panels" },
    { name = "ProfessionsBookFrame", group = "panels" },
    { name = "CollectionsJournal", group = "panels" },
    { name = "QuestLogFrame", group = "panels" },
    { name = "PVEFrame", group = "panels" },
    { name = "PVPFrame", group = "panels" },
    { name = "PVPParentFrame", group = "panels" },
    { name = "FriendsFrame", group = "panels" },
    { name = "CommunitiesFrame", group = "panels" },
    { name = "SettingsPanel", group = "panels" },
    { name = "GameMenuFrame", group = "panels" },
    { name = "AddonList", group = "panels" },
    { name = "HelpFrame", group = "panels" },
    { name = "ReadyCheckFrame", group = "panels" },
    { name = "QuickKeybindFrame", group = "panels" },
    { name = "TutorialFrame", group = "panels" },
    { name = "SplashFrame", group = "panels" },
    { name = "TalkingHeadFrame", group = "panels" },
    { name = "WorldMapFrame", group = "panels" },
    { name = "AchievementFrame", group = "panels" },
    { name = "EncounterJournal", group = "panels" },
    { name = "PlayerSpellsFrame", group = "panels" },
    { name = "PlayerTalentFrame", group = "panels" },
    { name = "GuildBankFrame", group = "panels" },
    { name = "MacroFrame", group = "panels" },
    { name = "InspectFrame", group = "panels" },
    { name = "AuctionHouseFrame", group = "panels" },
    { name = "CalendarFrame", group = "panels" },
    { name = "TimeManagerFrame", group = "panels" },
    { name = "ChatConfigFrame", group = "panels" },
    -- Interaction windows
    { name = "MerchantFrame", group = "dialogs" },
    { name = "MailFrame", group = "dialogs" },
    { name = "BankFrame", group = "dialogs" },
    { name = "TradeFrame", group = "dialogs" },
    { name = "GossipFrame", group = "dialogs" },
    { name = "QuestFrame", group = "dialogs" },
    { name = "QuestLogDetailFrame", group = "dialogs" },
    { name = "QuestLogPopupDetailFrame", group = "dialogs" },
    { name = "TaxiFrame", group = "dialogs" },
    { name = "DressUpFrame", group = "dialogs" },
    { name = "TabardFrame", group = "dialogs" },
    { name = "ModelPreviewFrame", group = "dialogs" },
    { name = "LootFrame", group = "dialogs" },
    { name = "ItemTextFrame", group = "dialogs" },
    { name = "PetitionFrame", group = "dialogs" },
    { name = "PetStableFrame", group = "dialogs" },
    { name = "StableFrame", group = "dialogs" },
    { name = "PVPBannerFrame", group = "dialogs" },
    { name = "GuildInviteFrame", group = "dialogs" },
    { name = "GuildRegistrarFrame", group = "dialogs" },
    { name = "WorldStateScoreFrame", group = "dialogs" },
    -- Bags
    { name = "ContainerFrameCombinedBags", group = "bags" },
    { name = "ContainerFrame1", group = "bags" },
    { name = "ContainerFrame2", group = "bags" },
    { name = "ContainerFrame3", group = "bags" },
    { name = "ContainerFrame4", group = "bags" },
    { name = "ContainerFrame5", group = "bags" },
    { name = "ContainerFrame6", group = "bags" },
    { name = "ContainerFrame7", group = "bags" },
    { name = "ContainerFrame8", group = "bags" },
    { name = "ContainerFrame9", group = "bags" },
    { name = "ContainerFrame10", group = "bags" },
    { name = "ContainerFrame11", group = "bags" },
    { name = "ContainerFrame12", group = "bags" },
    { name = "ContainerFrame13", group = "bags" },
}

local function IsFrameObject(value)
    if value == nil then
        return false
    end
    local kind = type(value)
    if kind ~= "table" and kind ~= "userdata" then
        return false
    end
    return type(value.SetPoint) == "function" or type(value.GetObjectType) == "function"
end

local function SafeNumber(value)
    if type(value) ~= "number" then
        return nil
    end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then
            return nil
        end
    end
    if value ~= value or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function Clamp(value, minValue, maxValue)
    value = SafeNumber(value)
    if not value then
        return minValue
    end
    if value < minValue then
        return minValue
    elseif value > maxValue then
        return maxValue
    end
    return value
end

local function InCombat()
    if type(InCombatLockdown) ~= "function" then
        return false
    end
    local ok, value = pcall(InCombatLockdown)
    return ok and value and true or false
end

local function IsProtected(frame)
    if not IsFrameObject(frame) or type(frame.IsProtected) ~= "function" then
        return false
    end
    local ok, value = pcall(frame.IsProtected, frame)
    return ok and value and true or false
end

local function IsKeyDown(globalName)
    local func = _G[globalName]
    if type(func) ~= "function" then
        return false
    end
    local ok, value = pcall(func)
    return ok and value and true or false
end

local function CanHookFrameScript(frame, script)
    if not IsFrameObject(frame) or type(frame.HookScript) ~= "function" then
        return false
    end
    if type(frame.HasScript) == "function" then
        local ok, has = pcall(frame.HasScript, frame, script)
        if ok and not has then
            return false
        end
    end
    return true
end

local function ReadFrameFlag(frame, method)
    if not IsFrameObject(frame) or type(frame[method]) ~= "function" then
        return nil
    end
    local ok, value = pcall(frame[method], frame)
    if not ok then
        return nil
    end
    return value and true or false
end

local function IsShiftDown()
    return IsKeyDown("IsShiftKeyDown")
end

local function IsCtrlDown()
    return IsKeyDown("IsControlKeyDown")
end

local function IsAltDown()
    return IsKeyDown("IsAltKeyDown")
end

local function EnsureStore(module)
    local db = module and module.db
    if type(db) ~= "table" then
        return nil
    end
    if type(db.windowMove) ~= "table" then
        db.windowMove = {}
    end
    local store = db.windowMove
    if type(store.positions) ~= "table" then
        store.positions = {}
    end
    if type(store.scales) ~= "table" then
        store.scales = {}
    end
    return store
end

local function BuildOptions(ctx)
    return {
        requireShift = ctx:GetOption("requireShift") == true,
        savePosStrategy = ctx:GetOption("savePosStrategy") or "session",
        allowScale = ctx:GetOption("allowScale") ~= false,
        saveScaleStrategy = ctx:GetOption("saveScaleStrategy") or "session",
        scaleStep = Clamp(ctx:GetOption("scaleStep") or DEFAULT_SCALE_STEP, 0.05, 0.25),
        rightClickReset = ctx:GetOption("rightClickReset") ~= false,
        movePanels = ctx:GetOption("movePanels") ~= false,
        moveDialogs = ctx:GetOption("moveDialogs") ~= false,
        moveBags = ctx:GetOption("moveBags") ~= false,
    }
end

local function GroupEnabled(options, group)
    if group == "panels" then
        return options.movePanels
    elseif group == "dialogs" then
        return options.moveDialogs
    elseif group == "bags" then
        return options.moveBags
    end
    return true
end

local function CapturePoints(frame)
    if not IsFrameObject(frame)
        or type(frame.GetNumPoints) ~= "function"
        or type(frame.GetPoint) ~= "function"
    then
        return nil
    end
    local okCount, count = pcall(frame.GetNumPoints, frame)
    count = okCount and SafeNumber(count) or 0
    if count <= 0 then
        return nil
    end
    local points = {}
    for index = 1, math.floor(count) do
        local ok, point, relativeTo, relativePoint, x, y = pcall(frame.GetPoint, frame, index)
        if ok and point then
            local relativeName
            if relativeTo == _G.UIParent then
                relativeName = "UIParent"
            elseif relativeTo and type(relativeTo.GetName) == "function" then
                local okName, name = pcall(relativeTo.GetName, relativeTo)
                if okName and type(name) == "string" and name ~= "" then
                    relativeName = name
                elseif type(relativeTo.GetParent) == "function" then
                    local okParent, parent = pcall(relativeTo.GetParent, relativeTo)
                    if okParent and parent == _G.UIParent then
                        relativeName = "UIParent"
                    end
                end
            end
            local nx, ny = SafeNumber(x), SafeNumber(y)
            if nx and ny then
                points[#points + 1] = {
                    point = point,
                    relativeFrame = relativeName,
                    relativePoint = relativePoint or point,
                    x = nx,
                    y = ny,
                }
            end
        end
    end
    if #points == 0 then
        return nil
    end
    return points
end

local function ResolveRelativeFrame(name)
    if type(name) == "string" and name ~= "" then
        local frame = _G[name]
        if IsFrameObject(frame) then
            return frame
        end
    end
    return _G.UIParent
end

local function ApplyPoints(frame, points)
    if not IsFrameObject(frame) or type(points) ~= "table" or #points == 0 then
        return false
    end
    if type(frame.ClearAllPoints) == "function" then
        pcall(frame.ClearAllPoints, frame)
    end
    if type(frame.SetPoint) ~= "function" then
        return false
    end
    for _, data in ipairs(points) do
        local relative = ResolveRelativeFrame(data.relativeFrame)
        local point = data.point or "CENTER"
        local relativePoint = data.relativePoint or point
        pcall(frame.SetPoint, frame, point, relative, relativePoint,
            tonumber(data.x) or 0, tonumber(data.y) or 0)
    end
    return true
end

local function RememberOriginals(frame)
    if originalPoints[frame] == nil then
        originalPoints[frame] = CapturePoints(frame) or false
    end
    if originalScales[frame] == nil then
        local ok, scale = pcall(frame.GetScale, frame)
        originalScales[frame] = ok and (SafeNumber(scale) or 1) or 1
    end
end

local function SavePosition(state)
    if not state or not state.active then
        return
    end
    local options = state.options
    if options.savePosStrategy == "off" then
        return
    end
    local points = CapturePoints(state.frame)
    if not points then
        return
    end
    if options.savePosStrategy == "permanent" then
        local store = EnsureStore(state.module)
        if store then
            store.positions[state.name] = points
        end
    else
        sessionPositions[state.name] = points
    end
end

local function ClearSavedPosition(module, name)
    local store = EnsureStore(module)
    if store then
        store.positions[name] = nil
    end
    sessionPositions[name] = nil
end

local function SaveScale(state, scale)
    if not state or not state.active then
        return
    end
    local number = SafeNumber(scale)
    if not number then
        return
    end
    if state.options.saveScaleStrategy == "permanent" then
        local store = EnsureStore(state.module)
        if store then
            store.scales[state.name] = number
        end
    else
        sessionScales[state.name] = number
    end
end

local function ApplySavedFrame(state)
    if not state or not state.active or not IsFrameObject(state.frame) then
        return
    end
    local frame = state.frame
    if InCombat() then
        return
    end
    local options = state.options
    if options.savePosStrategy ~= "off" then
        local points
        if options.savePosStrategy == "permanent" then
            local store = EnsureStore(state.module)
            points = store and store.positions[state.name]
        end
        points = points or sessionPositions[state.name]
        if points then
            ApplyPoints(frame, points)
        end
    end
    if options.allowScale then
        local scale
        if options.saveScaleStrategy == "permanent" then
            local store = EnsureStore(state.module)
            scale = store and store.scales[state.name]
        end
        scale = scale or sessionScales[state.name]
        if scale then
            pcall(frame.SetScale, frame, Clamp(scale, MIN_SCALE, MAX_SCALE))
        end
    end
end

local function AdjustScale(state, delta)
    if not state or not state.active or not state.options.allowScale then
        return
    end
    local frame = state.frame
    if not IsFrameObject(frame) or InCombat() then
        return
    end
    local step = SafeNumber(delta)
    if not step or step == 0 then
        return
    end
    local ok, currentValue = pcall(frame.GetScale, frame)
    local current = ok and SafeNumber(currentValue) or 1
    if not current or current <= 0 then
        current = 1
    end
    local newScale = Clamp(current + state.options.scaleStep * step, MIN_SCALE, MAX_SCALE)
    if math.abs(newScale - current) < SCALE_EPSILON then
        return
    end
    pcall(frame.SetScale, frame, newScale)
    state.currentScale = newScale
    SaveScale(state, newScale)
end

local function OnHandleMouseDown(state, button)
    if not state or not state.active or button ~= "LeftButton" then
        return
    end
    if not contexts[state.ctx] then
        return
    end
    if state.options.requireShift and not IsShiftDown() then
        return
    end
    local frame = state.frame
    if InCombat() then
        return
    end
    if type(frame.SetMovable) == "function" then
        pcall(frame.SetMovable, frame, true)
    end
    if type(frame.StartMoving) == "function" then
        local ok = pcall(frame.StartMoving, frame)
        if ok then
            state.moving = true
        end
    end
end

local function ResetSinglePosition(state)
    local frame = state.frame
    ClearSavedPosition(state.module, state.name)
    local points = originalPoints[frame]
    if type(points) == "table" then
        ApplyPoints(frame, points)
    end
    if type(frame.SetUserPlaced) == "function" then
        pcall(frame.SetUserPlaced, frame, false)
    end
end

local function ResetSingleScale(state)
    local frame = state.frame
    local store = EnsureStore(state.module)
    if store then
        store.scales[state.name] = nil
    end
    sessionScales[state.name] = nil
    local scale = SafeNumber(originalScales[frame]) or 1
    pcall(frame.SetScale, frame, scale)
end

local function OnHandleMouseUp(state, button)
    if not state or not state.active then
        return
    end
    local frame = state.frame
    if button == "LeftButton" then
        if state.moving then
            state.moving = false
            pcall(frame.StopMovingOrSizing, frame)
            SavePosition(state)
        end
    elseif button == "RightButton" and state.options.rightClickReset then
        if IsShiftDown() then
            ResetSinglePosition(state)
        elseif IsCtrlDown() then
            ResetSingleScale(state)
        elseif IsAltDown() then
            -- Reserved for BlizzMove-style reattach gestures.
        end
    end
end

local function OnFrameShow(frame)
    local state = activeStates[frame]
    if not state or not state.active then
        return
    end
    ApplySavedFrame(state)
    local ctx = state.ctx
    if ctx and type(ctx.NewTimer) == "function" then
        ctx:NewTimer(0, function()
            if state.active and activeStates[frame] == state and not state.moving then
                ApplySavedFrame(state)
            end
        end)
    end
end

local function OnDirectDragMouseDown(frame, button)
    local state = activeStates[frame]
    if not state or not state.active or not state.directDrag then
        return
    end
    OnHandleMouseDown(state, button)
end

local function OnDirectDragMouseUp(frame, button)
    local state = activeStates[frame]
    if not state or not state.active or not state.directDrag then
        return
    end
    OnHandleMouseUp(state, button)
end

local function EnsureDirectDragHooks(frame)
    if directDragHooked[frame] then
        return true
    end
    if not CanHookFrameScript(frame, "OnMouseDown")
        or not CanHookFrameScript(frame, "OnMouseUp")
    then
        return false
    end
    local okDown = pcall(frame.HookScript, frame, "OnMouseDown", OnDirectDragMouseDown)
    local okUp = pcall(frame.HookScript, frame, "OnMouseUp", OnDirectDragMouseUp)
    if not okDown or not okUp then
        return false
    end
    directDragHooked[frame] = true
    return true
end

local function OnFrameMouseWheel(frame, delta)
    local state = activeStates[frame]
    if not state or not state.active then
        return
    end
    if not IsCtrlDown() then
        return
    end
    AdjustScale(state, delta)
end

local function EnsureFrameHooks(frame)
    if hookedFrames[frame] then
        return
    end
    if type(frame.HookScript) ~= "function" then
        return
    end
    hookedFrames[frame] = true
    if CanHookFrameScript(frame, "OnShow") then
        pcall(frame.HookScript, frame, "OnShow", OnFrameShow)
    end
    if CanHookFrameScript(frame, "OnMouseWheel") then
        pcall(frame.HookScript, frame, "OnMouseWheel", OnFrameMouseWheel)
    end
end

local function DeferRestore(func)
    if type(func) ~= "function" then
        return
    end
    if ns.Runtime and type(ns.Runtime.RegisterEvent) == "function" then
        local token
        token = ns.Runtime:RegisterEvent("PLAYER_REGEN_ENABLED", function()
            if token then
                ns.Runtime:UnregisterEvent(token)
            end
            func()
        end, "windowmove")
    end
end

local function DetachState(info, state)
    if not state then
        return
    end
    state.active = false
    local frame = state.frame
    if frame and activeStates[frame] == state then
        activeStates[frame] = nil
    end
    if info and info.frames[state.name] == state then
        info.frames[state.name] = nil
    end
    if state.handle and ns.UI and type(ns.UI.ReleaseMoveHandle) == "function" then
        pcall(ns.UI.ReleaseMoveHandle, ns.UI, state.handle)
    end
    state.handle = nil
    if IsFrameObject(frame) then
        local function restore()
            if state.originalMouseEnabled ~= nil and type(frame.EnableMouse) == "function" then
                pcall(frame.EnableMouse, frame, state.originalMouseEnabled)
            end
            if state.originalMouseWheelEnabled ~= nil and type(frame.EnableMouseWheel) == "function" then
                pcall(frame.EnableMouseWheel, frame, state.originalMouseWheelEnabled)
            end
            if state.originalMovable ~= nil and type(frame.SetMovable) == "function" then
                pcall(frame.SetMovable, frame, state.originalMovable)
            end
            if state.originalClamped ~= nil and type(frame.SetClampedToScreen) == "function" then
                pcall(frame.SetClampedToScreen, frame, state.originalClamped)
            end
        end
        if InCombat() then
            DeferRestore(restore)
        else
            restore()
        end
    end
end

local function AttachFrame(info, name, group)
    local frame = _G[name]
    if not IsFrameObject(frame) then
        return false
    end
    local existing = info.frames[name]
    if existing and existing.frame == frame then
        return true
    end
    if InCombat() then
        info.needsDeferred = true
        return false
    end
    local protected = IsProtected(frame)
    local directDrag = false
    local handle = nil
    if not protected
        and type(frame.EnableMouse) == "function"
        and EnsureDirectDragHooks(frame)
    then
        -- Unprotected frames are hooked directly. A full-size child overlay
        -- would sit above native child content (e.g. EncounterJournal's
        -- suggestFrame) and swallow mouse-wheel events, because WoW only
        -- propagates mouse clicks/motion, not wheel input.
        directDrag = true
    else
        local UI = ns.UI
        if not UI or type(UI.CreateMoveHandle) ~= "function" then
            return false
        end
        handle = UI:CreateMoveHandle(frame, { levelOffset = 1 })
        if not handle then
            return false
        end
    end
    RememberOriginals(frame)
    local state = {
        frame = frame,
        name = name,
        group = group,
        module = info.module,
        ctx = info.ctx,
        options = info.options,
        active = true,
        handle = handle,
        directDrag = directDrag,
        moving = false,
    }
    if directDrag then
        state.originalMouseEnabled = ReadFrameFlag(frame, "IsMouseEnabled")
        pcall(frame.EnableMouse, frame, true)
    end
    state.originalMouseWheelEnabled = ReadFrameFlag(frame, "IsMouseWheelEnabled")
    if type(frame.IsMovable) == "function" then
        local ok, movable = pcall(frame.IsMovable, frame)
        if ok then
            state.originalMovable = movable and true or false
        end
    end
    if type(frame.IsClampedToScreen) == "function" then
        local ok, clamped = pcall(frame.IsClampedToScreen, frame)
        if ok then
            state.originalClamped = clamped and true or false
        end
    end
    if type(frame.SetMovable) == "function" then
        pcall(frame.SetMovable, frame, true)
    end
    if type(frame.SetClampedToScreen) == "function" then
        pcall(frame.SetClampedToScreen, frame, true)
    end
    if type(frame.EnableMouseWheel) == "function" then
        pcall(frame.EnableMouseWheel, frame, true)
    end
    EnsureFrameHooks(frame)
    if handle and type(handle.SetScript) == "function" then
        pcall(handle.SetScript, handle, "OnMouseDown", function(_, button)
            OnHandleMouseDown(state, button)
        end)
        pcall(handle.SetScript, handle, "OnMouseUp", function(_, button)
            OnHandleMouseUp(state, button)
        end)
    end
    info.frames[name] = state
    activeStates[frame] = state
    ApplySavedFrame(state)
    return true
end

local function SyncFrames(info)
    if not info or not info.active then
        return
    end
    local toDetach = {}
    for name, state in pairs(info.frames) do
        if not GroupEnabled(info.options, state.group) then
            toDetach[#toDetach + 1] = state
        end
    end
    for _, state in ipairs(toDetach) do
        DetachState(info, state)
    end
    for _, def in ipairs(WINDOW_FRAMES) do
        if GroupEnabled(info.options, def.group) then
            local ok = AttachFrame(info, def.name, def.group)
            if ok then
                info.needsDeferred = false
            end
        end
    end
end

local function ApplyOptionsChange(ctx, key, value)
    local info = contexts[ctx]
    if not info then
        return
    end
    local options = BuildOptions(ctx)
    info.options = options
    if key == "savePosStrategy" then
        if value ~= "permanent" then
            local store = EnsureStore(info.module)
            if store then
                store.positions = {}
            end
        end
        if value == "off" then
            for name in pairs(sessionPositions) do
                sessionPositions[name] = nil
            end
        end
    elseif key == "saveScaleStrategy" then
        if value ~= "permanent" then
            local store = EnsureStore(info.module)
            if store then
                store.scales = {}
            end
        end
    end
    for _, state in pairs(info.frames) do
        state.options = options
    end
    if key == "movePanels" or key == "moveDialogs" or key == "moveBags" then
        SyncFrames(info)
    elseif key == "allowScale" then
        if value ~= false then
            for _, state in pairs(info.frames) do
                ApplySavedFrame(state)
            end
        end
    end
end

local function Activate(ctx)
    local module = ctx.module
    EnsureStore(module)
    local info = {
        ctx = ctx,
        module = module,
        options = BuildOptions(ctx),
        frames = {},
        active = true,
        needsDeferred = false,
    }
    contexts[ctx] = info
    SyncFrames(info)
    ctx:RegisterEvent("ADDON_LOADED", function()
        SyncFrames(info)
    end)
    ctx:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        SyncFrames(info)
    end)
    ctx:RegisterEvent("PLAYER_REGEN_ENABLED", function()
        SyncFrames(info)
    end)
    ctx:AddCleanup(function()
        info.active = false
        local states = {}
        for _, state in pairs(info.frames) do
            states[#states + 1] = state
        end
        for _, state in ipairs(states) do
            DetachState(info, state)
        end
        contexts[ctx] = nil
    end)
end

local function ResetPositions(module)
    local store = EnsureStore(module)
    if store then
        store.positions = {}
    end
    for name in pairs(sessionPositions) do
        sessionPositions[name] = nil
    end
    for frame, points in pairs(originalPoints) do
        if type(points) == "table" and IsFrameObject(frame) then
            local function restore()
                ApplyPoints(frame, points)
                if type(frame.SetUserPlaced) == "function" then
                    pcall(frame.SetUserPlaced, frame, false)
                end
            end
            if InCombat() then
                DeferRestore(restore)
            else
                restore()
            end
        end
    end
    ns:Print(T("Saved window positions reset.", "已重置保存的窗口位置。"))
    if ns.Reload then
        ns.Reload:MarkPending("windowmove.resetPositions",
            T("Reset remembered window positions", "重置已保存的窗口位置"))
    end
end

local function ResetScales(module)
    local store = EnsureStore(module)
    if store then
        store.scales = {}
    end
    for name in pairs(sessionScales) do
        sessionScales[name] = nil
    end
    for frame, scale in pairs(originalScales) do
        if IsFrameObject(frame) then
            local function restore()
                pcall(frame.SetScale, frame, SafeNumber(scale) or 1)
            end
            if InCombat() then
                DeferRestore(restore)
            else
                restore()
            end
        end
    end
    ns:Print(T("Saved window scales reset.", "已重置保存的窗口缩放。"))
    if ns.Reload then
        ns.Reload:MarkPending("windowmove.resetScales",
            T("Reset remembered window scales", "重置已保存的窗口缩放"))
    end
end

ns.WindowMove = {
    Activate = Activate,
    ApplyOption = ApplyOptionsChange,
    ResetPositions = ResetPositions,
    ResetScales = ResetScales,
    EnsureStore = EnsureStore,
    GetActiveState = function(frame)
        return activeStates[frame]
    end,
    GetOriginalPoints = function(frame)
        return originalPoints[frame]
    end,
    FrameDefinitions = WINDOW_FRAMES,
}

local dragFeature = {
    id = "windowmove.drag",
    name = T("Move Blizzard windows", "移动暴雪窗口"),
    description = T("Drag Blizzard panels and dialogs to move them, optionally hold Shift first, scale them with Ctrl+wheel, and remember window positions and scales.",
        "拖动暴雪面板与对话框调整位置，可选按住 Shift 后再拖动，按住 Ctrl 滚轮缩放，并记住窗口位置与缩放。"),
    group = T("Window Movement", "窗口移动"),
    order = 10,
    default = false,
    keywords = { "windowmove", "move", "movable", "drag", "window", "panel", "blizzmove", "窗口移动", "窗体移动", "拖动", "窗口", "面板", "位置", "缩放" },
    options = {
        {
            key = "requireShift",
            type = "boolean",
            default = false,
            name = T("Require Shift to drag", "需要按住 Shift 拖动"),
            description = T("Only start moving a window while holding Shift.", "仅当按住 Shift 时才拖动窗口。"),
            keywords = { "shift", "modifier", "require", "拖动", "修饰键" },
        },
        {
            key = "savePosStrategy",
            type = "select",
            default = "session",
            name = T("Position Memory", "位置记忆"),
            description = T("How window positions are remembered: never, during this session, or permanently.",
                "窗口位置的记忆方式：不记住、本次会话内记住或永久记住。"),
            choices = {
                { value = "off", label = T("Do not remember", "不记住") },
                { value = "session", label = T("Session (until reload)", "本次会话（重载前）") },
                { value = "permanent", label = T("Remember permanently", "永久记住") },
            },
            keywords = { "position", "save", "remember", "session", "permanent", "位置", "记忆", "保存" },
        },
        {
            key = "allowScale",
            type = "boolean",
            default = true,
            name = T("Ctrl+wheel scaling", "Ctrl+滚轮缩放窗口"),
            description = T("Hold Ctrl and scroll the mouse wheel over a window to adjust its scale.",
                "按住 Ctrl 在窗口上滚动鼠标滚轮调整缩放。"),
            keywords = { "scale", "wheel", "zoom", "ctrl", "缩放", "滚轮", "尺寸" },
        },
        {
            key = "saveScaleStrategy",
            type = "select",
            default = "session",
            name = T("Scale Memory", "缩放记忆"),
            description = T("How window scales are remembered: during this session or permanently.",
                "窗口缩放的记忆方式：本次会话内记住或永久记住。"),
            choices = {
                { value = "session", label = T("Session (until reload)", "本次会话（重载前）") },
                { value = "permanent", label = T("Remember permanently", "永久记住") },
            },
            keywords = { "scale", "save", "remember", "session", "permanent", "缩放", "记忆", "保存" },
        },
        {
            key = "scaleStep",
            parent = "windowmove.drag",
            dependsOn = "allowScale",
            type = "slider",
            default = DEFAULT_SCALE_STEP,
            min = 0.05,
            max = 0.25,
            step = 0.01,
            name = T("Scale Step", "缩放步进"),
            description = T("Scale change per mouse wheel notch.", "每滚动一格鼠标滚轮的缩放变化量。"),
            formatter = function(value)
                return string.format("%.2f", tonumber(value) or DEFAULT_SCALE_STEP)
            end,
            keywords = { "scale", "step", "wheel", "缩放", "步进" },
        },
        {
            key = "rightClickReset",
            type = "boolean",
            default = true,
            name = T("Right-click reset", "右键重置"),
            description = T("Shift+right-click a window to reset its position, Ctrl+right-click to reset its scale.",
                "按住 Shift 右键点击窗口重置位置，按住 Ctrl 右键点击重置缩放。"),
            keywords = { "right click", "reset", "position", "scale", "右键", "重置" },
        },
        {
            key = "movePanels",
            type = "boolean",
            default = true,
            name = T("Move main panels", "移动主面板"),
            description = T("Include character, spellbook, collections, quest log, map and similar Blizzard panels.",
                "包含角色、法术书、收藏、任务日志、地图等暴雪主面板。"),
            keywords = { "panels", "character", "spellbook", "map", "面板", "角色", "地图" },
        },
        {
            key = "moveDialogs",
            type = "boolean",
            default = true,
            name = T("Move interaction windows", "移动交互窗口"),
            description = T("Include merchant, mail, bank, trade, gossip, loot and similar windows.",
                "包含商人、邮件、银行、交易、对话、拾取等窗口。"),
            keywords = { "dialog", "merchant", "mail", "bank", "trade", "交互", "商人", "邮件" },
        },
        {
            key = "moveBags",
            type = "boolean",
            default = true,
            name = T("Move bag windows", "移动背包窗口"),
            description = T("Include the combined bag window and individual bag frames.",
                "包含整合背包窗口与各独立背包窗口。"),
            keywords = { "bags", "container", "inventory", "背包", "容器" },
        },
    },
    activate = function(ctx)
        Activate(ctx)
    end,
    applyOption = function(ctx, key, value)
        ApplyOptionsChange(ctx, key, value)
    end,
}

WarbandMateAPI:DefineModule({
    id = "windowmove",
    api = 1,
    title = T("Window Movement", "窗口移动"),
    description = T("Move Blizzard panels and dialogs by dragging, scale windows with Ctrl+wheel, and remember their positions and scales.",
        "拖动移动暴雪面板与对话框，按住 Ctrl 滚轮缩放窗口，并记住窗口位置与缩放。"),
    category = "interface",
    group = "visuals",
    order = 105,
    keywords = { "windowmove", "window movement", "move", "movable", "drag", "blizzmove", "window", "position", "scale", "窗口移动", "窗体移动", "窗口", "拖动", "位置", "缩放" },
    owns = { "CharacterFrame", "SpellBookFrame", "MerchantFrame", "MailFrame", "ContainerFrame1", "WorldMapFrame" },
    features = { dragFeature },
    controls = {
        {
            type = "header",
            name = T("Window Positions & Scales", "窗口位置与缩放"),
        },
        {
            type = "info",
            description = T("Shift+right-click a window to reset its position; Ctrl+right-click to reset its scale. The buttons below clear all remembered layouts for this feature.",
                "按住 Shift 右键点击窗口可重置位置，按住 Ctrl 右键点击可重置缩放。下方按钮可清空此功能记住的全部布局。"),
        },
        {
            type = "button",
            key = "windowmove.resetPositions",
            name = T("Remembered Window Positions", "已保存的窗口位置"),
            label = T("Reset", "重置"),
            reload = true,
            description = T("Clear all remembered window positions and restore windows captured this session to their original layout. A UI reload completes cleanup for all frames.",
                "清空所有已记住的窗口位置，并将本次会话记录的窗口恢复到原始布局。重载界面可完成所有窗口的清理。"),
            confirm = {
                title = T("Reset Window Positions", "重置窗口位置"),
                message = T("Clear all remembered Blizzard window positions?", "确定清空所有已记住的暴雪窗口位置吗？"),
                confirmText = T("Reset", "重置"),
                danger = true,
            },
            onClick = function(module)
                ResetPositions(module)
            end,
        },
        {
            type = "button",
            key = "windowmove.resetScales",
            name = T("Remembered Window Scales", "已保存的窗口缩放"),
            label = T("Reset", "重置"),
            reload = true,
            description = T("Clear all remembered window scales and restore windows captured this session to their original scale. A UI reload completes cleanup for all frames.",
                "清空所有已记住的窗口缩放，并将本次会话记录的窗口恢复到原始缩放。重载界面可完成所有窗口的清理。"),
            confirm = {
                title = T("Reset Window Scales", "重置窗口缩放"),
                message = T("Clear all remembered Blizzard window scales?", "确定清空所有已记住的暴雪窗口缩放吗？"),
                confirmText = T("Reset", "重置"),
                danger = true,
            },
            onClick = function(module)
                ResetScales(module)
            end,
        },
        {
            type = "header",
            name = T("Gestures", "操作方式"),
        },
        {
            type = "info",
            description = T("Drag a supported window to move it. If Require Shift is enabled, hold Shift first. Hold Ctrl and scroll the mouse wheel over a window to resize it; right-click with Shift or Ctrl resets that window.",
                "直接拖动支持的窗口即可移动；启用“需要按住 Shift 拖动”时需先按住 Shift。按住 Ctrl 在窗口上滚动滚轮可缩放；按住 Shift 或 Ctrl 右键点击可重置该窗口。"),
        },
    },
})
