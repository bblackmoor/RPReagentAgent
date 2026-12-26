RPReagentAgentGUI = {}

local Controller = RPReagentAgent.Controller
local Theme = RPReagentAgent.Theme
local Widgets = RPReagentAgent.Widgets
local CreateModernDropdown = Widgets.CreateModernDropdown
local CreateModernButton = Widgets.CreateModernButton
local CreateSmallButton = Widgets.CreateSmallButton
local GetAllToonsWithProfessions = Controller.GetAllToonsWithProfessions
local GetProfessionsForToon = Controller.GetProfessionsForToon
Controller.AttachView(RPReagentAgentGUI)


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

function RPReagentAgentGUI.IsShown()
    return mainFrame:IsShown()
end

-- Add to ESC key handler
table.insert(UISpecialFrames, "RPReagentAgentMainFrame")

-- Modern dark backdrop
mainFrame:SetBackdrop({
    bgFile = Theme.Textures.DialogDark,
    edgeFile = Theme.Textures.TooltipBorder,
    tile = true,
    tileSize = 32,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
mainFrame:SetBackdropColor(unpack(Theme.Colors.WindowFill))
mainFrame:SetBackdropBorderColor(unpack(Theme.Colors.WindowBorder))

-- Logo icon
local logoIcon = mainFrame:CreateTexture(nil, "ARTWORK")
logoIcon:SetTexture(Theme.Textures.AddonIcon)
logoIcon:SetSize(32, 32)
logoIcon:SetPoint("TOP", mainFrame, "TOP", -110, -12)

-- Title text directly on main frame
local title = mainFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
title:SetPoint("TOP", mainFrame, "TOP", 10, -19)
title:SetText(Theme.MarkupText("@{Accent}@RP Reagent Agent|r"))
title:SetFont(Theme.Font, Theme.Sizes.Title, "OUTLINE")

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
    return Widgets.CreateTab(parent, text, position, onClick, function()
        return currentTab == text
    end)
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

-- Expansion checkboxes
local expansionLabel = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
expansionLabel:SetPoint("TOP", filtersContainer, "TOP", -120, -10)
expansionLabel:SetText(Theme.MarkupText("@{Accent}@Expansions:|r"))
expansionLabel:SetFont(Theme.Font, Theme.Sizes.Body)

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
    label:SetFont(Theme.Font, Theme.Sizes.Label)

    table.insert(expansionCheckboxes, checkbox)

    col = col + 1
    if col >= 2 then
        col = 0
        row = row + 1
    end
end

-- Expansion Select All / Deselect All buttons
local expSelectAllButton = CreateModernButton(filtersContainer, "Select All", Theme.Actions.Positive)
expSelectAllButton:SetSize(80, 22)
expSelectAllButton:SetPoint("LEFT", expansionLabel, "RIGHT", 10, 0)
expSelectAllButton:SetScript("OnClick", function()
    for _, checkbox in ipairs(expansionCheckboxes) do
        checkbox:SetChecked(true)
        selectedExpansions[checkbox.expKey] = true
    end
    RPReagentAgentDB.selectedExpansions = selectedExpansions
end)

local expDeselectAllButton = CreateModernButton(filtersContainer, "Deselect All", Theme.Actions.Destructive)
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
excludeProfessionLabel:SetText(Theme.MarkupText("@{Accent}@Trade Goods:|r"))
excludeProfessionLabel:SetFont(Theme.Font, Theme.Sizes.Body)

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
    label:SetFont(Theme.Font, Theme.Sizes.Label)

    table.insert(excludeCheckboxes, checkbox)

    col = col + 1
    if col >= 2 then
        col = 0
        row = row + 1
    end
end

-- Select All / Deselect All buttons (created after checkboxes so they can access the array)
local selectAllButton = CreateModernButton(filtersContainer, "Select All", Theme.Actions.Positive)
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

local deselectAllButton = CreateModernButton(filtersContainer, "Deselect All", Theme.Actions.Destructive)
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
autoOpenLabel:SetFont(Theme.Font, Theme.Sizes.Label)

autoOpenCheckbox:SetScript("OnClick", function(self)
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    RPReagentAgentTrackerDB.autoOpen = self:GetChecked()
end)

-- Binding filter (applies to general deposit and withdrawal)
local excludeBoundCheckbox = CreateFrame("CheckButton", nil, filtersContainer, "UICheckButtonTemplate")
excludeBoundCheckbox:SetSize(24, 24)
excludeBoundCheckbox:SetPoint("TOPLEFT", autoOpenCheckbox, "BOTTOMLEFT", 0, -3)
excludeBoundCheckbox:SetChecked(Controller.GetExcludeBoundItems())

local excludeBoundLabel = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
excludeBoundLabel:SetPoint("LEFT", excludeBoundCheckbox, "RIGHT", 5, 0)
excludeBoundLabel:SetText("Exclude Soulbound and Warbound")
excludeBoundLabel:SetFont(Theme.Font, Theme.Sizes.Label)
excludeBoundCheckbox:SetScript("OnClick", function(self)
    Controller.SetExcludeBoundItems(self:GetChecked())
end)

-- Load saved checkbox state and cached recipes after addon loads
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("ADDON_LOADED")
loadFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "RPReagentAgent" then
        autoOpenCheckbox:SetChecked(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.autoOpen or false)
        excludeBoundCheckbox:SetChecked(Controller.GetExcludeBoundItems())

        -- Load cached recipes (will show message if none cached)
        if RPReagentAgent and RPReagentAgent.LoadCachedRecipes then
            RPReagentAgent:LoadCachedRecipes()
        end

        self:UnregisterEvent("ADDON_LOADED")
    end
end)

local depositButton = CreateModernButton(filtersContainer, "Deposit Reagents", Theme.Actions.Positive)
depositButton:SetPoint("TOP", excludeBoundCheckbox, "BOTTOM", 80, -10)
depositButton:SetScript("OnClick", function()
    Controller.Deposit(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local withdrawButton = CreateModernButton(filtersContainer, "Withdraw Reagents", Theme.Actions.Withdraw)
withdrawButton:SetPoint("TOP", depositButton, "BOTTOM", 0, -10)
withdrawButton:SetScript("OnClick", function()
    Controller.Withdraw(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local infoText = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
infoText:SetPoint("BOTTOM", filtersContainer, "BOTTOM", 0, 20)
infoText:SetWidth(340)
infoText:SetJustifyH("CENTER")
infoText:SetText(Theme.MarkupText("@{Muted}@Bank or Warbank must be open to use this addon|r"))
infoText:SetFont(Theme.Font, Theme.Sizes.Label)

local cancelTransferButton = CreateFrame("Button", nil, mainFrame, "UIPanelButtonTemplate")
cancelTransferButton:SetSize(62, 24)
cancelTransferButton:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 9, -12)
cancelTransferButton:SetText("Cancel")
cancelTransferButton:SetScript("OnClick", function() Controller.CancelTransfer() end)
cancelTransferButton:Hide()

function RPReagentAgentGUI.OnTransferProgress(active, message)
    if active then
        cancelTransferButton:Show()
        title:SetText(Theme.MarkupText("@{Accent}@Transfer|r ") .. (message:match("%d+/%d+") or ""))
        infoText:SetText(message)
    else
        cancelTransferButton:Hide()
        title:SetText(Theme.MarkupText("@{Accent}@RP Reagent Agent|r"))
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
showLearnedLabel:SetFont(Theme.Font, Theme.Sizes.Body)

local showUnlearnedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showUnlearnedCheckbox:SetSize(24, 24)
showUnlearnedCheckbox:SetPoint("TOPLEFT", showLearnedCheckbox, "BOTTOMLEFT", 0, -5)
showUnlearnedCheckbox:SetChecked(true)

local showUnlearnedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showUnlearnedLabel:SetPoint("LEFT", showUnlearnedCheckbox, "RIGHT", 5, 0)
showUnlearnedLabel:SetText("Unlearned Recipes")
showUnlearnedLabel:SetFont(Theme.Font, Theme.Sizes.Body)

local showCollectedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showCollectedCheckbox:SetSize(24, 24)
showCollectedCheckbox:SetPoint("TOPLEFT", showLearnedCheckbox, "TOPRIGHT", 150, 0)
showCollectedCheckbox:SetChecked(true)

local showCollectedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showCollectedLabel:SetPoint("LEFT", showCollectedCheckbox, "RIGHT", 5, 0)
showCollectedLabel:SetText("Collected")
showCollectedLabel:SetFont(Theme.Font, Theme.Sizes.Body)

local showNotCollectedCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showNotCollectedCheckbox:SetSize(24, 24)
showNotCollectedCheckbox:SetPoint("TOPLEFT", showCollectedCheckbox, "BOTTOMLEFT", 0, -5)
showNotCollectedCheckbox:SetChecked(true)

local showNotCollectedLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showNotCollectedLabel:SetPoint("LEFT", showNotCollectedCheckbox, "RIGHT", 5, 0)
showNotCollectedLabel:SetText("Not Collected")
showNotCollectedLabel:SetFont(Theme.Font, Theme.Sizes.Body)

local showSelectedOnlyCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showSelectedOnlyCheckbox:SetSize(24, 24)
showSelectedOnlyCheckbox:SetPoint("TOPLEFT", showUnlearnedCheckbox, "BOTTOMLEFT", 0, -5)
showSelectedOnlyCheckbox:SetChecked(false)

local showSelectedOnlyLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
showSelectedOnlyLabel:SetPoint("LEFT", showSelectedOnlyCheckbox, "RIGHT", 5, 0)
showSelectedOnlyLabel:SetText("Selected Only")
showSelectedOnlyLabel:SetFont(Theme.Font, Theme.Sizes.Body)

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
searchBoxLabel:SetFont(Theme.Font, Theme.Sizes.Label)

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
searchPlaceholder:SetFont(Theme.Font, Theme.Sizes.Label)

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
    edgeFile = Theme.Textures.White,
    tile = false,
    tileSize = 0,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
borderFrame:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
recipeScrollBar:SetBackdropColor(unpack(Theme.Colors.ScrollTrackFill))
recipeScrollBar:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
recipeScrollBar:SetOrientation("VERTICAL")
recipeScrollBar:SetValueStep(20)
recipeScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local recipeThumb = recipeScrollBar:CreateTexture(nil, "OVERLAY")
recipeThumb:SetTexture(Theme.Textures.White)
recipeThumb:SetSize(14, 40)
recipeThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
recipeScrollBar:SetThumbTexture(recipeThumb)

-- Thumb hover effect
recipeScrollBar:SetScript("OnEnter", function(self)
    recipeThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumbHover))
end)
recipeScrollBar:SetScript("OnLeave", function(self)
    recipeThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
recipeScrollUpButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
recipeScrollUpButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local recipeUpArrow = recipeScrollUpButton:CreateTexture(nil, "ARTWORK")
recipeUpArrow:SetTexture(Theme.Textures.ScrollDown)
recipeUpArrow:SetSize(16, 16)
recipeUpArrow:SetPoint("CENTER")
recipeUpArrow:SetRotation(math.rad(180))

recipeScrollUpButton:SetScript("OnClick", function()
    local current = recipeScrollBar:GetValue()
    recipeScrollBar:SetValue(math.max(0, current - 20))
end)

recipeScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

recipeScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
end)

-- Scroll down button
local recipeScrollDownButton = CreateFrame("Button", nil, scrollParent, "BackdropTemplate")
recipeScrollDownButton:SetSize(16, 16)
recipeScrollDownButton:SetPoint("BOTTOMRIGHT", scrollParent, "BOTTOMRIGHT", -2, 2)
recipeScrollDownButton:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
recipeScrollDownButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
recipeScrollDownButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local recipeDownArrow = recipeScrollDownButton:CreateTexture(nil, "ARTWORK")
recipeDownArrow:SetTexture(Theme.Textures.ScrollDown)
recipeDownArrow:SetSize(16, 16)
recipeDownArrow:SetPoint("CENTER")

recipeScrollDownButton:SetScript("OnClick", function()
    local current = recipeScrollBar:GetValue()
    local _, maxVal = recipeScrollBar:GetMinMaxValues()
    recipeScrollBar:SetValue(math.min(maxVal, current + 20))
end)

recipeScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

recipeScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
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
    highlight:SetColorTexture(unpack(Theme.Colors.RowHover))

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
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        edgeSize = 2,
    })
    quantityBox:SetBackdropColor(unpack(Theme.Colors.InputFill))
    quantityBox:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    quantityBox:SetFontObject("GameFontNormal")
    quantityBox:SetTextColor(unpack(Theme.Colors.Text))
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
            displayName = Theme.MarkupText("@{Success}@[C]|r ") .. displayName  -- Green [C] at front for collected
        else
            displayName = Theme.MarkupText("@{Danger}@[X]|r ") .. displayName  -- Red [X] at front for not collected
        end
    end

    label:SetText(displayName)
    label:SetFont(Theme.Font, Theme.Sizes.Label)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)

    -- Set text color based on learned status
    if isLearned then
        label:SetTextColor(unpack(Theme.Colors.LearnedText))
    else
        label:SetTextColor(unpack(Theme.Colors.UnlearnedText))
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
            GameTooltip:AddLine(Theme.MarkupText("@{Success}@Learned|r"), 0, 1, 0)
        else
            GameTooltip:AddLine(Theme.MarkupText("@{Danger}@Not Learned|r"), 1, 0, 0)
        end

        -- Add collection status if collectible
        if isCollectible then
            GameTooltip:AddLine(" ")
            if isCollected then
                GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Collection Status:|r @{Success}@Collected|r"))
            else
                GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Collection Status:|r @{Danger}@Not Collected|r"))
            end
        end

        if not isLearned then

            -- Display source information captured during recipe scan
            if sourceInfo and sourceInfo.sourceText then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(Theme.MarkupText("@{Gold}@How to Learn:|r"), 1, 0.67, 0)
                -- Split by newline if cost is included
                for line in sourceInfo.sourceText:gmatch("[^\n]+") do
                    GameTooltip:AddLine(line, 1, 1, 1)
                end
            elseif recipeID and RPReagentAgent.RecipeSources[recipeID] then
                -- Fallback to manual database if available
                local source = RPReagentAgent.RecipeSources[recipeID]
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(Theme.MarkupText("@{Gold}@How to Learn:|r"), 1, 0.67, 0)

                local typeColor = Theme.MarkupText("@{Accent}@")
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
            GameTooltip:AddLine(Theme.MarkupText("@{White}@Required Reagents:|r"), 1, 1, 1)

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
                    color = Theme.MarkupText("@{Success}@")  -- Green if we have enough
                else
                    color = Theme.MarkupText("@{Danger}@")  -- Red if we don't have enough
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
noRecipesMessage:SetText(Theme.MarkupText("@{Gold}@No recipes found!|r\n\n@{White}@To use this feature:|r\n\n1. Open your profession window\n   (e.g., Leatherworking, Alchemy, etc.)\n\n2. The addon will automatically scan\n   and cache all your recipes\n\n3. Recipes will persist between sessions"))
noRecipesMessage:SetFont(Theme.Font, Theme.Sizes.Body)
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
exactAmountsLabel:SetFont(Theme.Font, Theme.Sizes.Label)

