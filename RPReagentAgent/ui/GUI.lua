RPReagentAgentGUI = {}

local Controller = RPReagentAgent.Controller
local Theme = RPReagentAgent.Theme
local Widgets = RPReagentAgent.Widgets
local Typography = RPReagentAgent.Typography
local scheduleFontRefresh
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

-- Flat charcoal backdrop
mainFrame:SetBackdrop(Theme.FlatBackdrop)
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
title:SetFont(Theme.Font, Theme.Sizes.Title)

-- Close button
local closeBtn = CreateFrame("Button", nil, mainFrame)
closeBtn:SetSize(32, 32)
closeBtn:SetPoint("TOPRIGHT", mainFrame, "TOPRIGHT", -10, -10)
closeBtn:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
closeBtn:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
closeBtn:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
closeBtn:SetScript("OnClick", function() mainFrame:Hide() end)

-- Tab system
local currentTab = "Transfers"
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
toonDropdownContainer:SetPoint("TOPLEFT", recipesContainer, "TOPLEFT", 12, -10)
toonDropdownContainer:SetSize(182, 60)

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

filtersTab = CreateTab(mainFrame, "Transfers", 0, function()
    currentTab = "Transfers"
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
    RPReagentAgentGUI.toonDropdown = CreateModernDropdown(toonDropdownContainer, "Character:", toonsList, currentToon, function(value)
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
    end, 182)
    RPReagentAgentGUI.toonDropdown:SetPoint("TOP", toonDropdownContainer, "TOP", 0, 0)
end)

trackerTab = CreateTab(mainFrame, "Inventory", 2, function()
    currentTab = "Inventory"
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

-- Persistent filter selections and presentation state.
RPReagentAgentDB = RPReagentAgentDB or {}
RPReagentAgentDB.selectedExpansions = RPReagentAgentDB.selectedExpansions or {}
RPReagentAgentDB.excludedProfessions = RPReagentAgentDB.excludedProfessions or {}
RPReagentAgentDB.filterSections = RPReagentAgentDB.filterSections or {}
local selectedExpansions = RPReagentAgentDB.selectedExpansions
excludedProfessions = RPReagentAgentDB.excludedProfessions
local expansionList = {}
for _, exp in ipairs({"Classic", "TBC", "WotLK", "Cataclysm", "MoP", "WoD", "Legion", "BfA", "Shadowlands", "Dragonflight", "TWW", "Midnight"}) do
    table.insert(expansionList, {key = exp, name = RPReagentAgent.ExpansionData[exp].name})
end
local professionList = {}
for key, data in pairs(RPReagentAgent.TradeGoodsData) do
    if key ~= "All" then
        table.insert(professionList, {key = key, name = data.name})
    end
end
table.sort(professionList, function(a, b) return a.name < b.name end)
local expansionSection = Widgets.CreateSelectionSection(filtersContainer, "Expansions", expansionList, selectedExpansions, RPReagentAgentDB.filterSections, "expansions")
expansionSection:SetPoint("TOP", filtersContainer, "TOP", 0, -10)
local tradeSection = Widgets.CreateSelectionSection(filtersContainer, "Exclude Trade Goods", professionList, excludedProfessions, RPReagentAgentDB.filterSections, "tradeGoods")
tradeSection:SetPoint("TOP", expansionSection, "BOTTOM", 0, -8)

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
professionDropdown:SetPoint("TOP", tradeSection, "BOTTOM", 0, -12)

local bankTypeOptions = {
    {text = "Bank", value = "Bank"},
    {text = "Warbank", value = "Warbank"}
}

local bankTypeDropdown = CreateModernDropdown(filtersContainer, "Bank Type:", bankTypeOptions, "Bank", function(value)
    selectedBankType = value
    RPReagentAgentDB.selectedBankType = value
end)
bankTypeDropdown:SetPoint("TOP", professionDropdown, "BOTTOM", 0, -10)

-- Persistent preferences use switches rather than selection checkboxes.
local autoOpenToggle = Widgets.CreateToggle(filtersContainer, "Auto-open with Bank",
    RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.autoOpen or false, function(checked)
        if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
        RPReagentAgentTrackerDB.autoOpen = checked
    end)
autoOpenToggle:SetPoint("TOPLEFT", bankTypeDropdown, "BOTTOMLEFT", 0, -15)

-- Binding filter (applies to general deposit and withdrawal)
local excludeBoundToggle = Widgets.CreateToggle(filtersContainer, "Exclude Soulbound and Warbound",
    Controller.GetExcludeBoundItems(), function(checked)
        Controller.SetExcludeBoundItems(checked)
    end)
excludeBoundToggle:SetPoint("TOPLEFT", autoOpenToggle, "BOTTOMLEFT", 0, -3)

-- Load saved preference state and cached recipes after addon loads
local loadFrame = CreateFrame("Frame")
loadFrame:RegisterEvent("ADDON_LOADED")
loadFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "RPReagentAgent" then
        autoOpenToggle:SetChecked(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.autoOpen or false)
        excludeBoundToggle:SetChecked(Controller.GetExcludeBoundItems())

        -- Load cached recipes (will show message if none cached)
        if RPReagentAgent and RPReagentAgent.LoadCachedRecipes then
            RPReagentAgent:LoadCachedRecipes()
        end

        self:UnregisterEvent("ADDON_LOADED")
    end
end)

