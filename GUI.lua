RPReagentAgentGUI = {}

local mainFrame = CreateFrame("Frame", "RPReagentAgentMainFrame", UIParent, "BackdropTemplate")
mainFrame:SetSize(420, 820)
mainFrame:SetPoint("CENTER")
mainFrame:SetMovable(true)
mainFrame:EnableMouse(true)
mainFrame:RegisterForDrag("LeftButton")
mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
mainFrame:SetScript("OnDragStop", mainFrame.StopMovingOrSizing)
mainFrame:SetFrameStrata("HIGH")
mainFrame:SetFrameLevel(100)
mainFrame:Hide()

-- Add to ESC key handler
table.insert(UISpecialFrames, "RPReagentAgentMainFrame")

-- Modern dark backdrop
mainFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
mainFrame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
mainFrame:SetBackdropBorderColor(0, 0.8, 1, 1)

-- Logo icon
local logoIcon = mainFrame:CreateTexture(nil, "ARTWORK")
logoIcon:SetTexture("Interface\\AddOns\\RPReagentAgent\\assets\\RBM_64x64_transparent")
logoIcon:SetSize(32, 32)
logoIcon:SetPoint("TOP", mainFrame, "TOP", -110, -12)

-- Title text directly on main frame
local title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", mainFrame, "TOP", 10, -19)
title:SetText("|cFF00D4FFRP Reagent Agent|r")
title:SetFont("Fonts\\FRIZQT__.TTF", 18, "OUTLINE")

-- Close button
local closeBtn = CreateFrame("Button", nil, mainFrame)
closeBtn:SetSize(32, 32)
closeBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -10, -10)
closeBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
closeBtn:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
closeBtn:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
closeBtn:SetScript("OnClick", function() mainFrame:Hide() end)

-- Tab system
local currentTab = "Filters"

local function CreateTab(parent, text, position, onClick)
    local tab = CreateFrame("Button", nil, parent, "BackdropTemplate")
    tab:SetSize(100, 30)
    -- Center tabs: 3 tabs * 100px + 2 gaps * 10px = 320px total width
    -- Start at center minus half total width, then add position offset
    local startOffset = -160 -- Half of 320px
    tab:SetPoint("TOP", parent, "TOP", startOffset + (position * 110) + 50, -50)
    tab:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    
    local tabText = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tabText:SetPoint("CENTER")
    tabText:SetText(text)
    tabText:SetFont("Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
    
    tab.UpdateAppearance = function(self, isActive)
        if isActive then
            self:SetBackdropColor(0.0, 0.53, 1.0, 0.5)
            self:SetBackdropBorderColor(0.0, 0.53, 1.0, 1.0)
            tabText:SetTextColor(1, 1, 1)
        else
            self:SetBackdropColor(0.1, 0.1, 0.1, 0.5)
            self:SetBackdropBorderColor(0.3, 0.3, 0.3, 0.8)
            tabText:SetTextColor(0.7, 0.7, 0.7)
        end
    end
    
    tab:SetScript("OnClick", onClick)
    tab:SetScript("OnEnter", function(self)
        if currentTab ~= text then
            self:SetBackdropColor(0.2, 0.2, 0.2, 0.5)
        end
    end)
    tab:SetScript("OnLeave", function(self)
        self:UpdateAppearance(currentTab == text)
    end)
    
    return tab
end

-- Create tab containers
local filtersContainer = CreateFrame("Frame", nil, mainFrame)
filtersContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -90)
filtersContainer:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, 10)

local recipesContainer = CreateFrame("Frame", nil, mainFrame)
recipesContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -90)
recipesContainer:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, 10)
recipesContainer:Hide()

-- Create a separate container for the toon dropdown that we can clear
local toonDropdownContainer = CreateFrame("Frame", nil, recipesContainer)
toonDropdownContainer:SetPoint("TOP", recipesContainer, "TOP", 0, 0)
toonDropdownContainer:SetSize(320, 80)

local trackerContainer = CreateFrame("Frame", nil, mainFrame)
trackerContainer:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 10, -90)
trackerContainer:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, 10)
trackerContainer:Hide()

-- Recipe expansion filter - define at higher scope BEFORE tab definitions
local selectedRecipeExpansion = "Classic"
local characterName = UnitName("player") .. "-" .. GetRealmName()
local expansionLoaded = false
local recipeExpansionDropdown  -- Forward declare

-- Load saved expansion from SavedVariables when addon loads
local function LoadSavedExpansion()
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.recipeSettings then RPReagentAgentTrackerDB.recipeSettings = {} end
    if not RPReagentAgentTrackerDB.recipeSettings[characterName] then
        RPReagentAgentTrackerDB.recipeSettings[characterName] = {}
    end
    selectedRecipeExpansion = RPReagentAgentTrackerDB.recipeSettings[characterName].selectedExpansion or "Classic"
    
    -- Update dropdown text to match loaded expansion
    if recipeExpansionDropdown and recipeExpansionDropdown.selectedText then
        local displayName = RPReagentAgent.ExpansionData[selectedRecipeExpansion].name
        recipeExpansionDropdown.selectedText:SetText(displayName)
    end
    
    expansionLoaded = true
end

-- Forward declare CreateModernDropdown (defined later in the file)
local CreateModernDropdown

-- Function to get all toons with scanned professions
local function GetAllToonsWithProfessions()
    local toons = {}
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes then
        for characterName, _ in pairs(RPReagentAgentTrackerDB.characterRecipes) do
            table.insert(toons, {text = characterName, value = characterName})
        end
    end
    -- Always include current character
    local currentToon = UnitName("player") .. "-" .. GetRealmName()
    local found = false
    for _, toon in ipairs(toons) do
        if toon.value == currentToon then
            found = true
            break
        end
    end
    if not found then
        table.insert(toons, {text = currentToon, value = currentToon})
    end
    table.sort(toons, function(a, b) return a.text < b.text end)
    return toons
end

-- Function to get professions for a specific character
local function GetProfessionsForToon(characterName)
    local professions = {{text = "Select Profession", value = "Select Profession"}}
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes and RPReagentAgentTrackerDB.characterRecipes[characterName] then
        for profName, _ in pairs(RPReagentAgentTrackerDB.characterRecipes[characterName]) do
            table.insert(professions, {text = profName, value = profName})
        end
    end
    table.sort(professions, function(a, b) 
        if a.value == "Select Profession" then return true end
        if b.value == "Select Profession" then return false end
        return a.text < b.text 
    end)
    return professions
end

-- Tab buttons
local filtersTab, recipesTab, trackerTab

filtersTab = CreateTab(mainFrame, "Filters", 0, function()
    currentTab = "Filters"
    filtersContainer:Show()
    recipesContainer:Hide()
    trackerContainer:Hide()
    filtersTab:UpdateAppearance(true)
    recipesTab:UpdateAppearance(false)
    trackerTab:UpdateAppearance(false)
end)

recipesTab = CreateTab(mainFrame, "Recipes", 1, function()
    currentTab = "Recipes"
    filtersContainer:Hide()
    recipesContainer:Show()
    trackerContainer:Hide()
    filtersTab:UpdateAppearance(false)
    recipesTab:UpdateAppearance(true)
    trackerTab:UpdateAppearance(false)
    
    -- Clear the toon dropdown container completely
    local children = {toonDropdownContainer:GetChildren()}
    for _, child in ipairs(children) do
        child:Hide()
        child:SetParent(nil)
    end
    
    -- Recreate toon dropdown with latest character list
    local currentToon = UnitName("player") .. "-" .. GetRealmName()
    local toonsList = GetAllToonsWithProfessions()
    RPReagentAgentGUI.toonDropdown = CreateModernDropdown(toonDropdownContainer, "Select a Toon:", toonsList, currentToon, function(value)
        selectedToon = value
        RPReagentAgentGUI.selectedToon = value  -- Update global reference

        -- Update profession dropdown with selected toon's professions
        local professions = GetProfessionsForToon(value)
        if #professions > 0 then
            professionRecipesOptions = professions
            
            -- Reset to "Select Profession" when switching toons
            if professionRecipesDropdown and professionRecipesDropdown.selectedText then
                professionRecipesDropdown.selectedText:SetText("Select Profession")
            end
            
            -- Clear recipe list
            RPReagentAgentGUI.PopulateRecipeList(nil)
        else
            print("|cFFFFFF00RPReagentAgent:|r " .. value .. " has no scanned professions.")
            if professionRecipesDropdown and professionRecipesDropdown.selectedText then
                professionRecipesDropdown.selectedText:SetText("Select Profession")
            end
            RPReagentAgentGUI.PopulateRecipeList(nil)
        end
    end)
    RPReagentAgentGUI.toonDropdown:SetPoint("TOP", toonDropdownContainer, "TOP", 0, -10)
end)

trackerTab = CreateTab(mainFrame, "Tracker", 2, function()
    currentTab = "Tracker"
    filtersContainer:Hide()
    recipesContainer:Hide()
    trackerContainer:Show()
    filtersTab:UpdateAppearance(false)
    recipesTab:UpdateAppearance(false)
    trackerTab:UpdateAppearance(true)
end)

filtersTab:UpdateAppearance(true)
recipesTab:UpdateAppearance(false)
trackerTab:UpdateAppearance(false)

local selectedExpansion = "All"
local selectedProfession = "All"
local excludedProfessions = {}  -- Table to store multiple excluded professions
local selectedBankType = "Both"

-- Modern dropdown creator
CreateModernDropdown = function(parent, label, options, defaultValue, onSelect)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(320, 60)
    
    local labelText = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    labelText:SetPoint("TOP", container, "TOP", 0, 0)
    labelText:SetText(label)
    labelText:SetFont("Fonts\\FRIZQT__.TTF", 12)
    
    local dropdown = CreateFrame("Button", nil, container, "BackdropTemplate")
    dropdown:SetSize(320, 35)
    dropdown:SetPoint("TOP", labelText, "BOTTOM", 0, -5)
    dropdown:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    dropdown:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    dropdown:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    
    local selectedText = dropdown:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    selectedText:SetPoint("LEFT", dropdown, "LEFT", 10, 0)
    selectedText:SetText(defaultValue)
    selectedText:SetFont("Fonts\\FRIZQT__.TTF", 12)
    
    local arrow = dropdown:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(24, 24)
    arrow:SetPoint("RIGHT", dropdown, "RIGHT", -10, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    
    local menu = CreateFrame("Frame", nil, dropdown, "BackdropTemplate")
    local menuHeight = math.min(200, #options * 25 + 10)
    menu:SetSize(320, menuHeight)
    menu:SetPoint("TOP", dropdown, "BOTTOM", 0, -2)
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    menu:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    menu:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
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
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = false,
            edgeSize = 2,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        })
        scrollBar:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
        scrollBar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
        scrollBar:SetOrientation("VERTICAL")
        scrollBar:SetValueStep(1)
        scrollBar:SetObeyStepOnDrag(true)
        
        local thumb = scrollBar:CreateTexture(nil, "OVERLAY")
        thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
        thumb:SetSize(14, 40)
        thumb:SetVertexColor(0.3, 0.3, 0.3, 1)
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
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = nil,
            tile = false
        })
        btn:SetBackdropColor(0, 0, 0, 0)
        
        local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        btnText:SetPoint("LEFT", btn, "LEFT", 10, 0)
        btnText:SetText(option.text)
        btnText:SetFont("Fonts\\FRIZQT__.TTF", 11)
        
        btn:SetScript("OnEnter", function(self)
            self:SetBackdropColor(0.2, 0.5, 0.8, 0.5)
        end)
        btn:SetScript("OnLeave", function(self)
            self:SetBackdropColor(0, 0, 0, 0)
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
        self:SetBackdropBorderColor(0.5, 0.5, 0.5, 1)
    end)
    dropdown:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    end)
    
    -- Store reference to selectedText for external updates
    container.selectedText = selectedText
    
    return container
end

-- Modern styled buttons
local function CreateModernButton(parent, text, color, width, height)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 320, height or 45)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    btn:SetBackdropColor(color.r, color.g, color.b, 0.3)
    btn:SetBackdropBorderColor(color.r, color.g, color.b, 0.8)
    
    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    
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

-- Expansion checkboxes
local expansionLabel = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
expansionLabel:SetPoint("TOP", filtersContainer, "TOP", -120, -10)
expansionLabel:SetText("|cFF00D4FFExpansions:|r")
expansionLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local expansionCheckboxContainer = CreateFrame("Frame", nil, filtersContainer)
expansionCheckboxContainer:SetSize(320, 150)
expansionCheckboxContainer:SetPoint("TOP", filtersContainer, "TOP", 0, -35)

-- Load saved selected expansions
if not RPReagentAgentDB then RPReagentAgentDB = {} end
if not RPReagentAgentDB.selectedExpansions then
    RPReagentAgentDB.selectedExpansions = {}
end
local selectedExpansions = RPReagentAgentDB.selectedExpansions

-- Create expansion checkboxes
local expansionCheckboxes = {}
local expansionList = {}
for _, exp in ipairs({"Classic", "TBC", "WotLK", "Cataclysm", "MoP", "WoD", "Legion", "BfA", "Shadowlands", "Dragonflight", "TWW", "Midnight"}) do
    table.insert(expansionList, {key = exp, name = RPReagentAgent.ExpansionData[exp].name})
end

local row = 0
local col = 0
for i, exp in ipairs(expansionList) do
    local checkbox = CreateFrame("CheckButton", nil, expansionCheckboxContainer, "UICheckButtonTemplate")
    checkbox:SetSize(20, 20)
    checkbox:SetPoint("TOPLEFT", expansionCheckboxContainer, "TOPLEFT", col * 160, -row * 25)
    checkbox.expKey = exp.key
    
    -- Load saved state
    if selectedExpansions[exp.key] then
        checkbox:SetChecked(true)
    end
    
    checkbox:SetScript("OnClick", function(self)
        selectedExpansions[self.expKey] = self:GetChecked() or nil
        RPReagentAgentDB.selectedExpansions = selectedExpansions
    end)
    
    local label = expansionCheckboxContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", checkbox, "RIGHT", 5, 0)
    label:SetText(exp.name)
    label:SetFont("Fonts\\FRIZQT__.TTF", 11)
    
    table.insert(expansionCheckboxes, checkbox)
    
    col = col + 1
    if col >= 2 then
        col = 0
        row = row + 1
    end