-- Withdraw button
local withdrawRecipeButton = CreateModernButton(recipesContainer, "Withdraw Reagents", Theme.Actions.Withdraw, 160, 35)
withdrawRecipeButton:SetPoint("BOTTOM", recipesContainer, "BOTTOM", -75, 15)

-- Check Reagents button
local checkReagentsButton = CreateModernButton(recipesContainer, "Check Reagents", Theme.Actions.Check, 140, 35)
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
-- Read controls into plain records; the controller owns selection and dispatch.
local function ReadRecipeSelection(visibleOnly)
    local entries = {}
    for _, recipeFrame in ipairs(recipeCheckboxes) do
        if recipeFrame.checkbox and recipeFrame.checkbox:GetChecked()
                and (not visibleOnly or recipeFrame:IsShown()) then
            entries[#entries + 1] = {
                name = recipeFrame.recipeName,
                id = recipeFrame.recipeID,
                reagents = recipeFrame.reagents,
                quantityText = recipeFrame.quantityBox:GetText(),
            }
        end
    end
    return Controller.BuildRecipeSelection(entries)
end

-- Public handler used by button and macro.
function RPReagentAgentGUI.TriggerReagentCheck()
    Controller.CheckRecipes(ReadRecipeSelection(false))
end

checkReagentsButton:SetScript("OnClick", function()
    RPReagentAgentGUI.TriggerReagentCheck()
end)
withdrawRecipeButton:SetScript("OnClick", function()
    if not Controller.WithdrawRecipes(ReadRecipeSelection(true), exactAmountsCheckbox:GetChecked()) then
        return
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

    local filters = {
        showLearned = showLearnedCheckbox:GetChecked(),
        showUnlearned = showUnlearnedCheckbox:GetChecked(),
        showCollected = showCollectedCheckbox:GetChecked(),
        showNotCollected = showNotCollectedCheckbox:GetChecked(),
        showSelectedOnly = showSelectedOnlyCheckbox:GetChecked(),
        searchText = searchBox:GetText():lower(),
        expansion = selectedRecipeExpansion,
    }

    local shownCount = 0
    local hiddenCount = 0
    local visibleIndex = 0
    local maxVisible = 500  -- Limit to avoid WoW rendering issues with many items

    for _, recipeFrame in ipairs(recipeCheckboxes) do
        local recipe = {
            isLearned = recipeFrame.isLearned,
            expansion = recipeFrame.expansion,
            recipeName = recipeFrame.recipeName,
            isCollectible = recipeFrame.isCollectible,
            isCollected = recipeFrame.isCollected,
        }
        if Controller.RecipeMatches(recipe, filters,
                not filters.showSelectedOnly or recipeFrame.checkbox:GetChecked()) then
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
local scanButton = CreateModernButton(trackerContainer, "Scan", Theme.Actions.Scan)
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
local clearCurrentButton = CreateModernButton(trackerContainer, "Clear Current", Theme.Actions.ClearCurrent)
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
local clearAllButton = CreateModernButton(trackerContainer, "Clear All", Theme.Actions.Destructive)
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
trackerSearchLabel:SetFont(Theme.Font, Theme.Sizes.Label)

local trackerSearchBox = CreateFrame("EditBox", nil, trackerContainer, "InputBoxTemplate")
trackerSearchBox:SetSize(300, 30)
trackerSearchBox:SetPoint("TOP", trackerSearchLabel, "BOTTOM", 0, -5)
trackerSearchBox:SetAutoFocus(false)
trackerSearchBox:SetFontObject(GameFontNormal)
trackerSearchBox:SetTextInsets(8, 30, 0, 0)  -- Add right padding for clear button

local trackerSearchPlaceholder = trackerSearchBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
trackerSearchPlaceholder:SetPoint("LEFT", trackerSearchBox, "LEFT", 8, 0)
trackerSearchPlaceholder:SetText("Type to search items...")
trackerSearchPlaceholder:SetFont(Theme.Font, Theme.Sizes.Label)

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
    edgeFile = Theme.Textures.White,
    tile = false,
    tileSize = 0,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
trackerBorderFrame:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
trackerScrollBar:SetBackdropColor(unpack(Theme.Colors.ScrollTrackFill))
trackerScrollBar:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
trackerScrollBar:SetOrientation("VERTICAL")
trackerScrollBar:SetValueStep(1)
trackerScrollBar:SetObeyStepOnDrag(true)

-- Scrollbar thumb
local trackerThumb = trackerScrollBar:CreateTexture(nil, "OVERLAY")
trackerThumb:SetTexture(Theme.Textures.White)
trackerThumb:SetSize(14, 40)
trackerThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
trackerScrollBar:SetThumbTexture(trackerThumb)

-- Thumb hover effect
trackerScrollBar:SetScript("OnEnter", function(self)
    trackerThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumbHover))