local depositButton = CreateModernButton(filtersContainer, "Deposit Reagents", Theme.Actions.Positive)
depositButton:SetPoint("TOP", excludeBoundToggle, "BOTTOM", 0, -10)
depositButton:SetScript("OnClick", function()
    Controller.Deposit(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local withdrawButton = CreateModernButton(filtersContainer, "Withdraw Reagents", Theme.Actions.Withdraw)
withdrawButton:SetPoint("TOP", depositButton, "BOTTOM", 0, -10)
withdrawButton:SetScript("OnClick", function()
    Controller.Withdraw(selectedExpansions, selectedProfession, excludedProfessions, selectedBankType)
end)

local infoText = filtersContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
infoText:SetPoint("BOTTOM", filtersContainer, "BOTTOM", 0, 20)
infoText:SetWidth(340)
infoText:SetJustifyH("CENTER")
infoText:SetText(Theme.MarkupText("@{Muted}@Bank or Warbank must be open to use this addon|r"))
infoText:SetFont(Theme.Font, Theme.Sizes.Label)

local cancelTransferButton = CreateModernButton(mainFrame, "Cancel", Theme.Actions.Destructive, 62, 24)
cancelTransferButton:SetPoint("TOPLEFT", mainFrame, "TOPLEFT", 9, -12)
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
RPReagentAgentGUI.toonDropdown = CreateModernDropdown(toonDropdownContainer, "Character:", toonsList, currentToon, function(value)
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
end, 182)
RPReagentAgentGUI.toonDropdown:SetPoint("TOP", toonDropdownContainer, "TOP", 0, 0)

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
end, 182)
professionRecipesDropdown:SetPoint("LEFT", toonDropdownContainer, "RIGHT", 10, 0)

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

-- Compact recipe status menu; the four independent filters retain their semantics.
local statusLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
statusLabel:SetPoint("TOP", professionRecipesDropdown, "BOTTOM", 0, -8)
statusLabel:SetFont(Theme.Font, Theme.Sizes.Body)
statusLabel:SetText("Recipe status:")
local statusButton = CreateSmallButton(recipesContainer, "All recipes", 182)
statusButton:SetPoint("TOP", statusLabel, "BOTTOM", 0, -5)
local statusMenu = CreateFrame("Frame", nil, recipesContainer, "BackdropTemplate")
statusMenu:SetSize(182, 112)
statusMenu:SetPoint("TOP", statusButton, "BOTTOM", 0, -2)
statusMenu:SetBackdrop(Theme.FlatBackdrop)
statusMenu:SetBackdropColor(unpack(Theme.Colors.WindowFill))
statusMenu:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
statusMenu:SetFrameStrata("DIALOG")
statusMenu:Hide()
local function StatusCheck(label, index)
    local check = CreateFrame("CheckButton", nil, statusMenu, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("TOPLEFT", statusMenu, "TOPLEFT", 5, -4 - (index-1)*26)
    check:SetChecked(true)
    local text = statusMenu:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", check, "RIGHT", 4, 0)
    text:SetFont(Theme.Font, Theme.Sizes.Label)
    text:SetText(label)
    return check
end
local showLearnedCheckbox = StatusCheck("Learned", 1)
local showUnlearnedCheckbox = StatusCheck("Unlearned", 2)
local showCollectedCheckbox = StatusCheck("Collected", 3)
local showNotCollectedCheckbox = StatusCheck("Not collected", 4)
local showSelectedOnlyCheckbox = CreateFrame("CheckButton", nil, recipesContainer, "UICheckButtonTemplate")
showSelectedOnlyCheckbox:SetSize(24, 24)
showSelectedOnlyCheckbox:SetChecked(false)
local showSelectedOnlyLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
showSelectedOnlyLabel:SetPoint("LEFT", showSelectedOnlyCheckbox, "RIGHT", 4, 0)
showSelectedOnlyLabel:SetText("Selected only")
showSelectedOnlyLabel:SetFont(Theme.Font, Theme.Sizes.Label)
statusButton:SetScript("OnClick", function()
    if statusMenu:IsShown() then statusMenu:Hide() else statusMenu:Show() end
end)
recipesContainer:HookScript("OnHide", function() statusMenu:Hide() end)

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
end, 182)
recipeExpansionDropdown:SetPoint("TOPLEFT", toonDropdownContainer, "BOTTOMLEFT", 0, -8)

-- Update dropdown text if expansion was already loaded (e.g., on first show)
if expansionLoaded and recipeExpansionDropdown.selectedText then
    local displayName = RPReagentAgent.ExpansionData[selectedRecipeExpansion].name
    recipeExpansionDropdown.selectedText:SetText(displayName)
end

-- Search box
local searchBox = CreateFrame("EditBox", nil, recipesContainer, "BackdropTemplate")
searchBox:SetSize(374, 30)
searchBox:SetPoint("TOPLEFT", recipeExpansionDropdown, "BOTTOMLEFT", 0, -8)
searchBox:SetAutoFocus(false)
searchBox:SetFontObject("GameFontHighlight")
searchBox:SetBackdrop(Theme.FlatBackdrop)
searchBox:SetBackdropColor(unpack(Theme.Colors.InputFill))
searchBox:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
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

-- Bulk selection menu
local selectionButton = CreateSmallButton(recipesContainer, "Selection", 120)
selectionButton:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -6)
showSelectedOnlyCheckbox:SetPoint("LEFT", selectionButton, "RIGHT", 16, 0)
local selectionMenu = CreateFrame("Frame", nil, recipesContainer, "BackdropTemplate")
selectionMenu:SetSize(182, 108)
selectionMenu:SetPoint("TOPLEFT", selectionButton, "BOTTOMLEFT", 0, -2)
selectionMenu:SetBackdrop(Theme.FlatBackdrop)
selectionMenu:SetBackdropColor(unpack(Theme.Colors.WindowFill))
selectionMenu:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
selectionMenu:SetFrameStrata("DIALOG")
selectionMenu:Hide()
selectionButton:SetScript("OnClick", function()
    statusMenu:Hide()
    if selectionMenu:IsShown() then selectionMenu:Hide() else selectionMenu:Show() end
end)
statusButton:HookScript("OnClick", function() selectionMenu:Hide() end)
recipesContainer:HookScript("OnHide", function() selectionMenu:Hide() end)
local selectAllLearnedBtn = CreateSmallButton(selectionMenu, "Select all learned", 172)
selectAllLearnedBtn:SetPoint("TOP", selectionMenu, "TOP", 0, -4)
local selectAllUnlearnedBtn = CreateSmallButton(selectionMenu, "Select all unlearned", 172)
selectAllUnlearnedBtn:SetPoint("TOP", selectAllLearnedBtn, "BOTTOM", 0, -4)
local deselectAllBtn = CreateSmallButton(selectionMenu, "Deselect all", 172)
deselectAllBtn:SetPoint("TOP", selectAllUnlearnedBtn, "BOTTOM", 0, -4)

local recipeColumnLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
recipeColumnLabel:SetPoint("TOPLEFT", selectionButton, "BOTTOMLEFT", 5, -7)
recipeColumnLabel:SetFont(Theme.Font, Theme.Sizes.Small)
recipeColumnLabel:SetText("Recipe")
local quantityColumnLabel = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
quantityColumnLabel:SetPoint("TOP", recipeColumnLabel, "TOP", 310, 0)
quantityColumnLabel:SetFont(Theme.Font, Theme.Sizes.Small)
quantityColumnLabel:SetText("Qty")

-- Create border frame first (outside, no clipping)
local borderFrame = CreateFrame("Frame", nil, recipesContainer, "BackdropTemplate")
borderFrame:SetPoint("TOPLEFT", recipeColumnLabel, "BOTTOMLEFT", -5, -5)
borderFrame:SetPoint("BOTTOMRIGHT", recipesContainer, "BOTTOMRIGHT", -14, 112)
borderFrame:SetBackdrop({
    bgFile = nil,
    edgeFile = Theme.Textures.White,
    tile = false,
    tileSize = 0,
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
local selectionSummary = recipesContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
selectionSummary:SetPoint("BOTTOMLEFT", recipesContainer, "BOTTOMLEFT", 12, 88)
selectionSummary:SetFont(Theme.Font, Theme.Sizes.Small)
local function UpdateSelectionSummary()
    local selected, quantity, visible = 0, 0, 0
    for _, row in ipairs(recipeCheckboxes) do
        if row.checkbox:GetChecked() then
            selected = selected + 1
            quantity = quantity + (tonumber(row.quantityBox:GetText()) or 1)
            if row:IsShown() then visible = visible + 1 end
        end
    end
    selectionSummary:SetText(selected .. " selected / " .. quantity .. " crafts" ..
        (visible ~= selected and (" (" .. visible .. " visible)") or ""))
end
UpdateSelectionSummary()

local function CreateRecipeCheckbox(index, recipeName, isLearned, expansion, recipeID, reagents, sourceInfo, isCollectible, isCollected)
    -- Create main recipe frame (like ItemLocker does)
    local recipeFrame = CreateFrame("Frame", nil, scrollChild)
    recipeFrame:SetSize(334, 25)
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
    quantityBox:SetPoint("RIGHT", recipeFrame, "RIGHT", -4, 0)
    quantityBox:SetBackdrop({
        bgFile = Theme.Textures.White,
        edgeFile = Theme.Textures.White,
        edgeSize = Theme.BorderSize,
    })
    quantityBox:SetBackdropColor(unpack(Theme.Colors.InputFill))
    quantityBox:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
    quantityBox:SetFontObject("GameFontHighlight")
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
        UpdateSelectionSummary()
    end)

    -- Label (shortened to make room for quantity box)
    local label = recipeFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
            if showSelectedOnlyCheckbox:GetChecked() then UpdateRecipeList() else UpdateSelectionSummary() end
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
local noRecipesMessage = scrollParent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
noRecipesMessage:SetPoint("TOPLEFT", scrollParent, "TOPLEFT", 15, -20)
noRecipesMessage:SetWidth(300)
noRecipesMessage:SetJustifyH("LEFT")
noRecipesMessage:SetText(Theme.MarkupText("@{Gold}@No recipes found!|r\n\n@{White}@To use this feature:|r\n\n1. Open your profession window\n   (e.g., Leatherworking, Alchemy, etc.)\n\n2. The addon will automatically scan\n   and cache all your recipes\n\n3. Recipes will persist between sessions"))
noRecipesMessage:SetFont(Theme.Font, Theme.Sizes.Body)
noRecipesMessage:SetSpacing(4)
noRecipesMessage:Hide()

-- Exact amounts preference
RPReagentAgentDB.recipeSettings = RPReagentAgentDB.recipeSettings or {}
local exactAmountsCheckbox = Widgets.CreateToggle(recipesContainer, "Withdraw exact amounts only",
    RPReagentAgentDB.recipeSettings.exactAmounts, function(checked)
        RPReagentAgentDB.recipeSettings.exactAmounts = checked
    end)
exactAmountsCheckbox:SetPoint("BOTTOMLEFT", recipesContainer, "BOTTOMLEFT", 12, 53)

-- Withdraw button
local withdrawRecipeButton = CreateModernButton(recipesContainer, "Withdraw Reagents", Theme.Actions.Withdraw, 160, 35)
withdrawRecipeButton:SetPoint("BOTTOMRIGHT", recipesContainer, "BOTTOMRIGHT", -14, 10)

-- Check Reagents button
local checkReagentsButton = CreateModernButton(recipesContainer, "Check Reagents", Theme.Actions.Check, 140, 35)
checkReagentsButton:SetPoint("BOTTOMLEFT", recipesContainer, "BOTTOMLEFT", 12, 10)

-- Add tooltip to Check Reagents button
checkReagentsButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Check Reagents")
    GameTooltip:AddLine("Check if you have enough reagents to craft selected recipes.", 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Macro Support:", 0, 1, 0.5)
    GameTooltip:AddLine("Create a macro with: /rpreagentagent check", 1, 0.82, 0, true)
    GameTooltip:AddLine("Or use: /rpra check", 1, 0.82, 0, true)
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
    selectionMenu:Hide()
    UpdateRecipeList()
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
    selectionMenu:Hide()
    UpdateRecipeList()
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
    selectionMenu:Hide()
    UpdateRecipeList()
end)

-- Filter checkbox handlers
UpdateRecipeList = function()
    preserveScrollPosition = true  -- Preserve scroll when filtering
    local enabled = 0
    for _, check in ipairs({showLearnedCheckbox, showUnlearnedCheckbox, showCollectedCheckbox, showNotCollectedCheckbox}) do
        if check:GetChecked() then enabled = enabled + 1 end
    end
    statusButton:SetCaption(enabled == 4 and "All recipes" or (enabled .. " of 4 filters"))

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
    UpdateSelectionSummary()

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

    UpdateSelectionSummary()
    -- Update cached professions if a profession name is provided
    if professionName and recipes and #recipes > 0 then
        cachedProfessions[professionName] = recipes
        currentProfession = professionName
    end

    -- Show/hide instructional message
    if not recipes or #recipes == 0 then
        noRecipesMessage:Show()
        scrollChild:SetHeight(1)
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

-- ========== CHARACTER INVENTORY TAB ==========

-- Scan button to record current character's reagents
local scanButton = CreateModernButton(trackerContainer, "Scan", Theme.Actions.Scan)
scanButton:SetSize(70, 30)
scanButton:SetPoint("TOPRIGHT", trackerContainer, "TOPRIGHT", -52, -10)
scanButton:SetScript("OnClick", function()
    if RPReagentAgent and RPReagentAgent.ScanCharacterReagents then
        RPReagentAgent:ScanCharacterReagents()
    end
end)

-- Forward declaration for UpdateTrackerDisplay
local UpdateTrackerDisplay
local collapsedCharacters = {}
local collapsedSections = {}
local inventoryMenu = CreateFrame("Frame", nil, trackerContainer, "BackdropTemplate")
inventoryMenu:SetSize(170, 78)
inventoryMenu:SetBackdrop(Theme.FlatBackdrop)
inventoryMenu:SetBackdropColor(unpack(Theme.Colors.WindowFill))
inventoryMenu:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
inventoryMenu:SetFrameStrata("DIALOG")
inventoryMenu:Hide()
local menuButton = CreateSmallButton(trackerContainer, "...", 32)
menuButton:SetPoint("LEFT", scanButton, "RIGHT", 6, 0)
inventoryMenu:SetPoint("TOPRIGHT", menuButton, "BOTTOMRIGHT", 0, -3)
menuButton:SetScript("OnClick", function()
    if inventoryMenu:IsShown() then inventoryMenu:Hide() else inventoryMenu:Show() end
end)
trackerContainer:HookScript("OnHide", function() inventoryMenu:Hide() end)

-- Clear Current button
local clearCurrentButton = CreateModernButton(inventoryMenu, "Clear Current", Theme.Actions.ClearCurrent)
clearCurrentButton:SetSize(158, 30)
clearCurrentButton:SetPoint("TOP", inventoryMenu, "TOP", 0, -5)
clearCurrentButton:SetScript("OnClick", function()
    inventoryMenu:Hide()
    StaticPopup_Show("RPREAGENTAGENT_CLEAR_CURRENT")
end)
StaticPopupDialogs["RPREAGENTAGENT_CLEAR_CURRENT"] = {
    text = "Clear saved reagent data for the current character?",
    button1 = "Clear", button2 = "Cancel", timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function()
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
    end,
}

-- Clear All Data button
local clearAllButton = CreateModernButton(inventoryMenu, "Clear All", Theme.Actions.Destructive)
clearAllButton:SetSize(158, 30)
clearAllButton:SetPoint("TOP", clearCurrentButton, "BOTTOM", 0, -5)
clearAllButton:SetScript("OnClick", function()
    inventoryMenu:Hide()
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
end, 182)
trackerExpansionDropdown:SetPoint("TOPLEFT", trackerContainer, "TOPLEFT", 12, -50)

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
end, 182)
trackerProfessionDropdown:SetPoint("LEFT", trackerExpansionDropdown, "RIGHT", 10, 0)