end

-- Expansion Select All / Deselect All buttons
local expSelectAllButton = CreateModernButton(filtersContainer, "Select All", {r=0.2, g=0.6, b=0.2})
expSelectAllButton:SetSize(80, 22)
expSelectAllButton:SetPoint("LEFT", expansionLabel, "RIGHT", 10, 0)
expSelectAllButton:SetScript("OnClick", function()
    for _, checkbox in ipairs(expansionCheckboxes) do
        checkbox:SetChecked(true)
        selectedExpansions[checkbox.expKey] = true
    end
    RPReagentAgentDB.selectedExpansions = selectedExpansions
end)

local expDeselectAllButton = CreateModernButton(filtersContainer, "Deselect All", {r=0.8, g=0.2, b=0.2})
expDeselectAllButton:SetSize(90, 22)
expDeselectAllButton:SetPoint("LEFT", expSelectAllButton, "RIGHT", 5, 0)
expDeselectAllButton:SetScript("OnClick", function()
    selectedExpansions = {}
    RPReagentAgentDB.selectedExpansions = selectedExpansions
    for _, checkbox in ipairs(expansionCheckboxes) do
        checkbox:SetChecked(false)
    end
end)

-- Trade Goods checkboxes
local excludeProfessionLabel = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
excludeProfessionLabel:SetPoint("TOP", expansionCheckboxContainer, "BOTTOM", -120, -10)
excludeProfessionLabel:SetText("|cFF00D4FFTrade Goods:|r")
excludeProfessionLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local excludeCheckboxContainer = CreateFrame("Frame", nil, filtersContainer)
excludeCheckboxContainer:SetSize(320, 120)
excludeCheckboxContainer:SetPoint("TOP", expansionCheckboxContainer, "BOTTOM", 0, -35)

-- Load saved excluded professions
if not RPReagentAgentDB then RPReagentAgentDB = {} end
if RPReagentAgentDB.excludedProfessions then
    excludedProfessions = RPReagentAgentDB.excludedProfessions
end

-- Create checkboxes for each trade goods category
local excludeCheckboxes = {}
local professionList = {}
for key, data in pairs(RPReagentAgent.TradeGoodsData) do
    if key ~= "All" then
        table.insert(professionList, {key = key, name = data.name})
    end
end
table.sort(professionList, function(a, b) return a.name < b.name end)

local row = 0
local col = 0
for i, prof in ipairs(professionList) do
    local checkbox = CreateFrame("CheckButton", nil, excludeCheckboxContainer, "UICheckButtonTemplate")
    checkbox:SetSize(20, 20)
    checkbox:SetPoint("TOPLEFT", excludeCheckboxContainer, "TOPLEFT", col * 160, -row * 25)
    checkbox.profKey = prof.key  -- Store the key with the checkbox
    
    -- Load saved state
    if excludedProfessions[prof.key] then
        checkbox:SetChecked(true)
    end
    
    checkbox:SetScript("OnClick", function(self)
        excludedProfessions[self.profKey] = self:GetChecked() or nil
        RPReagentAgentDB.excludedProfessions = excludedProfessions
    end)
    
    local label = excludeCheckboxContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", checkbox, "RIGHT", 5, 0)
    label:SetText(prof.name)
    label:SetFont("Fonts\\FRIZQT__.TTF", 11)
    
    table.insert(excludeCheckboxes, checkbox)
    
    col = col + 1
    if col >= 2 then
        col = 0
        row = row + 1
    end
end

-- Select All / Deselect All buttons (created after checkboxes so they can access the array)
local selectAllButton = CreateModernButton(filtersContainer, "Select All", {r=0.2, g=0.6, b=0.2})
selectAllButton:SetSize(80, 22)
selectAllButton:SetPoint("LEFT", excludeProfessionLabel, "RIGHT", 10, 0)
selectAllButton:SetScript("OnClick", function()
    -- Update all checkboxes and their data
    for _, checkbox in ipairs(excludeCheckboxes) do
        checkbox:SetChecked(true)
        excludedProfessions[checkbox.profKey] = true
    end
    RPReagentAgentDB.excludedProfessions = excludedProfessions
end)

local deselectAllButton = CreateModernButton(filtersContainer, "Deselect All", {r=0.8, g=0.2, b=0.2})
deselectAllButton:SetSize(90, 22)
deselectAllButton:SetPoint("LEFT", selectAllButton, "RIGHT", 5, 0)
deselectAllButton:SetScript("OnClick", function()
    excludedProfessions = {}
    RPReagentAgentDB.excludedProfessions = excludedProfessions
    -- Update all checkboxes
    for _, checkbox in ipairs(excludeCheckboxes) do
        checkbox:SetChecked(false)
    end
end)

-- Profession dropdown
local professionOptions = {
    {text = "All Professions", value = "All"},
    {text = "Alchemy", value = "Alchemy"},
    {text = "Blacksmithing", value = "Blacksmithing"},
    {text = "Enchanting", value = "Enchanting"},
    {text = "Engineering", value = "Engineering"},
    {text = "Herbalism", value = "Herbalism"},
    {text = "Inscription", value = "Inscription"},
    {text = "Jewelcrafting", value = "Jewelcrafting"},
    {text = "Leatherworking", value = "Leatherworking"},
    {text = "Mining", value = "Mining"},
    {text = "Skinning", value = "Skinning"},
    {text = "Tailoring", value = "Tailoring"},
    {text = "Cooking", value = "Cooking"},
    {text = "Fishing", value = "Fishing"}
}

local selectedProfession = RPReagentAgentDB.selectedProfession or "All"
local professionDropdown = CreateModernDropdown(filtersContainer, "Profession:", professionOptions, selectedProfession, function(value)
    selectedProfession = value
    RPReagentAgentDB.selectedProfession = value
end)
professionDropdown:SetPoint("TOP", excludeCheckboxContainer, "BOTTOM", 0, -35)

local bankTypeOptions = {
    {text = "Bank", value = "Bank"},
    {text = "Warbank", value = "Warbank"}
}

local bankTypeDropdown = CreateModernDropdown(filtersContainer, "Bank Type:", bankTypeOptions, "Bank", function(value)
    selectedBankType = value
    RPReagentAgentDB.selectedBankType = value
end)
bankTypeDropdown:SetPoint("TOP", professionDropdown, "BOTTOM", 0, -10)

-- Auto-open checkbox
local autoOpenCheckbox = CreateFrame("CheckButton", nil, filtersContainer, "UICheckButtonTemplate")
autoOpenCheckbox:SetSize(24, 24)
autoOpenCheckbox:SetPoint("TOP", bankTypeDropdown, "BOTTOM", -80, -15)

local autoOpenLabel = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
autoOpenLabel:SetPoint("LEFT", autoOpenCheckbox, "RIGHT", 5, 0)
autoOpenLabel:SetText("Auto-open with Bank")
autoOpenLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)

autoOpenCheckbox:SetScript("OnClick", function(self)
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    RPReagentAgentTrackerDB.autoOpen = self:GetChecked()
end)

-- Load saved checkbox state and cached recipes after addon loads
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("ADDON_LOADED")
loadFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "RPReagentAgent" then
        autoOpenCheckbox:SetChecked(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.autoOpen or false)
        
        -- Load cached recipes (will show message if none cached)
        if RPReagentAgent and RPReagentAgent.LoadCachedRecipes then
            RPReagentAgent:LoadCachedRecipes()
        end
        
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

local depositButton = CreateModernButton(filtersContainer, "Deposit Reagents", {r=0.2, g=0.6, b=0.2})
depositButton:SetPoint("TOP", autoOpenCheckbox, "BOTTOM", 80, -27)
depositButton:SetScript("OnClick", function()
    RPReagentAgent:DepositReagents(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local withdrawButton = CreateModernButton(filtersContainer, "Withdraw Reagents", {r=0.2, g=0.5, b=0.8})
withdrawButton:SetPoint("TOP", depositButton, "BOTTOM", 0, -15)
withdrawButton:SetScript("OnClick", function()
    RPReagentAgent:WithdrawReagents(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local infoText = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
infoText:SetPoint("BOTTOM", filtersContainer, "BOTTOM", 0, 20)
infoText:SetWidth(340)
infoText:SetJustifyH("CENTER")
infoText:SetText("|cFF888888Bank or Warbank must be open to use this addon|r")
infoText:SetFont("Fonts\\FRIZQT__.TTF", 11)

local cancelTransferButton = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
cancelTransferButton:SetSize(62, 24)
cancelTransferButton:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 9, -12)
cancelTransferButton:SetText("Cancel")
cancelTransferButton:SetScript("OnClick", function() RPReagentAgent:CancelTransfer() end)
cancelTransferButton:Hide()

function RPReagentAgent.OnTransferProgress(active, message)
    if active then
        cancelTransferButton:Show()
        title:SetText("|cFF00D4FFTransfer|r " .. (message:match("%d+/%d+") or ""))
        infoText:SetText(message)
    else
        cancelTransferButton:Hide()
        title:SetText("|cFF00D4FFRP Reagent Agent|r")
        infoText:SetText(message)
    end
end


-- ========== RECIPES TAB ==========

-- Profession dropdown
local selectedProfessionRecipes = nil
local professionRecipesOptions = {
    {text = "Select Profession", value = "Select Profession"},
    {text = "Alchemy", value = "Alchemy"},
    {text = "Blacksmithing", value = "Blacksmithing"},
    {text = "Cooking", value = "Cooking"},
    {text = "Enchanting", value = "Enchanting"},
    {text = "Engineering", value = "Engineering"},
    {text = "Fishing", value = "Fishing"},
    {text = "Herbalism", value = "Herbalism"},
    {text = "Inscription", value = "Inscription"},
    {text = "Jewelcrafting", value = "Jewelcrafting"},
    {text = "Leatherworking", value = "Leatherworking"},
    {text = "Mining", value = "Mining"},
    {text = "Skinning", value = "Skinning"},
    {text = "Tailoring", value = "Tailoring"}
}

-- Store all cached professions
local cachedProfessions = {}
local currentProfession = nil
local selectedToon = UnitName("player") .. "-" .. GetRealmName()

-- Expose to global RPReagentAgentGUI for event handlers
RPReagentAgentGUI.currentProfession = currentProfession
RPReagentAgentGUI.selectedToon = selectedToon

-- Toon selector dropdown
local currentToon = UnitName("player") .. "-" .. GetRealmName()
local toonsList = GetAllToonsWithProfessions()
RPReagentAgentGUI.toonDropdown = CreateModernDropdown(toonDropdownContainer, "Select a Toon:", toonsList, currentToon, function(value)
    selectedToon = value
    RPReagentAgentGUI.selectedToon = value  -- Update global reference
    
    -- Update profession dropdown with selected toon's professions
    local professions = GetProfessionsForToon(value)
    if #professions > 0 then
        -- Update profession dropdown options
        professionRecipesOptions = professions
        
        -- Load first profession for this toon
        local firstProf = professions[1].value
        if professionRecipesDropdown and professionRecipesDropdown.selectedText then
            professionRecipesDropdown.selectedText:SetText(firstProf)
        end
        
        -- Load recipes for this toon and profession
        if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes and
           RPReagentAgentTrackerDB.characterRecipes[value] and
           RPReagentAgentTrackerDB.characterRecipes[value][firstProf] then
            RPReagentAgentGUI.PopulateRecipeList(RPReagentAgentTrackerDB.characterRecipes[value][firstProf], firstProf)
        end
    else
        print("|cFFFFFF00RPReagentAgent:|r " .. value .. " has no scanned professions.")
        RPReagentAgentGUI.PopulateRecipeList(nil)
    end
end)
RPReagentAgentGUI.toonDropdown:SetPoint("TOP", toonDropdownContainer, "TOP", 0, -10)

local professionRecipesDropdown = CreateModernDropdown(recipesContainer, "Profession:", professionRecipesOptions, "Select Profession", function(value)
    selectedProfessionRecipes = value
    currentProfession = value
    RPReagentAgentGUI.currentProfession = value  -- Update global reference
    
    -- If "Select Profession" is chosen, clear the recipe list
    if value == "Select Profession" then
        RPReagentAgentGUI.PopulateRecipeList(nil)
        return
    end
    
    -- Save selected profession to persist between sessions
    if not RPReagentAgentDB then RPReagentAgentDB = {} end
    RPReagentAgentDB.lastViewedProfession = value
    
    -- Load recipes for selected toon and profession
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes and
       RPReagentAgentTrackerDB.characterRecipes[RPReagentAgentGUI.selectedToon] and
       RPReagentAgentTrackerDB.characterRecipes[RPReagentAgentGUI.selectedToon][value] then
        RPReagentAgentGUI.PopulateRecipeList(RPReagentAgentTrackerDB.characterRecipes[RPReagentAgentGUI.selectedToon][value], value)
    else
        print("|cFFFFFF00RPReagentAgent:|r No cached recipes for " .. RPReagentAgentGUI.selectedToon .. " - " .. value .. ".")
        RPReagentAgentGUI.PopulateRecipeList(nil)
    end
end)
professionRecipesDropdown:SetPoint("TOP", toonDropdownContainer, "BOTTOM", 0, 0)

-- Temporary stub - will be replaced with full implementation later
RPReagentAgentGUI.PopulateRecipeList = function() end

-- Function to load all cached professions
function RPReagentAgentGUI.LoadAllProfessions(professionData)
    local currentToon = UnitName("player") .. "-" .. GetRealmName()
    
    -- Update toon dropdown with all available toons
    if toonDropdown and toonDropdown.selectedText then
        local toons = GetAllToonsWithProfessions()
        -- Refresh dropdown (this is a simple approach, ideally we'd rebuild the menu)
    end
    
    -- Load current character's professions from account-wide database
    local characterProfessions = {}
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes and
       RPReagentAgentTrackerDB.characterRecipes[currentToon] then
        characterProfessions = RPReagentAgentTrackerDB.characterRecipes[currentToon]
    end
    
    cachedProfessions = characterProfessions
    
    -- Don't auto-load any profession - let user select manually
    -- Keep dropdown on "Select Profession" by default
end

-- Filter checkboxes
local showLearnedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showLearnedCheckbox:SetSize(24, 24)
showLearnedCheckbox:SetPoint("TOPLEFT", professionRecipesDropdown, "BOTTOMLEFT", 0, -10)
showLearnedCheckbox:SetChecked(true)

local showLearnedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showLearnedLabel:SetPoint("LEFT", showLearnedCheckbox, "RIGHT", 5, 0)
showLearnedLabel:SetText("Learned Recipes")
showLearnedLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local showUnlearnedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showUnlearnedCheckbox:SetSize(24, 24)
showUnlearnedCheckbox:SetPoint("TOPLEFT", showLearnedCheckbox, "BOTTOMLEFT", 0, -5)
showUnlearnedCheckbox:SetChecked(true)

local showUnlearnedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showUnlearnedLabel:SetPoint("LEFT", showUnlearnedCheckbox, "RIGHT", 5, 0)
showUnlearnedLabel:SetText("Unlearned Recipes")
showUnlearnedLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local showCollectedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showCollectedCheckbox:SetSize(24, 24)
showCollectedCheckbox:SetPoint("TOPLEFT", showLearnedCheckbox, "TOPRIGHT", 150, 0)
showCollectedCheckbox:SetChecked(true)

local showCollectedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showCollectedLabel:SetPoint("LEFT", showCollectedCheckbox, "RIGHT", 5, 0)
showCollectedLabel:SetText("Collected")
showCollectedLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local showNotCollectedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showNotCollectedCheckbox:SetSize(24, 24)
showNotCollectedCheckbox:SetPoint("TOPLEFT", showCollectedCheckbox, "BOTTOMLEFT", 0, -5)
showNotCollectedCheckbox:SetChecked(true)

local showNotCollectedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showNotCollectedLabel:SetPoint("LEFT", showNotCollectedCheckbox, "RIGHT", 5, 0)
showNotCollectedLabel:SetText("Not Collected")
showNotCollectedLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local showSelectedOnlyCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showSelectedOnlyCheckbox:SetSize(24, 24)
showSelectedOnlyCheckbox:SetPoint("TOPLEFT", showUnlearnedCheckbox, "BOTTOMLEFT", 0, -5)
showSelectedOnlyCheckbox:SetChecked(false)

local showSelectedOnlyLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showSelectedOnlyLabel:SetPoint("LEFT", showSelectedOnlyCheckbox, "RIGHT", 5, 0)
showSelectedOnlyLabel:SetText("Selected Only")
showSelectedOnlyLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

-- Forward declare UpdateRecipeList (will be defined later)
local UpdateRecipeList

local recipeExpansionOptions = {}
for _, exp in ipairs({"Classic", "TBC", "WotLK", "Cataclysm", "MoP", "WoD", "Legion", "BfA", "Shadowlands", "Dragonflight", "TWW", "Midnight"}) do
    table.insert(recipeExpansionOptions, {text = RPReagentAgent.ExpansionData[exp].name, value = exp})
end

-- Get display name for saved expansion
local savedExpansionName = RPReagentAgent.ExpansionData[selectedRecipeExpansion].name

recipeExpansionDropdown = CreateModernDropdown(recipesContainer, "Expansion:", recipeExpansionOptions, savedExpansionName, function(value)
    selectedRecipeExpansion = value
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.recipeSettings then RPReagentAgentTrackerDB.recipeSettings = {} end
    if not RPReagentAgentTrackerDB.recipeSettings[characterName] then
        RPReagentAgentTrackerDB.recipeSettings[characterName] = {}
    end
    RPReagentAgentTrackerDB.recipeSettings[characterName].selectedExpansion = value  -- Save to account-wide SavedVariables per character
    UpdateRecipeList()
end)
recipeExpansionDropdown:SetPoint("TOPLEFT", showUnlearnedCheckbox, "BOTTOMLEFT", 0, -30)

-- Update dropdown text if expansion was already loaded (e.g., on first show)
if expansionLoaded and recipeExpansionDropdown.selectedText then
    local displayName = RPReagentAgent.ExpansionData[selectedRecipeExpansion].name
    recipeExpansionDropdown.selectedText:SetText(displayName)
end

-- Search box
local searchBoxLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
searchBoxLabel:SetPoint("TOPLEFT", recipeExpansionDropdown, "BOTTOMLEFT", 5, -10)
searchBoxLabel:SetText("Search:")
searchBoxLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)

local searchBox = CreateFrame("EditBox", nil, recipesContainer, "InputBoxTemplate")
searchBox:SetSize(300, 30)
searchBox:SetPoint("TOPLEFT", searchBoxLabel, "BOTTOMLEFT", 0, -5)
searchBox:SetAutoFocus(false)
searchBox:SetFontObject(GameFontNormal)
searchBox:SetTextInsets(8, 8, 0, 0)

-- Search box placeholder text
local searchPlaceholder = searchBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
searchPlaceholder:SetPoint("LEFT", searchBox, "LEFT", 8, 0)
searchPlaceholder:SetText("Type to search recipes...")
searchPlaceholder:SetFont("Fonts\\FRIZQT__.TTF", 11)

searchBox:SetScript("OnTextChanged", function(self)
    local text = self:GetText()
    if text and text ~= "" then
        searchPlaceholder:Hide()
    else
        searchPlaceholder:Show()
    end
    UpdateRecipeList()
end)

searchBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
end)

searchBox:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
end)

-- Selection buttons
local function CreateSmallButton(parent, text, width)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width, 30)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    btn:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
    btn:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
    
    local btnText = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    btnText:SetPoint("CENTER")
    btnText:SetText(text)
    btnText:SetFont("Fonts\\FRIZQT__.TTF", 10)
    
    btn:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.3, 0.3, 0.3, 0.8)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
    end)
    
    return btn
