local _, addon = ...

local function clearTable(t)
    for k in pairs(t) do
        t[k] = nil
    end
end

function addon:InitializeTracker()
    self.playerGUID = UnitGUID("player")
    self.petGUID = UnitGUID("pet")
    self.trackerFrame = CreateFrame("Frame")
    self.trackerFrame:RegisterEvent("PLAYER_LOGIN")
    self.trackerFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
    self.trackerFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.trackerFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.trackerFrame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    self.trackerFrame:RegisterEvent("UNIT_PET")
    self.trackerFrame:RegisterEvent("UNIT_TARGET")
    self.trackerFrame:RegisterEvent("RAID_TARGET_UPDATE")
    self.trackerFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
    self.trackerFrame:RegisterEvent("RAID_ROSTER_UPDATE")
    self.trackerFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    self.trackerFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "PLAYER_LOGIN" then
            addon.playerGUID = UnitGUID("player")
            addon.petGUID = UnitGUID("pet")
            addon:RefreshGroupGUIDs()
            addon:RefreshAll()
        elseif event == "PLAYER_TARGET_CHANGED" then
            addon:TrackSelectedTarget("target")
            addon:ScanUnitTokens()
            addon:ScheduleRefresh()
        elseif event == "PLAYER_REGEN_ENABLED" then
            addon.inCombat = false
            addon:PrunePostCombatTargets()
            addon:ScheduleRefresh()
        elseif event == "PLAYER_REGEN_DISABLED" then
            addon.inCombat = true
            addon:ScheduleRefresh()
        elseif event == "UNIT_PET" then
            local unit = ...
            if unit == "player" then
                addon.petGUID = UnitGUID("pet")
            end
            addon:ScanUnitTokens()
            addon:ScheduleRefresh()
        elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
            addon:OnCombatLogEvent(...)
        else
            addon:RefreshGroupGUIDs()
            addon:ScanUnitTokens()
            addon:ScheduleRefresh()
        end
    end)

    self.elapsedSinceRefresh = 0
    self.trackerFrame:SetScript("OnUpdate", function(_, elapsed)
        local profile = addon:GetProfile()
        if not profile.enabled then
            return
        end
        addon.elapsedSinceRefresh = (addon.elapsedSinceRefresh or 0) + elapsed
        if addon.pendingRefresh or addon.elapsedSinceRefresh >= (profile.refreshInterval or 0.25) then
            addon.elapsedSinceRefresh = 0
            addon.pendingRefresh = false
            addon:RefreshGroupGUIDs()
            addon:ScanUnitTokens()
            addon:PurgeTargets()
            addon:SortTargets()
            addon:UpdateDisplay()
        end
    end)
end

function addon:ScheduleRefresh()
    self.pendingRefresh = true
end

function addon:RefreshAll()
    self:RefreshGroupGUIDs()
    self:TrackSelectedTarget("target")
    self:ScanUnitTokens()
    self:PurgeTargets()
    self:SortTargets()
    self:UpdateDisplay()
end

function addon:GetOrCreateTarget(guid, name, entryReason)
    if not guid or guid == "" then
        return nil
    end
    local target = self.targets[guid]
    if not target then
        target = {
            guid = guid,
            name = name or "Unknown",
            auras = {},
            lastSeen = GetTime(),
            createdAt = GetTime(),
            entryReason = entryReason or "unknown",
            mark = 0,
            unitToken = nil,
            unitTokenSeen = 0,
            hadLiveToken = false,
            lastLiveTokenSeen = 0,
            health = 0,
            maxHealth = 0,
            level = nil,
            classification = nil,
            creatureType = nil,
            combatFlags = nil,
            isTemporaryObject = false,
            dead = false,
        }
        self.targets[guid] = target
    else
        if name and name ~= "" then
            target.name = name
        end
        if entryReason and (not target.entryReason or target.entryReason == "unknown") then
            target.entryReason = entryReason
        end
    end
    return target
end

