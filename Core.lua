local addonName, addon = ...
if not addon then
    addon = {}
end

_G.NerdyTargetList = addon
_G.NTL = addon

addon.name = addonName or "NerdyTargetList"
addon.displayName = "Nerdy Target List"
addon.version = "0.2.0"
addon.targets = {}
addon.sortedTargets = {}
addon.unitIndex = {}
addon.pendingRefresh = false
addon.inCombat = false

local defaults = {
    profile = {
        schemaVersion = 14,
        enabled = true,
        locked = false,
        clickThrough = false,
        showBackground = true,
        showTitle = true,
        showTargetCount = false,
        showMinimapButton = true,
        showOnlyHostile = true,
        showOtherCasters = true,
        trackAllPlayerDebuffs = true,
        trackRegistryDebuffsFromOthers = true,
        clickTargeting = true,
        allowNameTargetFallback = false,
        enableMouseoverUnitFrames = true,
        preferCurrentTargetToken = true,
        compactRows = true,
        showRowBorders = true,
        showRowDetails = false,
        autoShrink = true,
        showTargetIndicator = false,
        showRaidIcons = true,
        showHealthBar = true,
        showUnitName = true,
        showHealthText = true,
        showDuplicateIndex = true,
        useModernStyle = false,
        smartNameShortening = true,
        showResizeGrip = true,
        invertBars = false,
        expandUpwards = false,
        scale = 1,
        alpha = 0.95,
        width = 170,
        healthWidth = 170,
        rowHeight = 22,
        rows = 10,
        columns = 1,
        fontSize = 11,
        curseTimerSize = 11,
        iconSize = 16,
        targetIndicatorSize = 10,
        auraIconSize = 16,
        auraSpacing = 2,
        spacing = 3,
        auraSlots = 5,
        barTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        refreshInterval = 0.20,
        staleUnitSeconds = 2.00,
        removeDeadAfter = 8,
        removeEmptyAfter = 12,
        removeLostCombatAfter = 45,
        removeTemporaryObjectAfter = 3,
        markPriority = { 8, 7, 6, 5, 4, 3, 2, 1, 0 },
        sortCurrentTargetFirst = false,
        ignoredNames = "",
        trackedSpellNames = "",
        debug = false,
        taintDebug = false,
        colors = {
            background = { 0.02, 0.015, 0.01, 0.78 },
            border = { 0.52, 0.42, 0.25, 0.95 },
            row = { 0.04, 0.025, 0.015, 0.78 },
            rowHighlight = { 0.25, 0.22, 0.12, 0.70 },
            text = { 0.92, 0.92, 0.92, 1.00 },
            subtext = { 0.70, 0.70, 0.70, 1.00 },
            ownAura = { 0.35, 0.85, 0.35, 1.00 },
            otherAura = { 0.65, 0.65, 0.65, 1.00 },
            expiringAura = { 1.00, 0.45, 0.20, 1.00 },
            expiredAura = { 0.40, 0.40, 0.40, 0.75 },
        },
        frame = {
            point = "CENTER",
            relativePoint = "CENTER",
            x = 0,
            y = 0,
        },
        minimapButton = {
            point = "TOPRIGHT",
            relativePoint = "TOPRIGHT",
            x = -135,
            y = -85,
            size = 34,
        },
    },
    customDurations = {},
}

local function copyTable(src)
    local dst = {}
    if src then
        for k, v in pairs(src) do
            if type(v) == "table" then
                dst[k] = copyTable(v)
            else
                dst[k] = v
            end
        end
    end
    return dst
end

local function mergeDefaults(dst, src)
    if type(dst) ~= "table" then
        dst = {}
    end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = mergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function addon:Debug(message)
    if self.db and self.db.profile and self.db.profile.debug then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffNTL:|r " .. tostring(message))
    end
end

function addon:Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffNerdyTargetList:|r " .. tostring(message))
end

function addon:GetProfile()
    return self.db and self.db.profile or defaults.profile
end