end

local selectAllLearnedBtn = CreateSmallButton(recipesContainer, "Select All Learned", 110)
selectAllLearnedBtn:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -10)

local selectAllUnlearnedBtn = CreateSmallButton(recipesContainer, "Select All Unlearned", 120)
selectAllUnlearnedBtn:SetPoint("LEFT", selectAllLearnedBtn, "RIGHT", 5, 0)

local deselectAllBtn = CreateSmallButton(recipesContainer, "Deselect All", 90)
deselectAllBtn:SetPoint("LEFT", selectAllUnlearnedBtn, "RIGHT", 5, 0)

-- Create border frame first (outside, no clipping)
local borderFrame = CreateFrame("Frame", nil, recipesContainer, "BackdropTemplate")
borderFrame:SetPoint("TOPLEFT", selectAllLearnedBtn, "BOTTOMLEFT", 0, -10)
borderFrame:SetPoint("BOTTOMRIGHT", recipesContainer, "BOTTOMRIGHT", -30, 120)
borderFrame:SetBackdrop({
    bgFile = nil,
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    tileSize = 0,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
borderFrame:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

-- Create a clipping parent frame INSIDE the border (like ItemLocker does)
local scrollParent = CreateFrame("Frame", nil, borderFrame)
scrollParent:SetPoint("TOPLEFT", 5, -5)  -- 5px padding from border
scrollParent:SetPoint("BOTTOMRIGHT", -5, 5)  -- 5px padding from border
scrollParent:SetClipsChildren(true)  -- This is the key!

-- Scrollable recipe list inside the clipping parent
local scrollFrame = CreateFrame("ScrollFrame", nil, scrollParent)
scrollFrame:SetPoint("TOPLEFT", 0, 0)
scrollFrame:SetPoint("BOTTOMRIGHT", -20, 0)

local scrollChild = CreateFrame("Frame", nil, scrollFrame)
scrollChild:SetWidth(scrollFrame:GetWidth())
scrollChild:SetHeight(1)
scrollFrame:SetScrollChild(scrollChild)

-- Modern custom scrollbar with arrows
local recipeScrollBar = CreateFrame("Slider", nil, scrollFrame, "BackdropTemplate")
recipeScrollBar:SetPoint("TOPRIGHT", scrollParent, "TOPRIGHT", -2, -18)
recipeScrollBar:SetPoint("BOTTOMRIGHT", scrollParent, "BOTTOMRIGHT", -2, 18)
recipeScrollBar:SetWidth(16)
recipeScrollBar:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
recipeScrollBar:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
recipeScrollBar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
recipeScrollBar:SetOrientation("VERTICAL")
recipeScrollBar:SetValueStep(20)
recipeScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local recipeThumb = recipeScrollBar:CreateTexture(nil, "OVERLAY")
recipeThumb:SetTexture("Interface\\Buttons\\WHITE8X8")
recipeThumb:SetSize(14, 40)
recipeThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
recipeScrollBar:SetThumbTexture(recipeThumb)

-- Thumb hover effect
recipeScrollBar:SetScript("OnEnter", function(self)
    recipeThumb:SetVertexColor(0.5, 0.5, 0.5, 1)
end)
recipeScrollBar:SetScript("OnLeave", function(self)
    recipeThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
end)

-- Connect scrollbar to scrollframe with throttling for better performance
local lastScrollUpdate = 0
recipeScrollBar:SetScript("OnValueChanged", function(self, value)
    local now = GetTime()
    if now - lastScrollUpdate >= 0.05 then
        scrollFrame:SetVerticalScroll(value)
        lastScrollUpdate = now
    end
end)

-- Scroll up button
local recipeScrollUpButton = CreateFrame("Button", nil, scrollParent, "BackdropTemplate")
recipeScrollUpButton:SetSize(16, 16)
recipeScrollUpButton:SetPoint("TOPRIGHT", scrollParent, "TOPRIGHT", -2, -2)
recipeScrollUpButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
recipeScrollUpButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
recipeScrollUpButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local recipeUpArrow = recipeScrollUpButton:CreateTexture(nil, "ARTWORK")
recipeUpArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
recipeUpArrow:SetSize(16, 16)
recipeUpArrow:SetPoint("CENTER")
recipeUpArrow:SetRotation(math.rad(180))

recipeScrollUpButton:SetScript("OnClick", function()
    local current = recipeScrollBar:GetValue()
    recipeScrollBar:SetValue(math.max(0, current - 20))
end)

recipeScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

recipeScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

-- Scroll down button
local recipeScrollDownButton = CreateFrame("Button", nil, scrollParent, "BackdropTemplate")
recipeScrollDownButton:SetSize(16, 16)
recipeScrollDownButton:SetPoint("BOTTOMRIGHT", scrollParent, "BOTTOMRIGHT", -2, 2)
recipeScrollDownButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
recipeScrollDownButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
recipeScrollDownButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local recipeDownArrow = recipeScrollDownButton:CreateTexture(nil, "ARTWORK")
recipeDownArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
recipeDownArrow:SetSize(16, 16)
recipeDownArrow:SetPoint("CENTER")

recipeScrollDownButton:SetScript("OnClick", function()
    local current = recipeScrollBar:GetValue()
    local _, maxVal = recipeScrollBar:GetMinMaxValues()
    recipeScrollBar:SetValue(math.min(maxVal, current + 20))
end)

recipeScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

recipeScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

scrollFrame:SetScript("OnMouseWheel", function(self, delta)
    local current = recipeScrollBar:GetValue()
    local minVal, maxVal = recipeScrollBar:GetMinMaxValues()
    local newValue = current - (delta * 20)
    newValue = math.max(minVal, math.min(maxVal, newValue))
    recipeScrollBar:SetValue(newValue)
end)

local preserveScrollPosition = false

scrollFrame:SetScript("OnScrollRangeChanged", function(self, xrange, yrange)
    local currentValue = recipeScrollBar:GetValue()
    recipeScrollBar:SetMinMaxValues(0, yrange)
    
    -- Preserve scroll position when filtering, reset when loading new profession
    if preserveScrollPosition and currentValue > 0 then
        recipeScrollBar:SetValue(math.min(currentValue, yrange))
    else
        recipeScrollBar:SetValue(0)
    end
    
    if yrange == 0 then
        recipeScrollBar:Hide()
    else
        recipeScrollBar:Show()
    end
end)

scrollFrame:EnableMouseWheel(true)

-- Recipe list container (will be populated dynamically)
local recipeCheckboxes = {}

local function CreateRecipeCheckbox(index, recipeName, isLearned, expansion, recipeID, reagents, sourceInfo, isCollectible, isCollected)
    -- Create main recipe frame (like ItemLocker does)
    local recipeFrame = CreateFrame("Frame", nil, scrollChild)
    recipeFrame:SetSize(300, 25)  -- Fixed width
    recipeFrame:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 10, -10 - ((index - 1) * 25))
    recipeFrame:EnableMouse(true)
    recipeFrame:SetFrameLevel(scrollChild:GetFrameLevel() + 1)  -- Lower frame level for recipe frames
    
    -- Highlight effect on hover
    local highlight = recipeFrame:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints(recipeFrame)
    highlight:SetColorTexture(1, 1, 1, 0.08)
    
    -- Checkbox
    local checkbox = CreateFrame("CheckButton", nil, recipeFrame, "UICheckButtonTemplate")
    checkbox:SetSize(20, 20)
    checkbox:SetPoint("LEFT", recipeFrame, "LEFT", 0, 0)
    checkbox:EnableMouse(false)  -- Let parent handle mouse events
    
    -- Quantity input box (right side)
    local quantityBox = CreateFrame("EditBox", nil, recipeFrame, "BackdropTemplate")
    quantityBox:SetSize(40, 20)
    quantityBox:SetPoint("RIGHT", recipeFrame, "RIGHT", -20, 0)
    quantityBox:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 2,
    })
    quantityBox:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    quantityBox:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    quantityBox:SetFontObject("GameFontNormal")
    quantityBox:SetTextColor(1, 1, 1)
    quantityBox:SetAutoFocus(false)
    quantityBox:SetNumeric(true)
    quantityBox:SetMaxLetters(4)
    quantityBox:SetText("")
    quantityBox:SetJustifyH("CENTER")
    quantityBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    quantityBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    quantityBox:SetScript("OnTextChanged", function(self)
        -- Save quantity value
        if not RPReagentAgentDB.recipeQuantities then
            RPReagentAgentDB.recipeQuantities = {}
        end
        local value = self:GetText()
        if value and value ~= "" then
            RPReagentAgentDB.recipeQuantities[recipeID] = tonumber(value) or 1
        else
            RPReagentAgentDB.recipeQuantities[recipeID] = nil
        end
    end)
    
    -- Label (shortened to make room for quantity box)
    local label = recipeFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("LEFT", checkbox, "RIGHT", 5, 0)
    label:SetPoint("RIGHT", quantityBox, "LEFT", -5, 0)
    
    -- Add collection status icon if collectible (at the front so it's always visible)
    local displayName = recipeName
    if isCollectible then
        if isCollected then
            displayName = "|cFF00FF00[C]|r " .. displayName  -- Green [C] at front for collected
        else
            displayName = "|cFFFF0000[X]|r " .. displayName  -- Red [X] at front for not collected
        end
    end

    label:SetText(displayName)
    label:SetFont("Fonts\\FRIZQT__.TTF", 11)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)

    -- Set text color based on learned status
    if isLearned then
        label:SetTextColor(0.2, 1.0, 0.2)
    else
        label:SetTextColor(1.0, 0.5, 0.5)
    end
    label:Show()  -- Explicitly show the label

    -- Store label reference in recipeFrame for later access
    recipeFrame.label = label

    -- Click on recipeFrame to toggle checkbox (works for entire row)
    recipeFrame:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            checkbox:SetChecked(not checkbox:GetChecked())
            -- Save selected state
            if not RPReagentAgentDB.selectedRecipes then
                RPReagentAgentDB.selectedRecipes = {}
            end
            if checkbox:GetChecked() then
                RPReagentAgentDB.selectedRecipes[recipeID] = true
            else
                RPReagentAgentDB.selectedRecipes[recipeID] = nil
            end
        end
    end)
    
    recipeFrame.recipeName = recipeName
    recipeFrame.isLearned = isLearned
    recipeFrame.expansion = expansion or "Classic"
    recipeFrame.recipeID = recipeID
    recipeFrame.reagents = reagents or {}
    recipeFrame.isCollectible = isCollectible
    recipeFrame.isCollected = isCollected
    recipeFrame.checkbox = checkbox
    recipeFrame.label = label
    recipeFrame.quantityBox = quantityBox
    
    -- Add tooltip to recipeFrame
    recipeFrame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:ClearLines()
        
        -- Add recipe name and learned status
        GameTooltip:AddLine(recipeName, 1, 1, 1)
        GameTooltip:AddLine(" ")
        
        if isLearned then
            GameTooltip:AddLine("|cFF00FF00Learned|r", 0, 1, 0)
        else
            GameTooltip:AddLine("|cFFFF0000Not Learned|r", 1, 0, 0)
        end
        
        -- Add collection status if collectible
        if isCollectible then
            GameTooltip:AddLine(" ")
            if isCollected then
                GameTooltip:AddLine("|cFFFFAA00Collection Status:|r |cFF00FF00Collected|r")
            else
                GameTooltip:AddLine("|cFFFFAA00Collection Status:|r |cFFFF0000Not Collected|r")
            end
        end
        
        if not isLearned then
            
            -- Display source information captured during recipe scan
            if sourceInfo and sourceInfo.sourceText then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cFFFFAA00How to Learn:|r", 1, 0.67, 0)
                -- Split by newline if cost is included
                for line in sourceInfo.sourceText:gmatch("[^\n]+") do
                    GameTooltip:AddLine(line, 1, 1, 1)
                end
            elseif recipeID and RPReagentAgent.RecipeSources[recipeID] then
                -- Fallback to manual database if available
                local source = RPReagentAgent.RecipeSources[recipeID]
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|cFFFFAA00How to Learn:|r", 1, 0.67, 0)
                
                local typeColor = "|cFF00D4FF"
                GameTooltip:AddLine(typeColor .. source.type .. "|r", 0, 0.83, 1)
                
                if source.source then
                    GameTooltip:AddLine("  " .. source.source, 1, 1, 1)
                end
                
                if source.location then
                    GameTooltip:AddLine("  " .. source.location, 0.8, 0.8, 0.8)
                end
                
                if source.coords then
                    GameTooltip:AddLine("  " .. source.coords, 0.6, 0.6, 0.6)
                end
                
                if source.notes then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("  " .. source.notes, 0.7, 0.7, 0.7, true)
                end
            end
        end
        
        -- Add reagent information
        if reagents and #reagents > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cFFFFFFFFRequired Reagents:|r", 1, 1, 1)
            
            for _, reagent in ipairs(reagents) do
                -- Get item name from itemID if not already in reagent data
                local itemName = reagent.name
                if not itemName or itemName == "" then
                    local itemInfo = C_Item.GetItemInfo(reagent.itemID)
                    itemName = itemInfo or "Unknown"
                end
                
                local required = reagent.quantity or 0
                -- Get count in bank (true = include bank, false = exclude equipped)
                local inBank = C_Item.GetItemCount(reagent.itemID, true, false, true) or 0
                
                local color
                if inBank >= required then
                    color = "|cFF00FF00"  -- Green if we have enough
                else
                    color = "|cFFFF0000"  -- Red if we don't have enough
                end
                
                GameTooltip:AddDoubleLine(
                    "  " .. itemName,
                    color .. inBank .. "/" .. required .. "|r",
                    1, 1, 1,
                    1, 1, 1
                )
            end
        end
        
        GameTooltip:Show()
    end)
    
    recipeFrame:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
    end)
    
    -- Hide by default, let UpdateRecipeList show the ones that should be visible
    recipeFrame:Hide()
    
    return recipeFrame