function addon:TrackSelectedTarget(token)
    token = token or "target"
    if not UnitExists(token) then
        return nil
    end

    local guid = UnitGUID(token)
    local name = UnitName(token)
    if not guid or not name or name == "" or self:IsIgnoredName(name) then
        return nil
    end

    if self:IsDeadUnitToken(token) then
        local existing = self.targets[guid]
        if existing then
            self:MarkTargetDead(existing, GetTime())
            self:ScheduleRefresh()
        end
        return nil
    end

    local profile = self:GetProfile()
    if profile.showOnlyHostile and not UnitCanAttack("player", token) then
        return nil
    end

    local target = self:GetOrCreateTarget(guid, name, "player-selected")
    if not target then
        return nil
    end

    local now = GetTime()
    target.selectedByPlayer = true
    target.selectedAt = now
    target.lastSeen = now
    target.entryReason = target.entryReason or "player-selected"

    self:ScanUnitToken(token, true, "player-selected")
    return target
end

function addon:ClearRaidMarkFromOtherTargets(ownerGUID, mark)
    mark = tonumber(mark) or 0
    if mark <= 0 then
        return
    end
    for guid, target in pairs(self.targets) do
        if guid ~= ownerGUID and tonumber(target.mark) == mark then
            target.mark = 0
            target.markSeen = nil
        end
    end
end

function addon:RemoveAura(target, spellId, spellName)
    if not target or not target.auras then
        return
    end
    local lowerName = spellName and string.lower(spellName) or nil
    for key, aura in pairs(target.auras) do
        if (spellId and aura.spellId == spellId) or (lowerName and string.lower(aura.name or "") == lowerName) then
            target.auras[key] = nil
        end
    end
end

function addon:UpsertAura(target, aura)
    if not target or not aura or not aura.name then
        return
    end
    local key = aura.spellId and tostring(aura.spellId) or string.lower(aura.name)
    local now = GetTime()
    aura.key = key
    aura.updatedAt = now
    target.auras[key] = aura
    target.lastAuraSeen = now
    target.lastSeen = now
end

function addon:RefreshGroupGUIDs()
    if not self.groupGUIDs then
        self.groupGUIDs = {}
    else
        clearTable(self.groupGUIDs)
    end

    local function add(token)
        if token and UnitExists(token) then
            local guid = UnitGUID(token)
            if guid then
                self.groupGUIDs[guid] = token
            end
        end
    end

    self.playerGUID = UnitGUID("player") or self.playerGUID
    self.petGUID = UnitGUID("pet") or self.petGUID

    add("player")
    add("pet")
    add("vehicle")

    local raidCount = GetNumRaidMembers and GetNumRaidMembers() or 0
    if raidCount and raidCount > 0 then
        for i = 1, raidCount do
            add("raid" .. i)
            add("raid" .. i .. "pet")
        end
    else
        local partyCount = GetNumPartyMembers and GetNumPartyMembers() or 0
        for i = 1, partyCount do
            add("party" .. i)
            add("party" .. i .. "pet")
        end
    end
end

function addon:IsKnownGroupUnitGUID(guid)
    if not guid then
        return false
    end
    if guid == self.playerGUID or guid == self.petGUID then
        return true
    end
    return self.groupGUIDs and self.groupGUIDs[guid] and true or false
end

function addon:IsGroupCombatParticipant(guid, flags)
    if self:IsKnownGroupUnitGUID(guid) then
        return true
    end
    return self:IsGroupAffiliatedFlags(flags)
end