-- Search box
local trackerSearchBox = CreateFrame("EditBox", nil, trackerContainer, "BackdropTemplate")
trackerSearchBox:SetSize(250, 30)
trackerSearchBox:SetPoint("TOPLEFT", trackerContainer, "TOPLEFT", 12, -10)
trackerSearchBox:SetAutoFocus(false)
trackerSearchBox:SetFontObject("GameFontHighlight")
trackerSearchBox:SetBackdrop(Theme.FlatBackdrop)
trackerSearchBox:SetBackdropColor(unpack(Theme.Colors.InputFill))
trackerSearchBox:SetBackdropBorderColor(unpack(Theme.Colors.ControlBorder))
trackerSearchBox:SetTextInsets(8, 30, 0, 0)  -- Add right padding for clear button

local trackerSearchPlaceholder = trackerSearchBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
trackerSearchPlaceholder:SetPoint("LEFT", trackerSearchBox, "LEFT", 8, 0)
trackerSearchPlaceholder:SetText("Search reagents...")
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
local inventorySummary = trackerContainer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
inventorySummary:SetPoint("TOPLEFT", trackerContainer, "TOPLEFT", 12, -120)
inventorySummary:SetFont(Theme.Font, Theme.Sizes.Small)
local collapseAll = CreateSmallButton(trackerContainer, "Collapse all", 90)
collapseAll:SetPoint("TOPRIGHT", trackerContainer, "TOPRIGHT", -12, -112)
local expandAll = CreateSmallButton(trackerContainer, "Expand all", 90)
expandAll:SetPoint("RIGHT", collapseAll, "LEFT", -5, 0)
local function SetInventoryCollapsed(value)
    for key in pairs(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents or {}) do
        collapsedCharacters[key] = value
        for _, suffix in ipairs({"_bags", "_reagentBank", "_bank"}) do
            collapsedSections[key .. suffix] = value
        end
    end
    UpdateTrackerDisplay()
