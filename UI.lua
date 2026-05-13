local _, addon = ...

local ROOT_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 8,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

local HEALTH_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    tile = true,
    tileSize = 16,
    edgeSize = 8,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

local HEALTH_BORDER = {
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local GAME_ROW_BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local MODERN_ROOT_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local MODERN_ROW_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

local MODERN_HEALTH_BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

local MODERN_HEALTH_BORDER = {
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 1,
    insets = { left = 0, right = 0, top = 0, bottom = 0 },
}

local MODERN_BAR_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local DEFAULT_BAR_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local TARGET_LEFT_TEXTURE = "Interface\\AddOns\\NerdyTargetList\\img\\target-left"
local TARGET_RIGHT_TEXTURE = "Interface\\AddOns\\NerdyTargetList\\img\\target-right"

local function safeSetBackdrop(frame, backdrop)
    if frame and frame.SetBackdrop then
        frame:SetBackdrop(backdrop)
    end
end

local function getTableLength(t)
    local count = 0
    if t then
        for _ in pairs(t) do
            count = count + 1
        end
    end
    return count
end

function addon:InitializeUI()
    local frame = CreateFrame("Frame", "NerdyTargetListFrame", UIParent)
    self.mainFrame = frame
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", function(selfFrame)
        addon:StartMainFrameDrag(selfFrame)
    end)
    frame:SetScript("OnDragStop", function(selfFrame)
        addon:StopMainFrameDrag(selfFrame)
    end)

    frame.caption = frame:CreateFontString(nil, "HIGH", "GameFontWhite")
    frame.caption:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -2)
    frame.caption:SetTextColor(1, 1, 1, 1)
    frame.caption:SetText("Nerdy Target List")

    frame.status = frame:CreateFontString(nil, "HIGH", "GameFontHighlightSmall")
    frame.status:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -2)
    frame.status:SetText("")

    frame.resizeGrip = CreateFrame("Button", nil, frame)
    if frame.resizeGrip.SetFrameLevel then
        frame.resizeGrip:SetFrameLevel(frame:GetFrameLevel() + 50)
    end
    frame.resizeGrip:SetWidth(14)
    frame.resizeGrip:SetHeight(14)
    frame.resizeGrip:EnableMouse(true)
    frame.resizeGrip:RegisterForDrag("LeftButton")
    frame.resizeGrip:SetScript("OnDragStart", function()
        addon:StartMainFrameResize()
    end)
    frame.resizeGrip:SetScript("OnDragStop", function()
        addon:StopMainFrameResize()
    end)
    frame.resizeGrip.texture = frame.resizeGrip:CreateTexture(nil, "OVERLAY")
    frame.resizeGrip.texture:SetAllPoints(frame.resizeGrip)
    frame.resizeGrip.texture:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")

    self.rows = {}
    self:ApplyLayout()
    frame:Show()
end

local function getCursorInUIParentScale()
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale() or 1
    return x / scale, y / scale
end

local function getFrameTopLeft(frame)
    if not frame then
        return 0, 0
    end
    local left = frame:GetLeft()
    local top = frame:GetTop()
    if left and top then
        return left, top
    end
    local point, _, _, x, y = frame:GetPoint(1)
    return x or 0, y or 0
end

function addon:StartMainFrameDrag(frame)
    local profile = self:GetProfile()
    if profile.locked or (InCombatLockdown and InCombatLockdown()) then
        return
    end

    frame = frame or self.mainFrame
    if not frame then
        return
    end

    local cursorX, cursorY = getCursorInUIParentScale()
    local left, top = getFrameTopLeft(frame)
    self.draggingMainFrame = true
    self.mainFrameDrag = {
        frame = frame,
        cursorX = cursorX,
        cursorY = cursorY,
        left = left,
        top = top,
    }

    if not self.dragDriver then
        self.dragDriver = CreateFrame("Frame")
        self.dragDriver:SetScript("OnUpdate", function()
            addon:UpdateMainFrameDrag()
        end)
    end
    self.dragDriver:Show()
end

function addon:UpdateMainFrameDrag()
    local drag = self.mainFrameDrag
    if not drag or not drag.frame then
        return
    end
    local cursorX, cursorY = getCursorInUIParentScale()
    local dx = cursorX - drag.cursorX
    local dy = cursorY - drag.cursorY
    drag.frame:ClearAllPoints()
    drag.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", drag.left + dx, drag.top + dy)
end

function addon:StopMainFrameDrag(frame)
    if self.dragDriver then
        self.dragDriver:Hide()
    end
    frame = frame or (self.mainFrameDrag and self.mainFrameDrag.frame) or self.mainFrame
    if frame then
        self:SaveFramePosition(frame, self.db.profile.frame)
    end
    self.mainFrameDrag = nil
    self.suppressRowClickUntil = GetTime and (GetTime() + 0.15) or nil
    self.draggingMainFrame = false
end

function addon:StartMainFrameResize()
    local profile = self:GetProfile()
    if profile.locked or (InCombatLockdown and InCombatLockdown()) then
        return
    end

    local cursorX = getCursorInUIParentScale()
    self.resizingMainFrame = true
    self.mainFrameResize = {
        cursorX = cursorX,
        healthWidth = tonumber(profile.healthWidth) or 130,
        scale = tonumber(profile.scale) or 1,
        columns = math.max(1, self:GetConfiguredColumns()),
    }

    if not self.resizeDriver then
        self.resizeDriver = CreateFrame("Frame")
        self.resizeDriver:SetScript("OnUpdate", function()
            addon:UpdateMainFrameResize()
        end)
    end
    self.resizeDriver:Show()