function addon:TrackGroupCombatEngagement(eventData)
    if not eventData then
        return nil
    end

    local hostileGUID = nil
    local hostileName = nil
    local hostileFlags = nil

    local sourceIsGroup = self:IsGroupCombatParticipant(eventData.sourceGUID, eventData.sourceFlags)
    local destIsGroup = self:IsGroupCombatParticipant(eventData.destGUID, eventData.destFlags)
    local sourceIsHostile = self:IsHostileCombatantFlags(eventData.sourceFlags)
    local destIsHostile = self:IsHostileCombatantFlags(eventData.destFlags)

    if sourceIsGroup and destIsHostile then
        hostileGUID = eventData.destGUID
        hostileName = eventData.destName
        hostileFlags = eventData.destFlags
    elseif destIsGroup and sourceIsHostile then
        hostileGUID = eventData.sourceGUID
        hostileName = eventData.sourceName
        hostileFlags = eventData.sourceFlags
    else
        return nil
    end

    if not hostileGUID or not hostileName or hostileName == "" then
        return nil
    end
    if self:IsIgnoredName(hostileName) then
        return nil
    end

    local profile = self:GetProfile()
    if profile.showOnlyHostile and not self:IsHostileCombatantFlags(hostileFlags) then
        return nil
    end

    local target = self:GetOrCreateTarget(hostileGUID, hostileName, "group-combat")
    if not target then
        return nil
    end

    if target.dead then
        return nil
    end

    local now = GetTime()
    target.combatFlags = hostileFlags
    target.isTemporaryObject = target.isTemporaryObject or self:IsLikelyTemporaryObject(target, nil)
    self:MarkTargetCombatObserved(target, now)

    local token = self:ResolveBestTokenForGUID(hostileGUID)
    if token then
        target.unitToken = token
        target.unitTokenSeen = now
        self.unitIndex[hostileGUID] = token
        target.health = UnitHealth(token) or target.health or 0
        target.maxHealth = UnitHealthMax(token) or target.maxHealth or 0
        local mark = GetRaidTargetIndex(token) or 0
        if mark > 0 then
            self:ClearRaidMarkFromOtherTargets(hostileGUID, mark)
            target.markSeen = now
        end
        target.mark = mark
    end

    return target
end

function addon:ShouldTrackAura(spellName, spellId, isMine, auraType)
    local profile = self:GetProfile()
    if not spellName or spellName == "" then
        return false
    end
    if auraType and auraType ~= "DEBUFF" then
        return false
    end
    if isMine and profile.trackAllPlayerDebuffs then
        return true
    end
    if self:IsTrackedByName(spellName) then
        if isMine then
            return true
        end
        return profile.trackRegistryDebuffsFromOthers and profile.showOtherCasters
    end
    return false
end

function addon:GetAuraDuration(spellName, observedDuration, observedExpiration)
    if tonumber(observedDuration) and observedDuration > 0 then
        return observedDuration, observedExpiration
    end
    local duration = self:GetRegisteredDuration(spellName)
    if duration and duration > 0 then
        return duration, GetTime() + duration
    end
    return 0, 0
end

function addon:NormalizeCombatLogEvent(...)
    local arg = { ... }
    local data = {
        timestamp = arg[1],
        subEvent = arg[2],
    }

    if type(data.subEvent) ~= "string" then
        return nil
    end

    if type(arg[3]) == "boolean" then
        data.hideCaster = arg[3]
        data.sourceGUID = arg[4]
        data.sourceName = arg[5]
        data.sourceFlags = arg[6]

        if type(arg[7]) == "number" and type(arg[10]) == "number" then
            data.sourceRaidFlags = arg[7]
            data.destGUID = arg[8]
            data.destName = arg[9]
            data.destFlags = arg[10]
            data.destRaidFlags = arg[11]
            data.spellIndex = 12
        else
            data.sourceRaidFlags = 0
            data.destGUID = arg[7]
            data.destName = arg[8]
            data.destFlags = arg[9]
            data.destRaidFlags = 0
            data.spellIndex = 10
        end
    else
        data.hideCaster = false
        data.sourceGUID = arg[3]
        data.sourceName = arg[4]
        data.sourceFlags = arg[5]

        if type(arg[6]) == "number" and type(arg[9]) == "number" then
            data.sourceRaidFlags = arg[6]
            data.destGUID = arg[7]
            data.destName = arg[8]
            data.destFlags = arg[9]
            data.destRaidFlags = arg[10]
            data.spellIndex = 11
        else
            data.sourceRaidFlags = 0
            data.destGUID = arg[6]
            data.destName = arg[7]
            data.destFlags = arg[8]
            data.destRaidFlags = 0
            data.spellIndex = 9
        end
    end

    data.spellId = arg[data.spellIndex]
    data.spellName = arg[data.spellIndex + 1]
    data.spellSchool = arg[data.spellIndex + 2]
    data.auraType = arg[data.spellIndex + 3]
    data.missType = arg[data.spellIndex + 3]

    return data
end

