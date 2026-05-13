local _, addon = ...

function addon:GetTargetAuraCount(target)
    local count = 0
    if target and target.auras then
        for _ in pairs(target.auras) do
            count = count + 1
        end
    end
    return count
end

function addon:GetLowestRemainingAuraTime(target)
    local now = GetTime()
    local lowest = 999999
    if target and target.auras then
        for _, aura in pairs(target.auras) do
            if aura.expires and aura.expires > 0 then
                local remaining = aura.expires - now
                if remaining < lowest then
                    lowest = remaining
                end
            end
        end
    end
    return lowest
end

function addon:GetMarkRank(mark)
    mark = tonumber(mark) or 0
    if self.markRanks and self.markRanks[mark] then
        return self.markRanks[mark]
    end
    return 99
end

function addon:GetDuplicateKey(target)
    if not target then
        return ""
    end
    local name = tostring(target.name or "Unknown")
    local level = tostring(target.level or "")
    return name .. "|" .. level
end

function addon:AnnotateDuplicateNames(list)
    local counts = {}
    local indexes = {}

    for _, target in ipairs(list or {}) do
        target.duplicateCount = nil
        target.duplicateIndex = nil
        local key = self:GetDuplicateKey(target)
        counts[key] = (counts[key] or 0) + 1
    end

    for _, target in ipairs(list or {}) do
        local key = self:GetDuplicateKey(target)
        local count = counts[key] or 0
        if count > 1 then
            indexes[key] = (indexes[key] or 0) + 1
            target.duplicateCount = count
            target.duplicateIndex = indexes[key]
        end
    end
end

function addon:SortTargets()
    local list = self.sortedTargets
    for k in pairs(list) do
        list[k] = nil
    end

    local seenGUIDs = {}
    for guid, target in pairs(self.targets) do
        local actualGUID = target and target.guid or guid
        if target
            and actualGUID
            and not target.dead
            and not seenGUIDs[actualGUID]
            and not self:IsIgnoredName(target.name) then
            seenGUIDs[actualGUID] = true
            table.insert(list, target)
        end
    end

    local currentGUID = UnitExists("target") and UnitGUID("target") or nil
    local profile = self:GetProfile()

    table.sort(list, function(a, b)
        if profile.sortCurrentTargetFirst and currentGUID then
            local ac = a.guid == currentGUID
            local bc = b.guid == currentGUID
            if ac ~= bc then
                return ac
            end
        end

        local ar = addon:GetMarkRank(a.mark)
        local br = addon:GetMarkRank(b.mark)
        if ar ~= br then
            return ar < br
        end

        local aa = addon:GetTargetAuraCount(a)
        local ba = addon:GetTargetAuraCount(b)
        if aa ~= ba then
            return aa > ba
        end

        local at = addon:GetLowestRemainingAuraTime(a)
        local bt = addon:GetLowestRemainingAuraTime(b)
        if at ~= bt then
            return at < bt
        end

        local ah = tonumber(a.maxHealth) or 0
        local bh = tonumber(b.maxHealth) or 0
        if ah ~= bh then
            return ah > bh
        end

        return tostring(a.name or "") < tostring(b.name or "")
    end)

    self:AnnotateDuplicateNames(list)
end