end

function addon:UpdateMainFrameResize()
    local resize = self.mainFrameResize
    if not resize then
        return
    end
    local cursorX = getCursorInUIParentScale()
    local dx = (cursorX - resize.cursorX) / math.max(0.1, resize.scale or 1)
    local perColumnDelta = dx / math.max(1, resize.columns or 1)
    local profile = self:GetProfile()
    profile.healthWidth = self:Clamp((resize.healthWidth or 130) + perColumnDelta, 40, 600)
    profile.width = profile.healthWidth
    self:ApplyLayout()
end

function addon:StopMainFrameResize()
    if self.resizeDriver then
        self.resizeDriver:Hide()
    end
    self.mainFrameResize = nil
    self.resizingMainFrame = false
    if self.optionsFrame and self.optionsFrame:IsShown() then
        self:RefreshOptionsForm()
    end
end

function addon:SaveFramePosition(frame, storage)
    if not frame or not storage then
        return
    end
    local left, top = getFrameTopLeft(frame)
    storage.point = "TOPLEFT"
    storage.relativePoint = "BOTTOMLEFT"
    storage.x = left or 0
    storage.y = top or 0
end

function addon:RestoreFramePosition(frame, storage)
    frame:ClearAllPoints()
    if storage.point == "TOPLEFT" and storage.relativePoint == "BOTTOMLEFT" then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", storage.x or 0, storage.y or 0)
    else
        frame:SetPoint(storage.point or "CENTER", UIParent, storage.relativePoint or "CENTER", storage.x or 0, storage.y or 0)
    end
end

function addon:ShowMainFrame()
    if self.mainFrame then
        self.mainFrame:Show()
    end
end

function addon:HideMainFrame()
    if self.mainFrame then
        self.mainFrame:Hide()
    end
end

function addon:GetBarPadding()
    if self:IsModernStyle() then
        return 4
    end
    return 5
end

function addon:GetFirstSectionWidth()
    local profile = self:GetProfile()
    local size = 0
    if profile.showRaidIcons then
        size = size + self:Clamp(profile.iconSize, 8, 40)
    end
    if profile.showTargetIndicator then
        size = size + self:Clamp(profile.targetIndicatorSize or 8, 6, 24)
    end
    if size > 0 then
        size = size + self:GetBarPadding()
    end
    return math.max(1, size)
end

function addon:GetSecondSectionWidth()
    local profile = self:GetProfile()
    if profile.showHealthBar == false and profile.showUnitName == false then
        return 1
    end
    return self:Clamp(profile.healthWidth or profile.width or 130, 40, 600) + self:GetBarPadding()
end

function addon:GetThirdSectionWidth()
    local profile = self:GetProfile()
    local slots = self:Clamp(profile.auraSlots or 5, 1, 14)
    local icon = self:Clamp(profile.auraIconSize or 16, 8, 40)
    local spacing = self:Clamp(profile.auraSpacing or 2, 0, 12)
    return slots * icon + math.max(0, slots - 1) * spacing + self:GetBarPadding()
end

function addon:GetBarWidth()
    return self:GetFirstSectionWidth() + self:GetSecondSectionWidth() + self:GetThirdSectionWidth()
end

function addon:IsModernStyle()
    local profile = self:GetProfile()
    return profile and profile.useModernStyle and true or false
end

function addon:GetActiveBarTexture()
    local profile = self:GetProfile()
    if self:IsModernStyle() then
        return MODERN_BAR_TEXTURE
    end
    return profile.barTexture or DEFAULT_BAR_TEXTURE
end

function addon:GetNameTextMaxWidth(row)
    if not row or not row.healthBar then
        return 1
    end
    local width = row.healthBar:GetWidth() or self:GetSecondSectionWidth()
    width = width - 6
    if self:GetProfile().showHealthText and row.hpText and row.hpText:IsShown() then
        width = width - ((row.hpText:GetWidth() or 34) + 4)
    end
    if row.duplicateText and row.duplicateText:IsShown() then
        width = width - ((row.duplicateText:GetWidth() or 20) + 4)
    end
    return math.max(1, width)
end

function addon:GetConfiguredRows()
    return self:Clamp(self:GetProfile().rows, 1, 40)
end

function addon:GetConfiguredColumns()
    return self:Clamp(self:GetProfile().columns or 1, 1, 10)
end

function addon:GetVisibleGridRows()
    local profile = self:GetProfile()
    local rows = self:GetConfiguredRows()
    if profile.autoShrink then
        local targets = self.sortedTargets and #self.sortedTargets or 0
        if targets <= 0 then
            return profile.showTitle and 0 or 1
        end
        return math.max(1, math.min(rows, math.ceil(targets / self:GetConfiguredColumns())))
    end
    return rows
end

function addon:GetVisibleSlotCount()
    local rows = self:GetVisibleGridRows()
    local columns = self:GetConfiguredColumns()
    return math.max(1, rows * columns)
end