end)
trackerScrollBar:SetScript("OnLeave", function(self)
    trackerThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
trackerScrollUpButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
trackerScrollUpButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local trackerUpArrow = trackerScrollUpButton:CreateTexture(nil, "ARTWORK")
trackerUpArrow:SetTexture(Theme.Textures.ScrollDown)
trackerUpArrow:SetSize(16, 16)
trackerUpArrow:SetPoint("CENTER")
trackerUpArrow:SetRotation(math.rad(180))

trackerScrollUpButton:SetScript("OnClick", function()
    local current = trackerScrollBar:GetValue()
    trackerScrollBar:SetValue(math.max(0, current - 20))
end)

trackerScrollUpButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

trackerScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
end)

-- Scroll down button
local trackerScrollDownButton = CreateFrame("Button", nil, trackerScrollParent, "BackdropTemplate")
trackerScrollDownButton:SetSize(16, 16)
trackerScrollDownButton:SetPoint("BOTTOMRIGHT", trackerScrollParent, "BOTTOMRIGHT", -2, 2)
trackerScrollDownButton:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
trackerScrollDownButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
trackerScrollDownButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local trackerDownArrow = trackerScrollDownButton:CreateTexture(nil, "ARTWORK")
trackerDownArrow:SetTexture(Theme.Textures.ScrollDown)
trackerDownArrow:SetSize(16, 16)
trackerDownArrow:SetPoint("CENTER")