end
expandAll:SetScript("OnClick", function() SetInventoryCollapsed(false) end)
collapseAll:SetScript("OnClick", function() SetInventoryCollapsed(true) end)
trackerBorderFrame:SetPoint("TOP", trackerContainer, "TOP", 0, -150)
trackerBorderFrame:SetPoint("LEFT", trackerContainer, "LEFT", 12, 0)
trackerBorderFrame:SetPoint("RIGHT", trackerContainer, "RIGHT", -12, 0)
trackerBorderFrame:SetPoint("BOTTOM", trackerContainer, "BOTTOM", 0, 10)
trackerBorderFrame:SetBackdrop({
    bgFile = nil,
    edgeFile = Theme.Textures.White,
    tile = false,
    tileSize = 0,
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
local noDataMessage = trackerScrollParent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
noDataMessage:SetPoint("TOPLEFT", trackerScrollParent, "TOPLEFT", 15, -20)
noDataMessage:SetWidth(300)
noDataMessage:SetJustifyH("LEFT")
noDataMessage:SetText(Theme.MarkupText("@{Gold}@No character data found!|r\n\n@{White}@Click 'Scan' to record this character's reagents.|r\n\nData will be saved across all your characters."))
noDataMessage:SetFont(Theme.Font, Theme.Sizes.Body)
noDataMessage:SetSpacing(4)

-- Collapsed state is declared before the action callbacks.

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

    local characterCount = 0
    for _, data in pairs(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents or {}) do
        if Controller.TrackerCharacterMatches(data, trackerSearchBox:GetText():lower()) then
            characterCount = characterCount + 1
        end
    end
    inventorySummary:SetText(characterCount .. " characters")
    if not RPReagentAgentTrackerDB or not RPReagentAgentTrackerDB.characterReagents or not next(RPReagentAgentTrackerDB.characterReagents) then
        trackerScrollChild:SetHeight(1)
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
        charHeaderFrame:SetSize(330, 35)
        local headerFill = charHeaderFrame:CreateTexture(nil, "BACKGROUND")
        headerFill:SetAllPoints()
        headerFill:SetColorTexture(unpack(Theme.Colors.SmallButtonFill))
        charHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 10, yOffset)

        local expandIcon = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        expandIcon:SetPoint("LEFT", charHeaderFrame, "LEFT", 5, 5)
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
        charHeader:SetFont(Theme.Font, Theme.Sizes.Subheading)

        -- Totals on second line
        local charTotals = charHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
            local scanTime = trackerScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            scanTime:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)
            scanTime:SetText(Theme.MarkupText("@{Muted}@Last scanned: ") .. (data.lastScan and date("%Y-%m-%d %H:%M", data.lastScan) or "Unknown") .. "|r")
            scanTime:SetFont(Theme.Font, Theme.Sizes.Small)
            yOffset = yOffset - 20

            -- Display bags (collapsible)
            if data.bags and next(data.bags) then
                local bagsKey = characterKey .. "_bags"
                local bagsHeaderFrame = CreateFrame("Button", nil, trackerScrollChild)
                bagsHeaderFrame:SetSize(280, 16)
                bagsHeaderFrame:SetPoint("TOPLEFT", trackerScrollChild, "TOPLEFT", 25, yOffset)

                local bagsIcon = bagsHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                bagsIcon:SetPoint("LEFT", bagsHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[bagsKey] == nil then
                    collapsedSections[bagsKey] = false
                end
                bagsIcon:SetText(collapsedSections[bagsKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                bagsIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local bagsLabel = bagsHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName)
                            itemText:SetPoint("RIGHT", itemFrame, "RIGHT", -55, 0)
                            itemText:SetJustifyH("LEFT")
                            itemText:SetWordWrap(false)
                            local quantityText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            quantityText:SetPoint("RIGHT", itemFrame, "RIGHT", 0, 0)
                            quantityText:SetFont(Theme.Font, Theme.Sizes.Small)
                            quantityText:SetText(count)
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

                local reagentBankIcon = reagentBankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                reagentBankIcon:SetPoint("LEFT", reagentBankHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[reagentBankKey] == nil then
                    collapsedSections[reagentBankKey] = false
                end
                reagentBankIcon:SetText(collapsedSections[reagentBankKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                reagentBankIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local reagentBankLabel = reagentBankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName)
                            itemText:SetPoint("RIGHT", itemFrame, "RIGHT", -55, 0)
                            itemText:SetJustifyH("LEFT")
                            itemText:SetWordWrap(false)
                            local quantityText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            quantityText:SetPoint("RIGHT", itemFrame, "RIGHT", 0, 0)
                            quantityText:SetFont(Theme.Font, Theme.Sizes.Small)
                            quantityText:SetText(count)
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

                local bankIcon = bankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                bankIcon:SetPoint("LEFT", bankHeaderFrame, "LEFT", 0, 0)
                -- Default to expanded if not set
                if collapsedSections[bankKey] == nil then
                    collapsedSections[bankKey] = false
                end
                bankIcon:SetText(collapsedSections[bankKey] and Theme.MarkupText("@{White}@+|r") or Theme.MarkupText("@{White}@-|r"))
                bankIcon:SetFont(Theme.Font, Theme.Sizes.Button)

                local bankLabel = bankHeaderFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

                            local itemText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            itemText:SetPoint("LEFT", itemFrame, "LEFT", 0, 0)
                            itemText:SetText(itemName)
                            itemText:SetPoint("RIGHT", itemFrame, "RIGHT", -55, 0)
                            itemText:SetJustifyH("LEFT")
                            itemText:SetWordWrap(false)
                            local quantityText = itemFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                            quantityText:SetPoint("RIGHT", itemFrame, "RIGHT", 0, 0)
                            quantityText:SetFont(Theme.Font, Theme.Sizes.Small)
                            quantityText:SetText(count)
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
    -- Only refresh if we're on the inventory tab and have tracker data
    if currentTab == "Inventory" and RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents and not updatePending then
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

settingsFrame:SetBackdrop(Theme.FlatBackdrop)
settingsFrame:SetBackdropColor(unpack(Theme.Colors.SettingsFill))
settingsFrame:SetBackdropBorderColor(unpack(Theme.Colors.WindowBorder))

-- Title
local settingsTitle = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
settingsTitle:SetPoint("TOP", settingsFrame, "TOP", 0, -15)
settingsTitle:SetText("RPReagentAgent")
settingsTitle:SetFont(Theme.Font, Theme.Sizes.Large)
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

-- Create tab buttons using the same appearance as the main window.
for i, tabName in ipairs(tabs) do
    local tabBtn
    tabBtn = Widgets.CreateTab(settingsFrame, tabName, i - 1, function()
        for _, panel in ipairs(tabPanels) do
            panel:Hide()
        end
        selectedTab = i
        tabPanels[i]:Show()
        for index, btn in ipairs(tabButtons) do
            btn:UpdateAppearance(index == selectedTab)
        end
    end, function()
        return selectedTab == i
    end)
    tabBtn:SetSize(140, 30)
    tabBtn:ClearAllPoints()
    tabBtn:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 10 + ((i - 1) * 145), -45)
    tabBtn:UpdateAppearance(i == selectedTab)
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

local scaleValueText = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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
    edgeSize = Theme.BorderSize,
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
    if scheduleFontRefresh then scheduleFontRefresh() end
end)

-- Scale info text
local scaleInfo = settingsPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
scaleInfo:SetPoint("TOP", scaleSlider, "BOTTOM", 0, -10)
scaleInfo:SetWidth(260)
scaleInfo:SetJustifyH("CENTER")
scaleInfo:SetText(Theme.MarkupText("@{Muted}@Adjust the size of the main window\n(0.5 = 50%, 1.0 = 100%, 1.5 = 150%)\n\n@{Gold}@Tip:|r Use 0.5, 0.75, 1.0, or 1.25 for best quality|r"))
scaleInfo:SetFont(Theme.Font, Theme.Sizes.Small)

-- Reset button
local resetButton = CreateModernButton(settingsPanel, "Reset to Default", Theme.Actions.Neutral, 140, 30)
resetButton:SetPoint("BOTTOM", settingsPanel, "BOTTOM", 0, 20)
resetButton:SetScript("OnClick", function()
    scaleSlider:SetValue(1.0)
end)

-- ========== HELP TAB CONTENT ==========
local helpPanel = tabPanels[2]

local helpTitle = helpPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
helpTitle:SetPoint("TOP", helpPanel, "TOP", 0, -15)
helpTitle:SetText("How to Use RPReagentAgent")
helpTitle:SetFont(Theme.Font, Theme.Sizes.Subheading)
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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

local helpText = helpScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
helpText:SetPoint("TOPLEFT", helpScrollChild, "TOPLEFT", 10, -10)
helpText:SetPoint("TOPRIGHT", helpScrollChild, "TOPRIGHT", -10, -10)
helpText:SetWidth(370)
helpText:SetJustifyH("LEFT")
helpText:SetText(Theme.MarkupText([[@{Success}@Inventory Tab:|r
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
  - Open bank and scan via Inventory tab to update cache
• Click "Withdraw Reagents" to withdraw from bank
• Use "Selected Only" to filter to selected recipes
• Quantities persist across profession window reopening

@{Success}@Slash Commands:|r
• /rpreagentagent check - Check reagents for selected recipes
• /rpreagentagent selected - Show saved selected recipes
• /rpreagentagent clear - Clear saved selected recipes
• /rpra check - Short form for check command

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
aboutTitle:SetFont(Theme.Font, Theme.Sizes.Subheading)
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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
    edgeSize = Theme.BorderSize,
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

local aboutText = aboutScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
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

-- Both windows must refresh even when hidden or their tabs are inactive.
scheduleFontRefresh = Typography.Watch(mainFrame, settingsFrame)

-- Initialize scale after saved variables are loaded
function RPReagentAgentGUI.InitializeScale()
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.scale then
        RPReagentAgentTrackerDB.scale = 1.0
    end

    mainFrame:SetScale(RPReagentAgentTrackerDB.scale)
    scheduleFontRefresh()

    -- Force frame to snap to pixel grid to prevent blurry borders
    mainFrame:SetClampedToScreen(true)

    if RPReagentAgentGUI.scaleSlider then
        RPReagentAgentGUI.scaleSlider:SetValue(RPReagentAgentTrackerDB.scale)
    end
    if RPReagentAgentGUI.scaleValueText then
        RPReagentAgentGUI.scaleValueText:SetText(string.format("%.2f", RPReagentAgentTrackerDB.scale))
    end
end