function addon:OnCombatLogEvent(...)
    local eventData = self:NormalizeCombatLogEvent(...)
    if not eventData then
        return
    end

    local subEvent = eventData.subEvent
    local sourceGUID = eventData.sourceGUID
    local sourceName = eventData.sourceName
    local sourceFlags = eventData.sourceFlags
    local destGUID = eventData.destGUID
    local destName = eventData.destName
    local destFlags = eventData.destFlags
    local spellId = eventData.spellId
    local spellName = eventData.spellName
    local auraType = eventData.auraType
    local missType = eventData.missType

    local profile = self:GetProfile()
    if not profile.enabled then
        return
    end

    if subEvent == "UNIT_DIED" or subEvent == "UNIT_DESTROYED" or subEvent == "UNIT_DISSIPATES" or subEvent == "PARTY_KILL" then
        local target = self.targets[destGUID]
        if not target and sourceGUID and self.targets[sourceGUID] then
            target = self.targets[sourceGUID]
        end
        if target then
            self:MarkTargetDead(target, GetTime())
            self:ScheduleRefresh()
        end
        return
    end

    local engagedTarget = self:TrackGroupCombatEngagement(eventData)
    if engagedTarget then
        self:ScheduleRefresh()
    end

    if not destGUID or not destName then
        return
    end
    if profile.showOnlyHostile and not self:IsHostileByFlags(destFlags) then
        return
    end
    if self:IsIgnoredName(destName) then
        return
    end

    local isMine = sourceGUID == self.playerGUID or sourceGUID == self.petGUID or self:IsPlayerSource(sourceFlags)

    if subEvent == "SPELL_AURA_APPLIED" or subEvent == "SPELL_AURA_REFRESH" then
        if not self:ShouldTrackAura(spellName, spellId, isMine, auraType) then
            return
        end
        if not engagedTarget and not self.targets[destGUID] then
            return
        end
        local target = engagedTarget or self.targets[destGUID]
        if not target then
            return
        end
        if destName and destName ~= "" then
            target.name = destName
        end
        if not target then
            return
        end
        local duration, expiration = self:GetAuraDuration(spellName)
        self:UpsertAura(target, {
            name = spellName,
            spellId = spellId,
            icon = spellId and GetSpellTexture(spellId) or nil,
            duration = duration,
            expires = expiration,
            sourceName = sourceName,
            sourceGUID = sourceGUID,
            isMine = isMine,
            fromCombatLog = true,
        })
        self:ScheduleRefresh()
    elseif subEvent == "SPELL_AURA_REMOVED" then
        local target = self.targets[destGUID]
        if target then
            self:RemoveAura(target, spellId, spellName)
            target.lastSeen = GetTime()
            self:ScheduleRefresh()
        end
    elseif subEvent == "SPELL_MISSED" then
        if isMine and missType == "RESIST" and self:IsTrackedByName(spellName) then
            self:Print(spellName .. " resisted by " .. tostring(destName))
        end
    end
end



function addon:IsLikelyTemporaryObjectName(name)
    if not name or name == "" then
        return false
    end
    local lower = string.lower(name)
    if lower == "totem" then
        return true
    end
    if string.find(lower, " totem", 1, true) or string.find(lower, "totem ", 1, true) then
        return true
    end
    if string.find(lower, "-totem", 1, true) or string.find(lower, "totem-", 1, true) then
        return true
    end
    return false
end

function addon:IsLikelyTemporaryObject(target, token)
    local name = target and target.name or nil
    local creatureType = target and target.creatureType or nil

    if token and UnitExists(token) then
        name = UnitName(token) or name
        if UnitCreatureType then
            creatureType = UnitCreatureType(token) or creatureType
        end
    end

    if creatureType and string.lower(tostring(creatureType)) == "totem" then
        return true
    end

    return self:IsLikelyTemporaryObjectName(name)
end

function addon:IsDeadUnitToken(token)
    if not token or not UnitExists(token) then
        return false
    end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost(token) then
        return true
    end
    local maxHealth = UnitHealthMax and (UnitHealthMax(token) or 0) or 0
    local health = UnitHealth and (UnitHealth(token) or 0) or 0
    return maxHealth > 0 and health <= 0
end

function addon:MarkTargetDead(target, now)
    if not target then
        return
    end
    now = now or GetTime()
    target.dead = true
    target.deadAt = target.deadAt or now
    target.health = 0
    target.inCombat = false
    target.lastSeen = now
    target.lastCombatSeen = now
    if target.auras then
        clearTable(target.auras)
    end
end