end

-- Instructional message for first-time users
local noRecipesMessage = scrollParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
noRecipesMessage:SetPoint("TOPLEFT", scrollParent, "TOPLEFT", 15, -20)
noRecipesMessage:SetWidth(300)
noRecipesMessage:SetJustifyH("LEFT")
noRecipesMessage:SetText("|cFFFFAA00No recipes found!|r\n\n|cFFFFFFFFTo use this feature:|r\n\n1. Open your profession window\n   (e.g., Leatherworking, Alchemy, etc.)\n\n2. The addon will automatically scan\n   and cache all your recipes\n\n3. Recipes will persist between sessions")
noRecipesMessage:SetFont("Fonts\\FRIZQT__.TTF", 12)
noRecipesMessage:SetSpacing(4)
noRecipesMessage:Hide()

-- Exact amounts checkbox
local exactAmountsCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
exactAmountsCheckbox:SetSize(24, 24)
exactAmountsCheckbox:SetPoint("BOTTOMLEFT", scrollFrame, "BOTTOMLEFT", 0, -45)
-- Load saved state
if not RPReagentAgentDB then RPReagentAgentDB = {} end
if not RPReagentAgentDB.recipeSettings then RPReagentAgentDB.recipeSettings = {} end
if RPReagentAgentDB.recipeSettings.exactAmounts then
    exactAmountsCheckbox:SetChecked(true)
end
-- Save state when changed
exactAmountsCheckbox:SetScript("OnClick", function(self)
    RPReagentAgentDB.recipeSettings.exactAmounts = self:GetChecked()
end)

local exactAmountsLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
exactAmountsLabel:SetPoint("LEFT", exactAmountsCheckbox, "RIGHT", 5, 0)
exactAmountsLabel:SetText("Withdraw exact amounts only")
exactAmountsLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)

-- Withdraw button
local withdrawRecipeButton = CreateModernButton(recipesContainer, "Withdraw Reagents", {r=0.2, g=0.5, b=0.8}, 160, 35)
withdrawRecipeButton:SetPoint("BOTTOM", recipesContainer, "BOTTOM", -75, 15)

-- Check Reagents button
local checkReagentsButton = CreateModernButton(recipesContainer, "Check Reagents", {r=0.5, g=0.8, b=0.2}, 140, 35)
checkReagentsButton:SetPoint("LEFT", withdrawRecipeButton, "RIGHT", 10, 0)

-- Add tooltip to Check Reagents button
checkReagentsButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Check Reagents")
    GameTooltip:AddLine("Check if you have enough reagents to craft selected recipes.", 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Macro Support:", 0, 1, 0.5)
    GameTooltip:AddLine("Create a macro with: /rpreagentagent check", 1, 0.82, 0, true)
    GameTooltip:AddLine("Or use: /rpa check", 1, 0.82, 0, true)
    GameTooltip:Show()
end)

checkReagentsButton:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
end)
-- Function to trigger reagent check (for button and macro)
function RPReagentAgentGUI.TriggerReagentCheck()
    -- Get selected recipes
    local selectedRecipes = {}
    
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.checkbox and recipeFrame.checkbox:GetChecked() then
            local quantity = tonumber(recipeFrame.quantityBox:GetText()) or 1
            if quantity > 0 then
                table.insert(selectedRecipes, {
                    name = recipeFrame.recipeName,
                    id = recipeFrame.recipeID,
                    reagents = recipeFrame.reagents,
                    quantity = quantity
                })
            end
        end
    end
    
    if #selectedRecipes == 0 then
        print("|cFFFF0000RPReagentAgent:|r Please select at least one recipe!")
        return
    end
    
    -- Call the reagent check function
    if RPReagentAgent and RPReagentAgent.CheckCraftingReagents then
        RPReagentAgent:CheckCraftingReagents(selectedRecipes)
    else
        print("|cFFFF0000RPReagentAgent:|r Reagent check function not available!")
    end
end

checkReagentsButton:SetScript("OnClick", function()
    RPReagentAgentGUI.TriggerReagentCheck()
end)
withdrawRecipeButton:SetScript("OnClick", function()
    -- Collect checked recipes with quantities
    local selectedRecipes = {}
    
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.checkbox and recipeFrame.checkbox:GetChecked() and recipeFrame:IsShown() then
            local quantity = tonumber(recipeFrame.quantityBox:GetText()) or 1
            if quantity > 0 then
                table.insert(selectedRecipes, {
                    name = recipeFrame.recipeName,
                    id = recipeFrame.recipeID,
                    reagents = recipeFrame.reagents,
                    quantity = quantity
                })
            end
        end
    end
    
    if #selectedRecipes == 0 then
        print("|cFFFF0000RPReagentAgent:|r No recipes selected!")
        return
    end
    
    -- Check if exact amounts only is enabled
    local exactOnly = exactAmountsCheckbox:GetChecked()
    
    if exactOnly then
        -- Withdraw exact amounts based on quantities
        RPReagentAgent:WithdrawExactRecipeAmounts(selectedRecipes)
    else
        -- Withdraw all available reagents for selected recipes
        RPReagentAgent:WithdrawAllRecipeReagents(selectedRecipes)
    end
    
    -- Clear all quantity textboxes after withdrawal
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.quantityBox then
            recipeFrame.quantityBox:SetText("")
        end
    end
end)

-- Button click handlers for selection
selectAllLearnedBtn:SetScript("OnClick", function()
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.isLearned and recipeFrame:IsShown() and recipeFrame.checkbox then
            recipeFrame.checkbox:SetChecked(true)
            -- Save to saved data
            if not RPReagentAgentDB.selectedRecipes then
                RPReagentAgentDB.selectedRecipes = {}
            end
            RPReagentAgentDB.selectedRecipes[recipeFrame.recipeID] = true
        end
    end
end)

selectAllUnlearnedBtn:SetScript("OnClick", function()
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if not recipeFrame.isLearned and recipeFrame:IsShown() and recipeFrame.checkbox then
            recipeFrame.checkbox:SetChecked(true)
            -- Save to saved data
            if not RPReagentAgentDB.selectedRecipes then
                RPReagentAgentDB.selectedRecipes = {}
            end
            RPReagentAgentDB.selectedRecipes[recipeFrame.recipeID] = true
        end
    end
end)

deselectAllBtn:SetScript("OnClick", function()
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.checkbox then
            recipeFrame.checkbox:SetChecked(false)
            -- Clear from saved data
            if RPReagentAgentDB.selectedRecipes then
                RPReagentAgentDB.selectedRecipes[recipeFrame.recipeID] = nil
            end
        end
        if recipeFrame.quantityBox then
            recipeFrame.quantityBox:SetText("")
            -- Clear quantity from saved data
            if RPReagentAgentDB.recipeQuantities then
                RPReagentAgentDB.recipeQuantities[recipeFrame.recipeID] = nil
            end
        end
    end
end)