function addon:ApplyCompactDefaultMigration(profile)
    if not profile then
        return
    end

    local previousSchemaVersion = tonumber(profile.schemaVersion) or 0
    if previousSchemaVersion == defaults.profile.schemaVersion then
        return
    end

    profile.schemaVersion = defaults.profile.schemaVersion
    profile.showTitle = true
    profile.showTargetCount = false
    profile.showBackground = true
    profile.compactRows = true
    profile.showRowBorders = true
    profile.showRowDetails = false
    profile.autoShrink = true
    profile.showTargetIndicator = true
    profile.showRaidIcons = true
    profile.showHealthBar = true
    profile.showUnitName = true
    profile.showHealthText = true
    profile.showDuplicateIndex = true
    profile.useModernStyle = false
    profile.smartNameShortening = true
    profile.showResizeGrip = true
    profile.invertBars = false
    profile.expandUpwards = false
    profile.width = 130
    profile.healthWidth = 130
    profile.rowHeight = 18
    profile.rows = 10
    profile.columns = 1
    profile.fontSize = 10
    profile.curseTimerSize = 11
    profile.iconSize = 16
    profile.targetIndicatorSize = 8
    profile.auraIconSize = 16
    profile.auraSpacing = 2
    profile.spacing = 4
    profile.auraSlots = 5
    profile.barTexture = "Interface\\TargetingFrame\\UI-StatusBar"
    if previousSchemaVersion < 8 then
        profile.removeLostCombatAfter = 45
    end
    if previousSchemaVersion < 9 then
        profile.allowNameTargetFallback = false
    end
    if previousSchemaVersion < 10 then
        profile.allowNameTargetFallback = false
    end
    if previousSchemaVersion < 11 then
        profile.removeTemporaryObjectAfter = 3
    end
    if previousSchemaVersion < 12 then
        profile.showBackground = true
        profile.showRowBorders = true
        profile.useModernStyle = false
        profile.smartNameShortening = true
        profile.showResizeGrip = true
        profile.healthWidth = math.max(tonumber(profile.healthWidth) or 100, 130)
        profile.width = profile.healthWidth
        profile.rowHeight = math.max(tonumber(profile.rowHeight) or 16, 18)
        profile.fontSize = math.max(tonumber(profile.fontSize) or 9, 10)
        if type(profile.colors) == "table" then
            profile.colors.background = { 0.03, 0.02, 0.01, 0.78 }
            profile.colors.border = { 0.72, 0.56, 0.30, 0.95 }
            profile.colors.row = { 0.05, 0.03, 0.02, 0.72 }
        end
    end
    if previousSchemaVersion < 13 then
        profile.showTargetIndicator = false
        profile.showBackground = true
        profile.showRowBorders = true
        profile.useModernStyle = false
        profile.healthWidth = math.max(tonumber(profile.healthWidth) or 130, 170)
        profile.width = profile.healthWidth
        profile.rowHeight = math.max(tonumber(profile.rowHeight) or 18, 22)
        profile.fontSize = math.max(tonumber(profile.fontSize) or 10, 11)
        profile.spacing = math.max(tonumber(profile.spacing) or 3, 3)
        if type(profile.colors) == "table" then
            profile.colors.background = { 0.02, 0.015, 0.01, 0.78 }
            profile.colors.border = { 0.52, 0.42, 0.25, 0.95 }
            profile.colors.row = { 0.04, 0.025, 0.015, 0.78 }
        end
    end
    if previousSchemaVersion < 14 then
        profile.allowNameTargetFallback = false
    end
end

function addon:ResetProfile()
    NerdyTargetListDB = copyTable(defaults)
    self.db = NerdyTargetListDB
    self:RebuildConfigurationCaches()
    self:ApplyLayout()
    self:RefreshAll()
    self:ApplyMinimapButtonLayout()
    self:Print("profile reset")
end

function addon:RebuildConfigurationCaches()
    local profile = self:GetProfile()
    self.markRanks = {}
    for index, mark in ipairs(profile.markPriority or defaults.profile.markPriority) do
        self.markRanks[tonumber(mark) or 0] = index
    end
    if not self.markRanks[0] then
        self.markRanks[0] = 99
    end

    self.ignoredNameParts = {}
    local ignored = profile.ignoredNames or ""
    for part in string.gmatch(ignored, "[^,]+") do
        part = self:Trim(part)
        if part ~= "" then
            table.insert(self.ignoredNameParts, string.lower(part))
        end
    end

    self.trackedNameOverrides = {}
    local tracked = profile.trackedSpellNames or ""
    for part in string.gmatch(tracked, "[^,]+") do
        part = self:Trim(part)
        if part ~= "" then
            self.trackedNameOverrides[string.lower(part)] = true
        end
    end
