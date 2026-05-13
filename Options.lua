local _, addon = ...

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function setFontString(fontString, text)
    if fontString then
        fontString:SetText(text)
    end
end

local function roundToStep(value, step)
    if not step or step <= 0 then
        return value
    end
    return math.floor((value / step) + 0.5) * step
end


local DEFAULT_MARK_PRIORITY = { 8, 7, 6, 5, 4, 3, 2, 1, 0 }
local MARK_PRIORITY_UI_ORDER = { 8, 7, 6, 5, 4, 3, 2, 1, 0 }

local function normalizeMarkPriority(priority)
    local result = {}
    local seen = {}
    if type(priority) == "table" then
        for _, mark in ipairs(priority) do
            mark = tonumber(mark)
            if mark and mark >= 0 and mark <= 8 and not seen[mark] then
                table.insert(result, mark)
                seen[mark] = true
            end
        end
    end
    for _, mark in ipairs(DEFAULT_MARK_PRIORITY) do
        if not seen[mark] then
            table.insert(result, mark)
            seen[mark] = true
        end
    end
    return result
end

local function getMarkRankFromPriority(priority, mark)
    mark = tonumber(mark) or 0
    priority = normalizeMarkPriority(priority)
    for index, currentMark in ipairs(priority) do
        if currentMark == mark then
            return index
        end
    end
    return 9
end

local function setDropDownText(dropdown, text)
    if not dropdown then
        return
    end
    if UIDropDownMenu_SetText then
        UIDropDownMenu_SetText(dropdown, tostring(text or ""))
    elseif dropdown.GetName then
        setFontString(_G[dropdown:GetName() .. "Text"], tostring(text or ""))
    end
end

local function setDropDownWidth(dropdown, width)
    if not dropdown then
        return
    end
    if UIDropDownMenu_SetWidth then
        UIDropDownMenu_SetWidth(dropdown, width)
    elseif dropdown.SetWidth then
        dropdown:SetWidth(width)
    end
end

local function addSpecialFrame(frameName)
    if not frameName or not UISpecialFrames then
        return
    end
    for _, existingName in ipairs(UISpecialFrames) do
        if existingName == frameName then
            return
        end
    end
    table.insert(UISpecialFrames, frameName)
end

local function setFrameLayer(frame, level)
    if not frame then
        return
    end
    if level and frame.SetFrameLevel then
        frame:SetFrameLevel(level)
    end
    if frame.EnableMouse then
        frame:EnableMouse(true)
    end
end

local function createSectionTitle(parent, text, x, y)
    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    title:SetText(text)
    return title
end

function addon:InitializeOptions()
    local frame = CreateFrame("Frame", "NerdyTargetListOptionsFrame", UIParent)
    self.optionsFrame = frame
    frame:SetWidth(620)
    frame:SetHeight(500)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetFrameLevel(100)
    if frame.SetToplevel then
        frame:SetToplevel(true)
    end
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(0.02, 0.02, 0.02, 0.96)
    frame:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetScript("OnHide", function() addon:OnOptionsHidden() end)
    frame:Hide()

    addSpecialFrame("NerdyTargetListOptionsFrame")

    frame.dragHandle = CreateFrame("Frame", nil, frame)
    frame.dragHandle:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -6)
    frame.dragHandle:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -96, -38)
    frame.dragHandle:SetFrameLevel(frame:GetFrameLevel() + 1)
    frame.dragHandle:EnableMouse(true)
    frame.dragHandle:RegisterForDrag("LeftButton")
    frame.dragHandle:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame.dragHandle:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -14)
    frame.title:SetText("Nerdy Target List settings")

    frame.close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    setFrameLayer(frame.close, frame:GetFrameLevel() + 20)
    frame.close:SetWidth(72)
    frame.close:SetHeight(22)
    frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -12)
    frame.close:SetText("Close")
    frame.close:SetScript("OnClick", function() addon:HideOptions() end)

    frame.apply = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    setFrameLayer(frame.apply, frame:GetFrameLevel() + 20)
    frame.apply:SetWidth(72)
    frame.apply:SetHeight(22)
    frame.apply:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    frame.apply:SetText("Apply")
    frame.apply:SetScript("OnClick", function() addon:ReadOptionsForm(); addon:ApplyLayout(); addon:RefreshAll() end)

    frame.reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    setFrameLayer(frame.reset, frame:GetFrameLevel() + 20)
    frame.reset:SetWidth(72)
    frame.reset:SetHeight(22)
    frame.reset:SetPoint("RIGHT", frame.apply, "LEFT", -8, 0)
    frame.reset:SetText("Reset")
    frame.reset:SetScript("OnClick", function() addon:ResetProfile(); addon:RefreshOptionsForm() end)

    self.optionCheckboxes = {}
    self.optionSliders = {}
    self.optionEditBoxes = {}
    self.markPriorityControls = {}
    self.optionPages = {}
    self.optionTabs = {}

    self:BuildOptionsForm()
    self:RefreshOptionsForm()