-- Filter checkbox handlers
UpdateRecipeList = function()
    preserveScrollPosition = true  -- Preserve scroll when filtering
    
    local showLearned = showLearnedCheckbox:GetChecked()
    local showUnlearned = showUnlearnedCheckbox:GetChecked()
    local showCollected = showCollectedCheckbox:GetChecked()
    local showNotCollected = showNotCollectedCheckbox:GetChecked()
    local showSelectedOnly = showSelectedOnlyCheckbox:GetChecked()
    local searchText = searchBox:GetText():lower()
    
    local shownCount = 0
    local hiddenCount = 0
    local visibleIndex = 0
    local maxVisible = 500  -- Limit to avoid WoW rendering issues with many items

    for _, recipeFrame in ipairs(recipeCheckboxes) do
        -- Learned filter with AND logic
        local matchesLearnedFilter = true
        if showLearned and showUnlearned then
            matchesLearnedFilter = true  -- Show all recipes
        elseif showLearned and not showUnlearned then
            matchesLearnedFilter = recipeFrame.isLearned  -- Only show learned
        elseif not showLearned and showUnlearned then
            matchesLearnedFilter = not recipeFrame.isLearned  -- Only show unlearned
        else
            matchesLearnedFilter = false  -- Hide all recipes
        end
        
        local matchesExpansionFilter = recipeFrame.expansion == selectedRecipeExpansion
        local matchesSearch = searchText == "" or recipeFrame.recipeName:lower():find(searchText, 1, true)
        
        -- Selected only filter
        local matchesSelectedFilter = not showSelectedOnly or recipeFrame.checkbox:GetChecked()
        
        -- Collection status filter
        local matchesCollectionFilter = true
        if showCollected and showNotCollected then
            -- Both checked: show all items (no filter)
            matchesCollectionFilter = true
        elseif showCollected or showNotCollected then
            -- One checked: apply collection filter
            if recipeFrame.isCollectible then
                if showCollected and not showNotCollected then
                    matchesCollectionFilter = recipeFrame.isCollected  -- Only show collected
                elseif not showCollected and showNotCollected then
                    matchesCollectionFilter = not recipeFrame.isCollected  -- Only show not collected
                end
            else
                -- Non-collectible items: hide when collection filter is active
                matchesCollectionFilter = false
            end
        end
        
        if matchesLearnedFilter and matchesExpansionFilter and matchesSearch and matchesCollectionFilter and matchesSelectedFilter then
            if visibleIndex < maxVisible then
                recipeFrame:Show()
                -- Reposition to remove gaps
                recipeFrame:ClearAllPoints()
                local yOffset = -10 - (visibleIndex * 25)
                recipeFrame:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 10, yOffset)
                visibleIndex = visibleIndex + 1
                shownCount = shownCount + 1

                -- Explicitly show the label (fix for rendering issue with many items)
                if recipeFrame.label then
                    recipeFrame.label:Show()
                end
            else
                recipeFrame:Hide()
                hiddenCount = hiddenCount + 1
                shownCount = shownCount + 1  -- Still count as shown for the message
            end
        else
            recipeFrame:Hide()
            hiddenCount = hiddenCount + 1
        end
    end
    
    -- Update scroll child height based on visible items (add extra padding at bottom)
    local scrollHeight = math.min(32767, math.max(1, visibleIndex * 25 + 20))
    scrollChild:SetHeight(scrollHeight)

    -- Print recipe count to chat
    local expansionName = RPReagentAgent.ExpansionData[selectedRecipeExpansion].name
    local displayCount = shownCount
    local professionText = professionName and (professionName .. " ") or ""
    if shownCount > 500 then
        displayCount = 500
        print("|cFF00D4FFRPReagentAgent:|r Showing first 500 of " .. shownCount .. " " .. professionText .. "recipe(s) for " .. expansionName .. " (too many to display at once)")
    else
        print("|cFF00D4FFRPReagentAgent:|r Showing " .. shownCount .. " " .. professionText .. "recipe(s) for " .. expansionName)
    end
end

showLearnedCheckbox:SetScript("OnClick", UpdateRecipeList)
showUnlearnedCheckbox:SetScript("OnClick", UpdateRecipeList)
showCollectedCheckbox:SetScript("OnClick", UpdateRecipeList)
showNotCollectedCheckbox:SetScript("OnClick", UpdateRecipeList)
showSelectedOnlyCheckbox:SetScript("OnClick", UpdateRecipeList)

-- Function to refresh checkbox states from saved data
function RPReagentAgentGUI.RefreshCheckboxStates()
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if RPReagentAgentDB.selectedRecipes and RPReagentAgentDB.selectedRecipes[recipeFrame.recipeID] then
            recipeFrame.checkbox:SetChecked(true)
        else
            recipeFrame.checkbox:SetChecked(false)
        end
    end
end

-- Function to populate recipe list (will be called from Core.lua)
function RPReagentAgentGUI.PopulateRecipeList(recipes, professionName)
    preserveScrollPosition = false  -- Reset scroll to top when loading new profession
    
    -- Clear existing recipe frames
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        recipeFrame:Hide()
        recipeFrame:SetParent(nil)
    end
    recipeCheckboxes = {}
    
    -- Update cached professions if a profession name is provided
    if professionName and recipes and #recipes > 0 then
        cachedProfessions[professionName] = recipes
        currentProfession = professionName
    end
    
    -- Show/hide instructional message
    if not recipes or #recipes == 0 then
        noRecipesMessage:Show()
        return
    else
        noRecipesMessage:Hide()
    end
    
    -- Sort recipes alphabetically by name
    table.sort(recipes, function(a, b)
        return a.name:lower() < b.name:lower()
    end)

    -- Create new recipe frames
    for i, recipe in ipairs(recipes) do
        local recipeFrame = CreateRecipeCheckbox(i, recipe.name, recipe.isLearned, recipe.expansion, recipe.id, recipe.reagents, recipe.sourceInfo, recipe.isCollectible, recipe.isCollected)
        
        -- Restore selected state from saved data
        if RPReagentAgentDB.selectedRecipes and RPReagentAgentDB.selectedRecipes[recipe.id] then
            recipeFrame.checkbox:SetChecked(true)
        else
            recipeFrame.checkbox:SetChecked(false)
        end
        
        -- Restore quantity value from saved data
        if RPReagentAgentDB.recipeQuantities and RPReagentAgentDB.recipeQuantities[recipe.id] then
            recipeFrame.quantityBox:SetText(tostring(RPReagentAgentDB.recipeQuantities[recipe.id]))
        else
            recipeFrame.quantityBox:SetText("")
        end
        
        table.insert(recipeCheckboxes, recipeFrame)
    end
    
    -- Update scroll child height (add extra padding at bottom to prevent clipping)
    scrollChild:SetHeight(math.max(1, #recipes * 25 + 20))
    
    -- Apply filters
    UpdateRecipeList()
end

-- ========== CHARACTER TRACKER TAB ==========

-- Scan button to record current character's reagents
local scanButton = CreateModernButton(trackerContainer, "Scan", {r=0.0, g=0.53, b=1.0})
scanButton:SetSize(100, 45)
scanButton:SetPoint("TOP", trackerContainer, "TOP", -110, -10)
scanButton:SetScript("OnClick", function()
    if RPReagentAgent and RPReagentAgent.ScanCharacterReagents then
        RPReagentAgent:ScanCharacterReagents()
    end
end)

-- Forward declaration for UpdateTrackerDisplay
local UpdateTrackerDisplay

-- Clear Current button
local clearCurrentButton = CreateModernButton(trackerContainer, "Clear Current", {r=0.8, g=0.5, b=0.2})
clearCurrentButton:SetSize(100, 45)
clearCurrentButton:SetPoint("LEFT", scanButton, "RIGHT", 10, 0)
clearCurrentButton:SetScript("OnClick", function()
    local playerName = UnitName("player")
    local realmName = GetRealmName()
    local characterKey = playerName .. "-" .. realmName
    
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents and RPReagentAgentTrackerDB.characterReagents[characterKey] then
        RPReagentAgentTrackerDB.characterReagents[characterKey] = nil
        collapsedCharacters[characterKey] = nil
        collapsedSections[characterKey .. "_bags"] = nil
        collapsedSections[characterKey .. "_bank"] = nil
        if UpdateTrackerDisplay then
            UpdateTrackerDisplay()
        end
        print("|cFF00FF00RPReagentAgent:|r Cleared data for " .. characterKey)
    else
        print("|cFFFF0000RPReagentAgent:|r No data found for current character")
    end
end)

-- Clear All Data button
local clearAllButton = CreateModernButton(trackerContainer, "Clear All", {r=0.8, g=0.2, b=0.2})
clearAllButton:SetSize(100, 45)
clearAllButton:SetPoint("LEFT", clearCurrentButton, "RIGHT", 10, 0)
clearAllButton:SetScript("OnClick", function()
    -- Confirmation dialog
    StaticPopupDialogs["RPREAGENTAGENT_CLEAR_TRACKER"] = {
        text = "Are you sure you want to clear ALL character reagent data?\n\nThis cannot be undone!",
        button1 = "Yes, Clear All",
        button2 = "Cancel",
        OnAccept = function()
            if RPReagentAgentTrackerDB then
                RPReagentAgentTrackerDB.characterReagents = {}
                collapsedCharacters = {}
                collapsedSections = {}
                if UpdateTrackerDisplay then
                    UpdateTrackerDisplay()
                end
                print("|cFF00FF00RPReagentAgent:|r All character data cleared!")
            end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
    }
    StaticPopup_Show("RPREAGENTAGENT_CLEAR_TRACKER")
end)

-- Expansion filter
local trackerExpansion = "All"
local trackerExpansionOptions = {}
for _, exp in ipairs({"All", "Classic", "TBC", "WotLK", "Cataclysm", "MoP", "WoD", "Legion", "BfA", "Shadowlands", "Dragonflight", "TWW", "Midnight"}) do
    table.insert(trackerExpansionOptions, {text = RPReagentAgent.ExpansionData[exp].name, value = exp})
end

local trackerExpansionDropdown = CreateModernDropdown(trackerContainer, "Expansion:", trackerExpansionOptions, RPReagentAgent.ExpansionData["All"].name, function(value)
    trackerExpansion = value
    UpdateTrackerDisplay()
end)
trackerExpansionDropdown:SetPoint("TOP", trackerContainer, "TOP", 0, -65)

-- Profession filter
local trackerProfession = "All"
local trackerProfessionOptions = {}
for key, data in pairs(RPReagentAgent.ProfessionData) do
    table.insert(trackerProfessionOptions, {text = data.name, value = key})
end
table.sort(trackerProfessionOptions, function(a, b) return a.text < b.text end)

local trackerProfessionDropdown = CreateModernDropdown(trackerContainer, "Trade Goods:", trackerProfessionOptions, RPReagentAgent.TradeGoodsData["All"].name, function(value)
    trackerProfession = value
    UpdateTrackerDisplay()
end)
trackerProfessionDropdown:SetPoint("TOP", trackerExpansionDropdown, "BOTTOM", 0, -10)

-- Search box
local trackerSearchLabel = trackerContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
trackerSearchLabel:SetPoint("TOP", trackerProfessionDropdown, "BOTTOM", 0, -15)
trackerSearchLabel:SetText("Search Item:")
trackerSearchLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)

local trackerSearchBox = CreateFrame("EditBox", nil, trackerContainer, "InputBoxTemplate")
trackerSearchBox:SetSize(300, 30)
trackerSearchBox:SetPoint("TOP", trackerSearchLabel, "BOTTOM", 0, -5)
trackerSearchBox:SetAutoFocus(false)
trackerSearchBox:SetFontObject(GameFontNormal)
trackerSearchBox:SetTextInsets(8, 30, 0, 0)  -- Add right padding for clear button

local trackerSearchPlaceholder = trackerSearchBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
trackerSearchPlaceholder:SetPoint("LEFT", trackerSearchBox, "LEFT", 8, 0)
trackerSearchPlaceholder:SetText("Type to search items...")
trackerSearchPlaceholder:SetFont("Fonts\\FRIZQT__.TTF", 11)

-- Clear button (X)
local trackerClearButton = CreateFrame("Button", nil, trackerSearchBox)
trackerClearButton:SetSize(20, 20)
trackerClearButton:SetPoint("RIGHT", trackerSearchBox, "RIGHT", -5, 0)
trackerClearButton:SetNormalTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
trackerClearButton:SetHighlightTexture("Interface\\FriendsFrame\\ClearBroadcastIcon")
trackerClearButton:SetAlpha(0.7)
trackerClearButton:Hide()  -- Hidden by default

trackerClearButton:SetScript("OnClick", function()
    trackerSearchBox:SetText("")
    trackerSearchBox:ClearFocus()
end)

trackerClearButton:SetScript("OnEnter", function(self)
    self:SetAlpha(1.0)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Clear search")
    GameTooltip:Show()
end)

trackerClearButton:SetScript("OnLeave", function(self)
    self:SetAlpha(0.7)
    GameTooltip:Hide()
end)

trackerSearchBox:SetScript("OnTextChanged", function(self)
    local text = self:GetText()
    if text and text ~= "" then
        trackerSearchPlaceholder:Hide()
        trackerClearButton:Show()
    else
        trackerSearchPlaceholder:Show()
        trackerClearButton:Hide()
    end
    UpdateTrackerDisplay()
end)

trackerSearchBox:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
end)

trackerSearchBox:SetScript("OnEscapePressed", function(self)
    self:SetText("")
    self:ClearFocus()
end)