function addon:IsLiveTokenForTarget(target)
    if not target or not target.unitToken then
        return false
    end
    local token = target.unitToken
    return UnitExists(token) and UnitGUID(token) == target.guid
end

function addon:IsUnitTokenInCombat(token)
    if not token or not UnitExists(token) then
        return false
    end
    if UnitAffectingCombat then
        local ok, inCombat = pcall(UnitAffectingCombat, token)
        return ok and inCombat and true or false
    end
    return false
end

function addon:MarkTargetCombatObserved(target, now)
    if not target then
        return
    end
    if target.dead then
        return
    end
    now = now or GetTime()
    target.engagedWithGroup = true
    target.engagedAt = target.engagedAt or now
    target.lastCombatSeen = now
    target.lastSeen = now
end

function addon:GetGroupOwnerTokenForTargetToken(token)
    token = tostring(token or "")
    if token == "pettarget" then
        return "pet"
    end
    local raidOwner = string.match(token, "^(raid%d+)target")
    if raidOwner then
        return raidOwner
    end
    local partyOwner = string.match(token, "^(party%d+)target")
    if partyOwner then
        return partyOwner
    end
    return nil
end

function addon:TokenImpliesGroupEngagement(token)
    if not token or not UnitExists(token) then
        return false
    end
    if not UnitCanAttack("player", token) then
        return false
    end

    local owner = self:GetGroupOwnerTokenForTargetToken(token)
    if owner then
        if owner == "pet" and UnitExists("pet") then
            return true
        end
        if UnitExists(owner) then
            if self:IsUnitTokenInCombat(owner) then
                return true
            end
            local targetTarget = token .. "target"
            if UnitExists(targetTarget) and UnitGUID(targetTarget) == UnitGUID(owner) then
                return true
            end
        end
    end

    local targetTarget = token .. "target"
    if UnitExists(targetTarget) and self:IsKnownGroupUnitGUID(UnitGUID(targetTarget)) then
        return true
    end

    return false
end

function addon:ShouldCreateFromObservedToken(token)
    if token == "target" then
        return true, "player-selected"
    end
    if self:TokenImpliesGroupEngagement(token) then
        return true, "group-live-token"
    end
    return false, nil
end

function addon:GetCandidateUnitTokens()
    local tokens = self.candidateTokens
    if not tokens then
        tokens = {}
        self.candidateTokens = tokens
    end
    clearTable(tokens)

    local function add(token)
        table.insert(tokens, token)
    end

    add("target")
    add("focus")
    add("mouseover")
    add("targettarget")
    add("focustarget")
    add("pettarget")
    for i = 1, 5 do
        add("boss" .. i)
        add("boss" .. i .. "target")
    end

    local raidCount = GetNumRaidMembers and GetNumRaidMembers() or 0
    if raidCount and raidCount > 0 then
        for i = 1, raidCount do
            add("raid" .. i .. "target")
            add("raid" .. i .. "targettarget")
        end
    else
        local partyCount = GetNumPartyMembers and GetNumPartyMembers() or 0
        for i = 1, partyCount do
            add("party" .. i .. "target")
            add("party" .. i .. "targettarget")
        end
    end

    return tokens
end

function addon:ResolveBestTokenForGUID(guid)
    if not guid then
        return nil
    end
    local profile = self:GetProfile()
    if profile.preferCurrentTargetToken and UnitExists("target") and UnitGUID("target") == guid then
        return "target"
    end
    if UnitExists("mouseover") and UnitGUID("mouseover") == guid then
        return "mouseover"
    end
    if UnitExists("focus") and UnitGUID("focus") == guid then
        return "focus"
    end
    for _, token in ipairs(self:GetCandidateUnitTokens()) do
        if UnitExists(token) and UnitGUID(token) == guid then
            return token
        end
    end
    return nil
end

function addon:ScanUnitTokens()
    local profile = self:GetProfile()
    if not profile.enabled then
        return
    end

    clearTable(self.unitIndex)
    for _, token in ipairs(self:GetCandidateUnitTokens()) do
        local allowCreate, reason = self:ShouldCreateFromObservedToken(token)
        self:ScanUnitToken(token, allowCreate, reason)
    end
end