end

function addon:OnOptionsHidden()
    self.optionsVisible = false
    self:ApplyLayout()
end

function addon:HideOptions()
    if self.optionsFrame then
        self.optionsFrame:Hide()
    end
end

function addon:ShowOptions()
    if not self.optionsFrame then
        return
    end
    self:RefreshOptionsForm()
    self.optionsFrame:SetFrameStrata("DIALOG")
    self.optionsFrame:SetFrameLevel(100)
    self.optionsFrame:Show()
    if self.optionsFrame.Raise then
        self.optionsFrame:Raise()
    end
    self.optionsVisible = true
end

function addon:ToggleOptions()
    if not self.optionsFrame then
        return
    end
    if self.optionsFrame:IsShown() then
        self:HideOptions()
    else
        self:ShowOptions()
    end
end

function addon:ShowOptionsTab(tabId)
    if not tabId then
        return
    end
    self.currentOptionsTab = tabId
    for id, page in pairs(self.optionPages or {}) do
        if id == tabId then
            page:Show()
        else
            page:Hide()
        end
    end
    for id, button in pairs(self.optionTabs or {}) do
        if id == tabId then
            button:SetAlpha(1)
            if button.SetButtonState then
                button:SetButtonState("PUSHED", true)
            end
        else
            button:SetAlpha(0.72)
            if button.SetButtonState then
                button:SetButtonState("NORMAL", false)
            end
        end
    end
end

function addon:CreateOptionPage(id, label, index)
    local f = self.optionsFrame
    local tab = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    setFrameLayer(tab, f:GetFrameLevel() + 20)
    tab:SetWidth(112)
    tab:SetHeight(22)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + (index - 1) * 116, -42)
    tab:SetText(label)
    tab:SetScript("OnClick", function() addon:ShowOptionsTab(id) end)
    self.optionTabs[id] = tab

    local page = CreateFrame("Frame", nil, f)
    if page.SetFrameLevel then
        page:SetFrameLevel(f:GetFrameLevel() + 10)
    end
    page:EnableMouse(false)
    page:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -74)
    page:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 46)
    page:Hide()
    self.optionPages[id] = page
    return page
end

