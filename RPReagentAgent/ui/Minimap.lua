local Controller = RPReagentAgent.Controller
local Theme = RPReagentAgent.Theme

local minimapButton = CreateFrame("Button", "RPReagentAgentMinimapButton", Minimap)
minimapButton:SetSize(32, 32)
minimapButton:SetFrameStrata("MEDIUM")
minimapButton:SetFrameLevel(8)

-- Set default position initially (will be updated in ADDON_LOADED when SavedVariables are loaded)
local defaultAngle = math.rad(225)
local defaultRadius = 100
minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(defaultAngle) * defaultRadius, math.sin(defaultAngle) * defaultRadius)
minimapButton:SetMovable(true)
minimapButton:EnableMouse(true)
minimapButton:RegisterForDrag("LeftButton")
minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
icon:SetTexture(Theme.Textures.AddonIcon)
icon:SetSize(20, 20)
icon:SetPoint("CENTER", 0, 1)

local border = minimapButton:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(52, 52)
border:SetPoint("TOPLEFT", 0, 0)

minimapButton:SetScript("OnDragStart", function(self)
    if IsAltKeyDown() then
        self:LockHighlight()
        self:SetScript("OnUpdate", function(self)
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale

            local angle = math.atan2(py - my, px - mx)
            local x = math.cos(angle) * 100
            local y = math.sin(angle) * 100

            self:ClearAllPoints()
            self:SetPoint("CENTER", Minimap, "CENTER", x, y)
        end)
    end
end)

minimapButton:SetScript("OnDragStop", function(self)
    self:UnlockHighlight()
    self:SetScript("OnUpdate", nil)

    -- Save the new position (account-wide)
    local mx, my = Minimap:GetCenter()
    local bx, by = self:GetCenter()
    local x = bx - mx
    local y = by - my

    Controller.SaveMinimapPosition(x, y)
end)

minimapButton:SetScript("OnClick", function(self, button)
    if button == "LeftButton" then
        Controller.NotifyView("Toggle")
    elseif button == "RightButton" then
        Controller.NotifyView("ToggleSettings")
    end
end)

minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("RPReagentAgent", 1, 1, 1)
    GameTooltip:AddLine("Left-click to open", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click for settings", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Alt+drag to move", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end)

minimapButton:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
end)

-- Initialize scale and minimap button position after addon loads
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "RPReagentAgent" then
        Controller.NotifyView("InitializeScale")

        local position = Controller.GetMinimapPosition()
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", position.x, position.y)

        self:UnregisterEvent("ADDON_LOADED")
    end
end)