trackerScrollDownButton:SetScript("OnClick", function()
    local current = trackerScrollBar:GetValue()
    local _, maxVal = trackerScrollBar:GetMinMaxValues()
    trackerScrollBar:SetValue(math.min(maxVal, current + 20))
end)

trackerScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

trackerScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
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
noDataMessage:SetText(Theme.MarkupText("@{Gold}@No character data found!|r\n\n@{White}@Click 'Scan Current Character' to record this character's reagents.|r\n\nData will be saved across all your characters."))
noDataMessage:SetFont(Theme.Font, Theme.Sizes.Body)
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

    local characterKeys = Controller.GetTrackerCharacterKeys(RPReagentAgentTrackerDB.characterReagents)

    for _, characterKey in ipairs(characterKeys) do
        local data = RPReagentAgentTrackerDB.characterReagents[characterKey]
        local shouldShowCharacter = Controller.TrackerCharacterMatches(data, searchText)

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
        expandIcon:SetText(collapsedCharacters[characterKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
        expandIcon:SetFont(Theme.Font, Theme.Sizes.Large, "OUTLINE")

        local totalBags, totalRPReagentAgent, totalBank = Controller.GetTrackerTotals(data)

        local charHeader = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        charHeader:SetPoint("TOPLEFT", expandIcon, "TOPRIGHT", 5, 0)
        charHeader:SetText(Theme.MarkupText("@{Accent}@") .. characterKey .. "|r")
        charHeader:SetFont(Theme.Font, Theme.Sizes.Subheading, "OUTLINE")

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
            totalsText = Theme.MarkupText("@{Muted}@(") .. table.concat(parts, ", ") .. ")|r"
        end
        charTotals:SetText(totalsText)
        charTotals:SetFont(Theme.Font, Theme.Sizes.Small)

        charHeaderFrame:SetScript("OnClick", function()
            collapsedCharacters[characterKey] = not collapsedCharacters[characterKey]
            UpdateTrackerDisplay()
        end)

        charHeaderFrame:SetScript("OnEnter", function(self)
            expandIcon:SetTextColor(unpack(Theme.Colors.HoverText))
            charHeader:SetTextColor(unpack(Theme.Colors.HoverText))
        end)

        charHeaderFrame:SetScript("OnLeave", function(self)
            expandIcon:SetTextColor(unpack(Theme.Colors.Text))
            charHeader:SetTextColor(unpack(Theme.Colors.AccentText))
        end)

        yOffset = yOffset - 40

        -- Only show details if not collapsed
        if not collapsedCharacters[characterKey] then
            -- Last scan time
            local scanTime = trackerScrollChild:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            scanTime:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
            scanTime:SetText(Theme.MarkupText("@{Muted}@Last scanned: ") .. date("%Y-%m-%d %H:%M", data.lastScan) .. "|r")
            scanTime:SetFont(Theme.Font, Theme.Sizes.Small)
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
                bagsIcon:SetText(collapsedSections[bagsKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                bagsIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local bagsLabel = bagsHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bagsLabel:SetPoint("LEFT", bagsIcon, "RIGHT", 5, 0)
                bagsLabel:SetText(Theme.MarkupText("@{Gold}@Bags|r"))
                bagsLabel:SetFont(Theme.Font, Theme.Sizes.Label)

                bagsHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[bagsKey] = not collapsedSections[bagsKey]
                    UpdateTrackerDisplay()
                end)

                bagsHeaderFrame:SetScript("OnEnter", function(self)
                    bagsIcon:SetTextColor(unpack(Theme.Colors.HoverText))
                    bagsLabel:SetTextColor(unpack(Theme.Colors.HoverText))
                end)

                bagsHeaderFrame:SetScript("OnLeave", function(self)
                    bagsIcon:SetTextColor(unpack(Theme.Colors.Text))
                    bagsLabel:SetTextColor(unpack(Theme.Colors.GoldText))
                end)

                yOffset = yOffset - 18

                if not collapsedSections[bagsKey] then
                    for itemID, count in pairs(data.bags) do
                        local itemName = Controller.GetTrackerItemName(itemID)

                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. Theme.MarkupText(" @{Muted}@x") .. count .. "|r")
                            itemText:SetFont(Theme.Font, Theme.Sizes.Small)

                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)

                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Expansion:|r ") .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end

                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Trade Goods:|r ") .. RPReagentAgent.TradeGoodsData[profession].name)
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
                reagentBankIcon:SetText(collapsedSections[reagentBankKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                reagentBankIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local reagentBankLabel = reagentBankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                reagentBankLabel:SetPoint("LEFT", reagentBankIcon, "RIGHT", 5, 0)
                reagentBankLabel:SetText(Theme.MarkupText("@{Success}@Reagent Bank|r"))
                reagentBankLabel:SetFont(Theme.Font, Theme.Sizes.Label)

                reagentBankHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[reagentBankKey] = not collapsedSections[reagentBankKey]
                    UpdateTrackerDisplay()
                end)

                reagentBankHeaderFrame:SetScript("OnEnter", function(self)
                    reagentBankIcon:SetTextColor(unpack(Theme.Colors.HoverText))
                    reagentBankLabel:SetTextColor(unpack(Theme.Colors.HoverText))
                end)

                reagentBankHeaderFrame:SetScript("OnLeave", function(self)
                    reagentBankIcon:SetTextColor(unpack(Theme.Colors.Text))
                    reagentBankLabel:SetTextColor(unpack(Theme.Colors.SuccessText))
                end)

                yOffset = yOffset - 18

                if not collapsedSections[reagentBankKey] then
                    for itemID, count in pairs(data.reagentBank) do
                        local itemName = Controller.GetTrackerItemName(itemID)

                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. Theme.MarkupText(" @{Muted}@x") .. count .. "|r")
                            itemText:SetFont(Theme.Font, Theme.Sizes.Small)

                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)

                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Expansion:|r ") .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end

                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Trade Goods:|r ") .. RPReagentAgent.TradeGoodsData[profession].name)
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
                bankIcon:SetText(collapsedSections[bankKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                bankIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local bankLabel = bankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                bankLabel:SetPoint("LEFT", bankIcon, "RIGHT", 5, 0)
                bankLabel:SetText(Theme.MarkupText("@{Gold}@Bank|r"))
                bankLabel:SetFont(Theme.Font, Theme.Sizes.Label)

                bankHeaderFrame:SetScript("OnClick", function()
                    collapsedSections[bankKey] = not collapsedSections[bankKey]
                    UpdateTrackerDisplay()
                end)

                bankHeaderFrame:SetScript("OnEnter", function(self)
                    bankIcon:SetTextColor(unpack(Theme.Colors.HoverText))
                    bankLabel:SetTextColor(unpack(Theme.Colors.HoverText))
                end)

                bankHeaderFrame:SetScript("OnLeave", function(self)
                    bankIcon:SetTextColor(unpack(Theme.Colors.Text))
                    bankLabel:SetTextColor(unpack(Theme.Colors.GoldText))
                end)

                yOffset = yOffset - 18

                if not collapsedSections[bankKey] then
                    for itemID, count in pairs(data.bank) do
                        local itemName = Controller.GetTrackerItemName(itemID)

                        -- Apply search filter
                        if searchText == "" or itemName:lower():find(searchText, 1, true) then
                            local itemFrame = CreateFrame("Frame", nil, trackerScrollChild)
                            itemFrame:SetSize(280, 16)
                            itemFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 40, yOffset)

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName .. Theme.MarkupText(" @{Muted}@x") .. count .. "|r")
                            itemText:SetFont(Theme.Font, Theme.Sizes.Small)

                            -- Add tooltip
                            itemFrame:SetScript("OnEnter", function(self)
                                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                                GameTooltip:SetItemByID(itemID)

                                -- Add expansion info
                                if RPReagentAgent and RPReagentAgent.GetItemExpansion then
                                    local expansion = RPReagentAgent.GetItemExpansion(itemID)
                                    if expansion and RPReagentAgent.ExpansionData[expansion] then
                                        GameTooltip:AddLine(" ")
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Expansion:|r ") .. RPReagentAgent.ExpansionData[expansion].name)
                                    end
                                end

                                -- Add profession info
                                if RPReagentAgent and RPReagentAgent.GetItemProfession then
                                    local profession = RPReagentAgent.GetItemProfession(itemID)
                                    if profession and RPReagentAgent.ProfessionData[profession] then
                                        GameTooltip:AddLine(Theme.MarkupText("@{Gold}@Profession:|r ") .. RPReagentAgent.ProfessionData[profession].name)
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
    bgFile = Theme.Textures.DialogDark,
    edgeFile = Theme.Textures.TooltipBorder,
    tile = true,
    tileSize = 32,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
settingsFrame:SetBackdropColor(unpack(Theme.Colors.SettingsFill))
settingsFrame:SetBackdropBorderColor(unpack(Theme.Colors.WindowBorder))

-- Title
local settingsTitle = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
settingsTitle:SetPoint("TOP", settingsFrame, "TOP", 0, -15)
settingsTitle:SetText("RPReagentAgent")
settingsTitle:SetFont(Theme.Font, Theme.Sizes.Large, "OUTLINE")
settingsTitle:SetTextColor(unpack(Theme.Colors.AccentText))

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
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        tile = false,
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    tabBtn:SetBackdropColor(unpack(Theme.Colors.InputFill))
    tabBtn:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

    local tabText = tabBtn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tabText:SetPoint("CENTER")
    tabText:SetText(tabName)
    tabText:SetFont(Theme.Font, Theme.Sizes.Body)

    tabBtn:SetScript("OnClick", function()
        -- Hide all panels
        for _, panel in ipairs(tabPanels) do
            panel:Hide()
        end
        -- Reset all button colors
        for _, btn in ipairs(tabButtons) do
            btn:SetBackdropColor(unpack(Theme.Colors.InputFill))
            btn:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
        end
        -- Show selected panel and highlight button
        tabPanels[i]:Show()
        tabBtn:SetBackdropColor(unpack(Theme.Colors.SettingsActiveTabFill))
        tabBtn:SetBackdropBorderColor(unpack(Theme.Colors.WindowBorder))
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
        tabButtons[1]:SetBackdropColor(unpack(Theme.Colors.SettingsActiveTabFill))
        tabButtons[1]:SetBackdropBorderColor(unpack(Theme.Colors.WindowBorder))
    end

    table.insert(tabPanels, panel)
end

-- ========== SETTINGS TAB CONTENT ==========
local settingsPanel = tabPanels[1]

-- UI Scale section
local scaleLabel = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleLabel:SetPoint("TOPLEFT", settingsPanel, "TOPLEFT", 20, -20)
scaleLabel:SetText("UI Scale:")
scaleLabel:SetFont(Theme.Font, Theme.Sizes.Body)

local scaleValueText = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
scaleValueText:SetPoint("LEFT", scaleLabel, "RIGHT", 10, 0)
scaleValueText:SetText("1.00")  -- Default value, will be updated by InitializeScale
scaleValueText:SetFont(Theme.Font, Theme.Sizes.Body)
scaleValueText:SetTextColor(unpack(Theme.Colors.AccentText))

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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    tile = false,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
scaleSlider:SetBackdropColor(unpack(Theme.Colors.InputFill))
scaleSlider:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local scaleThumb = scaleSlider:CreateTexture(nil, "OVERLAY")
scaleThumb:SetSize(16, 20)
scaleThumb:SetTexture(Theme.Textures.White)
scaleThumb:SetVertexColor(unpack(Theme.Colors.ScaleThumb))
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
scaleInfo:SetText(Theme.MarkupText("@{Muted}@Adjust the size of the main window\n(0.5 = 50%, 1.0 = 100%, 1.5 = 150%)\n\n@{Gold}@Tip:|r Use 0.5, 0.75, 1.0, or 1.25 for best quality|r"))
scaleInfo:SetFont(Theme.Font, Theme.Sizes.Tiny)

-- Reset button
local resetButton = CreateFrame("Button", nil, settingsPanel, "BackdropTemplate")
resetButton:SetSize(120, 30)
resetButton:SetPoint("BOTTOM", settingsPanel, "BOTTOM", 0, 20)
resetButton:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    tile = false,
    edgeSize = 2,
    insets = { left = 0, right = 0, top = 0, bottom = 0 }
})
resetButton:SetBackdropColor(unpack(Theme.Colors.ResetFill))
resetButton:SetBackdropBorderColor(unpack(Theme.Colors.ResetBorder))