function addon:CreateOptionCheckbox(parent, key, label, x, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    setFrameLayer(cb, parent:GetFrameLevel() + 10)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.text:SetText(label)
    cb.key = key
    cb:SetScript("OnClick", function(selfFrame)
        addon.db.profile[selfFrame.key] = selfFrame:GetChecked() and true or false
        addon:RebuildConfigurationCaches()
        addon:ApplyLayout()
        addon:RefreshAll()
        if selfFrame.key == "showMinimapButton" then
            addon:ApplyMinimapButtonLayout()
        end
    end)
    table.insert(self.optionCheckboxes, cb)
    return cb
end

function addon:CreateOptionSlider(parent, key, label, minValue, maxValue, step, x, y, width)
    local name = "NerdyTargetListSlider" .. key
    local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    setFrameLayer(slider, parent:GetFrameLevel() + 10)
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    slider:SetWidth(width or 230)
    slider:SetMinMaxValues(minValue, maxValue)
    slider:SetValueStep(step)
    slider.key = key
    slider.step = step
    slider.label = label
    setFontString(_G[name .. "Low"], tostring(minValue))
    setFontString(_G[name .. "High"], tostring(maxValue))
    slider:SetScript("OnValueChanged", function(selfFrame, value)
        local rounded = roundToStep(value, selfFrame.step)
        addon.db.profile[selfFrame.key] = rounded
        setFontString(_G[selfFrame:GetName() .. "Text"], selfFrame.label .. ": " .. tostring(rounded))
        addon:ApplyLayout()
        addon:RefreshAll()
    end)
    table.insert(self.optionSliders, slider)
    return slider
end

function addon:CreateOptionEditBox(parent, key, label, x, y, width)
    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    title:SetText(label)

    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    setFrameLayer(eb, parent:GetFrameLevel() + 10)
    eb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 4, -4)
    eb:SetWidth(width or 280)
    eb:SetHeight(20)
    eb:SetAutoFocus(false)
    eb.key = key
    eb:SetScript("OnEnterPressed", function(selfFrame)
        addon:ReadOptionsForm()
        addon:ApplyLayout()
        addon:RefreshAll()
        selfFrame:ClearFocus()
    end)
    eb:SetScript("OnEscapePressed", function(selfFrame)
        selfFrame:ClearFocus()
        addon:RefreshOptionsForm()
        addon:HideOptions()
    end)
    table.insert(self.optionEditBoxes, eb)
    return eb
end


function addon:GetMarkPriorityRankForMark(mark)
    local profile = self:GetProfile()
    return getMarkRankFromPriority(profile.markPriority, mark)
end

function addon:SetMarkPriorityRank(mark, newRank)
    local profile = self:GetProfile()
    mark = tonumber(mark) or 0
    newRank = self:Clamp(tonumber(newRank) or 9, 1, 9)

    local priority = normalizeMarkPriority(profile.markPriority)
    local oldRank = getMarkRankFromPriority(priority, mark)
    if oldRank == newRank then
        return
    end

    local swappedMark = priority[newRank]
    priority[oldRank] = swappedMark
    priority[newRank] = mark
    profile.markPriority = normalizeMarkPriority(priority)

    self:RebuildConfigurationCaches()
    self:RefreshOptionsForm()
    self:RefreshAll()
end

function addon:CreateMarkPriorityControl(parent, mark, x, y)
    local row = CreateFrame("Frame", nil, parent)
    row:SetWidth(180)
    row:SetHeight(24)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if row.SetFrameLevel then
        row:SetFrameLevel(parent:GetFrameLevel() + 10)
    end
    row:EnableMouse(false)

    if mark > 0 and self.markTextures and self.markTextures[mark] then
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetWidth(18)
        row.icon:SetHeight(18)
        row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.icon:SetTexture(self.markTextures[mark])
    else
        row.noneIcon = CreateFrame("Frame", nil, row)
        row.noneIcon:SetWidth(18)
        row.noneIcon:SetHeight(18)
        row.noneIcon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.noneIcon:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false,
            edgeSize = 8,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        row.noneIcon:SetBackdropColor(0.03, 0.03, 0.03, 0.85)
        row.noneIcon:SetBackdropBorderColor(0.55, 0.55, 0.55, 0.95)
        row.noneText = row.noneIcon:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.noneText:SetPoint("CENTER", row.noneIcon, "CENTER", 0, 0)
        row.noneText:SetText("-")
    end

    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.label:SetPoint("LEFT", row, "LEFT", 24, 0)
    row.label:SetWidth(52)
    row.label:SetJustifyH("LEFT")
    row.label:SetText(self.markNames and self.markNames[mark] or tostring(mark))

    local dropdownName = "NerdyTargetListMarkPriorityDropdown" .. tostring(mark)
    row.dropdown = CreateFrame("Frame", dropdownName, row, "UIDropDownMenuTemplate")
    row.dropdown:SetPoint("LEFT", row, "LEFT", 70, -2)
    row.dropdown.mark = mark
    setFrameLayer(row.dropdown, parent:GetFrameLevel() + 20)
    setDropDownWidth(row.dropdown, 48)
    setDropDownText(row.dropdown, tostring(self:GetMarkPriorityRankForMark(mark)))

    if UIDropDownMenu_Initialize then
        UIDropDownMenu_Initialize(row.dropdown, function(selfFrame, level)
            local currentRank = addon:GetMarkPriorityRankForMark(mark)
            for rank = 1, 9 do
                local rankValue = rank
                local info = UIDropDownMenu_CreateInfo()
                info.text = tostring(rankValue)
                info.value = rankValue
                info.checked = currentRank == rankValue
                info.func = function()
                    addon:SetMarkPriorityRank(mark, rankValue)
                    if CloseDropDownMenus then
                        CloseDropDownMenus()
                    end
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
    end

    table.insert(self.markPriorityControls, { mark = mark, dropdown = row.dropdown })
    return row
end

function addon:BuildMarkPriorityEditor(parent)
    createSectionTitle(parent, "Mark priority", 4, -4)

    for index, mark in ipairs(MARK_PRIORITY_UI_ORDER) do
        local column = (index - 1) % 3
        local row = math.floor((index - 1) / 3)
        self:CreateMarkPriorityControl(parent, mark, 4 + column * 180, -28 - row * 34)
    end

    local tip = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tip:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -138)
    tip:SetWidth(540)
    tip:SetJustifyH("LEFT")
    tip:SetText("Tip: 1 = highest sort priority, 9 = lowest. Selecting an occupied priority swaps the two marks. 'None' controls unmarked targets.")
    self.markPriorityTip = tip