function addon:CreateRow(index)
    local parent = self.mainFrame
    local button = CreateFrame("Button", "NerdyTargetListRow" .. index, parent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:EnableMouse(true)
    button:SetMovable(false)
    button:SetScript("OnDragStart", function()
        addon:StartMainFrameDrag(addon.mainFrame)
    end)
    button:SetScript("OnDragStop", function()
        addon:StopMainFrameDrag(addon.mainFrame)
    end)
    button:SetScript("PostClick", function(selfFrame, mouseButton)
        addon.lastRowClickContext = {
            time = GetTime and GetTime() or 0,
            button = mouseButton,
            combat = InCombatLockdown and InCombatLockdown() or false,
            name = selfFrame.targetData and selfFrame.targetData.name or nil,
            guid = selfFrame.targetData and selfFrame.targetData.guid or nil,
            secureUnit = selfFrame.secureUnit,
            visualUnit = selfFrame.visualUnit,
            boundGUID = selfFrame.boundGUID,
            secureNameFallback = selfFrame.secureNameFallback,
            secureUnitStale = selfFrame.secureUnitStale,
        }
        if addon.draggingMainFrame or (addon.suppressRowClickUntil and GetTime and GetTime() < addon.suppressRowClickUntil) then
            return
        end
        if mouseButton == "LeftButton" and addon:GetProfile().clickTargeting then
             if InCombatLockdown and InCombatLockdown() then
                if not selfFrame.secureUnit and not selfFrame.secureNameFallback then
                    addon:Print("cannot target " .. tostring(selfFrame.targetData and selfFrame.targetData.name or "unit") .. ": no pre-bound unit token or name macro is available in combat")
                end
                return
            end
            if selfFrame.secureNameFallback then
                addon:RecordNameFallbackResult(selfFrame.targetData)
            elseif not selfFrame.secureUnit then
                addon:TargetListTarget(selfFrame.targetData)
            end
        elseif mouseButton == "RightButton" then
            addon:ToggleOptions()
        end
    end)
    button:SetScript("OnEnter", function(selfFrame)
        addon.hoveredRow = selfFrame
        selfFrame.hovered = true
        addon:ApplyRowBorderState(selfFrame)
        addon:ShowRowTooltip(selfFrame)
    end)
    button:SetScript("OnLeave", function(selfFrame)
        if addon.hoveredRow == selfFrame then
            addon.hoveredRow = nil
        end
        selfFrame.hovered = false
        addon:ApplyRowBorderState(selfFrame)
        GameTooltip:Hide()
    end)

    button.firstSection = CreateFrame("Frame", nil, button)
    button.firstSection:EnableMouse(false)

    button.targetIndicator = button.firstSection:CreateTexture(nil, "OVERLAY")
    button.targetIndicator:Hide()

    button.mark = button.firstSection:CreateTexture(nil, "OVERLAY")
    button.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    button.mark:Hide()

    button.secondSection = CreateFrame("Frame", nil, button)
    button.secondSection:EnableMouse(false)

    button.healthBar = CreateFrame("StatusBar", nil, button.secondSection)
    button.healthBar:SetStatusBarTexture(DEFAULT_BAR_TEXTURE)
    button.healthBar:SetMinMaxValues(0, 100)
    button.healthBar:SetValue(0)
    safeSetBackdrop(button.healthBar, HEALTH_BACKDROP)
    button.healthBar:SetBackdropColor(0, 0, 0, 1)

    button.healthBorder = CreateFrame("Frame", nil, button.healthBar)
    safeSetBackdrop(button.healthBorder, HEALTH_BORDER)
    button.healthBorder:SetBackdropColor(0, 0, 0, 0)
    button.healthBorder:SetPoint("TOPLEFT", button.healthBar, "TOPLEFT", -2, 2)
    button.healthBorder:SetPoint("BOTTOMRIGHT", button.healthBar, "BOTTOMRIGHT", 2, -2)

    button.nameText = button.healthBar:CreateFontString(nil, "HIGH", "GameFontWhite")
    button.nameText:SetJustifyH("LEFT")
    button.nameText:SetJustifyV("MIDDLE")

    button.hpText = button.healthBar:CreateFontString(nil, "HIGH", "GameFontWhite")
    button.hpText:SetJustifyH("RIGHT")
    button.hpText:SetJustifyV("MIDDLE")

    button.duplicateText = button.healthBar:CreateFontString(nil, "HIGH", "GameFontWhite")
    button.duplicateText:SetJustifyH("RIGHT")
    button.duplicateText:SetJustifyV("MIDDLE")
    button.duplicateText:SetTextColor(1, 0.85, 0.35, 1)

    button.plainNameText = button.secondSection:CreateFontString(nil, "HIGH", "GameFontWhite")
    button.plainNameText:SetJustifyH("LEFT")
    button.plainNameText:SetJustifyV("MIDDLE")
    button.plainNameText:Hide()

    button.thirdSection = CreateFrame("Frame", nil, button)
    button.thirdSection:EnableMouse(false)

    button.auraIcons = {}
    for i = 1, 14 do
        local aura = CreateFrame("Frame", nil, button.thirdSection)
        aura.icon = aura:CreateTexture(nil, "ARTWORK")
        aura.icon:SetAllPoints(aura)
        aura.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        aura.timeText = aura:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        aura.timeText:SetPoint("CENTER", aura, "CENTER", 0, 0)
        aura.timeText:SetJustifyH("CENTER")
        aura.timeText:SetTextColor(1, 1, 1, 1)
        aura:Hide()
        button.auraIcons[i] = aura
    end

    self.rows[index] = button
    return button
end

function addon:EnsureRows()
    local count = self:GetConfiguredRows() * self:GetConfiguredColumns()
    for i = 1, count do
        if not self.rows[i] then
            self:CreateRow(i)
        end
    end
end

function addon:ApplyLayout()
    if not self.mainFrame or not self.db then
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        self.pendingLayout = true
        return
    end

    local profile = self:GetProfile()
    self:EnsureRows()

    local rows = self:GetConfiguredRows()
    local columns = self:GetConfiguredColumns()
    local visibleRows = self:GetVisibleGridRows()
    local rowHeight = self:Clamp(profile.rowHeight, 10, 80)
    local spacing = self:Clamp(profile.spacing or 4, 0, 20)
    local titleHeight = profile.showTitle and (12 + spacing) or spacing
    local barWidth = self:GetBarWidth()
    local frameWidth = columns * barWidth
    local frameHeight = titleHeight + (visibleRows * (rowHeight + spacing)) + spacing
    if visibleRows == 0 then
        frameHeight = titleHeight + spacing
    end

    self.mainFrame:SetWidth(frameWidth)
    self.mainFrame:SetHeight(frameHeight)
    self.mainFrame:SetScale(self:Clamp(profile.scale, 0.5, 2.5))
    self.mainFrame:SetAlpha(self:Clamp(profile.alpha, 0.1, 1))
    self:RestoreFramePosition(self.mainFrame, profile.frame)

    if profile.showBackground then
        safeSetBackdrop(self.mainFrame, self:IsModernStyle() and MODERN_ROOT_BACKDROP or ROOT_BACKDROP)
        if self:IsModernStyle() then
            self.mainFrame:SetBackdropColor(0.02, 0.02, 0.02, 0.82)
            self.mainFrame:SetBackdropBorderColor(0.16, 0.16, 0.16, 1)
        else
            self:SetBackdropColorFromProfile(self.mainFrame, "background")
            self:SetBackdropBorderColorFromProfile(self.mainFrame, "border")
        end
    else
        safeSetBackdrop(self.mainFrame, nil)
    end
    self.mainFrame:EnableMouse(not profile.clickThrough)

    self.mainFrame.caption:SetFont(STANDARD_TEXT_FONT, self:Clamp(profile.fontSize or 10, 8, 24), "THINOUTLINE")
    if self:IsModernStyle() then
        self.mainFrame.caption:SetTextColor(0.92, 0.92, 0.92, 1)
    else
        self.mainFrame.caption:SetTextColor(1, 0.82, 0, 1)
    end
    self.mainFrame.caption:SetText(self.displayName or "Nerdy Target List")
    if profile.showTitle then
        self.mainFrame.caption:Show()
    else
        self.mainFrame.caption:Hide()
    end
    self.mainFrame.status:Hide()

    local firstWidth = self:GetFirstSectionWidth()
    local secondWidth = self:GetSecondSectionWidth()
    local thirdWidth = self:GetThirdSectionWidth()
    local markSize = self:Clamp(profile.iconSize, 8, 40)
    local targetIndicatorSize = self:Clamp(profile.targetIndicatorSize or 8, 6, 24)
    local auraIconSize = self:Clamp(profile.auraIconSize, 8, 40)
    local auraSlots = self:Clamp(profile.auraSlots or 5, 1, 14)
    local fontSize = self:Clamp(profile.fontSize, 8, 24)
    local curseTimerSize = self:Clamp(profile.curseTimerSize or profile.fontSize or 11, 6, 24)
    local padding = self:GetBarPadding()

    for i, row in ipairs(self.rows) do
        local rowIndex = ((i - 1) % rows) + 1
        local colIndex = math.floor((i - 1) / rows) + 1
        local x = (colIndex - 1) * barWidth
        local y
        row:ClearAllPoints()
        if profile.expandUpwards then
            y = spacing + ((rowIndex - 1) * (rowHeight + spacing))
            row:SetPoint("BOTTOMLEFT", self.mainFrame, "BOTTOMLEFT", x, y)
        else
            y = -titleHeight - ((rowIndex - 1) * (rowHeight + spacing))
            row:SetPoint("TOPLEFT", self.mainFrame, "TOPLEFT", x, y)
        end
        row:SetWidth(barWidth)
        row:SetHeight(rowHeight)
        safeSetBackdrop(row, self:IsModernStyle() and MODERN_ROW_BACKDROP or GAME_ROW_BACKDROP)
        if self:IsModernStyle() then
            row:SetBackdropColor(0.025, 0.025, 0.025, 0.92)
            row:SetBackdropBorderColor(0.13, 0.13, 0.13, 1)
        else
            local rr, rg, rb, ra = self:GetColor("row")
            row:SetBackdropColor(rr, rg, rb, ra)
            row:SetBackdropBorderColor(0.38, 0.28, 0.16, 0.95)
        end

        row.firstSection:ClearAllPoints()
        row.secondSection:ClearAllPoints()
        row.thirdSection:ClearAllPoints()

        if profile.invertBars then
            row.thirdSection:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.secondSection:SetPoint("LEFT", row.thirdSection, "RIGHT", 0, 0)
            row.firstSection:SetPoint("LEFT", row.secondSection, "RIGHT", 0, 0)
        else
            row.firstSection:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.secondSection:SetPoint("LEFT", row.firstSection, "RIGHT", 0, 0)
            row.thirdSection:SetPoint("LEFT", row.secondSection, "RIGHT", 0, 0)
        end
        row.firstSection:SetWidth(firstWidth)
        row.firstSection:SetHeight(rowHeight)
        row.secondSection:SetWidth(secondWidth)
        row.secondSection:SetHeight(rowHeight)
        row.thirdSection:SetWidth(thirdWidth)
        row.thirdSection:SetHeight(rowHeight)

        row.targetIndicator:SetWidth(targetIndicatorSize)
        row.targetIndicator:SetHeight(targetIndicatorSize)
        row.targetIndicator:ClearAllPoints()
        if profile.invertBars then
            row.targetIndicator:SetTexture(TARGET_LEFT_TEXTURE)
            row.targetIndicator:SetPoint("RIGHT", row.firstSection, "RIGHT", 0, 0)
        else
            row.targetIndicator:SetTexture(TARGET_RIGHT_TEXTURE)
            row.targetIndicator:SetPoint("LEFT", row.firstSection, "LEFT", 0, 0)
        end

        row.mark:SetWidth(markSize)
        row.mark:SetHeight(markSize)
        row.mark:ClearAllPoints()
        if profile.invertBars then
            row.mark:SetPoint("LEFT", row.firstSection, "LEFT", 0, 0)
        else
            row.mark:SetPoint("RIGHT", row.firstSection, "RIGHT", 0, 0)
        end

        local healthInset = self:IsModernStyle() and 4 or 5
        row.healthBar:ClearAllPoints()
        row.healthBar:SetPoint("LEFT", row.secondSection, "LEFT", padding, 0)
        row.healthBar:SetWidth(math.max(1, secondWidth - padding - healthInset))
        row.healthBar:SetHeight(math.max(1, rowHeight - healthInset))
        row.healthBar:SetStatusBarTexture(self:GetActiveBarTexture())
        safeSetBackdrop(row.healthBar, self:IsModernStyle() and MODERN_HEALTH_BACKDROP or HEALTH_BACKDROP)
        if self:IsModernStyle() then
            row.healthBar:SetBackdropColor(0.03, 0.03, 0.03, 0.95)
            safeSetBackdrop(row.healthBorder, MODERN_HEALTH_BORDER)
        else
            row.healthBar:SetBackdropColor(0, 0, 0, 1)
            safeSetBackdrop(row.healthBorder, HEALTH_BORDER)
        end

        row.nameText:SetFont(STANDARD_TEXT_FONT, fontSize, "THINOUTLINE")
        row.hpText:SetFont(STANDARD_TEXT_FONT, fontSize, "THINOUTLINE")
        row.duplicateText:SetFont(STANDARD_TEXT_FONT, fontSize, "THINOUTLINE")
        row.plainNameText:SetFont(STANDARD_TEXT_FONT, fontSize, "THINOUTLINE")

        row.hpText:ClearAllPoints()
        row.hpText:SetPoint("RIGHT", row.healthBar, "RIGHT", -4, 0)
        row.hpText:SetWidth(42)
        row.hpText:SetHeight(math.max(1, rowHeight - 6))

        row.duplicateText:ClearAllPoints()
        if profile.showHealthText then
            row.duplicateText:SetPoint("RIGHT", row.hpText, "LEFT", -2, 0)
        else
            row.duplicateText:SetPoint("RIGHT", row.healthBar, "RIGHT", -4, 0)
        end
        row.duplicateText:SetWidth(20)
        row.duplicateText:SetHeight(math.max(1, rowHeight - 4))

        row.nameText:ClearAllPoints()
        row.nameText:SetPoint("LEFT", row.healthBar, "LEFT", 5, 0)
        row.nameText:SetPoint("RIGHT", row.healthBar, "RIGHT", -4, 0)

        row.plainNameText:ClearAllPoints()
        row.plainNameText:SetPoint("LEFT", row.secondSection, "LEFT", 5, 0)
        row.plainNameText:SetPoint("RIGHT", row.secondSection, "RIGHT", -4, 0)

        if profile.showHealthBar then
            row.healthBar:Show()
            row.plainNameText:Hide()
        else
            row.healthBar:Hide()
            if profile.showUnitName then
                row.plainNameText:Show()
            else
                row.plainNameText:Hide()
            end
        end
        if profile.showUnitName then
            row.nameText:Show()
        else
            row.nameText:Hide()
        end
        if profile.showHealthText then
            row.hpText:Show()
        else
            row.hpText:Hide()
        end
        row.duplicateText:Hide()

        for auraIndex, aura in ipairs(row.auraIcons) do
            aura:SetWidth(auraIconSize)
            aura:SetHeight(auraIconSize)
            aura.timeText:SetFont(STANDARD_TEXT_FONT, curseTimerSize, "OUTLINE")
            aura:ClearAllPoints()
            local auraSpacing = self:Clamp(profile.auraSpacing or 2, 0, 12)
            if profile.invertBars then
                local rightOffset = padding + ((auraIndex - 1) * (auraIconSize + auraSpacing))
                aura:SetPoint("RIGHT", row.thirdSection, "RIGHT", -rightOffset, 0)
            else
                local leftOffset = padding + ((auraIndex - 1) * (auraIconSize + auraSpacing))
                aura:SetPoint("LEFT", row.thirdSection, "LEFT", leftOffset, 0)
            end
            aura.layoutAllowed = auraIndex <= auraSlots
            if not aura.layoutAllowed then
                aura:Hide()
            end
        end

        if i <= rows * columns then
            row:Show()
        else
            row:Hide()
        end
    end

    if self.mainFrame.resizeGrip then
        self.mainFrame.resizeGrip:ClearAllPoints()
        self.mainFrame.resizeGrip:SetPoint("BOTTOMRIGHT", self.mainFrame, "BOTTOMRIGHT", 3, -3)
        if profile.showResizeGrip and not profile.locked and not profile.clickThrough then
            self.mainFrame.resizeGrip:Show()
        else
            self.mainFrame.resizeGrip:Hide()
        end
    end

    self:UpdateDisplay()
end

function addon:ApplyDeferredSecureAttributes()
    if not self.rows then
        return
    end
    for _, row in ipairs(self.rows) do
        if row.pendingTargetData then
            self:ApplyRowSecureAttributes(row, row.pendingTargetData)
            row.pendingTargetData = nil
        end
    end
end

function addon:ApplyRowSecureAttributes(row, target)
    if not row then
        return
    end
    local profile = self:GetProfile()
    row.targetData = target

    local unit = nil
    if target then
        unit = self:ResolveBestTokenForGUID(target.guid) or target.unitToken
        if unit and (not UnitExists(unit) or UnitGUID(unit) ~= target.guid) then
            unit = nil
        end
    end

    row.visualUnit = unit
    row.secureUnitStale = false
    self.lastSecureUpdateContext = {
        time = GetTime and GetTime() or 0,
        combat = InCombatLockdown and InCombatLockdown() or false,
        name = target and target.name or nil,
        guid = target and target.guid or nil,
        unit = unit,
        clickTargeting = profile.clickTargeting,
        nameFallback = profile.allowNameTargetFallback,
    }
    if InCombatLockdown and InCombatLockdown() then
        row.pendingTargetData = target
        if target and row.boundGUID and row.boundGUID ~= target.guid then
            row.secureUnitStale = true
        elseif row.secureUnit and target and (not UnitExists(row.secureUnit) or UnitGUID(row.secureUnit) ~= target.guid) then
            row.secureUnitStale = true
        end
        return
    end

    row.secureUnit = unit
    row.secureNameFallback = false
    row.secureUnitStale = false
    row.boundGUID = target and target.guid or nil

    row:SetAttribute("unit", nil)
    row:SetAttribute("unit1", nil)
    row:SetAttribute("type1", nil)
    row:SetAttribute("macrotext1", nil)

    if profile.clickTargeting and unit then
        row:SetAttribute("unit", unit)
        row:SetAttribute("unit1", unit)
        row:SetAttribute("type1", "target")
    elseif profile.clickTargeting and profile.allowNameTargetFallback and target and target.name then
        local safe = self:IsNameTargetFallbackSafe(target)
        if safe then
            local macroText = self:BuildTargetExactMacroText(target.name)
            if macroText then
                row.secureNameFallback = true
                row:SetAttribute("type1", "macro")
                row:SetAttribute("macrotext1", macroText)
            end
        end
    end
end

function addon:CollectSortedAuras(target)
    local auras = {}
    if not target or not target.auras then
        return auras
    end
    for _, aura in pairs(target.auras) do
        table.insert(auras, aura)
    end
    table.sort(auras, function(a, b)
        if a.isMine ~= b.isMine then
            return a.isMine
        end
        local now = GetTime()
        local ar = a.expires and a.expires > 0 and (a.expires - now) or 999999
        local br = b.expires and b.expires > 0 and (b.expires - now) or 999999
        if ar ~= br then
            return ar < br
        end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return auras
end

function addon:UpdateDisplay()
    if not self.mainFrame or not self.rows then
        return
    end
    local profile = self:GetProfile()
    local lockedDown = InCombatLockdown and InCombatLockdown()
    local rows = self:GetConfiguredRows()
    local columns = self:GetConfiguredColumns()
    local visibleRows = self:GetVisibleGridRows()
    local visibleSlots = math.max(1, visibleRows * columns)
    local rowHeight = self:Clamp(profile.rowHeight, 10, 80)
    local spacing = self:Clamp(profile.spacing or 4, 0, 20)
    local titleHeight = profile.showTitle and (12 + spacing) or spacing
    local frameHeight = titleHeight + (visibleRows * (rowHeight + spacing)) + spacing
    if visibleRows == 0 then
        frameHeight = titleHeight + spacing
    end

    if lockedDown then
        self.pendingLayout = true
        self.pendingFrameHeight = frameHeight
    else
        self.mainFrame:SetHeight(frameHeight)
        self.pendingFrameHeight = nil
    end
    if self.mainFrame.status then
        self.mainFrame.status:SetText("")
        self.mainFrame.status:Hide()
    end

    local combatTargets = nil

    if lockedDown then
        combatTargets = {}
        local sortedByGUID = {}
        local usedGUIDs = {}

        for _, target in ipairs(self.sortedTargets or {}) do
            if target and target.guid then
                sortedByGUID[target.guid] = target
            end
        end

        for i, row in ipairs(self.rows) do
            if i <= visibleSlots and row.boundGUID and sortedByGUID[row.boundGUID] then
                combatTargets[i] = sortedByGUID[row.boundGUID]
                usedGUIDs[row.boundGUID] = true
            end
        end

        for i, row in ipairs(self.rows) do
            if i <= visibleSlots and not combatTargets[i] then
                local rowHasSecureBinding = row.boundGUID or row.secureUnit or row.secureNameFallback
                if not rowHasSecureBinding then
                    for _, target in ipairs(self.sortedTargets or {}) do
                        if target and target.guid and not usedGUIDs[target.guid] then
                            combatTargets[i] = target
                            usedGUIDs[target.guid] = true
                            break
                        end
                    end
                end
            end
        end
    end

    for i, row in ipairs(self.rows) do
        local target = lockedDown and combatTargets[i] or self.sortedTargets[i]
        if i <= visibleSlots then
            if not lockedDown then
                row:Show()
            end
            self:UpdateRow(row, target, i)
        else
            row.targetData = nil
            row:SetAlpha(0)
            if not lockedDown then
                row:EnableMouse(false)
                row:Show()
            end
        end
    end
end

function addon:FormatHealthValue(value)
    value = tonumber(value)
    if not value then
        return ""
    end
    if value >= 1000000 then
        return tostring(math.floor(value / 100000 + 0.5) / 10) .. "m"
    end
    if value >= 1000 then
        return tostring(math.floor(value / 100 + 0.5) / 10) .. "k"
    end
    return tostring(math.floor(value + 0.5))
end

function addon:GetUnitBarColor(token)
    local r, g, b = 0.75, 0.15, 0.15
    if token and UnitExists(token) then
        if UnitIsPlayer(token) then
            local _, class = UnitClass(token)
            local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
            if color then
                return color.r, color.g, color.b
            end
        else
            local reaction = UnitReaction(token, "player")
            local color = reaction and UnitReactionColor and UnitReactionColor[reaction]
            if color then
                return color.r, color.g, color.b
            end
        end
    end
    return r, g, b
end

function addon:GetValidatedRowToken(row, target)
    if not target then
        return nil
    end

    local function valid(token)
        return token and UnitExists(token) and UnitGUID(token) == target.guid
    end

    if valid(row and row.visualUnit) then
        return row.visualUnit
    end
    if valid(row and row.secureUnit) then
        return row.secureUnit
    end
    if valid(target.unitToken) then
        return target.unitToken
    end

    local resolved = self:ResolveBestTokenForGUID(target.guid)
    if valid(resolved) then
        return resolved
    end

    return nil
end

function addon:ApplyRowBorderState(row)
    if not row or not row.healthBorder then
        return
    end
    local profile = self:GetProfile()
    if row.hovered then
        row.healthBorder:SetBackdropBorderColor(1, 1, 1, 1)
        return
    end
    if not profile.showRowBorders then
        row.healthBorder:SetBackdropBorderColor(0, 0, 0, 0)
        return
    end
    local target = row.targetData
    local token = self:GetValidatedRowToken(row, target)
    local currentGUID = UnitExists("target") and UnitGUID("target") or nil
    if target and currentGUID and target.guid == currentGUID then
        row.healthBorder:SetBackdropBorderColor(1, 0.82, 0.12, 1)
    elseif token and UnitExists(token) and self:IsUnitTokenInCombat(token) then
        row.healthBorder:SetBackdropBorderColor(0.9, 0.15, 0.1, 1)
    elseif self:IsModernStyle() then
        row.healthBorder:SetBackdropBorderColor(0.16, 0.16, 0.16, 1)
    else
        row.healthBorder:SetBackdropBorderColor(0.55, 0.38, 0.18, 1)
    end
end

function addon:UpdateRow(row, target, index)
    if not row then
        return
    end
    if target and target.dead then
        target = nil
    end
    local profile = self:GetProfile()
    self:ApplyRowSecureAttributes(row, target)

    if not target then
        row.targetData = nil
        row:SetAlpha(0)
        if not (InCombatLockdown and InCombatLockdown()) then
            row:EnableMouse(false)
        end
        row.targetIndicator:Hide()
        row.mark:Hide()
        row.nameText:SetText("")
        row.plainNameText:SetText("")
        row.hpText:SetText("")
        if row.duplicateText then
            row.duplicateText:SetText("")
            row.duplicateText:Hide()
        end
        row.healthBar:SetValue(0)
        for _, auraFrame in ipairs(row.auraIcons) do
            auraFrame.auraData = nil
            auraFrame:Hide()
        end
        return
    end

    if not (InCombatLockdown and InCombatLockdown()) then
        row:EnableMouse(true)
    end
    row:SetAlpha(1)
    local currentGUID = UnitExists("target") and UnitGUID("target") or nil
    local isCurrentTarget = target.guid == currentGUID

    if profile.showTargetIndicator and isCurrentTarget then
        row.targetIndicator:Show()
    else
        row.targetIndicator:Hide()
    end

    local mark = tonumber(target.mark) or 0
    if profile.showRaidIcons and mark > 0 then
        SetRaidTargetIconTexture(row.mark, mark)
        row.mark:Show()
    else
        row.mark:Hide()
    end

    local name = tostring(target.name or "Unknown")
    if row.duplicateText then
        if profile.showDuplicateIndex and target.duplicateCount and target.duplicateCount > 1 then
            row.duplicateText:SetText("#" .. tostring(target.duplicateIndex or "?"))
            row.duplicateText:Show()
            row.nameText:ClearAllPoints()
            row.nameText:SetPoint("LEFT", row.healthBar, "LEFT", 5, 0)
            row.nameText:SetPoint("RIGHT", row.duplicateText, "LEFT", -2, 0)
        else
            row.duplicateText:SetText("")
            row.duplicateText:Hide()
            row.nameText:ClearAllPoints()
            row.nameText:SetPoint("LEFT", row.healthBar, "LEFT", 5, 0)
            if profile.showHealthText then
                row.nameText:SetPoint("RIGHT", row.hpText, "LEFT", -3, 0)
            else
                row.nameText:SetPoint("RIGHT", row.healthBar, "RIGHT", -4, 0)
            end
        end
    end

    self:SetFittedText(row.nameText, name, self:GetNameTextMaxWidth(row), profile.smartNameShortening)
    self:SetFittedText(row.plainNameText, name, math.max(1, self:GetSecondSectionWidth() - 6), profile.smartNameShortening)

    local maxHealth = tonumber(target.maxHealth) or 0
    local health = tonumber(target.health) or 0
    local displayUnit = self:GetValidatedRowToken(row, target)
    if displayUnit then
        maxHealth = UnitHealthMax(displayUnit) or maxHealth
        health = UnitHealth(displayUnit) or health
    end
    if target.dead then
        maxHealth = maxHealth > 0 and maxHealth or 1
        health = 0
    elseif maxHealth <= 0 then
        maxHealth = 100
        health = 100
    end
    row.healthBar:SetMinMaxValues(0, maxHealth)
    row.healthBar:SetValue(math.min(health, maxHealth))
    local r, g, b = self:GetUnitBarColor(displayUnit)
    row.healthBar:SetStatusBarColor(r, g, b, 1)
    row.hpText:SetText(self:FormatHealthValue(health))
    self:ApplyRowBorderState(row)

    local auras = self:CollectSortedAuras(target)
    local now = GetTime()
    for i, auraFrame in ipairs(row.auraIcons) do
        local aura = auras[i]
        if aura and auraFrame.layoutAllowed then
            auraFrame.icon:SetTexture(aura.icon or "Interface\\Icons\\Spell_Shadow_CurseOfTounges")
            local remaining = aura.expires and aura.expires > 0 and aura.expires - now or 0
            auraFrame.timeText:SetText(remaining > 0 and self:FormatTime(remaining) or "")
            if aura.isMine then
                auraFrame.icon:SetVertexColor(1, 1, 1, 1)
            elseif profile.showOtherCasters then
                auraFrame.icon:SetVertexColor(0.45, 0.45, 0.45, 1)
            else
                auraFrame.icon:SetVertexColor(0.25, 0.25, 0.25, 0.75)
            end
            auraFrame.auraData = aura
            auraFrame:Show()
        else
            auraFrame.auraData = nil
            auraFrame:Hide()
        end
    end
end

function addon:ShowRowTooltip(row)
    local target = row and row.targetData
    if not target then
        return
    end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(target.name or "Unknown", 1, 1, 1)
    GameTooltip:AddLine("Mark: " .. tostring(self.markNames[target.mark or 0] or "None"), 0.8, 0.8, 0.8)
    if target.duplicateCount and target.duplicateCount > 1 then
        GameTooltip:AddLine("Same-name target: #" .. tostring(target.duplicateIndex or "?") .. " of " .. tostring(target.duplicateCount), 1, 0.85, 0.35)
    end
    if target.guid then
        local shortGUID = string.sub(tostring(target.guid), -8)
        GameTooltip:AddLine("GUID: ..." .. shortGUID, 0.45, 0.45, 0.45)
    end
    local tooltipToken = self:GetValidatedRowToken(row, target)
    if row.secureUnit and tooltipToken == row.secureUnit and not row.secureUnitStale then
        GameTooltip:AddLine("Left click: target via " .. row.secureUnit, 0.4, 1, 0.4)
    elseif tooltipToken then
        GameTooltip:AddLine("Live token visible, but secure click cannot be rebound during combat.", 1, 0.75, 0.25)
    elseif row.secureUnitStale then
        GameTooltip:AddLine("Combat row is visual-only until secure targeting can be rebound out of combat.", 1, 0.55, 0.25)
    elseif row.secureNameFallback then
        GameTooltip:AddLine("Left click: name fallback. This is only enabled when no same-name collision is known.", 1, 0.85, 0.25)
    else
        local safe, reason = self:IsNameTargetFallbackSafe(target)
        if self:GetProfile().allowNameTargetFallback and not safe then
            GameTooltip:AddLine("No live unit token. Name fallback disabled: " .. tostring(reason) .. ".", 1, 0.45, 0.25)
        else
            GameTooltip:AddLine("No live unit token. Combat-log data is visible, but direct targeting is unavailable.", 1, 0.45, 0.25)
        end
    end
    if tooltipToken and self:GetProfile().enableMouseoverUnitFrames then
        GameTooltip:AddLine("Current row token: NTL:GetHoveredUnitToken().", 0.4, 0.8, 1)
    end
    if not self:GetProfile().locked then
        GameTooltip:AddLine("Drag row: move list", 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine("Right click: settings", 0.8, 0.8, 0.8)
    local auras = self:CollectSortedAuras(target)
    local now = GetTime()
    for _, aura in ipairs(auras) do
        local remaining = aura.expires and aura.expires > 0 and aura.expires - now or 0
        local owner = aura.isMine and "you" or tostring(aura.sourceName or "other")
        GameTooltip:AddDoubleLine(aura.name or "Aura", remaining > 0 and self:FormatTime(remaining) or "?", 0.9, 0.9, 0.9, 1, 1, 1)
        GameTooltip:AddLine("  source: " .. owner, 0.65, 0.65, 0.65)
    end
    GameTooltip:Show()
end