local resetButtonText = resetButton:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
resetButtonText:SetPoint("CENTER")
resetButtonText:SetText("Reset to Default")
resetButtonText:SetFont(Theme.Font, Theme.Sizes.Label, "OUTLINE")

resetButton:SetScript("OnClick", function()
    scaleSlider:SetValue(1.0)
end)

resetButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ResetHoverFill))
    self:SetBackdropBorderColor(unpack(Theme.Colors.ResetHoverBorder))
end)

resetButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ResetFill))
    self:SetBackdropBorderColor(unpack(Theme.Colors.ResetBorder))
end)

-- ========== HELP TAB CONTENT ==========
local helpPanel = tabPanels[2]

local helpTitle = helpPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
helpTitle:SetPoint("TOP", helpPanel, "TOP", 0, -15)
helpTitle:SetText("How to Use RPReagentAgent")
helpTitle:SetFont(Theme.Font, Theme.Sizes.Button, "OUTLINE")
helpTitle:SetTextColor(unpack(Theme.Colors.AccentText))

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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
helpScrollUpButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
helpScrollUpButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local helpUpArrow = helpScrollUpButton:CreateTexture(nil, "ARTWORK")
helpUpArrow:SetTexture(Theme.Textures.ScrollDown)
helpUpArrow:SetSize(16, 16)
helpUpArrow:SetPoint("CENTER")
helpUpArrow:SetRotation(math.rad(180))