end

function addon:BuildGeneralOptions(page)
    createSectionTitle(page, "Behavior", 4, -4)
    local left = {
        { "enabled", "Enable addon" },
        { "locked", "Lock main frame" },
        { "clickThrough", "Allow click-through root" },
        { "showMinimapButton", "Show movable settings button" },
        { "showOnlyHostile", "Only hostile targets" },
        { "showOtherCasters", "Show other casters" },
    }
    local right = {
        { "trackAllPlayerDebuffs", "Track all player debuffs" },
        { "trackRegistryDebuffsFromOthers", "Track known debuffs from others" },
        { "clickTargeting", "Left-click targets unit token" },
        { "allowNameTargetFallback", "Allow name-based targeting fallback" },
        { "enableMouseoverUnitFrames", "Expose hovered row token" },
        { "sortCurrentTargetFirst", "Sort current target first" },
    }
    for i, item in ipairs(left) do
        self:CreateOptionCheckbox(page, item[1], item[2], 4, -28 - (i - 1) * 28)
    end
    for i, item in ipairs(right) do
        self:CreateOptionCheckbox(page, item[1], item[2], 300, -28 - (i - 1) * 28)
    end
end

function addon:BuildFrameOptions(page)
    createSectionTitle(page, "Frame and row display", 4, -4)
    local checks = {
        { "useModernStyle", "Use modern style" },
        { "smartNameShortening", "Smart shorten long names" },
        { "showResizeGrip", "Show resize grip" },
        { "showTitle", "Show title" },
        { "showBackground", "Show frame background" },
        { "autoShrink", "Auto-shrink visible rows" },
        { "showTargetIndicator", "Show targeting arrow" },
        { "showRaidIcons", "Show raid icons" },
        { "showHealthBar", "Show health bar" },
        { "showUnitName", "Show unit name" },
        { "showHealthText", "Show HP text" },
        { "showDuplicateIndex", "Show duplicate-name index" },
        { "invertBars", "Invert bar display" },
        { "expandUpwards", "Expand bars upwards" },
    }
    for i, item in ipairs(checks) do
        self:CreateOptionCheckbox(page, item[1], item[2], 4, -28 - (i - 1) * 26)
    end

    local sliders = {
        { "scale", "Scale", 0.5, 2.5, 0.05 },
        { "alpha", "Alpha", 0.1, 1.0, 0.05 },
        { "healthWidth", "Health/name width", 40, 600, 5 },
        { "rows", "Rows", 1, 40, 1 },
        { "columns", "Columns", 1, 10, 1 },
        { "rowHeight", "Row height", 10, 80, 1 },
        { "spacing", "Spacing", 0, 20, 1 },
        { "fontSize", "Font size", 8, 24, 1 },
        { "curseTimerSize", "Aura timer font", 6, 24, 1 },
        { "iconSize", "Raid icon", 8, 40, 1 },
        { "targetIndicatorSize", "Target arrow", 6, 24, 1 },
        { "auraIconSize", "Aura icon", 8, 40, 1 },
        { "auraSlots", "Aura slots", 1, 14, 1 },
    }
    for i, s in ipairs(sliders) do
        local column = math.floor((i - 1) / 7)
        local row = (i - 1) - column * 7
        self:CreateOptionSlider(page, s[1], s[2], s[3], s[4], s[5], 250 + column * 160, -22 - row * 46, 140)
    end