-- Scrollable character list with border
local trackerBorderFrame = CreateFrame("Frame", nil, trackerContainer, "BackdropTemplate")
trackerBorderFrame:SetPoint("TOP", trackerSearchBox, "BOTTOM", 0, -10)
trackerBorderFrame:SetPoint("LEFT", trackerContainer, "LEFT", 40, 0)
trackerBorderFrame:SetPoint("RIGHT", trackerContainer, "RIGHT", -40, 0)
trackerBorderFrame:SetPoint("BOTTOM", trackerContainer, "BOTTOM", 0, 10)
trackerBorderFrame:SetBackdrop({
    bgFile = nil,
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    tileSize = 0,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
trackerBorderFrame:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local trackerScrollParent = CreateFrame("Frame", nil, trackerBorderFrame)
trackerScrollParent:SetPoint("TOPLEFT", 5, -5)
trackerScrollParent:SetPoint("BOTTOMRIGHT", -5, 5)
trackerScrollParent:SetClipsChildren(true)

local trackerScrollFrame = CreateFrame("ScrollFrame", nil, trackerScrollParent)
trackerScrollFrame:SetPoint("TOPLEFT", 0, 0)
trackerScrollFrame:SetPoint("BOTTOMRIGHT", -20, 0)

local trackerScrollChild = CreateFrame("Frame", nil, trackerScrollFrame)
trackerScrollChild:SetWidth(trackerScrollFrame:GetWidth())
trackerScrollChild:SetHeight(1)
trackerScrollFrame:SetScrollChild(trackerScrollChild)

-- Modern custom scrollbar with arrows
local trackerScrollBar = CreateFrame("Slider", nil, trackerScrollFrame, "BackdropTemplate")
trackerScrollBar:SetPoint("TOPRIGHT", trackerScrollParent, "TOPRIGHT", -2, -18)
trackerScrollBar:SetPoint("BOTTOMRIGHT", trackerScrollParent, "BOTTOMRIGHT", -2, 18)
trackerScrollBar:SetWidth(16)
trackerScrollBar:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
trackerScrollBar:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
trackerScrollBar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
trackerScrollBar:SetOrientation("VERTICAL")
trackerScrollBar:SetValueStep(1)
trackerScrollBar:SetObeyStepOnDrag(true)

-- Scrollbar thumb
local trackerThumb = trackerScrollBar:CreateTexture(nil, "OVERLAY")
trackerThumb:SetTexture("Interface\\Buttons\\WHITE8X8")
trackerThumb:SetSize(14, 40)
trackerThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
trackerScrollBar:SetThumbTexture(trackerThumb)

-- Thumb hover effect
trackerScrollBar:SetScript("OnEnter", function(self)
    trackerThumb:SetVertexColor(0.5, 0.5, 0.5, 1)
end)
trackerScrollBar:SetScript("OnLeave", function(self)
    trackerThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
end)

-- Connect scrollbar to scrollframe
trackerScrollBar:SetScript("OnValueChanged", function(self, value)
    trackerScrollFrame:SetVerticalScroll(value)
end)

-- Scroll up button
local trackerScrollUpButton = CreateFrame("Button", nil, trackerScrollParent, "BackdropTemplate")
trackerScrollUpButton:SetSize(16, 16)
trackerScrollUpButton:SetPoint("TOPRIGHT", trackerScrollParent, "TOPRIGHT", -2, -2)
trackerScrollUpButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
trackerScrollUpButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
trackerScrollUpButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local trackerUpArrow = trackerScrollUpButton:CreateTexture(nil, "ARTWORK")
trackerUpArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
trackerUpArrow:SetSize(16, 16)
trackerUpArrow:SetPoint("CENTER")
trackerUpArrow:SetRotation(math.rad(180))

trackerScrollUpButton:SetScript("OnClick", function()
    local current = trackerScrollBar:GetValue()
    trackerScrollBar:SetValue(math.max(0, current - 20))
end)

trackerScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

trackerScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

-- Scroll down button
local trackerScrollDownButton = CreateFrame("Button", nil, trackerScrollParent, "BackdropTemplate")
trackerScrollDownButton:SetSize(16, 16)
trackerScrollDownButton:SetPoint("BOTTOMRIGHT", trackerScrollParent, "BOTTOMRIGHT", -2, 2)
trackerScrollDownButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
trackerScrollDownButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
trackerScrollDownButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local trackerDownArrow = trackerScrollDownButton:CreateTexture(nil, "ARTWORK")
trackerDownArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
trackerDownArrow:SetSize(16, 16)
trackerDownArrow:SetPoint("CENTER")

trackerScrollDownButton:SetScript("OnClick", function()
    local current = trackerScrollBar:GetValue()
    local _, maxVal = trackerScrollBar:GetMinMaxValues()
    trackerScrollBar:SetValue(math.min(maxVal, current + 20))
end)

trackerScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

trackerScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

trackerScrollFrame:SetScript("OnMouseWheel", function(self, delta)
    local current = trackerScrollBar:GetValue()
    local minVal, maxVal = trackerScrollBar:GetMinMaxValues()
    local newValue = current - (delta * 20)
    newValue = math.max(minVal, math.min(maxVal, newValue))
    trackerScrollBar:SetValue(newValue)
end)

trackerScrollFrame:SetScript("OnScrollRangeChanged", function(self, xrange, yrange)
    trackerScrollBar:SetMinMaxValues(0, yrange)
    trackerScrollBar:SetValue(0)
    if yrange == 0 then
        trackerScrollBar:Hide()
    else
        trackerScrollBar:Show()
    end
end)

trackerScrollFrame:EnableMouseWheel(true)

-- No data message
local noDataMessage = trackerScrollParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
noDataMessage:SetPoint("TOPLEFT", trackerScrollParent, "TOPLEFT", 15, -20)
noDataMessage:SetWidth(300)
noDataMessage:SetJustifyH("LEFT")
noDataMessage:SetText("|cFFFFAA00No character data found!|r\n\n|cFFFFFFFFClick 'Scan Current Character' to record this character's reagents.|r\n\nData will be saved across all your characters.")
noDataMessage:SetFont("Fonts\\FRIZQT__.TTF", 12)
noDataMessage:SetSpacing(4)

-- Track collapsed state
local collapsedCharacters = {}
local collapsedSections = {}

-- Function to update tracker display
UpdateTrackerDisplay = function()
    -- Clear existing display - properly iterate and clear all children
    local children = {trackerScrollChild:GetChildren()}
    for _, child in ipairs(children) do
        child:ClearAllPoints()
        child:Hide()
    end
    
    -- Also clear font strings
    local regions = {trackerScrollChild:GetRegions()}
    for _, region in ipairs(regions) do
        if region:GetObjectType() == "FontString" then
            region:SetText("")
            region:Hide()
        end
    end
    
    if not RPReagentAgentTrackerDB or not RPReagentAgentTrackerDB.characterReagents or not next(RPReagentAgentTrackerDB.characterReagents) then
        noDataMessage:Show()
        return
    end
    
    noDataMessage:Hide()
    
    local yOffset = -10
    local searchText = trackerSearchBox:GetText():lower()

    -- Get character keys and sort them alphabetically
    local characterKeys = {}
    for characterKey in pairs(RPReagentAgentTrackerDB.characterReagents) do
        table.insert(characterKeys, characterKey)
    end
    table.sort(characterKeys, function(a, b)
        return a:lower() < b:lower()
    end)

    -- Iterate through each character in sorted order
    for _, characterKey in ipairs(characterKeys) do
        local data = RPReagentAgentTrackerDB.characterReagents[characterKey]
        -- If searching, check if this character has any matching items
        local shouldShowCharacter = true
        if searchText ~= "" then
            local hasMatchingItems = false
            -- Check bags
            if data.bags then
                for itemID, count in pairs(data.bags) do
                    C_Item.RequestLoadItemDataByID(itemID)
                    local itemName = C_Item.GetItemInfo(itemID) or ""
                    if itemName:lower():find(searchText, 1, true) then
                        hasMatchingItems = true
                        break
                    end
                end
            end
            -- Check reagent bank if not found in bags
            if not hasMatchingItems and data.reagentBank then
                for itemID, count in pairs(data.reagentBank) do
                    C_Item.RequestLoadItemDataByID(itemID)
                    local itemName = C_Item.GetItemInfo(itemID) or ""
                    if itemName:lower():find(searchText, 1, true) then
                        hasMatchingItems = true
                        break
                    end
                end
            end
            -- Check bank if not found in bags or reagent bank
            if not hasMatchingItems and data.bank then
                for itemID, count in pairs(data.bank) do
                    C_Item.RequestLoadItemDataByID(itemID)
                    local itemName = C_Item.GetItemInfo(itemID) or ""
                    if itemName:lower():find(searchText, 1, true) then
                        hasMatchingItems = true
                        break
                    end
                end
            end
            
            shouldShowCharacter = hasMatchingItems
        end
        
        if shouldShowCharacter then
        -- Character header (clickable to expand/collapse)
        local charHeaderFrame = CreateFrame("Button", nil, trackerScrollChild)
        charHeaderFrame:SetSize(300, 35)
        charHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 10, yOffset)
        
        local expandIcon = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        expandIcon:SetPoint("LEFT", charHeaderFrame, "LEFT", 0, 5)
        -- Default to expanded if not set
        if collapsedCharacters[characterKey] == nil then
            collapsedCharacters[characterKey] = false
        end
        expandIcon:SetText(collapsedCharacters[characterKey] and "|cFFFFFFFF+|r" or "|cFFFFFFFF-|r")
        expandIcon:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
        
        -- Calculate totals
        local totalBags = 0
        local totalRPReagentAgent = 0
        local totalBank = 0
        if data.bags then
            for _ in pairs(data.bags) do totalBags = totalBags + 1 end
        end
        if data.reagentBank then
            for _ in pairs(data.reagentBank) do totalRPReagentAgent = totalRPReagentAgent + 1 end
        end
        if data.bank then
            for _ in pairs(data.bank) do totalBank = totalBank + 1 end
        end
        
        local charHeader = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        charHeader:SetPoint("TOPLEFT", expandIcon, "TOPRIGHT", 5, 0)
        charHeader:SetText("|cFF00D4FF" .. characterKey .. "|r")
        charHeader:SetFont("Fonts\\FRIZQT__.TTF", 13, "OUTLINE")
        
        -- Totals on second line
        local charTotals = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        charTotals:SetPoint("TOPLEFT", charHeader, "BOTTOMLEFT", 0, -2)
        local totalsText = ""
        if totalBags > 0 or totalRPReagentAgent > 0 or totalBank > 0 then
            local parts = {}
            if totalBags > 0 then
                table.insert(parts, "Bags: " .. totalBags)
            end
            if totalRPReagentAgent > 0 then
                table.insert(parts, "Reagent Bank: " .. totalRPReagentAgent)
            end
            if totalBank > 0 then
                table.insert(parts, "Bank: " .. totalBank)
            end
            totalsText = "|cFF888888(" .. table.concat(parts, ", ") .. ")|r"
        end
        charTotals:SetText(totalsText)
        charTotals:SetFont("Fonts\\FRIZQT__.TTF", 10)
        
        charHeaderFrame:SetScript("OnClick", function()
            collapsedCharacters[characterKey] = not collapsedCharacters[characterKey]
            UpdateTrackerDisplay()
        end)
        
        charHeaderFrame:SetScript("OnEnter", function(self)
            expandIcon:SetTextColor(1, 1, 0)
            charHeader:SetTextColor(1, 1, 0)
        end)
        
        charHeaderFrame:SetScript("OnLeave", function(self)
            expandIcon:SetTextColor(1, 1, 1)
            charHeader:SetTextColor(0, 0.83, 1)
        end)
        
        yOffset = yOffset - 40
        
        -- Only show details if not collapsed
        if not collapsedCharacters[characterKey] then
            -- Last scan time
            local scanTime = trackerScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            scanTime:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
            scanTime:SetText("|cFF888888Last scanned: " .. date("%Y-%m-%d %H:%M", data.lastScan) .. "|r")
            scanTime:SetFont("Fonts\\FRIZQT__.TTF", 10)
            yOffset = yOffset - 20
            
            -- Display bags (collapsible)
            if data.bags and next(data.bags) then
                local bagsKey = characterKey .. "_bags"
                local bagsHeaderFrame = CreateFrame("Button", nil, trackerScrollChild)
                bagsHeaderFrame:SetSize(280, 16)
                bagsHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
                
                local bagsIcon = bagsHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bagsIcon:SetPoint("LEFT", bagsHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[bagsKey] == nil then
                    collapsedSections[bagsKey] = false
                end
                bagsIcon:SetText(collapsedSections[bagsKey] and "|cFFFFFFFF+|r" or "|cFFFFFFFF-|r")
                bagsIcon:SetFont("Fonts\\FRIZQT__.TTF", 14)
                
                local bagsLabel = bagsHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bagsLabel:SetPoint("LEFT", bagsIcon, "RIGHT", 5, 0)
                bagsLabel:SetText("|cFFFFAA00Bags|r")
                bagsLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)
                
                bagsHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[bagsKey] = not collapsedSections[bagsKey]
                    UpdateTrackerDisplay()
                end)
                
                bagsHeaderFrame:SetScript("OnEnter", function(self)
                    bagsIcon:SetTextColor(1, 1, 0)
                    bagsLabel:SetTextColor(1, 1, 0)
                end)
                
                bagsHeaderFrame:SetScript("OnLeave", function(self)
                    bagsIcon:SetTextColor(1, 1, 1)
                    bagsLabel:SetTextColor(1, 0.67, 0)
                end)
                
                yOffset = yOffset - 18
                
                if not collapsedSections[bagsKey] then
                    for itemID, count in pairs(data.bags) do
                        -- Request item info to cache it
                        C_Item.RequestLoadItemDataByID(itemID)
                        local itemName = C_Item.GetItemInfo(itemID) or "Item #" .. itemID
                        
                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)
                            
                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. " |cFF888888x" .. count .. "|r")
                            itemText:SetFont("Fonts\\FRIZQT__.TTF", 10)
                            
                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)
                                
                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine("|cFFFFAA00Expansion:|r " .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end
                                
                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine("|cFFFFAA00Trade Goods:|r " .. RPReagentAgent.TradeGoodsData[profession].name)
                                    end
                                end
                                
                                GameTooltip:Show()
                            end)
                            
                            itemFrame:SetScript("OnLeave", function(self)
                                GameTooltip:Hide()
                            end)
                            
                            yOffset = yOffset - 16
                        end
                    end
                end
            end
            
            -- Display reagent bank (collapsible)
            if data.reagentBank and next(data.reagentBank) then
                local reagentBankKey = characterKey .. "_reagentBank"
                local reagentBankHeaderFrame = CreateFrame("Button", nil, trackerScrollChild)
                reagentBankHeaderFrame:SetSize(280, 16)
                reagentBankHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
                
                local reagentBankIcon = reagentBankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                reagentBankIcon:SetPoint("LEFT", reagentBankHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[reagentBankKey] == nil then
                    collapsedSections[reagentBankKey] = false
                end
                reagentBankIcon:SetText(collapsedSections[reagentBankKey] and "|cFFFFFFFF+|r" or "|cFFFFFFFF-|r")
                reagentBankIcon:SetFont("Fonts\\FRIZQT__.TTF", 14)
                
                local reagentBankLabel = reagentBankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                reagentBankLabel:SetPoint("LEFT", reagentBankIcon, "RIGHT", 5, 0)
                reagentBankLabel:SetText("|cFF00FF00Reagent Bank|r")
                reagentBankLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)
                
                reagentBankHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[reagentBankKey] = not collapsedSections[reagentBankKey]
                    UpdateTrackerDisplay()
                end)
                
                reagentBankHeaderFrame:SetScript("OnEnter", function(self)
                    reagentBankIcon:SetTextColor(1, 1, 0)
                    reagentBankLabel:SetTextColor(1, 1, 0)
                end)
                
                reagentBankHeaderFrame:SetScript("OnLeave", function(self)
                    reagentBankIcon:SetTextColor(1, 1, 1)
                    reagentBankLabel:SetTextColor(0, 1, 0)
                end)
                
                yOffset = yOffset - 18
                
                if not collapsedSections[reagentBankKey] then
                    for itemID, count in pairs(data.reagentBank) do
                        -- Request item info to cache it
                        C_Item.RequestLoadItemDataByID(itemID)
                        local itemName = C_Item.GetItemInfo(itemID) or "Item #" .. itemID
                        
                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)
                            
                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. " |cFF888888x" .. count .. "|r")
                            itemText:SetFont("Fonts\\FRIZQT__.TTF", 10)
                            
                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)
                                
                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine("|cFFFFAA00Expansion:|r " .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end
                                
                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine("|cFFFFAA00Trade Goods:|r " .. RPReagentAgent.TradeGoodsData[profession].name)
                                    end
                                end
                                
                                GameTooltip:Show()
                            end)
                            
                            itemFrame:SetScript("OnLeave", function(self)
                                GameTooltip:Hide()
                            end)
                            
                            yOffset = yOffset - 16
                        end
                    end
                end
            end
            
            -- Display bank (collapsible)
            if data.bank and next(data.bank) then
                local bankKey = characterKey .. "_bank"
                local bankHeaderFrame = CreateFrame("Button", nil, trackerScrollChild)
                bankHeaderFrame:SetSize(280, 16)
                bankHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
                
                local bankIcon = bankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bankIcon:SetPoint("LEFT", bankHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[bankKey] == nil then
                    collapsedSections[bankKey] = false
                end
                bankIcon:SetText(collapsedSections[bankKey] and "|cFFFFFFFF+|r" or "|cFFFFFFFF-|r")
                bankIcon:SetFont("Fonts\\FRIZQT__.TTF", 14)
                
                local bankLabel = bankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bankLabel:SetPoint("LEFT", bankIcon, "RIGHT", 5, 0)
                bankLabel:SetText("|cFFFFAA00Bank|r")
                bankLabel:SetFont("Fonts\\FRIZQT__.TTF", 11)
                
                bankHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[bankKey] = not collapsedSections[bankKey]
                    UpdateTrackerDisplay()
                end)
                
                bankHeaderFrame:SetScript("OnEnter", function(self)
                    bankIcon:SetTextColor(1, 1, 0)
                    bankLabel:SetTextColor(1, 1, 0)
                end)
                
                bankHeaderFrame:SetScript("OnLeave", function(self)
                    bankIcon:SetTextColor(1, 1, 1)
                    bankLabel:SetTextColor(1, 0.67, 0)
                end)
                
                yOffset = yOffset - 18
                
                if not collapsedSections[bankKey] then
                    for itemID, count in pairs(data.bank) do
                        -- Request item info to cache it
                        C_Item.RequestLoadItemDataByID(itemID)
                        local itemName = C_Item.GetItemInfo(itemID) or "Item #" .. itemID
                        
                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)
                            
                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. " |cFF888888x" .. count .. "|r")
                            itemText:SetFont("Fonts\\FRIZQT__.TTF", 10)
                            
                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)
                                
                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine("|cFFFFAA00Expansion:|r " .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end
                                
                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine("|cFFFFAA00Profession:|r " .. RPReagentAgent.ProfessionData[profession].name)
                                    end
                                end
                                
                                GameTooltip:Show()
                            end)
                            
                            itemFrame:SetScript("OnLeave", function(self)
                                GameTooltip:Hide()
                            end)
                            
                            yOffset = yOffset - 16
                        end
                    end
                end
            end
        end
        
        yOffset = yOffset - 15  -- Extra space between characters
        end -- if shouldShowCharacter
    end
    
    -- Update scroll height
    trackerScrollChild:SetHeight(math.max(1, math.abs(yOffset) + 20))