local helpScrollDownButton = CreateFrame("Button", nil, helpPanel, "BackdropTemplate")
helpScrollDownButton:SetSize(16, 16)
helpScrollDownButton:SetPoint("BOTTOMRIGHT", helpPanel, "BOTTOMRIGHT", -12, 22)
helpScrollDownButton:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
helpScrollDownButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
helpScrollDownButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local helpDownArrow = helpScrollDownButton:CreateTexture(nil, "ARTWORK")
helpDownArrow:SetTexture(Theme.Textures.ScrollDown)
helpDownArrow:SetSize(16, 16)
helpDownArrow:SetPoint("CENTER")

local helpScrollBar = CreateFrame("Slider", nil, helpScrollFrame, "BackdropTemplate")
helpScrollBar:SetPoint("TOPRIGHT", helpPanel, "TOPRIGHT", -12, -68)
helpScrollBar:SetPoint("BOTTOMRIGHT", helpPanel, "BOTTOMRIGHT", -12, 38)
helpScrollBar:SetWidth(16)
helpScrollBar:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
helpScrollBar:SetBackdropColor(unpack(Theme.Colors.ScrollTrackFill))
helpScrollBar:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
helpScrollBar:SetOrientation("VERTICAL")
helpScrollBar:SetValueStep(20)
helpScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local helpThumb = helpScrollBar:CreateTexture(nil, "OVERLAY")
helpThumb:SetTexture(Theme.Textures.White)
helpThumb:SetSize(14, 40)
helpThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
helpScrollBar:SetThumbTexture(helpThumb)

