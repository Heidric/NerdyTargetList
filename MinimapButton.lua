local _, addon = ...

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

function addon:InitializeMinimapButton()
    local button = CreateFrame("Button", "NerdyTargetListMovableButton", UIParent)
    self.minimapButton = button
    button:SetFrameStrata("MEDIUM")
    button:SetMovable(true)
    button:EnableMouse(true)
    button:RegisterForDrag("LeftButton")
    button:SetBackdrop(BACKDROP)
    button:SetBackdropColor(0.04, 0.04, 0.04, 0.88)
    button:SetBackdropBorderColor(0.45, 0.70, 1.00, 1)

    button.text = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.text:SetPoint("CENTER", button, "CENTER", 0, 0)
    button.text:SetText("NTL")

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "LeftButton" then
            addon:ToggleOptions()
        elseif mouseButton == "RightButton" then
            if addon.mainFrame and addon.mainFrame:IsShown() then
                addon:HideMainFrame()
            else
                addon:ShowMainFrame()
            end
        end
    end)
    button:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    button:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        addon:SaveFramePosition(selfFrame, addon.db.profile.minimapButton)
    end)
    button:SetScript("OnEnter", function(selfFrame)
        GameTooltip:SetOwner(selfFrame, "ANCHOR_LEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine("Nerdy Target List", 1, 1, 1)
        GameTooltip:AddLine("Left click: settings", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Right click: show/hide target list", 0.8, 0.8, 0.8)
        GameTooltip:AddLine("Drag: move this button anywhere", 0.4, 0.8, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self:ApplyMinimapButtonLayout()
end

function addon:ApplyMinimapButtonLayout()
    if not self.minimapButton or not self.db then
        return
    end
    local profile = self:GetProfile()
    local cfg = profile.minimapButton
    self.minimapButton:SetWidth(cfg.size or 34)
    self.minimapButton:SetHeight(cfg.size or 34)
    self:RestoreFramePosition(self.minimapButton, cfg)
    if profile.showMinimapButton then
        self.minimapButton:Show()
    else
        self.minimapButton:Hide()
    end
end