function addon:ScanUnitToken(token, allowCreate, entryReason)
    if not token or not UnitExists(token) then
        return
    end
    local guid = UnitGUID(token)
    if not guid then
        return
    end

    local name = UnitName(token)
    if not name or name == "" or self:IsIgnoredName(name) then
        return
    end

    local unitDead = self:IsDeadUnitToken(token)
    local target = self.targets[guid]
    if unitDead and target then
        target.name = name
        target.maxHealth = UnitHealthMax(token) or target.maxHealth or 0
        target.unitToken = token
        target.unitTokenSeen = GetTime()
        target.hadLiveToken = true
        target.lastLiveTokenSeen = target.unitTokenSeen
        self:MarkTargetDead(target, GetTime())
        return
    end

    local profile = self:GetProfile()
    if profile.showOnlyHostile and not UnitCanAttack("player", token) then
        return
    end
    if not target and allowCreate then
        if unitDead then
            return
        end
        target = self:GetOrCreateTarget(guid, name, entryReason)
    end
    if not target then
        return
    end

    local now = GetTime()
    target.lastSeen = now
    if unitDead then
        target.name = name
        target.maxHealth = UnitHealthMax(token) or target.maxHealth or 0
        target.unitToken = token
        target.unitTokenSeen = now
        target.hadLiveToken = true
        target.lastLiveTokenSeen = now
        self:MarkTargetDead(target, now)
        return
    end
    if entryReason == "group-live-token" or (allowCreate and self:TokenImpliesGroupEngagement(token)) then
        target.entryReason = target.entryReason or entryReason or "group-live-token"
        self:MarkTargetCombatObserved(target, now)
    elseif entryReason == "player-selected" then
        target.selectedByPlayer = true
        target.selectedAt = target.selectedAt or now
    end
    target.health = UnitHealth(token) or 0
    target.maxHealth = UnitHealthMax(token) or 0
    target.level = UnitLevel(token)
    target.classification = UnitClassification(token)
    target.creatureType = UnitCreatureType and UnitCreatureType(token) or target.creatureType
    target.isTemporaryObject = target.isTemporaryObject or self:IsLikelyTemporaryObject(target, token)

    target.dead = false
    target.deadAt = nil
    local mark = GetRaidTargetIndex(token) or 0
    if mark > 0 then
        self:ClearRaidMarkFromOtherTargets(guid, mark)
        target.markSeen = GetTime()
    else
        target.markSeen = nil
    end
    target.mark = mark
    target.unitToken = token
    target.unitTokenSeen = GetTime()
    target.hadLiveToken = true
    target.lastLiveTokenSeen = target.unitTokenSeen
    target.inCombat = self:IsUnitTokenInCombat(token)
    if target.inCombat and target.engagedWithGroup then
        target.lastCombatSeen = GetTime()
    end
    self.unitIndex[guid] = token

    self:ScanUnitDebuffs(target, token)
end

function addon:ScanUnitDebuffs(target, token)
    if not target or not token then
        return
    end

    local found = {}
    for index = 1, 40 do
        local name, rank, icon, count, dispelType, duration, expirationTime, caster, isStealable, shouldConsolidate, spellId = UnitDebuff(token, index)
        if not name then
            break
        end
        local isMine = caster == "player" or caster == "pet" or caster == "vehicle"
        if self:ShouldTrackAura(name, spellId, isMine, "DEBUFF") then
            local actualDuration, actualExpiration = self:GetAuraDuration(name, duration, expirationTime)
            local key = spellId and tostring(spellId) or string.lower(name)
            found[key] = true
            self:UpsertAura(target, {
                name = name,
                spellId = spellId,
                icon = icon,
                count = count,
                dispelType = dispelType,
                duration = actualDuration,
                expires = actualExpiration,
                sourceName = caster,
                sourceGUID = nil,
                isMine = isMine,
                fromUnitScan = true,
            })
        end
    end

    for key, aura in pairs(target.auras) do
        if aura.fromUnitScan and aura.sourceName == "player" and not found[key] then
            target.auras[key] = nil
        end
    end
end