-- Thumb hover effect
helpScrollBar:SetScript("OnEnter", function(self)
    helpThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumbHover))
end)
helpScrollBar:SetScript("OnLeave", function(self)
    helpThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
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
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

helpScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
end)

helpScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

helpScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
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
helpText:SetText(Theme.MarkupText([[@{Success}@Tracker Tab:|r
• Click "Scan" to record your character's reagents
• View your reagents organized by expansion
• Search for specific reagents
• Filter by expansion (All, Classic, TBC, WotLK, Cata, MoP, WoD, Legion, BfA, Shadowlands, Dragonflight, War Within)

@{Success}@Recipes Tab:|r
• Select recipes using checkboxes
• Enter quantities in the text boxes
• Click "Check Reagents" to see what you need
  - Scans bags, reagent bank, bank, and warbank
  - Uses cached bank/warbank data if bank is closed
  - Open bank and scan via Tracker tab to update cache
• Click "Withdraw Reagents" to withdraw from bank
• Use "Selected Only" to filter to selected recipes
• Quantities persist across profession window reopening

@{Success}@Slash Commands:|r
• /rpreagentagent check - Check reagents for selected recipes
• /rpreagentagent selected - Show saved selected recipes
• /rpreagentagent clear - Clear saved selected recipes
• /rpa check - Short form for check command

@{Success}@Macro Support:|r
Create a macro with: /rpreagentagent check
This will check reagents for your selected recipes.]]))
helpText:SetFont(Theme.Font, Theme.Sizes.Body)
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
aboutTitle:SetFont(Theme.Font, Theme.Sizes.Button, "OUTLINE")
aboutTitle:SetTextColor(unpack(Theme.Colors.AccentText))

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
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
aboutScrollUpButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
aboutScrollUpButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local aboutUpArrow = aboutScrollUpButton:CreateTexture(nil, "ARTWORK")
aboutUpArrow:SetTexture(Theme.Textures.ScrollDown)
aboutUpArrow:SetSize(16, 16)
aboutUpArrow:SetPoint("CENTER")
aboutUpArrow:SetRotation(math.rad(180))