end

function addon:BuildTrackingOptions(page)
    self:BuildMarkPriorityEditor(page)

    createSectionTitle(page, "Filters", 4, -174)
    self.ignoredNamesBox = self:CreateOptionEditBox(page, "ignoredNames", "Ignored target name fragments, comma-separated", 4, -198, 260)
    self.trackedSpellNamesBox = self:CreateOptionEditBox(page, "trackedSpellNames", "Extra tracked spell names, comma-separated", 4, -256, 260)

    createSectionTitle(page, "Cleanup", 330, -174)
    local sliders = {
        { "refreshInterval", "Refresh interval", 0.05, 1.00, 0.05 },
        { "staleUnitSeconds", "Unit token stale seconds", 0.50, 10.00, 0.25 },
        { "removeDeadAfter", "Dead target remove seconds", 1, 60, 1 },
        { "removeEmptyAfter", "Empty target remove seconds", 1, 60, 1 },
        { "removeLostCombatAfter", "Lost-combat target remove seconds", 5, 300, 5 },
        { "removeTemporaryObjectAfter", "Temporary object remove seconds", 1, 30, 1 },
    }
    for i, s in ipairs(sliders) do
        self:CreateOptionSlider(page, s[1], s[2], s[3], s[4], s[5], 330, -198 - (i - 1) * 32, 230)
    end
end

function addon:BuildColorOptions(page)
    createSectionTitle(page, "Textures and colors", 4, -4)
    self.barTextureBox = self:CreateOptionEditBox(page, "barTexture", "Health bar texture path", 4, -32, 420)
    self.backgroundColorBox = self:CreateOptionEditBox(page, "color_background", "Background RGBA", 4, -92, 150)
    self.borderColorBox = self:CreateOptionEditBox(page, "color_border", "Border RGBA", 204, -92, 150)
    self.rowColorBox = self:CreateOptionEditBox(page, "color_row", "Row RGBA", 404, -92, 150)
    self.ownAuraColorBox = self:CreateOptionEditBox(page, "color_ownAura", "Own aura RGBA", 4, -152, 150)
    self.otherAuraColorBox = self:CreateOptionEditBox(page, "color_otherAura", "Other aura RGBA", 204, -152, 150)
    self.expiringAuraColorBox = self:CreateOptionEditBox(page, "color_expiringAura", "Expiring aura RGBA", 404, -152, 150)
end

function addon:BuildOptionsForm()
    local general = self:CreateOptionPage("general", "General", 1)
    local frame = self:CreateOptionPage("frame", "Frame", 2)
    local tracking = self:CreateOptionPage("tracking", "Tracking", 3)
    local colors = self:CreateOptionPage("colors", "Colors", 4)

    self:BuildGeneralOptions(general)
    self:BuildFrameOptions(frame)
    self:BuildTrackingOptions(tracking)
    self:BuildColorOptions(colors)
    self:ShowOptionsTab("general")
end

function addon:ColorToText(color)
    if type(color) ~= "table" then
        return "1,1,1,1"
    end
    return tostring(color[1] or 1) .. "," .. tostring(color[2] or 1) .. "," .. tostring(color[3] or 1) .. "," .. tostring(color[4] or 1)