function addon:PrunePostCombatTargets()
    for guid, target in pairs(self.targets) do
        if target then
            local hasRaidMark = (tonumber(target.mark) or 0) > 0
            local auraCount = 0
            if target.auras then
                for _ in pairs(target.auras) do
                    auraCount = auraCount + 1
                end
            end

            local liveToken = self:ResolveBestTokenForGUID(guid)
            if liveToken and self:IsDeadUnitToken(liveToken) then
                target.unitToken = liveToken
                target.unitTokenSeen = GetTime()
                self:MarkTargetDead(target, GetTime())
            elseif target.engagedWithGroup and not target.dead and not hasRaidMark and auraCount == 0 and not liveToken then
                self.targets[guid] = nil
            end
        end
    end
end

function addon:IsPlayerActuallyInCombat()
    if InCombatLockdown and InCombatLockdown() then
        return true
    end
    if UnitAffectingCombat then
        local ok, inCombat = pcall(UnitAffectingCombat, "player")
        if ok and inCombat then
            return true
        end
    end
    return self.inCombat and true or false
end

function addon:GetTargetAuraCount(target)
    if not target or not target.auras then
        return 0
    end
    local count = 0
    for _ in pairs(target.auras) do
        count = count + 1
    end
    return count
end

function addon:ShouldRemoveUnresolvedOutOfCombatTarget(target, now, hasLiveToken, hasRaidMark, auraCount)
    if not target or target.dead then
        return false
    end
    if not target.engagedWithGroup then
        return false
    end
    if hasLiveToken or hasRaidMark or auraCount > 0 then
        return false
    end
    if self:IsPlayerActuallyInCombat() then
        return false
    end

    local removeAfter = tonumber(self:GetProfile().removeOutOfCombatUnresolvedAfter) or 2.5
    local lastUsefulUpdate = target.lastCombatSeen or target.lastLiveTokenSeen or target.unitTokenSeen or target.lastSeen or target.createdAt or now
    return now - lastUsefulUpdate > removeAfter
end

function addon:PurgeTargets()
    local now = GetTime()
    local profile = self:GetProfile()
    for guid, target in pairs(self.targets) do
        for key, aura in pairs(target.auras) do
            if aura.expires and aura.expires > 0 and aura.expires + 1 < now then
                target.auras[key] = nil
            end
        end

        local auraCount = self:GetTargetAuraCount(target)

        local hasRaidMark = (tonumber(target.mark) or 0) > 0
        local hasLiveToken = self:IsLiveTokenForTarget(target)
        target.isTemporaryObject = target.isTemporaryObject or self:IsLikelyTemporaryObject(target, nil)
        local isTemporaryObject = target.isTemporaryObject and true or false
        local temporaryObjectAfter = tonumber(profile.removeTemporaryObjectAfter) or 3
        local tokenInCombat = false
        if hasLiveToken then
            tokenInCombat = self:IsUnitTokenInCombat(target.unitToken)
            target.inCombat = tokenInCombat
            if tokenInCombat and target.engagedWithGroup then
                target.lastCombatSeen = now
            end
        else
            target.inCombat = false
        end

        local lastCombatSeen = target.lastCombatSeen or target.engagedAt or target.lastSeen or target.createdAt or now
        local lostCombatAfter = tonumber(profile.removeLostCombatAfter) or 45
        local lostCombatTarget = target.engagedWithGroup
            and not target.dead
            and not hasRaidMark
            and not tokenInCombat
            and (now - lastCombatSeen > lostCombatAfter)

        local keepUntilDeath = target.engagedWithGroup and not target.dead and not lostCombatTarget
        local removeDeadAfter = tonumber(profile.removeDeadAfter) or 8
        if isTemporaryObject and temporaryObjectAfter < removeDeadAfter then
            removeDeadAfter = temporaryObjectAfter
        end
        local temporaryObjectLost = isTemporaryObject
            and not hasLiveToken
            and (now - (target.lastLiveTokenSeen or target.unitTokenSeen or target.lastSeen or target.createdAt or now) > temporaryObjectAfter)
        local unresolvedOutOfCombatTarget = self:ShouldRemoveUnresolvedOutOfCombatTarget(target, now, hasLiveToken, hasRaidMark, auraCount)

        if target.dead and target.deadAt and now - target.deadAt > removeDeadAfter then
            self.targets[guid] = nil
        elseif unresolvedOutOfCombatTarget then
        elseif temporaryObjectLost then
            self.targets[guid] = nil
        elseif lostCombatTarget then
            self.targets[guid] = nil
        elseif not keepUntilDeath and not hasRaidMark and auraCount == 0 and now - (target.lastSeen or 0) > (profile.removeEmptyAfter or 12) then
            self.targets[guid] = nil
        elseif target.unitToken and now - (target.unitTokenSeen or 0) > (profile.staleUnitSeconds or 2) then
            local token = self:ResolveBestTokenForGUID(guid)
            target.unitToken = token
            target.unitTokenSeen = token and now or 0
        end
    end
