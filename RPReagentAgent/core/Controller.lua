-- Application actions and frame-independent data queries.
-- This module takes plain values and notifies an attached view; it creates no frames.
local Agent = RPReagentAgent
local Controller = {}
Agent.Controller = Controller
local view

function Controller.AttachView(newView)
    view = newView
end

function Controller.NotifyView(action, ...)
    local handler = view and view[action]
    if type(handler) ~= "function" then return false end
    handler(...)
    return true
end

function Agent.OnTransferProgress(active, message)
    Controller.NotifyView("OnTransferProgress", active, message)
end

function Controller.RefreshLearnedRecipe(currentToon)
    if not view or not view.IsShown or not view.IsShown() then return end
    if view.selectedToon and view.selectedToon ~= currentToon then return end
    local profession = view.currentProfession
    local characters = RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes
    local recipes = profession and characters and characters[currentToon] and characters[currentToon][profession]
    if recipes then Controller.NotifyView("PopulateRecipeList", recipes, profession) end
end

function Controller.SaveMinimapPosition(x, y)
    RPReagentAgentTrackerDB = RPReagentAgentTrackerDB or {}
    RPReagentAgentTrackerDB.minimapButton = {x = x, y = y}
end

function Controller.GetMinimapPosition()
    RPReagentAgentTrackerDB = RPReagentAgentTrackerDB or {}
    if not RPReagentAgentTrackerDB.minimapButton then
        local angle = math.rad(225)
        local radius = 100
        Controller.SaveMinimapPosition(math.cos(angle) * radius, math.sin(angle) * radius)
    end
    return RPReagentAgentTrackerDB.minimapButton
end

function Controller.GetExcludeBoundItems()
    return Agent:GetExcludeBoundItems()
end

function Controller.SetExcludeBoundItems(exclude)
    Agent:SetExcludeBoundItems(exclude)
end

function Controller.Deposit(expansions, profession, tradeGoods, bankType)
    Agent:DepositReagents(expansions, profession, tradeGoods, bankType)
end

function Controller.Withdraw(expansions, profession, tradeGoods, bankType)
    Agent:WithdrawReagents(expansions, profession, tradeGoods, bankType)
end

function Controller.CancelTransfer()
    Agent:CancelTransfer()
end

-- Function to get all toons with scanned professions
function Controller.GetAllToonsWithProfessions()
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
function Controller.GetProfessionsForToon(characterName)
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

-- The learned, expansion, search, collection and selection filters are combined by AND.
function Controller.RecipeMatches(recipe, filters, selectedMatch)
    local matchesLearned
    if filters.showLearned and filters.showUnlearned then
        matchesLearned = true
    elseif filters.showLearned then
        matchesLearned = recipe.isLearned
    elseif filters.showUnlearned then
        matchesLearned = not recipe.isLearned
    else
        matchesLearned = false
    end
    local matchesCollection = true
    if filters.showCollected and filters.showNotCollected then
        matchesCollection = true
    elseif filters.showCollected or filters.showNotCollected then
        if recipe.isCollectible then
            if filters.showCollected then
                matchesCollection = recipe.isCollected
            else
                matchesCollection = not recipe.isCollected
            end
        else
            matchesCollection = false
        end
    end
    return not not (matchesLearned and recipe.expansion == filters.expansion
        and (filters.searchText == "" or recipe.recipeName:lower():find(filters.searchText, 1, true))
        and matchesCollection and selectedMatch)
end

function Controller.BuildRecipeSelection(entries)
    local selected = {}
    for _, entry in ipairs(entries) do
        local quantity = tonumber(entry.quantityText) or 1
        if quantity > 0 then
            selected[#selected + 1] = {name = entry.name, id = entry.id,
                reagents = entry.reagents, quantity = quantity}
        end
    end
    return selected
end

function Controller.CheckRecipes(selected)
    if #selected == 0 then
        print("|cFFFF0000RPReagentAgent:|r Please select at least one recipe!")
        return false
    end
    if not Agent.CheckCraftingReagents then
        print("|cFFFF0000RPReagentAgent:|r Reagent check function not available!")
        return false
    end
    Agent:CheckCraftingReagents(selected)
    return true
end

function Controller.WithdrawRecipes(selected, exactOnly)
    if #selected == 0 then
        print("|cFFFF0000RPReagentAgent:|r No recipes selected!")
        return false
    end
    if exactOnly then
        Agent:WithdrawExactRecipeAmounts(selected)
    else
        Agent:WithdrawAllRecipeReagents(selected)
    end
    return true
end

function Controller.GetTrackerCharacterKeys(characters)
    local keys = {}
    for key in pairs(characters) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return a:lower() < b:lower() end)
    return keys
end

function Controller.TrackerCharacterMatches(data, searchText)
    if searchText == "" then return true end
    for _, section in ipairs({"bags", "reagentBank", "bank"}) do
        for itemID in pairs(data[section] or {}) do
            C_Item.RequestLoadItemDataByID(itemID)
            local itemName = C_Item.GetItemInfo(itemID) or ""
            if itemName:lower():find(searchText, 1, true) then return true end
        end
    end
    return false
end

function Controller.GetTrackerItemName(itemID)
    C_Item.RequestLoadItemDataByID(itemID)
    return C_Item.GetItemInfo(itemID) or "Item #" .. itemID
end

local function CountKeys(items)
    local count = 0
    for _ in pairs(items or {}) do count = count + 1 end
    return count
end

function Controller.GetTrackerTotals(data)
    return CountKeys(data.bags), CountKeys(data.reagentBank), CountKeys(data.bank)
end