end

function addon:ParseColorText(text, fallback)
    local values = {}
    for part in string.gmatch(tostring(text or ""), "[^,]+") do
        local value = tonumber(self:Trim(part))
        if value then
            table.insert(values, self:Clamp(value, 0, 1))
        end
    end
    if #values >= 3 then
        return { values[1], values[2], values[3], values[4] or 1 }
    end
    return fallback
end

function addon:RefreshOptionsForm()
    if not self.optionsFrame or not self.db then
        return
    end
    local profile = self:GetProfile()
    for _, cb in ipairs(self.optionCheckboxes or {}) do
        cb:SetChecked(profile[cb.key] and true or false)
    end
    for _, slider in ipairs(self.optionSliders or {}) do
        slider:SetValue(profile[slider.key])
        setFontString(_G[slider:GetName() .. "Text"], slider.label .. ": " .. tostring(profile[slider.key]))
    end

    profile.markPriority = normalizeMarkPriority(profile.markPriority)
    for _, control in ipairs(self.markPriorityControls or {}) do
        setDropDownText(control.dropdown, tostring(getMarkRankFromPriority(profile.markPriority, control.mark)))
    end
    if self.ignoredNamesBox then
        self.ignoredNamesBox:SetText(profile.ignoredNames or "")
    end
    if self.trackedSpellNamesBox then
        self.trackedSpellNamesBox:SetText(profile.trackedSpellNames or "")
    end
    if self.barTextureBox then
        self.barTextureBox:SetText(profile.barTexture or "Interface\\TargetingFrame\\UI-StatusBar")
    end
    if self.backgroundColorBox then
        self.backgroundColorBox:SetText(self:ColorToText(profile.colors.background))
    end
    if self.borderColorBox then
        self.borderColorBox:SetText(self:ColorToText(profile.colors.border))
    end
    if self.rowColorBox then
        self.rowColorBox:SetText(self:ColorToText(profile.colors.row))
    end
    if self.ownAuraColorBox then
        self.ownAuraColorBox:SetText(self:ColorToText(profile.colors.ownAura))
    end
    if self.otherAuraColorBox then
        self.otherAuraColorBox:SetText(self:ColorToText(profile.colors.otherAura))
    end
    if self.expiringAuraColorBox then
        self.expiringAuraColorBox:SetText(self:ColorToText(profile.colors.expiringAura))
    end
end

function addon:ReadOptionsForm()
    local profile = self:GetProfile()
    if self.ignoredNamesBox then
        profile.ignoredNames = self.ignoredNamesBox:GetText() or ""
    end
    if self.trackedSpellNamesBox then
        profile.trackedSpellNames = self.trackedSpellNamesBox:GetText() or ""
    end
    if self.barTextureBox then
        profile.barTexture = self.barTextureBox:GetText() or "Interface\\TargetingFrame\\UI-StatusBar"
    end

    if profile.colors then
        if self.backgroundColorBox then
            profile.colors.background = self:ParseColorText(self.backgroundColorBox:GetText(), profile.colors.background)
        end
        if self.borderColorBox then
            profile.colors.border = self:ParseColorText(self.borderColorBox:GetText(), profile.colors.border)
        end
        if self.rowColorBox then
            profile.colors.row = self:ParseColorText(self.rowColorBox:GetText(), profile.colors.row)
        end
        if self.ownAuraColorBox then
            profile.colors.ownAura = self:ParseColorText(self.ownAuraColorBox:GetText(), profile.colors.ownAura)
        end
        if self.otherAuraColorBox then
            profile.colors.otherAura = self:ParseColorText(self.otherAuraColorBox:GetText(), profile.colors.otherAura)
        end
        if self.expiringAuraColorBox then
            profile.colors.expiringAura = self:ParseColorText(self.expiringAuraColorBox:GetText(), profile.colors.expiringAura)
        end
    end

    self:RebuildConfigurationCaches()
    self:RefreshOptionsForm()
end
