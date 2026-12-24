local addonName, ns = ...

local UI = ns.UI
local ItemUtility = {}
UI.ItemUtility = ItemUtility

local COLLECTIBLE_KIND = {
    mount = { "Mount", "坐骑" },
    pet = { "Pet", "宠物" },
    toy = { "Toy", "玩具" },
    decor = { "Decor", "装饰" },
}

local LEVEL_RANK = {
    unknown = 0,
    maybe = 1,
    unusable = 2,
    duplicate = 3,
    needed = 4,
}

local function ItemIDFrom(value)
    if type(value) == "number" then
        return value > 0 and math.floor(value) or nil
    end
    if type(value) == "string" then
        local id = value:match("item:(%d+)") or value:match("|Hitem:(%d+)") or value
        id = tonumber(id)
        if id and id > 0 then
            return math.floor(id)
        end
    elseif type(value) == "table" then
        local id = value.itemID or value.itemId or value.id or value.link or value.hyperlink
        if id ~= nil then
            return ItemIDFrom(id)
        end
    end
    return nil
end

local function AddReason(result, code, text, level)
    if type(code) ~= "string" or code == "" then
        return
    end
    if type(text) ~= "string" or text == "" then
        text = nil
    end
    result.reasons[#result.reasons + 1] = {
        code = code,
        text = text,
        level = level or "unknown",
    }
    result.reasonCodes[#result.reasonCodes + 1] = code
    if not result.primaryReason and text and level == result.level then
        result.primaryReason = text
    end
    local rank = LEVEL_RANK[level] or 0
    if rank > (LEVEL_RANK[result.level] or 0) then
        result.level = level
        if text then
            result.primaryReason = text
        end
    end
end

local function ApplyCollectionResult(result, state)
    if type(state) ~= "table" then
        return
    end
    local CS = UI.CollectionStatus
    local statusText = nil
    if CS and type(CS.GetStatusLabel) == "function" then
        local ok, label = pcall(CS.GetStatusLabel, state)
        if ok and type(label) == "string" and label ~= "" then
            statusText = label
        end
    end
    local category = state.category
    if category == "transmog" then
        local status = state.status
        if status == "known" or status == "known_other"
            or status == "known_unusable" or status == "known_other_unusable"
        then
            AddReason(result, "appearance_known", statusText, "duplicate")
        elseif state.canLearn == true then
            AddReason(result, "appearance_missing", statusText, "needed")
        elseif state.usable == false then
            AddReason(result, "appearance_unusable", statusText, "unusable")
        elseif state.known == false then
            AddReason(result, "appearance_unknown_usable", statusText, "maybe")
        end
    elseif category == "ensemble" then
        if state.status == "known" then
            AddReason(result, "ensemble_known", statusText, "duplicate")
        elseif state.status == "partial" then
            AddReason(result, "ensemble_partial", statusText, "needed")
        elseif state.status == "untransmoggable" then
            AddReason(result, "ensemble_untransmoggable", statusText, "unusable")
        elseif state.status ~= "unknown" then
            AddReason(result, "ensemble_missing", statusText, "needed")
        end
    elseif category == "untransmoggable" then
        AddReason(result, "untransmoggable", statusText, "unusable")
    elseif COLLECTIBLE_KIND[category] then
        if state.collected == true then
            AddReason(result, "collectible_owned", statusText, "duplicate")
        elseif state.collected == false then
            AddReason(result, "collectible_missing", statusText, "needed")
        end
    end
end

function ItemUtility.Evaluate(itemOrID, opts)
    opts = type(opts) == "table" and opts or {}
    local result = {
        itemID = ItemIDFrom(itemOrID),
        source = type(opts.source) == "string" and opts.source or "generic",
        level = "unknown",
        reasons = {},
        reasonCodes = {},
        primaryReason = nil,
        collection = nil,
    }
    local CS = UI.CollectionStatus
    local state = nil
    if CS and type(CS.Resolve) == "function" then
        local ok, resolved = pcall(CS.Resolve, itemOrID, opts)
        if ok and type(resolved) == "table" then
            state = resolved
            result.collection = state
            if result.itemID == nil then
                local stateID = tonumber(state.itemID)
                if stateID and stateID > 0 then
                    result.itemID = math.floor(stateID)
                end
            end
        end
    end
    ApplyCollectionResult(result, state)
    if not result.primaryReason then
        for _, reason in ipairs(result.reasons) do
            if reason.text then
                result.primaryReason = reason.text
                break
            end
        end
    end
    return result
end

function ItemUtility.ShouldDim(result)
    return type(result) == "table" and result.level == "duplicate"
end