end

-- Update display after scan
scanButton:SetScript("OnClick", function()
    if RPReagentAgent and RPReagentAgent.ScanCharacterReagents then
        RPReagentAgent:ScanCharacterReagents()
        UpdateTrackerDisplay()
    end
end)

-- Initial display
UpdateTrackerDisplay()

-- Listen for item info updates and refresh display
local itemInfoFrame = CreateFrame("Frame")
local updatePending = false
itemInfoFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
itemInfoFrame:SetScript("OnEvent", function(self, event, itemID)
    -- Only refresh if we're on the tracker tab and have tracker data
    if currentTab == "Tracker" and RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents and not updatePending then
        -- Check if this item is in any character's data
        for _, data in pairs(RPReagentAgentTrackerDB.characterReagents) do
            if (data.bags and data.bags[itemID]) or (data.bank and data.bank[itemID]) then
                -- Debounce: schedule update for next frame to avoid infinite loop
                updatePending = true
                C_Timer.After(0.1, function()
                    UpdateTrackerDisplay()
                    updatePending = false
                end)
                break
            end
        end
    end
end)

function RPReagentAgentGUI.Toggle()
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        -- Load saved expansion on first show
        if not expansionLoaded then
            LoadSavedExpansion()
        end
        mainFrame:Show()
    end
end

function RPReagentAgentGUI.Show()
    mainFrame:Show()
end

function RPReagentAgentGUI.Hide()
    mainFrame:Hide()
end

-- ========== SETTINGS PANEL ==========

-- Create settings panel
local settingsFrame = CreateFrame("Frame", "RPReagentAgentSettingsFrame", UIParent, "BackdropTemplate")
settingsFrame:SetSize(450, 350)
settingsFrame:SetPoint("CENTER")
settingsFrame:SetMovable(true)
settingsFrame:EnableMouse(true)
settingsFrame:RegisterForDrag("LeftButton")
settingsFrame:SetScript("OnDragStart", settingsFrame.StartMoving)
settingsFrame:SetScript("OnDragStop", settingsFrame.StopMovingOrSizing)
settingsFrame:SetFrameStrata("DIALOG")
settingsFrame:SetFrameLevel(200)
settingsFrame:Hide()

settingsFrame:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 32,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
settingsFrame:SetBackdropColor(0, 0, 0, 0.95)
settingsFrame:SetBackdropBorderColor(0, 0.8, 1, 1)

-- Title
local settingsTitle = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
settingsTitle:SetPoint("TOP", settingsFrame, "TOP", 0, -15)
settingsTitle:SetText("RPReagentAgent")
settingsTitle:SetFont("Fonts\\FRIZQT__.TTF", 16, "OUTLINE")
settingsTitle:SetTextColor(0, 0.83, 1)

-- Close button
local settingsCloseBtn = CreateFrame("Button", nil, settingsFrame, "UIPanelCloseButton")
settingsCloseBtn:SetPoint("TOPRIGHT", settingsFrame, "TOPRIGHT", -5, -5)
settingsCloseBtn:SetScript("OnClick", function()
    settingsFrame:Hide()
end)

-- Tab system
local tabs = {"Settings", "Help", "About"}
local tabButtons = {}
local tabPanels = {}
local selectedTab = 1

-- Create tab buttons
for i, tabName in ipairs(tabs) do
    local tabBtn = CreateFrame("Button", nil, settingsFrame, "BackdropTemplate")
    tabBtn:SetSize(140, 30)
    tabBtn:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 10 + ((i - 1) * 145), -45)
    
    tabBtn:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    tabBtn:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
    tabBtn:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    
    local tabText = tabBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tabText:SetPoint("CENTER")
    tabText:SetText(tabName)
    tabText:SetFont("Fonts\\FRIZQT__.TTF", 12)
    
    tabBtn:SetScript("OnClick", function()
        -- Hide all panels
        for _, panel in ipairs(tabPanels) do
            panel:Hide()
        end
        -- Reset all button colors
        for _, btn in ipairs(tabButtons) do
            btn:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
            btn:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
        end
        -- Show selected panel and highlight button
        tabPanels[i]:Show()
        tabBtn:SetBackdropColor(0, 0.5, 0.8, 0.3)
        tabBtn:SetBackdropBorderColor(0, 0.8, 1, 1)
        selectedTab = i
    end)
    
    table.insert(tabButtons, tabBtn)
end

-- Create tab panels
for i, tabName in ipairs(tabs) do
    local panel = CreateFrame("Frame", nil, settingsFrame)
    panel:SetSize(430, 280)
    panel:SetPoint("TOP", settingsFrame, "TOP", 0, -80)
    panel:Hide()
    
    if i == 1 then
        panel:Show()  -- Show first tab by default
        tabButtons[1]:SetBackdropColor(0, 0.5, 0.8, 0.3)
        tabButtons[1]:SetBackdropBorderColor(0, 0.8, 1, 1)
    end
    
    table.insert(tabPanels, panel)
end

-- ========== SETTINGS TAB CONTENT ==========
local settingsPanel = tabPanels[1]

-- UI Scale section
local scaleLabel = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleLabel:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 20, -20)
scaleLabel:SetText("UI Scale:")
scaleLabel:SetFont("Fonts\\FRIZQT__.TTF", 12)

local scaleValueText = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleValueText:SetPoint("LEFT", scaleLabel, "RIGHT", 10, 0)
scaleValueText:SetText("1.00")  -- Default value, will be updated by InitializeScale
scaleValueText:SetFont("Fonts\\FRIZQT__.TTF", 12)
scaleValueText:SetTextColor(0, 0.83, 1)

-- Scale slider
local scaleSlider = CreateFrame("Slider", nil, settingsPanel, "BackdropTemplate")
RPReagentAgentGUI.scaleSlider = scaleSlider  -- Store reference for InitializeScale
RPReagentAgentGUI.scaleValueText = scaleValueText  -- Store reference for InitializeScale
scaleSlider:SetPoint("TOPLEFT", scaleLabel, "BOTTOMLEFT", 0, -10)
scaleSlider:SetSize(260, 20)
scaleSlider:SetOrientation("HORIZONTAL")
scaleSlider:SetMinMaxValues(0.5, 1.5)
scaleSlider:SetValue(1.0)  -- Default value, will be updated by InitializeScale
scaleSlider:SetValueStep(0.05)
scaleSlider:SetObeyStepOnDrag(true)

scaleSlider:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
scaleSlider:SetBackdropColor(0.1, 0.1, 0.1, 0.9)
scaleSlider:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local scaleThumb = scaleSlider:CreateTexture(nil, "OVERLAY")
scaleThumb:SetSize(16, 20)
scaleThumb:SetTexture("Interface\\Buttons\\WHITE8X8")
scaleThumb:SetVertexColor(0, 0.83, 1, 1)
scaleSlider:SetThumbTexture(scaleThumb)

scaleSlider:SetScript("OnValueChanged", function(self, value)
    value = math.floor(value * 20 + 0.5) / 20 -- Round to 0.05
    scaleValueText:SetText(string.format("%.2f", value))
    mainFrame:SetScale(value)
    RPReagentAgentTrackerDB.scale = value
end)

-- Scale info text
local scaleInfo = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleInfo:SetPoint("TOP", scaleSlider, "BOTTOM", 0, -10)
scaleInfo:SetWidth(260)
scaleInfo:SetJustifyH("CENTER")
scaleInfo:SetText("|cFF888888Adjust the size of the main window\n(0.5 = 50%, 1.0 = 100%, 1.5 = 150%)\n\n|cFFFFAA00Tip:|r Use 0.5, 0.75, 1.0, or 1.25 for best quality|r")
scaleInfo:SetFont("Fonts\\FRIZQT__.TTF", 9)

-- Reset button
local resetButton = CreateFrame("Button", nil, settingsPanel, "BackdropTemplate")
resetButton:SetSize(120, 30)
resetButton:SetPoint("BOTTOM", settingsPanel, "BOTTOM", 0, 20)
resetButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
resetButton:SetBackdropColor(0.8, 0.2, 0.2, 0.3)
resetButton:SetBackdropBorderColor(0.8, 0.2, 0.2, 0.8)

local resetButtonText = resetButton:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
resetButtonText:SetPoint("CENTER")
resetButtonText:SetText("Reset to Default")
resetButtonText:SetFont("Fonts\\FRIZQT__.TTF", 11, "OUTLINE")

resetButton:SetScript("OnClick", function()
    scaleSlider:SetValue(1.0)
end)

resetButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.8, 0.2, 0.2, 0.5)
    self:SetBackdropBorderColor(1.0, 0.4, 0.4, 1)
end)

resetButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.8, 0.2, 0.2, 0.3)
    self:SetBackdropBorderColor(0.8, 0.2, 0.2, 0.8)
end)

-- ========== HELP TAB CONTENT ==========
local helpPanel = tabPanels[2]

local helpTitle = helpPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
helpTitle:SetPoint("TOP", helpPanel, "TOP", 0, -15)
helpTitle:SetText("How to Use RPReagentAgent")
helpTitle:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
helpTitle:SetTextColor(0, 0.83, 1)

-- Create scroll frame for help content (custom scrollbar like main window)
local helpScrollFrame = CreateFrame("ScrollFrame", nil, helpPanel)
helpScrollFrame:SetPoint("TOPLEFT", helpPanel, "TOPLEFT", 10, -40)
helpScrollFrame:SetPoint("BOTTOMRIGHT", helpPanel, "BOTTOMRIGHT", -30, 20)
helpScrollFrame:EnableMouse(true)

