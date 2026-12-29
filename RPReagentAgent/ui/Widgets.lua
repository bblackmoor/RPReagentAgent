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
    tab:SetBackdrop(Theme.FlatBackdrop)

    local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tabText:SetPoint("CENTER")
    tabText:SetText(text)
    tabText:SetFont(Theme.Font, Theme.Sizes.Body)

    tab.UpdateAppearance = function(self, isActive)
        if isActive then
            self:SetBackdropColor(unpack(Theme.Colors.ActiveTabFill))
            self:SetBackdropBorderColor(unpack(Theme.Colors.ActiveTabBorder))
            tabText:SetTextColor(unpack(Theme.Colors.ActiveTabText))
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

-- A binary preference, with the entire row (including its label) clickable.
-- SetChecked updates the visual state without dispatching a user action.
function Widgets.CreateToggle(parent, text, checked, onChange)
    local toggle = CreateFrame("Button", nil, parent)
    toggle:SetSize(320, 24)
    toggle:RegisterForClicks("LeftButtonUp")

    local style = Theme.Toggle
    local track = CreateFrame("Frame", nil, toggle, "BackdropTemplate")
    track:SetSize(style.Width, style.Height)
    track:SetPoint("RIGHT", toggle, "RIGHT", 0, 0)
    track:SetBackdrop(Theme.FlatBackdrop)
    track:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    track:EnableMouse(false)

    local thumb = track:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(Theme.Textures.White)
    thumb:SetSize(style.ThumbSize, style.ThumbSize)

    local label = toggle:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", toggle, "LEFT", 0, 0)
    label:SetText(text)
    label:SetFont(Theme.Font, Theme.Sizes.Label)

    function toggle:GetChecked()
        return self.checked
    end

    function toggle:SetChecked(value)
        self.checked = not not value
        local side = self.checked and "RIGHT" or "LEFT"
        track:SetBackdropColor(unpack(self.checked and style.OnFill or style.OffFill))
        thumb:SetVertexColor(unpack(self.checked and style.OnThumb or style.OffThumb))
        thumb:ClearAllPoints()
        thumb:SetPoint(side, track, side, self.checked and -style.Padding or style.Padding, 0)
    end

    toggle:SetScript("OnClick", function(self)
        self:SetChecked(not self:GetChecked())
        onChange(self:GetChecked())
    end)
    toggle:SetScript("OnEnter", function()
        track:SetBackdropBorderColor(unpack(Theme.Colors.ControlHoverBorder))
    end)
    toggle:SetScript("OnLeave", function()
        track:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    end)

    toggle:SetChecked(checked)
    return toggle
end

-- Modern dropdown creator
function Widgets.CreateModernDropdown(parent, label, options, defaultValue, onSelect, width)
    width = width or 320
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(width, 60)

    local labelText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    labelText:SetPoint("TOP", container, "TOP", 0, 0)
    labelText:SetText(label)
    labelText:SetFont(Theme.Font, Theme.Sizes.Body)

    local dropdown = CreateFrame("Button", nil, container, "BackdropTemplate")
    dropdown:SetSize(width, 35)
    dropdown:SetPoint("TOP", labelText, "BOTTOM", 0, -5)
    dropdown:SetBackdrop(Theme.FlatBackdrop)
    dropdown:SetBackdropColor(unpack(Theme.Colors.InputFill))
    dropdown:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

    local selectedText = dropdown:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    selectedText:SetPoint("LEFT", dropdown, "LEFT", 10, 0)
    selectedText:SetPoint("RIGHT", dropdown, "RIGHT", -30, 0)
    selectedText:SetJustifyH("LEFT")
    selectedText:SetWordWrap(false)
    -- Saved filter keys can differ from their user-facing option labels.
    local defaultText = defaultValue
    for _, option in ipairs(options) do
        if option.value == defaultValue then
            defaultText = option.text
            break
        end
    end
    selectedText:SetText(defaultText)
    selectedText:SetFont(Theme.Font, Theme.Sizes.Body)

    local arrow = dropdown:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", dropdown, "RIGHT", -10, 0)
    arrow:SetTexture(Theme.Textures.DropdownArrow)

    local menu = CreateFrame("Frame", nil, dropdown, "BackdropTemplate")
    local menuHeight = math.min(200, #options * 25 + 10)
    menu:SetSize(width, menuHeight)
    menu:SetPoint("TOP", dropdown, "BOTTOM", 0, -2)
    menu:SetBackdrop(Theme.FlatBackdrop)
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
    scrollChild:SetSize(width - (needsScrollbar and 30 or 10), #options * 25)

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
            edgeSize = Theme.BorderSize,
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
        btn:SetSize(width - (needsScrollbar and 30 or 10), 25)
        btn:SetPoint("TOPLEFT", 0, -(i-1) * 25)
        btn:SetBackdrop({
            bgFile = Theme.Textures.White,
            edgeFile = nil,
            tile = false
        })
        btn:SetBackdropColor(unpack(Theme.Colors.Transparent))

        local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonHoverFill))
        self:SetBackdropBorderColor(unpack(Theme.Colors.ControlHoverBorder))
    end)
    dropdown:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.InputFill))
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
    btn:SetBackdrop(Theme.FlatBackdrop)
    btn:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
    btn:SetBackdropBorderColor(unpack(Theme.Colors.SmallButtonBorder))

    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont(Theme.Font, Theme.Sizes.Button)
    btnText:SetTextColor(color.r, color.g, color.b)

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonHoverFill))
        self:SetBackdropBorderColor(unpack(Theme.Colors.ControlHoverBorder))
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
        self:SetBackdropBorderColor(unpack(Theme.Colors.SmallButtonBorder))
    end)

    return btn