end



function addon:BuildTargetExactMacroText(name)
    name = tostring(name or "")
    name = string.gsub(name, "[\r\n]", " ")
    name = self:Trim(name)
    if name == "" then
        return nil
    end
    return "/targetexact " .. name
end

function addon:TryTargetByNameFallback(name)
    local macroText = self:BuildTargetExactMacroText(name)
    if not macroText then
        return false, "empty name"
    end

    if TargetByName then
        local ok = pcall(TargetByName, name, true)
        if ok then
            return true
        end
    end

    if TargetUnit then
        local ok = pcall(TargetUnit, name, true)
        if ok then
            return true
        end
        ok = pcall(TargetUnit, name)
        if ok then
            return true
        end
    end

    if RunMacroText then
        local ok = pcall(RunMacroText, macroText)
        if ok then
            return true
        end
        ok = pcall(RunMacroText, "/target " .. tostring(name or ""))
        if ok then
            return true
        end
    end

    return false, "no supported name-target API is available"
end


function addon:FindVisibleTokenByExactName(name, exceptGUID)
    if not name or name == "" then
        return nil, nil
    end
    for _, token in ipairs(self:GetCandidateUnitTokens()) do
        if UnitExists(token) and UnitName(token) == name then
            local guid = UnitGUID(token)
            if guid and guid ~= exceptGUID then
                return token, guid
            end
        end
    end
    return nil, nil
end

function addon:IsNameTargetFallbackSafe(target)
    if not target or not target.name or target.name == "" then
        return false, "empty target name"
    end
    if target.duplicateCount and target.duplicateCount > 1 then
        return false, "same-name targets are tracked"
    end
    local token, guid = self:FindVisibleTokenByExactName(target.name, target.guid)
    if token and guid then
        return false, "a visible same-name unit has another GUID"
    end
    if target.nameFallbackMismatchAt then
        return false, "previous name fallback selected another GUID"
    end
    return true
end

function addon:RecordNameFallbackResult(target)
    if not target or not target.guid then
        return
    end
    if UnitExists("target") and UnitName("target") == target.name then
        local selectedGUID = UnitGUID("target")
        if selectedGUID and selectedGUID ~= target.guid then
            target.nameFallbackMismatchAt = GetTime()
            self:Print("name fallback selected another " .. tostring(target.name) .. "; disabling name fallback for this row")
            self:ScheduleRefresh()
        end
    end
end

function addon:TargetListTarget(target)
    if not target then
        return false
    end

    local inCombat = InCombatLockdown and InCombatLockdown()
    if inCombat then
        self:Print("cannot target " .. tostring(target.name) .. ": direct targeting is protected in combat unless the row was already bound to a live unit token")
        return false
    end

    local token = self:ResolveBestTokenForGUID(target.guid) or target.unitToken
    if token and UnitExists(token) and UnitGUID(token) == target.guid and TargetUnit then
        local ok, err = pcall(TargetUnit, token)
        if ok then
            return true
        end
        self:Print("cannot target " .. tostring(target.name) .. ": TargetUnit failed - " .. tostring(err))
        return false
    end

    local profile = self:GetProfile()
    if profile.allowNameTargetFallback and target.name then
        local safe, unsafeReason = self:IsNameTargetFallbackSafe(target)
        if safe then
            local ok, reason = self:TryTargetByNameFallback(target.name)
            if ok then
                self:RecordNameFallbackResult(target)
                return true
            end
            self:Print("cannot target " .. tostring(target.name) .. ": " .. tostring(reason))
            return false
        end
        self:Print("cannot target " .. tostring(target.name) .. ": unsafe name fallback - " .. tostring(unsafeReason))
        return false
    end

    self:Print("cannot target " .. tostring(target.name) .. ": no live unit token is available; name fallback is disabled or unsafe")
    return false
end
