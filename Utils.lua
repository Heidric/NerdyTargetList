local _, addon = ...

addon.markNames = {
    [0] = "None",
    [1] = "Star",
    [2] = "Circle",
    [3] = "Diamond",
    [4] = "Triangle",
    [5] = "Moon",
    [6] = "Square",
    [7] = "Cross",
    [8] = "Skull",
}

addon.markTextures = {
    [1] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
    [2] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_2",
    [3] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3",
    [4] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_4",
    [5] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_5",
    [6] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_6",
    [7] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_7",
    [8] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
}

function addon:Trim(value)
    value = tostring(value or "")
    value = string.gsub(value, "^%s+", "")
    value = string.gsub(value, "%s+$", "")
    return value
end

function addon:Clamp(value, minValue, maxValue)
    value = tonumber(value) or minValue
    if value < minValue then
        return minValue
    end
    if value > maxValue then
        return maxValue
    end
    return value
end

function addon:FormatTime(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then
        return "0"
    end
    if seconds >= 60 then
        return string.format("%dm", math.floor(seconds / 60 + 0.5))
    end
    return string.format("%.0f", seconds)
end

function addon:GetColor(name)
    local profile = self:GetProfile()
    local color = profile.colors and profile.colors[name]
    if type(color) ~= "table" then
        return 1, 1, 1, 1
    end
    return color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1
end

function addon:SetBackdropColorFromProfile(frame, colorName)
    local r, g, b, a = self:GetColor(colorName)
    frame:SetBackdropColor(r, g, b, a)
end

function addon:SetBackdropBorderColorFromProfile(frame, colorName)
    local r, g, b, a = self:GetColor(colorName)
    frame:SetBackdropBorderColor(r, g, b, a)
end

function addon:ParseMarkPriority(text)
    local result = {}
    local seen = {}
    for part in string.gmatch(tostring(text or ""), "[^,]+") do
        local value = tonumber(self:Trim(part))
        if value and value >= 0 and value <= 8 and not seen[value] then
            table.insert(result, value)
            seen[value] = true
        end
    end
    for _, mark in ipairs({ 8, 7, 6, 5, 4, 3, 2, 1, 0 }) do
        if not seen[mark] then
            table.insert(result, mark)
        end
    end
    return result
end

function addon:FormatMarkPriority(priority)
    local parts = {}
    for _, mark in ipairs(priority or {}) do
        table.insert(parts, tostring(mark))
    end
    return table.concat(parts, ",")
end

function addon:CanSafelyMutateProtectedAttributes()
    return not InCombatLockdown()
end

function addon:BitBand(value, mask)
    value = tonumber(value)
    mask = tonumber(mask)
    if not value or not mask or not bit or not bit.band then
        return 0
    end
    return bit.band(value, mask)
end

function addon:IsHostileByFlags(flags)
    if flags == nil or flags == "" or not COMBATLOG_OBJECT_REACTION_HOSTILE then
        return true
    end
    if tonumber(flags) == nil then
        return true
    end
    return self:BitBand(flags, COMBATLOG_OBJECT_REACTION_HOSTILE) ~= 0
end

function addon:IsPlayerSource(flags)
    if flags == nil or flags == "" or not COMBATLOG_OBJECT_AFFILIATION_MINE then
        return false
    end
    return self:BitBand(flags, COMBATLOG_OBJECT_AFFILIATION_MINE) ~= 0
end

function addon:IsGroupAffiliatedFlags(flags)
    if flags == nil or flags == "" then
        return false
    end

    local mask = 0
    if COMBATLOG_OBJECT_AFFILIATION_MINE then
        mask = mask + COMBATLOG_OBJECT_AFFILIATION_MINE
    end
    if COMBATLOG_OBJECT_AFFILIATION_PARTY then
        mask = mask + COMBATLOG_OBJECT_AFFILIATION_PARTY
    end
    if COMBATLOG_OBJECT_AFFILIATION_RAID then
        mask = mask + COMBATLOG_OBJECT_AFFILIATION_RAID
    end

    if mask == 0 then
        return false
    end
    return self:BitBand(flags, mask) ~= 0
end

function addon:IsHostileCombatantFlags(flags)
    return self:IsHostileByFlags(flags)
end

function addon:GetSmartNameCandidates(name)
    name = tostring(name or "")
    local words = {}
    for word in string.gmatch(name, "%S+") do
        table.insert(words, word)
    end

    local candidates = { name }
    if #words <= 1 then
        return candidates
    end

    local function join(list)
        return table.concat(list, " ")
    end

    local function initial(word, withDot)
        local first = string.sub(tostring(word or ""), 1, 1)
        if first == "" then
            return ""
        end
        if withDot then
            return first .. "."
        end
        return first
    end

    local candidate = {}
    for i, word in ipairs(words) do
        if i < #words and string.len(word) > 3 then
            candidate[i] = initial(word, true)
        else
            candidate[i] = word
        end
    end
    table.insert(candidates, join(candidate))

    if #words > 2 then
        candidate = {}
        for i, word in ipairs(words) do
            if i == 1 or i == #words then
                candidate[i] = word
            else
                candidate[i] = initial(word, true)
            end
        end
        table.insert(candidates, join(candidate))
    end

    candidate = {}
    for i, word in ipairs(words) do
        if i < #words then
            candidate[i] = initial(word, true)
        else
            candidate[i] = word
        end
    end
    table.insert(candidates, join(candidate))

    candidate = {}
    for i, word in ipairs(words) do
        candidate[i] = initial(word, false)
    end
    table.insert(candidates, join(candidate))

    return candidates
end

function addon:SetFittedText(fontString, text, maxWidth, useSmartShortening)
    if not fontString then
        return
    end
    text = tostring(text or "")
    maxWidth = tonumber(maxWidth) or 0
    if maxWidth <= 0 then
        fontString:SetText(text)
        return
    end

    fontString:SetText(text)
    if not fontString.GetStringWidth then
        return
    end
    local currentWidth = fontString:GetStringWidth() or 0
    if currentWidth <= maxWidth or not useSmartShortening then
        return
    end

    local candidates = self:GetSmartNameCandidates(text)
    for _, candidate in ipairs(candidates) do
        fontString:SetText(candidate)
        if (fontString:GetStringWidth() or 0) <= maxWidth then
            return
        end
    end

    local shortened = text
    local marker = "~"
    while string.len(shortened) > 1 do
        shortened = string.sub(shortened, 1, string.len(shortened) - 1)
        fontString:SetText(shortened .. marker)
        if (fontString:GetStringWidth() or 0) <= maxWidth then
            return
        end
    end
    fontString:SetText(marker)
end