end

function Widgets.CreateSmallButton(parent, text, width)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, 30)
    btn:SetBackdrop(Theme.FlatBackdrop)
    btn:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
    btn:SetBackdropBorderColor(unpack(Theme.Colors.SmallButtonBorder))

    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont(Theme.Font, Theme.Sizes.Small)

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonHoverFill))
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
    end)

    function btn:SetCaption(value) btnText:SetText(value) end
    return btn
end

-- Compact multi-select section with persistent expansion state.
function Widgets.CreateSelectionSection(parent, title, options, selected, state, key)
    local section = CreateFrame("Frame", nil, parent)
    section:SetWidth(320)
    local header = Widgets.CreateModernButton(section, "", Theme.Actions.Neutral, 320, 26)
    header:SetPoint("TOP")
    local caption = header:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    caption:SetPoint("LEFT", 8, 0)
    caption:SetFont(Theme.Font, Theme.Sizes.Label)
    local body = CreateFrame("Frame", nil, section)
    body:SetPoint("TOP", header, "BOTTOM", 0, -4)
    local height = 26 + math.ceil(#options / 2) * 20
    body:SetSize(320, height)
    local checks = {}
    local function refresh()
        local count = 0
        for _, option in ipairs(options) do
            if selected[option.key] then count = count + 1 end
        end
        local open = state[key] == true
        caption:SetText((open and "- " or "+ ") .. title .. " (" .. count .. "/" .. #options .. ")")
        body:SetShown(open)
        section:SetHeight(open and (30 + height) or 26)
    end
    local function setAll(value)
        if not value then
            for k in pairs(selected) do selected[k] = nil end
        end
        for i, option in ipairs(options) do
            selected[option.key] = value or nil
            checks[i]:SetChecked(value)
        end
        refresh()
    end
    local all = Widgets.CreateModernButton(body, "Select All", Theme.Actions.Neutral, 100, 22)
    all:SetPoint("TOPLEFT")
    all:SetScript("OnClick", function() setAll(true) end)
    local clear = Widgets.CreateModernButton(body, "Clear All", Theme.Actions.Neutral, 100, 22)
    clear:SetPoint("LEFT", all, "RIGHT", 5, 0)
    clear:SetScript("OnClick", function() setAll(false) end)
    for i, option in ipairs(options) do
        local optionKey = option.key
        local row = CreateFrame("Button", nil, body)
        row:SetSize(160, 20)
        row:SetPoint("TOPLEFT", (i-1)%2*160, -26-math.floor((i-1)/2)*20)
        local check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        check:SetSize(18, 18)
        check:SetPoint("LEFT")
        check:EnableMouse(false)
        check:SetChecked(not not selected[optionKey])
        checks[i] = check
        local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", check, "RIGHT", 3, 0)
        label:SetFont(Theme.Font, Theme.Sizes.Label)
        label:SetText(option.name)
        row:SetScript("OnClick", function()
            selected[optionKey] = not selected[optionKey] or nil
            check:SetChecked(not not selected[optionKey])
            refresh()
        end)
    end
    header:SetScript("OnClick", function()
        state[key] = not state[key]
        refresh()
    end)
    refresh()
    return section
end