end

function addon:IsIgnoredName(name)
    if not name then
        return false
    end
    local lower = string.lower(name)
    for _, part in ipairs(self.ignoredNameParts or {}) do
        if string.find(lower, part, 1, true) then
            return true
        end
    end
    return false
end

function addon:IsTrackedByName(name)
    if not name then
        return false
    end
    if self.trackedNameOverrides and self.trackedNameOverrides[string.lower(name)] then
        return true
    end
    return self.spellDurations and self.spellDurations[string.lower(name)] ~= nil
end

function addon:InitializeDatabase()
    if type(NerdyTargetListDB) ~= "table" then
        if type(NerdyTargetLedgerDB) == "table" then
            NerdyTargetListDB = NerdyTargetLedgerDB
        else
            NerdyTargetListDB = copyTable(defaults)
        end
    else
        NerdyTargetListDB = mergeDefaults(NerdyTargetListDB, defaults)
    end

    NerdyTargetListDB = mergeDefaults(NerdyTargetListDB, defaults)
    self:ApplyCompactDefaultMigration(NerdyTargetListDB.profile)
    self.db = NerdyTargetListDB
    self:RebuildConfigurationCaches()
end

function addon:OnAddonLoaded(loadedName)
    if loadedName ~= self.name then
        return
    end
    self:InitializeDatabase()
    self:InitializeSpellRegistry()
    self:InitializeTracker()
    self:InitializeUI()
    self:InitializeOptions()
    self:InitializeMinimapButton()
    self:RegisterSlashCommands()
    self:Print("loaded. Use /ntl or the movable button to open settings.")
end


function addon:SetTaintLog(enabled)
    local value = enabled and "1" or "0"
    if SetCVar then
        SetCVar("taintLog", value)
        self:Print("taintLog " .. value .. ". Reload the UI before reproducing; then inspect Logs\\taint.log after logout/client exit.")
        return true
    end
    self:Print("SetCVar is unavailable on this client; use /console taintLog " .. value .. " manually")
    return false
end

function addon:DescribeRowClickContext(context)
    if not context then
        return "no row click context"
    end
    return "button=" .. tostring(context.button)
        .. ", combat=" .. tostring(context.combat)
        .. ", name=" .. tostring(context.name)
        .. ", guid=" .. tostring(context.guid)
        .. ", secureUnit=" .. tostring(context.secureUnit)
        .. ", visualUnit=" .. tostring(context.visualUnit)
        .. ", boundGUID=" .. tostring(context.boundGUID)
        .. ", nameFallback=" .. tostring(context.secureNameFallback)
        .. ", stale=" .. tostring(context.secureUnitStale)
end

function addon:DescribeSecureUpdateContext(context)
    if not context then
        return "no secure update context"
    end
    return "combat=" .. tostring(context.combat)
        .. ", name=" .. tostring(context.name)
        .. ", guid=" .. tostring(context.guid)
        .. ", unit=" .. tostring(context.unit)
        .. ", clickTargeting=" .. tostring(context.clickTargeting)
        .. ", nameFallback=" .. tostring(context.nameFallback)
end

function addon:RecordProtectedAction(event, blockedAddon, protectedFunction)
    local name = tostring(blockedAddon or "unknown")
    local fn = tostring(protectedFunction or "unknown")
    self.lastProtectedAction = {
        time = GetTime and GetTime() or 0,
        event = tostring(event),
        addon = name,
        fn = fn,
        combat = InCombatLockdown and InCombatLockdown() or false,
        pendingLayout = self.pendingLayout and true or false,
        rowClick = self.lastRowClickContext,
        secureUpdate = self.lastSecureUpdateContext,
    }

    if name == self.name or name == "NerdyTargetList" or (self.db and self.db.profile and self.db.profile.taintDebug) then
        self:Print(event .. ": addon=" .. name .. ", function=" .. fn .. ", combat=" .. tostring(self.lastProtectedAction.combat))
        if self.lastRowClickContext then
            self:Print("last row click: " .. self:DescribeRowClickContext(self.lastRowClickContext))
        end
        if self.lastSecureUpdateContext then
            self:Print("last secure update: " .. self:DescribeSecureUpdateContext(self.lastSecureUpdateContext))
        end
    end
