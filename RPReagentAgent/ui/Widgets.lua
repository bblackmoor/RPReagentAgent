local Theme = RPReagentAgent.Theme
local Widgets = {}
RPReagentAgent.Widgets = Widgets

function Widgets.CreateTab(parent, text, position, onClick, isActive)
    local tab = CreateFrame("Button", nil, parent, "BackdropTemplate")
    tab:SetSize(100, 30)
    -- Center tabs: 3 tabs * 100px + 2 gaps * 10px = 320px total width
    -- Start at center minus half total width, then add position offset
    local startOffset = -160 -- Half of 320px
    tab:SetPoint("TOP", parent, "TOP", startOffset + (position * 110) + 50, -50)
    tab:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })

    local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tabText:SetPoint("CENTER")
    tabText:SetText(text)
    tabText:SetFont(Theme.Font, Theme.Sizes.Body, "OUTLINE")

    tab.UpdateAppearance = function(self, isActive)
        if isActive then
            self:SetBackdropColor(unpack(Theme.Colors.ActiveTabFill))
            self:SetBackdropBorderColor(unpack(Theme.Colors.ActiveTabBorder))
            tabText:SetTextColor(unpack(Theme.Colors.Text))
        else
            self:SetBackdropColor(unpack(Theme.Colors.InactiveTabFill))
            self:SetBackdropBorderColor(unpack(Theme.Colors.InactiveTabBorder))
            tabText:SetTextColor(unpack(Theme.Colors.InactiveText))
        end
    end

    tab:SetScript("OnClick", onClick)
    tab:SetScript("OnEnter", function(self)
        if not isActive() then
            self:SetBackdropColor(unpack(Theme.Colors.TabHoverFill))
        end
    end)
    tab:SetScript("OnLeave", function(self)
        self:UpdateAppearance(isActive())
    end)

    return tab
end