local helpScrollChild = CreateFrame("Frame", nil, helpScrollFrame)
helpScrollChild:SetWidth(helpScrollFrame:GetWidth())
helpScrollChild:SetHeight(400)
helpScrollChild:EnableMouse(true)
helpScrollFrame:SetScrollChild(helpScrollChild)

-- Custom scrollbar with arrows (matching main window style)
local helpScrollUpButton = CreateFrame("Button", nil, helpPanel, "BackdropTemplate")
helpScrollUpButton:SetSize(16, 16)
helpScrollUpButton:SetPoint("TOPRIGHT", helpPanel, "TOPRIGHT", -12, -52)
helpScrollUpButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
helpScrollUpButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
helpScrollUpButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local helpUpArrow = helpScrollUpButton:CreateTexture(nil, "ARTWORK")
helpUpArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
helpUpArrow:SetSize(16, 16)
helpUpArrow:SetPoint("CENTER")
helpUpArrow:SetRotation(math.rad(180))

local helpScrollDownButton = CreateFrame("Button", nil, helpPanel, "BackdropTemplate")
helpScrollDownButton:SetSize(16, 16)
helpScrollDownButton:SetPoint("BOTTOMRIGHT", helpPanel, "BOTTOMRIGHT", -12, 22)
helpScrollDownButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
helpScrollDownButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
helpScrollDownButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local helpDownArrow = helpScrollDownButton:CreateTexture(nil, "ARTWORK")
helpDownArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
helpDownArrow:SetSize(16, 16)
helpDownArrow:SetPoint("CENTER")

local helpScrollBar = CreateFrame("Slider", nil, helpScrollFrame, "BackdropTemplate")
helpScrollBar:SetPoint("TOPRIGHT", helpPanel, "TOPRIGHT", -12, -68)
helpScrollBar:SetPoint("BOTTOMRIGHT", helpPanel, "BOTTOMRIGHT", -12, 38)
helpScrollBar:SetWidth(16)
helpScrollBar:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
helpScrollBar:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
helpScrollBar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
helpScrollBar:SetOrientation("VERTICAL")
helpScrollBar:SetValueStep(20)
helpScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local helpThumb = helpScrollBar:CreateTexture(nil, "OVERLAY")
helpThumb:SetTexture("Interface\\Buttons\\WHITE8X8")
helpThumb:SetSize(14, 40)
helpThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
helpScrollBar:SetThumbTexture(helpThumb)

-- Thumb hover effect
helpScrollBar:SetScript("OnEnter", function(self)
    helpThumb:SetVertexColor(0.5, 0.5, 0.5, 1)
end)
helpScrollBar:SetScript("OnLeave", function(self)
    helpThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
end)

helpScrollBar:SetScript("OnValueChanged", function(self, value)
    helpScrollFrame:SetVerticalScroll(value)
end)

helpScrollFrame:SetScript("OnVerticalScroll", function(self, offset)
    helpScrollBar:SetValue(offset)
end)

helpScrollFrame:EnableMouseWheel(true)

helpScrollUpButton:SetScript("OnClick", function()
    local current = helpScrollBar:GetValue()
    helpScrollBar:SetValue(math.max(0, current - 20))
end)

helpScrollDownButton:SetScript("OnClick", function()
    local current = helpScrollBar:GetValue()
    local _, maxVal = helpScrollBar:GetMinMaxValues()
    helpScrollBar:SetValue(math.min(maxVal, current + 20))
end)

helpScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

helpScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

helpScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

helpScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

-- Enable mouse wheel on panel
helpPanel:EnableMouse(true)
helpPanel:SetScript("OnMouseWheel", function(self, delta)
    local current = helpScrollBar:GetValue()
    local _, maxVal = helpScrollBar:GetMinMaxValues()
    helpScrollBar:SetValue(math.max(0, math.min(maxVal, current - delta * 20)))
end)

local helpText = helpScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
helpText:SetPoint("TOPLEFT", helpScrollChild, "TOPLEFT", 10, -10)
helpText:SetPoint("TOPRIGHT", helpScrollChild, "TOPRIGHT", -10, -10)
helpText:SetWidth(370)
helpText:SetJustifyH("LEFT")
helpText:SetText([[|cFF00FF00Tracker Tab:|r
• Click "Scan" to record your character's reagents
• View your reagents organized by expansion
• Search for specific reagents
• Filter by expansion (All, Classic, TBC, WotLK, Cata, MoP, WoD, Legion, BfA, Shadowlands, Dragonflight, War Within)

|cFF00FF00Recipes Tab:|r
• Select recipes using checkboxes
• Enter quantities in the text boxes
• Click "Check Reagents" to see what you need
  - Scans bags, reagent bank, bank, and warbank
  - Uses cached bank/warbank data if bank is closed
  - Open bank and scan via Tracker tab to update cache
• Click "Withdraw Reagents" to withdraw from bank
• Use "Selected Only" to filter to selected recipes
• Quantities persist across profession window reopening

|cFF00FF00Slash Commands:|r
• /rpreagentagent check - Check reagents for selected recipes
• /rpreagentagent selected - Show saved selected recipes
• /rpreagentagent clear - Clear saved selected recipes
• /rpa check - Short form for check command

|cFF00FF00Macro Support:|r
Create a macro with: /rpreagentagent check
This will check reagents for your selected recipes.]])
helpText:SetFont("Fonts\\FRIZQT__.TTF", 12)
helpText:SetWordWrap(true)

-- Update scrollbar min/max values when content is loaded
helpScrollChild:SetScript("OnSizeChanged", function()
    local height = helpScrollChild:GetHeight()
    local scrollHeight = helpScrollFrame:GetHeight()
    if height > scrollHeight then
        helpScrollBar:SetMinMaxValues(0, height - scrollHeight)
        helpScrollBar:Show()
        helpScrollUpButton:Show()
        helpScrollDownButton:Show()
    else
        helpScrollBar:Hide()
        helpScrollUpButton:Hide()
        helpScrollDownButton:Hide()
    end
end)

-- ========== ABOUT TAB CONTENT ==========
local aboutPanel = tabPanels[3]

local aboutTitle = aboutPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
aboutTitle:SetPoint("TOP", aboutPanel, "TOP", 0, -15)
aboutTitle:SetText("About RPReagentAgent")
aboutTitle:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
aboutTitle:SetTextColor(0, 0.83, 1)

-- Create scroll frame for about content (custom scrollbar like main window)
local aboutScrollFrame = CreateFrame("ScrollFrame", nil, aboutPanel)
aboutScrollFrame:SetPoint("TOPLEFT", aboutPanel, "TOPLEFT", 10, -40)
aboutScrollFrame:SetPoint("BOTTOMRIGHT", aboutPanel, "BOTTOMRIGHT", -30, 20)
aboutScrollFrame:EnableMouse(true)

local aboutScrollChild = CreateFrame("Frame", nil, aboutScrollFrame)
aboutScrollChild:SetWidth(aboutScrollFrame:GetWidth())
aboutScrollChild:SetHeight(400)
aboutScrollChild:EnableMouse(true)
aboutScrollFrame:SetScrollChild(aboutScrollChild)

-- Custom scrollbar with arrows (matching main window style)
local aboutScrollUpButton = CreateFrame("Button", nil, aboutPanel, "BackdropTemplate")
aboutScrollUpButton:SetSize(16, 16)
aboutScrollUpButton:SetPoint("TOPRIGHT", aboutPanel, "TOPRIGHT", -12, -52)
aboutScrollUpButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
aboutScrollUpButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
aboutScrollUpButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local aboutUpArrow = aboutScrollUpButton:CreateTexture(nil, "ARTWORK")
aboutUpArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
aboutUpArrow:SetSize(16, 16)
aboutUpArrow:SetPoint("CENTER")
aboutUpArrow:SetRotation(math.rad(180))

local aboutScrollDownButton = CreateFrame("Button", nil, aboutPanel, "BackdropTemplate")
aboutScrollDownButton:SetSize(16, 16)
aboutScrollDownButton:SetPoint("BOTTOMRIGHT", aboutPanel, "BOTTOMRIGHT", -12, 22)
aboutScrollDownButton:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
aboutScrollDownButton:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
aboutScrollDownButton:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)

local aboutDownArrow = aboutScrollDownButton:CreateTexture(nil, "ARTWORK")
aboutDownArrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
aboutDownArrow:SetSize(16, 16)
aboutDownArrow:SetPoint("CENTER")

local aboutScrollBar = CreateFrame("Slider", nil, aboutScrollFrame, "BackdropTemplate")
aboutScrollBar:SetPoint("TOPRIGHT", aboutPanel, "TOPRIGHT", -12, -68)
aboutScrollBar:SetPoint("BOTTOMRIGHT", aboutPanel, "BOTTOMRIGHT", -12, 38)
aboutScrollBar:SetWidth(16)
aboutScrollBar:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 2,
})
aboutScrollBar:SetBackdropColor(0.1, 0.1, 0.1, 0.8)
aboutScrollBar:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
aboutScrollBar:SetOrientation("VERTICAL")
aboutScrollBar:SetValueStep(20)
aboutScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local aboutThumb = aboutScrollBar:CreateTexture(nil, "OVERLAY")
aboutThumb:SetTexture("Interface\\Buttons\\WHITE8X8")
aboutThumb:SetSize(14, 40)
aboutThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
aboutScrollBar:SetThumbTexture(aboutThumb)

-- Thumb hover effect
aboutScrollBar:SetScript("OnEnter", function(self)
    aboutThumb:SetVertexColor(0.5, 0.5, 0.5, 1)
end)
aboutScrollBar:SetScript("OnLeave", function(self)
    aboutThumb:SetVertexColor(0.3, 0.3, 0.3, 1)
end)

aboutScrollBar:SetScript("OnValueChanged", function(self, value)
    aboutScrollFrame:SetVerticalScroll(value)
end)

aboutScrollFrame:SetScript("OnVerticalScroll", function(self, offset)
    aboutScrollBar:SetValue(offset)
end)

aboutScrollFrame:EnableMouseWheel(true)

aboutScrollUpButton:SetScript("OnClick", function()
    local current = aboutScrollBar:GetValue()
    aboutScrollBar:SetValue(math.max(0, current - 20))
end)

aboutScrollDownButton:SetScript("OnClick", function()
    local current = aboutScrollBar:GetValue()
    local _, maxVal = aboutScrollBar:GetMinMaxValues()
    aboutScrollBar:SetValue(math.min(maxVal, current + 20))
end)

aboutScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

aboutScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

aboutScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(0.3, 0.3, 0.3, 1)
end)

aboutScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(0.2, 0.2, 0.2, 0.8)
end)

-- Enable mouse wheel on panel
aboutPanel:EnableMouse(true)
aboutPanel:SetScript("OnMouseWheel", function(self, delta)
    local current = aboutScrollBar:GetValue()
    local _, maxVal = aboutScrollBar:GetMinMaxValues()
    aboutScrollBar:SetValue(math.max(0, math.min(maxVal, current - delta * 20)))
end)

local aboutText = aboutScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
aboutText:SetPoint("TOPLEFT", aboutScrollChild, "TOPLEFT", 10, -10)
aboutText:SetPoint("TOPRIGHT", aboutScrollChild, "TOPRIGHT", -10, -10)
aboutText:SetWidth(370)
aboutText:SetJustifyH("LEFT")
aboutText:SetText([[|cFF00FF00Version:|r 2.2.11

|cFF00FF00Author:|r Lil_Shorty

|cFF00FF00Description:|r
RPReagentAgent is a World of Warcraft addon that helps you manage your crafting reagents across your bags, bank, and reagent bank.

|cFF00FF00Features:|r
• Track reagents across all characters
• Check if you have enough reagents for crafting
• Withdraw recipe materials from bank
• Filter by expansion and trade goods
• Recipe selection with quantity persistence
• Macro support for quick reagent checking

|cFF00FF00Saved Variables:|r
• RPReagentAgentTrackerDB (Account-wide)
  - UI scale settings
  - Character reagent data
  
• RPReagentAgentDB (Per-character)
  - Recipe cache
  - Selected recipes
  - Recipe quantities
  - Minimap button position

|cFF00FF00Changelog:|r
See CHANGELOG.md for full version history.]])
aboutText:SetFont("Fonts\\FRIZQT__.TTF", 12)
aboutText:SetWordWrap(true)

-- Update scrollbar min/max values when content is loaded
aboutScrollChild:SetScript("OnSizeChanged", function()
    local height = aboutScrollChild:GetHeight()
    local scrollHeight = aboutScrollFrame:GetHeight()
    if height > scrollHeight then
        aboutScrollBar:SetMinMaxValues(0, height - scrollHeight)
        aboutScrollBar:Show()
        aboutScrollUpButton:Show()
        aboutScrollDownButton:Show()
    else
        aboutScrollBar:Hide()
        aboutScrollUpButton:Hide()
        aboutScrollDownButton:Hide()
    end
end)

-- Toggle function
function RPReagentAgentGUI.ToggleSettings()
    if settingsFrame:IsShown() then
        settingsFrame:Hide()
    else
        settingsFrame:Show()
    end
end

-- Initialize scale after saved variables are loaded
function RPReagentAgentGUI.InitializeScale()
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.scale then
        RPReagentAgentTrackerDB.scale = 1.0
    end
    
    -- Apply scale with pixel-perfect positioning
    local uiScale = UIParent:GetEffectiveScale()
    mainFrame:SetScale(RPReagentAgentTrackerDB.scale)
    
    -- Force frame to snap to pixel grid to prevent blurry borders
    mainFrame:SetClampedToScreen(true)
    
    if RPReagentAgentGUI.scaleSlider then
        RPReagentAgentGUI.scaleSlider:SetValue(RPReagentAgentTrackerDB.scale)
    end
    if RPReagentAgentGUI.scaleValueText then
        RPReagentAgentGUI.scaleValueText:SetText(string.format("%.2f", RPReagentAgentTrackerDB.scale))
    end
end