end

function addon:PrintDiagnostics()
    self:Print("version " .. tostring(self.version))
    self:Print("combat=" .. tostring(InCombatLockdown and InCombatLockdown())
        .. ", targets=" .. tostring(self.sortedTargets and #self.sortedTargets or 0)
        .. ", rows=" .. tostring(self.rows and #self.rows or 0))
    self:Print("last row click: " .. self:DescribeRowClickContext(self.lastRowClickContext))
    self:Print("last secure update: " .. self:DescribeSecureUpdateContext(self.lastSecureUpdateContext))
    if self.lastProtectedAction then
        self:Print("last protected action: " .. tostring(self.lastProtectedAction.event)
            .. ", addon=" .. tostring(self.lastProtectedAction.addon)
            .. ", function=" .. tostring(self.lastProtectedAction.fn)
            .. ", combat=" .. tostring(self.lastProtectedAction.combat))
    else
        self:Print("last protected action: none seen by NTL")
    end
end

function addon:GetHoveredUnitToken()
    if self.hoveredRow and self.GetValidatedRowToken then
        return self:GetValidatedRowToken(self.hoveredRow, self.hoveredRow.targetData)
    end
    return nil
end

function addon:GetHoveredTargetGUID()
    if self.hoveredRow and self.hoveredRow.targetData then
        return self.hoveredRow.targetData.guid
    end
    return nil
end

function addon:RegisterSlashCommands()
    SLASH_NERDYTARGETLIST1 = "/ntl"
    SLASH_NERDYTARGETLIST2 = "/nerdytargetlist"
    SLASH_NERDYTARGETLIST3 = "/nerdytargetledger"
    SlashCmdList.NERDYTARGETLIST = function(msg)
        msg = self:Trim(msg or "")
        local lower = string.lower(msg)
        if lower == "" or lower == "options" or lower == "config" then
            self:ToggleOptions()
        elseif lower == "show" then
            self:ShowMainFrame()
        elseif lower == "hide" then
            self:HideMainFrame()
        elseif lower == "lock" then
            self.db.profile.locked = true
            self:ApplyLayout()
            self:Print("frame locked")
        elseif lower == "unlock" then
            self.db.profile.locked = false
            self:ApplyLayout()
            self:Print("frame unlocked")
        elseif lower == "reset" then
            self:ResetProfile()
        elseif lower == "clear" then
            self.targets = {}
            self.sortedTargets = {}
            self:RefreshAll()
            self:Print("tracked targets cleared")
        elseif lower == "debug" then
            self.db.profile.debug = not self.db.profile.debug
            self:Print("debug " .. tostring(self.db.profile.debug))
        elseif lower == "taint" then
            self.db.profile.taintDebug = not self.db.profile.taintDebug
            self:Print("taint debug " .. tostring(self.db.profile.taintDebug))
        elseif lower == "taintlog on" then
            self:SetTaintLog(true)
        elseif lower == "taintlog off" then
            self:SetTaintLog(false)
        elseif lower == "diag" or lower == "diagnostics" then
            self:PrintDiagnostics()
        else
            self:Print("commands: /ntl, /ntl lock, /ntl unlock, /ntl reset, /ntl clear, /ntl show, /ntl hide, /ntl debug, /ntl taint, /ntl taintlog on, /ntl taintlog off, /ntl diag")
        end
    end
end

addon.eventFrame = CreateFrame("Frame")
addon.eventFrame:RegisterEvent("ADDON_LOADED")
addon.eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
addon.eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
addon.eventFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
addon.eventFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
addon.eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        addon:OnAddonLoaded(...)
    elseif event == "PLAYER_REGEN_DISABLED" then
        addon.inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        addon.inCombat = false
        addon:ApplyDeferredSecureAttributes()
        if addon.pendingLayout then
            addon.pendingLayout = false
            addon:ApplyLayout()
        else
            addon:RefreshAll()
        end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        addon:RecordProtectedAction(event, ...)
    end
end)