-- Modern dropdown creator
function Widgets.CreateModernDropdown(parent, label, options, defaultValue, onSelect)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(320, 60)

    local labelText = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    labelText:SetPoint("TOP", container, "TOP", 0, 0)
    labelText:SetText(label)
    labelText:SetFont(Theme.Font, Theme.Sizes.Body)

    local dropdown = CreateFrame("Button", nil, container, "BackdropTemplate")
    dropdown:SetSize(320, 35)
    dropdown:SetPoint("TOP", labelText, "BOTTOM", 0, -5)
    dropdown:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    dropdown:SetBackdropColor(unpack(Theme.Colors.InputFill))
    dropdown:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

    local selectedText = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selectedText:SetPoint("LEFT", dropdown, "LEFT", 10, 0)
    selectedText:SetText(defaultValue)
    selectedText:SetFont(Theme.Font, Theme.Sizes.Body)

    local arrow = dropdown:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(24, 24)
    arrow:SetPoint("RIGHT", dropdown, "RIGHT", -10, 0)
    arrow:SetTexture(Theme.Textures.ScrollDown)

    local menu = CreateFrame("Frame", nil, dropdown, "BackdropTemplate")
    local menuHeight = math.min(200, #options * 25 + 10)
    menu:SetSize(320, menuHeight)
    menu:SetPoint("TOP", dropdown, "BOTTOM", 0, -2)
    menu:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    menu:SetBackdropColor(unpack(Theme.Colors.WindowFill))
    menu:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    menu:SetFrameStrata("DIALOG")
    menu:Hide()

    local needsScrollbar = (#options * 25) > (menuHeight - 10)

    local scrollFrame = CreateFrame("ScrollFrame", nil, menu)
    scrollFrame:SetPoint("TOPLEFT", 5, -5)
    scrollFrame:SetPoint("BOTTOMRIGHT", needsScrollbar and -25 or -5, 5)

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollFrame:SetScrollChild(scrollChild)
    scrollChild:SetSize(needsScrollbar and 280 or 300, #options * 25)

    -- Scrollbar (only if needed)
    if needsScrollbar then
        local scrollBar = CreateFrame("Slider", nil, scrollFrame, "BackdropTemplate")
        scrollBar:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -5, -5)
        scrollBar:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -5, 5)
        scrollBar:SetWidth(16)
        scrollBar:SetBackdrop({
            bgFile = Theme.Textures.White,
            edgeFile = Theme.Textures.White,
            tile = false,
            edgeSize = 2,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        })
        scrollBar:SetBackdropColor(unpack(Theme.Colors.ScrollTrackFill))
        scrollBar:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
        scrollBar:SetOrientation("VERTICAL")
        scrollBar:SetValueStep(1)
        scrollBar:SetObeyStepOnDrag(true)

        local thumb = scrollBar:CreateTexture(nil, "OVERLAY")
        thumb:SetTexture(Theme.Textures.White)
        thumb:SetSize(14, 40)
        thumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
        scrollBar:SetThumbTexture(thumb)

        local maxScroll = math.max(0, (#options * 25) - (menuHeight - 10))
        scrollBar:SetMinMaxValues(0, maxScroll)
        scrollBar:SetValue(0)

        scrollBar:SetScript("OnValueChanged", function(self, value)
            scrollFrame:SetVerticalScroll(value)
        end)

        scrollFrame:SetScript("OnMouseWheel", function(self, delta)
            local current = scrollBar:GetValue()
            local newValue = current - (delta * 25)
            newValue = math.max(0, math.min(maxScroll, newValue))
            scrollBar:SetValue(newValue)
        end)
        scrollFrame:EnableMouseWheel(true)
    end

    -- Store reference for later use
    container.scrollChild = scrollChild
    container.menu = menu
    container.options = options
    container.onSelect = onSelect

    for i, option in ipairs(options) do
        local btn = CreateFrame("Button", nil, scrollChild, "BackdropTemplate")
        btn:SetSize(300, 25)
        btn:SetPoint("TOPLEFT", 0, -(i-1) * 25)
        btn:SetBackdrop({
            bgFile = Theme.Textures.White,
            edgeFile = nil,
            tile = false
        })
        btn:SetBackdropColor(unpack(Theme.Colors.Transparent))

        local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        btnText:SetPoint("LEFT", btn, "LEFT", 10, 0)
        btnText:SetText(option.text)
        btnText:SetFont(Theme.Font, Theme.Sizes.Label)

        btn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(unpack(Theme.Colors.DropdownHoverFill))
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(unpack(Theme.Colors.Transparent))
        end)
        btn:SetScript("OnClick", function(self)
            selectedText:SetText(option.text)
            onSelect(option.value)
            menu:Hide()
        end)
    end

    dropdown:SetScript("OnClick", function()
        if menu:IsShown() then
            menu:Hide()
        else
            menu:Show()
        end
    end)

    dropdown:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(unpack(Theme.Colors.ControlHoverBorder))
    end)
    dropdown:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    end)

    -- Store reference to selectedText for external updates
    container.selectedText = selectedText

    return container
end

-- Modern styled buttons
function Widgets.CreateModernButton(parent, text, color, width, height)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 320, height or 45)
    btn:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    btn:SetBackdropColor(color.r, color.g, color.b, 0.3)
    btn:SetBackdropBorderColor(color.r, color.g, color.b, 0.8)

    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont(Theme.Font, Theme.Sizes.Button, "OUTLINE")

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(color.r, color.g, color.b, 0.5)
        self:SetBackdropBorderColor(color.r + 0.2, color.g + 0.2, color.b + 0.2, 1)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(color.r, color.g, color.b, 0.3)
        self:SetBackdropBorderColor(color.r, color.g, color.b, 0.8)
    end)

    return btn
end

function Widgets.CreateSmallButton(parent, text, width)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, 30)
    btn:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    btn:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
    btn:SetBackdropBorderColor(unpack(Theme.Colors.SmallButtonBorder))

    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont(Theme.Font, Theme.Sizes.Small)

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonHoverFill))
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
    end)

    return btn
end