local aboutScrollDownButton = CreateFrame("Button", nil, aboutPanel, "BackdropTemplate")
aboutScrollDownButton:SetSize(16, 16)
aboutScrollDownButton:SetPoint("BOTTOMRIGHT", aboutPanel, "BOTTOMRIGHT", -12, 22)
aboutScrollDownButton:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
aboutScrollDownButton:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
aboutScrollDownButton:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))

local aboutDownArrow = aboutScrollDownButton:CreateTexture(nil, "ARTWORK")
aboutDownArrow:SetTexture(Theme.Textures.ScrollDown)
aboutDownArrow:SetSize(16, 16)
aboutDownArrow:SetPoint("CENTER")

local aboutScrollBar = CreateFrame("Slider", nil, aboutScrollFrame, "BackdropTemplate")
aboutScrollBar:SetPoint("TOPRIGHT", aboutPanel, "TOPRIGHT", -12, -68)
aboutScrollBar:SetPoint("BOTTOMRIGHT", aboutPanel, "BOTTOMRIGHT", -12, 38)
aboutScrollBar:SetWidth(16)
aboutScrollBar:SetBackdrop({
    bgFile = Theme.Textures.White,
    edgeFile = Theme.Textures.White,
    edgeSize = 2,
})
aboutScrollBar:SetBackdropColor(unpack(Theme.Colors.ScrollTrackFill))
aboutScrollBar:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
aboutScrollBar:SetOrientation("VERTICAL")
aboutScrollBar:SetValueStep(20)
aboutScrollBar:SetObeyStepOnDrag(false)

-- Scrollbar thumb
local aboutThumb = aboutScrollBar:CreateTexture(nil, "OVERLAY")
aboutThumb:SetTexture(Theme.Textures.White)
aboutThumb:SetSize(14, 40)
aboutThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
aboutScrollBar:SetThumbTexture(aboutThumb)

-- Thumb hover effect
aboutScrollBar:SetScript("OnEnter", function(self)
    aboutThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumbHover))
end)
aboutScrollBar:SetScript("OnLeave", function(self)
    aboutThumb:SetVertexColor(unpack(Theme.Colors.ScrollThumb))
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
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

aboutScrollUpButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
end)

aboutScrollDownButton:SetScript("OnEnter", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.ScrollButtonHoverFill))
end)

aboutScrollDownButton:SetScript("OnLeave", function(self)
    self:SetBackdropColor(unpack(Theme.Colors.SmallButtonFill))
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
aboutText:SetText(Theme.MarkupText([[@{Success}@Version:|r 2.2.11

@{Success}@Author:|r Lil_Shorty

@{Success}@Description:|r
RPReagentAgent is a World of Warcraft addon that helps you manage your crafting reagents across your bags, bank, and reagent bank.

@{Success}@Features:|r
• Track reagents across all characters
• Check if you have enough reagents for crafting
• Withdraw recipe materials from bank
• Filter by expansion and trade goods
• Recipe selection with quantity persistence
• Macro support for quick reagent checking

@{Success}@Saved Variables:|r
• RPReagentAgentTrackerDB (Account-wide)
  - UI scale settings
  - Character reagent data

• RPReagentAgentDB (Per-character)
  - Recipe cache
  - Selected recipes
  - Recipe quantities
  - Minimap button position

@{Success}@Changelog:|r
See CHANGELOG.md for full version history.]]))
aboutText:SetFont(Theme.Font, Theme.Sizes.Body)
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
