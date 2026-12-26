RPReagentAgent = {}

RPReagentAgentDB = RPReagentAgentDB or {}

-- Recipe cache per profession
RPReagentAgent.RecipeCache = {}  -- Format: {["Leatherworking"] = {recipes}, ["Alchemy"] = {recipes}, ...}

RPReagentAgent.ExpansionData = {
    ["All"] = {name = "All Expansions"},
    ["Classic"] = {name = "Classic"},
    ["TBC"] = {name = "The Burning Crusade"},
    ["WotLK"] = {name = "Wrath of the Lich King"},
    ["Cataclysm"] = {name = "Cataclysm"},
    ["MoP"] = {name = "Mists of Pandaria"},
    ["WoD"] = {name = "Warlords of Draenor"},
    ["Legion"] = {name = "Legion"},
    ["BfA"] = {name = "Battle for Azeroth"},
    ["Shadowlands"] = {name = "Shadowlands"},
    ["Dragonflight"] = {name = "Dragonflight"},
    ["TWW"] = {name = "The War Within"},
    ["Midnight"] = {name = "Midnight"}
}

RPReagentAgent.TradeGoodsData = {
    ["All"] = {name = "All Trade Goods", subclassID = nil},
    ["Cloth"] = {name = "Cloth", subclassID = 5},
    ["Elemental"] = {name = "Elemental", subclassID = 10},
    ["Enchanting"] = {name = "Enchanting", subclassID = 12},
    ["Inscription"] = {name = "Inscription", subclassID = 16},
    ["Herbs"] = {name = "Herbs", subclassID = 9},
    ["Jewelcrafting"] = {name = "Jewelcrafting", subclassID = 4},
    ["Leather"] = {name = "Leather", subclassID = 6},
    ["Lumber"] = {name = "Lumber", subclassID = 17},
    ["Cooking"] = {name = "Cooking", subclassID = 8},
    ["MetalStone"] = {name = "Metal & Stone", subclassID = 7},
    ["OptionalReagents"] = {name = "Optional Reagents", subclassID = 1},
    ["Parts"] = {name = "Parts", subclassID = 1},
    ["Other"] = {name = "Other", subclassID = 11}
}

-- Keep ProfessionData for backward compatibility (maps to TradeGoodsData)
RPReagentAgent.ProfessionData = RPReagentAgent.TradeGoodsData

-- Recipe source database (recipeID -> source info)
-- This will be populated over time with community contributions
-- Community members can contribute by adding entries in this format
RPReagentAgent.RecipeSources = {
    -- Example format:
    -- [recipeID] = {
    --     type = "Vendor" | "Drop" | "Trainer" | "Quest" | "Discovery" | "World Drop",
    --     source = "NPC Name or Item Name",
    --     location = "Zone Name",
    --     coords = "X, Y" (optional),
    --     notes = "Additional info" (optional)
    -- }
    
    -- Example entries (replace with actual recipe IDs as discovered):
    -- These are placeholder examples - actual recipe IDs need to be added
    -- Users can look up recipe IDs on Wowhead and contribute them
    
    -- To add your own recipe sources:
    -- 1. Find the recipe ID (hover over recipe in-game or check Wowhead)
    -- 2. Add an entry following the format above
    -- 3. Share with the community!
}

local function IsReagent(itemID)
    if not itemID then return false end
    
    local itemName, itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, 
          itemStackCount, itemEquipLoc, iconFileDataID, sellPrice, classID, subclassID = C_Item.GetItemInfo(itemID)
    
    if not classID then return false end
    
    -- Exclude actual weapons (classID 2) and armor (classID 4)
    if classID == 2 or classID == 4 then
        return false
    end
    
    -- Exclude profession tools (fishing poles, mining picks, etc.)
    if itemEquipLoc == "INVTYPE_PROFESSION_TOOL" then
        return false
    end
    
    if classID == 7 or classID == 19 then
        return true
    end
    return false
end

local expansionIDMap = {
    [0] = "Classic",
    [1] = "TBC",
    [2] = "WotLK",
    [3] = "Cataclysm",
    [4] = "MoP",
    [5] = "WoD",
    [6] = "Legion",
    [7] = "BfA",
    [8] = "Shadowlands",
    [9] = "Dragonflight",
    [10] = "TWW",
    [11] = "Midnight",
}

local function GetItemExpansion(itemID)
    if not itemID then return "Classic" end
    
    -- C_Item.GetItemInfo returns: name, link, quality, iLevel, reqLevel, class, subclass, maxStack, equipSlot, texture, vendorPrice, classID, subclassID, bindType, expacID, setID, isCraftingReagent
    local _, _, _, _, _, _, _, _, _, _, _, _, _, _, expansionID = C_Item.GetItemInfo(itemID)
    
    if expansionID and expansionIDMap[expansionID] then
        return expansionIDMap[expansionID]
    end
    
    return "Classic"
end

local function MatchesExpansionFilter(itemID, selectedExpansions)
    if not itemID then return false end
    
    -- If no expansions selected, include everything
    if not selectedExpansions or not next(selectedExpansions) then return true end
    
    local itemExpansion = GetItemExpansion(itemID)
    -- Check if item's expansion is in the selected list
    return selectedExpansions[itemExpansion] == true
end

local professionSubTypeMap = {
    ["Skinning"] = { ["Leather"] = true, ["Hide"] = true, ["Scale"] = true },
    ["Mining"] = { ["Metal & Stone"] = true, ["Ore"] = true, ["Bar"] = true },
    ["Herbalism"] = { ["Herb"] = true, ["Elemental"] = true },
    ["Enchanting"] = { ["Enchanting"] = true },
    ["Inscription"] = { ["Inscription"] = true },
    ["Jewelcrafting"] = { ["Jewelcrafting"] = true, ["Gem"] = true },
    ["Alchemy"] = { ["Alchemy"] = true, ["Herb"] = true },
    ["Blacksmithing"] = { ["Metal & Stone"] = true },
    ["Engineering"] = { ["Parts"] = true, ["Metal & Stone"] = true },
    ["Leatherworking"] = { ["Leather"] = true, ["Hide"] = true, ["Scale"] = true },
    ["Tailoring"] = { ["Cloth"] = true },
    ["Cooking"] = { ["Cooking"] = true, ["Meat"] = true },
    ["Fishing"] = { ["Fish"] = true },
}

local function GetItemProfession(itemID)
    if not itemID then return nil end
    
    local itemName, itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, 
          itemStackCount, itemEquipLoc, iconFileDataID, sellPrice, classID, subclassID = C_Item.GetItemInfo(itemID)
    
    if not classID or not subclassID then return nil end
    
    -- Only process Trade Goods (classID 7) and Reagents (classID 19)
    if classID ~= 7 and classID ~= 19 then
        return nil
    end
    
    -- Map subclassID to trade good category
    for key, data in pairs(RPReagentAgent.TradeGoodsData) do
        if key ~= "All" and data.subclassID == subclassID then
            return key
        end
    end
    
    return "Other"
end

local function MatchesProfessionFilter(itemID, professionFilter)
    if not itemID or professionFilter == "All" then return true end
    
    local tradeGoodCategory = GetItemProfession(itemID)
    if not tradeGoodCategory then
        return false
    end
    
    -- Map professions to their relevant trade goods categories
    local professionToTradeGoods = {
        ["Alchemy"] = {"Herbs", "Elemental", "Cooking"},
        ["Blacksmithing"] = {"MetalStone"},
        ["Enchanting"] = {"Enchanting"},
        ["Engineering"] = {"MetalStone", "Parts"},
        ["Herbalism"] = {"Herbs"},
        ["Inscription"] = {"Inscription", "Herbs"},
        ["Jewelcrafting"] = {"Jewelcrafting", "MetalStone"},
        ["Leatherworking"] = {"Leather"},
        ["Mining"] = {"MetalStone"},
        ["Skinning"] = {"Leather"},
        ["Tailoring"] = {"Cloth"},
        ["Cooking"] = {"Cooking"},
        ["Fishing"] = {"Cooking"}
    }
    
    local validCategories = professionToTradeGoods[professionFilter]
    if validCategories then
        for _, category in ipairs(validCategories) do
            if tradeGoodCategory == category then
                return true
            end
        end
    end
    
    return false
end

local function ShouldExcludeItem(itemID, excludedProfessions)
    -- If no checkboxes are checked, include everything
    if not itemID or not excludedProfessions or not next(excludedProfessions) then return false end
    
    local itemProfession = GetItemProfession(itemID)
    if not itemProfession then
        return false
    end
    
    -- INVERTED LOGIC: Exclude if NOT checked (unchecked items are excluded)
    -- If the item's trade good is NOT in the list (or is nil), it should be excluded
    return excludedProfessions[itemProfession] ~= true
end

local playerBags = {5, 0, 1, 2, 3, 4}
local depositSources = {5, 4, 3, 2, 1, 0}

local function transferReady(self)
    if self.TransferQueue.active then
        print("RP Reagent Agent: A transfer is already running.")
        return false
    end
    if not self:IsBankOpen() then
        print("RP Reagent Agent: Open the bank first.")
        return false
    end
    return true
end

local function soulbound(bag, slot)
    local tooltip = C_TooltipInfo.GetBagItem(bag, slot)
    for _, line in ipairs(tooltip and tooltip.lines or {}) do
        if line.leftText and (line.leftText == ITEM_SOULBOUND or line.leftText == ITEM_BIND_ON_PICKUP or line.leftText == "Soulbound") then
            return true
        end
    end
    return false
end

local function collectTasks(bags, getAmount)
    local tasks = {}
    for _, bag in ipairs(bags) do
        for slot = C_Container.GetContainerNumSlots(bag) or 0, 1, -1 do
            local item = C_Container.GetContainerItemInfo(bag, slot)
            if item and item.itemID and item.stackCount then
                local amount = getAmount(item, bag, slot)
                if amount and amount > 0 then
                    tasks[#tasks + 1] = {
                        bag = bag, slot = slot, id = item.itemID, count = item.stackCount,
                        amount = math.min(amount, item.stackCount), link = item.hyperlink
                    }
                end
            end
        end
    end
    return tasks
end

local function reverseBags(bags)
    local result = {}
    for i = #bags, 1, -1 do result[#result + 1] = bags[i] end
    return result
end

local function filterAmount(expansions, profession, exclusions, skipSoulbound)
    if type(expansions) ~= "table" then expansions = {} end
    profession = profession or "All"
    if type(exclusions) ~= "table" then exclusions = {} end
    return function(item, bag, slot)
        local id = item.itemID
        if IsReagent(id) and MatchesExpansionFilter(id, expansions) and
           MatchesProfessionFilter(id, profession) and not ShouldExcludeItem(id, exclusions) and
           (not skipSoulbound or not soulbound(bag, slot)) then
            return item.stackCount
        end
    end
end

function RPReagentAgent:DepositReagents(selectedExpansions, professionFilter, excludedProfessions, bankType)
    if not transferReady(self) then return end
    local banks = self:TransferBankBags(bankType or "Bank")
    local tasks = collectTasks(depositSources, filterAmount(selectedExpansions, professionFilter, excludedProfessions, false))
    self:StartTransfer("Deposit", tasks, banks)
end

function RPReagentAgent:WithdrawReagents(selectedExpansions, professionFilter, excludedProfessions, bankType)
    if not transferReady(self) then return end
    local banks = self:TransferBankBags(bankType or "Bank")
    if #banks == 0 then print("RP Reagent Agent: No accessible source bank tabs."); return end
    local tasks = collectTasks(reverseBags(banks), filterAmount(selectedExpansions, professionFilter, excludedProfessions, true))
    self:StartTransfer("Withdraw", tasks, playerBags)
end

function RPReagentAgent:IsBankOpen()
    return BankFrame and BankFrame:IsShown()
end

SLASH_RPREAGENTAGENT1 = "/rpa"
SLASH_RPREAGENTAGENT2 = "/rpreagentagent"
SlashCmdList["RPREAGENTAGENT"] = function(msg)
    local command, arg1, arg2 = strsplit(" ", msg)
    command = command and command:lower() or ""
    
    if command == "deposit" then
        RPReagentAgent:DepositReagents(arg1, arg2)
    elseif command == "withdraw" then
        RPReagentAgent:WithdrawReagents(arg1, arg2)
    elseif command == "clearrecipes" then
        RPReagentAgent.RecipeCache = {}
        if RPReagentAgentDB then
            RPReagentAgentDB.cachedRecipes = nil
        end
        if RPReagentAgentGUI and RPReagentAgentGUI.PopulateRecipeList then
            RPReagentAgentGUI.PopulateRecipeList(nil)
        end
        print("|cFF00FF00RPReagentAgent:|r Recipe cache cleared!")
    else
        if RPReagentAgentGUI and RPReagentAgentGUI.Toggle then
            RPReagentAgentGUI.Toggle()
        end
    end
end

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
icon:SetTexture("Interface\\AddOns\\RPReagentAgent\\assets\\RBM_64x64")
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

    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    RPReagentAgentTrackerDB.minimapButton = { x = x, y = y }
end)

minimapButton:SetScript("OnClick", function(self, button)
    if button == "LeftButton" then
        if RPReagentAgentGUI and RPReagentAgentGUI.Toggle then
            RPReagentAgentGUI.Toggle()
        end
    elseif button == "RightButton" then
        if RPReagentAgentGUI and RPReagentAgentGUI.ToggleSettings then
            RPReagentAgentGUI.ToggleSettings()
        end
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

-- Auto-open GUI when bank opens
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:SetScript("OnEvent", function(self, event)
    if event == "BANKFRAME_OPENED" then
        if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.autoOpen and RPReagentAgentGUI then
            RPReagentAgentGUI:Show()
        end
    end
end)

-- ========== RECIPE SYSTEM ==========

local function recipeNeeds(recipeList, exact, subtractHeld)
    local needs = {}
    for _, recipe in ipairs(recipeList or {}) do
        for _, reagent in ipairs(recipe.reagents or {}) do
            if reagent.itemID then
                needs[reagent.itemID] = (needs[reagent.itemID] or 0) +
                    (reagent.quantity or 1) * (recipe.quantity or 1)
            end
        end
    end
    if exact and subtractHeld then
        for id, count in pairs(needs) do
            needs[id] = math.max(0, count - (C_Item.GetItemCount(id, false, false, false) or 0))
        end
    end
    return needs
end
local function recipeTransfer(self, recipeList, exact, subtractHeld, excludeSoulbound, destinationBags)
    if not transferReady(self) then return end
    if not recipeList or #recipeList == 0 then print("RP Reagent Agent: No recipes selected."); return end
    local banks = self:TransferBankBags("Both")
    if #banks == 0 then print("RP Reagent Agent: No accessible source bank tabs."); return end
    local needs = recipeNeeds(recipeList, exact, subtractHeld)
    local tasks = collectTasks(reverseBags(banks), function(item, bag, slot)
        local needed = needs[item.itemID]
        if not needed or (excludeSoulbound and soulbound(bag, slot)) then return end
        if not exact then return item.stackCount end
        local amount = math.min(needed, item.stackCount)
        needs[item.itemID] = needed - amount
        return amount
    end)
    self:StartTransfer(exact and "Recipe amounts" or "Recipe withdrawal", tasks, destinationBags or playerBags)
end
function RPReagentAgent:WithdrawAllRecipeReagents(recipeList)
    recipeTransfer(self, recipeList, false, false, false)
end
function RPReagentAgent:WithdrawExactRecipeAmounts(recipeList)
    recipeTransfer(self, recipeList, true, true, false)
end

function RPReagentAgent:ScanRecipes()
    if not C_TradeSkillUI or not C_TradeSkillUI.IsTradeSkillReady() then
        print("|cFFFF0000RPReagentAgent:|r Please open your profession window first!")
        return false
    end
    
    -- Get current profession name
    local professionInfo = C_TradeSkillUI.GetBaseProfessionInfo()
    local professionName = "Unknown"
    if professionInfo and professionInfo.professionName then
        professionName = professionInfo.professionName
    end
    
    local recipes = {}
    local recipeIDs = C_TradeSkillUI.GetAllRecipeIDs()

    if not recipeIDs or #recipeIDs == 0 then
        print("|cFFFFFF00RPReagentAgent:|r No recipes found. Make sure a profession window is open.")
        return false
    end

    for _, recipeID in ipairs(recipeIDs) do
        local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeID)
        if recipeInfo and recipeInfo.name then
            local shouldSkip = false
            
            -- Skip "Recraft Equipment" and other non-craftable recipes
            if recipeInfo.name == "Recraft Equipment" then
                shouldSkip = true
            end
            
            -- Skip recipes from "Appendix" category
            if not shouldSkip and recipeInfo.categoryID then
                local categoryData = C_TradeSkillUI.GetCategoryInfo(recipeInfo.categoryID)
                if categoryData and categoryData.name and categoryData.name:lower():find("appendix") then
                    shouldSkip = true
                end
                
                -- Also check parent category
                if not shouldSkip and categoryData and categoryData.parentCategoryID then
                    local parentData = C_TradeSkillUI.GetCategoryInfo(categoryData.parentCategoryID)
                    if parentData and parentData.name and parentData.name:lower():find("appendix") then
                        shouldSkip = true
                    end
                end
            end
            
            if not shouldSkip then
                local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false)
            local reagents = {}
            
            if schematic and schematic.reagentSlotSchematics then
                local addedReagents = {}  -- Track added reagents to avoid duplicates
                
                for _, reagentSlot in ipairs(schematic.reagentSlotSchematics) do
                    -- Only include required reagents (dataSlotType 0 or 1), skip optional finishing reagents
                    local isRequired = reagentSlot.required or (reagentSlot.dataSlotType and reagentSlot.dataSlotType <= 1)
                    
                    if isRequired and reagentSlot.reagents and #reagentSlot.reagents > 0 then
                        -- Use the first reagent in the slot (they're alternatives)
                        local reagent = reagentSlot.reagents[1]
                        if reagent.itemID and not addedReagents[reagent.itemID] then
                            -- Fetch item name from server
                            local itemName = C_Item.GetItemInfo(reagent.itemID)
                            
                            table.insert(reagents, {
                                itemID = reagent.itemID,
                                name = itemName,  -- Cache the name
                                quantity = reagentSlot.quantityRequired or 1
                            })
                            addedReagents[reagent.itemID] = true
                        end
                    end
                end
            end
            
            -- Determine recipe expansion from category hierarchy
            local recipeExpansion = "Classic"
            if recipeInfo.categoryID then
                local categoryData = C_TradeSkillUI.GetCategoryInfo(recipeInfo.categoryID)
                if categoryData then
                    -- Check current category first (more specific)
                    local searchName = ""
                    if categoryData.name then
                        searchName = categoryData.name:lower()
                    end

                    -- If current category doesn't have expansion name, check parent
                    if not (searchName:find("midnight") or searchName:find("war within") or searchName:find("dragonflight") or searchName:find("shadowlands") or searchName:find("battle for azeroth") or searchName:find("legion") or searchName:find("warlords") or searchName:find("pandaria") or searchName:find("cataclysm") or searchName:find("wrath") or searchName:find("northrend") or searchName:find("lich king") or searchName:find("burning crusade") or searchName:find("outland") or searchName:find("tbc")) then
                        if categoryData.parentCategoryID then
                            local parentData = C_TradeSkillUI.GetCategoryInfo(categoryData.parentCategoryID)
                            if parentData and parentData.name then
                                searchName = parentData.name:lower()
                            end
                        end
                    end

                    -- Match expansion names (works for Patterns, Plans, Recipes, Schematics, Techniques, Designs, Formulas)
                    if searchName:find("midnight") then
                        recipeExpansion = "Midnight"
                    elseif searchName:find("war within") or searchName:find("khaz algar") or searchName:find("the war within") then
                        recipeExpansion = "TWW"
                    elseif searchName:find("dragonflight") or searchName:find("dragon isle") then
                        recipeExpansion = "Dragonflight"
                    elseif searchName:find("shadowlands") then
                        recipeExpansion = "Shadowlands"
                    elseif searchName:find("battle for azeroth") or searchName:find("bfa") or searchName:find("kul tiran") or searchName:find("zandalari") then
                        recipeExpansion = "BfA"
                    elseif searchName:find("legion") then
                        recipeExpansion = "Legion"
                    elseif searchName:find("warlords") or searchName:find("draenor") then
                        recipeExpansion = "WoD"
                    elseif searchName:find("pandaria") or searchName:find("mop") or searchName:find("mists of pandaria") then
                        recipeExpansion = "MoP"
                    elseif searchName:find("cataclysm") then
                        recipeExpansion = "Cataclysm"
                    elseif searchName:find("wrath") or searchName:find("northrend") or searchName:find("lich king") then
                        recipeExpansion = "WotLK"
                    elseif searchName:find("burning crusade") or searchName:find("outland") or searchName:find("tbc") then
                        recipeExpansion = "TBC"
                    end
                end
            end
            
            -- Extract source information for unlearned recipes
            local sourceInfo = nil
            if not recipeInfo.learned then
                local sourceText = nil
                
                -- Try C_TradeSkillUI.GetRecipeSourceText if available
                if C_TradeSkillUI.GetRecipeSourceText then
                    sourceText = C_TradeSkillUI.GetRecipeSourceText(recipeID)
                end
                
                -- If that didn't work, try recipeInfo.sourceText
                if not sourceText and recipeInfo.sourceText then
                    sourceText = recipeInfo.sourceText
                end
                
                if sourceText and sourceText ~= "" then
                    sourceInfo = {
                        sourceText = sourceText
                    }
                end
            end
            
            -- Check if recipe output is collectible
            local isCollected = false
            local isCollectible = false
            if schematic and schematic.outputItemID then
                local itemID = schematic.outputItemID
                
                -- Cache item info to ensure it's loaded
                C_Item.RequestLoadItemDataByID(itemID)
                
                -- Check if item is in a collection (pets, mounts, toys, transmog, housing decor, etc.)
                
                -- Check for toys
                if C_ToyBox and C_ToyBox.GetToyInfo(itemID) then
                    isCollectible = true
                    isCollected = PlayerHasToy(itemID)
                end
                
                -- Check for mounts
                if not isCollectible and C_MountJournal and C_MountJournal.GetMountFromItem then
                    local mountID = C_MountJournal.GetMountFromItem(itemID)
                    if mountID then
                        isCollectible = true
                        local _, _, _, _, _, _, _, _, _, _, isCollectedMount = C_MountJournal.GetMountInfoByID(mountID)
                        isCollected = isCollectedMount or false
                    end
                end
                
                -- Check for battle pets
                if not isCollectible and C_PetJournal and C_PetJournal.GetPetInfoByItemID then
                    local _, _, isCollectedPet = C_PetJournal.GetPetInfoByItemID(itemID)
                    if isCollectedPet ~= nil then
                        isCollectible = true
                        isCollected = isCollectedPet
                    end
                end
                
                -- Check for transmog
                if not isCollectible and C_TransmogCollection then
                    -- Try to get item appearance ID directly
                    local itemAppearanceID, itemModifiedAppearanceID = C_TransmogCollection.GetItemInfo(itemID)
                    if itemAppearanceID then
                        isCollectible = true
                        -- Check if THIS SPECIFIC ITEM is collected (not just the appearance)
                        local sources = C_TransmogCollection.GetAppearanceSources(itemAppearanceID)
                        if sources then
                            for _, sourceID in ipairs(sources) do
                                -- Validate sourceID is within valid range
                                if sourceID and type(sourceID) == "number" and sourceID >= -2147483648 and sourceID <= 2147483647 then
                                    local sourceInfo = C_TransmogCollection.GetSourceInfo(sourceID)
                                    -- Check if this source is from our specific item
                                    if sourceInfo and sourceInfo.itemID == itemID then
                                        isCollected = sourceInfo.isCollected
                                        break
                                    end
                                end
                            end
                        end
                    end
                end
                
                -- Check for housing decor (new in TWW)
                if not isCollectible then
                    local itemName, _, itemRarity, _, _, itemType, itemSubType, _, _, _, _, itemClassID, itemSubClassID = C_Item.GetItemInfo(itemID)
                    
                    -- Housing decor items have Type: "Housing" and SubType: "Decor" (ClassID: 20)
                    if itemType == "Housing" and itemSubType == "Decor" then
                        isCollectible = true
                        -- Try to check collection status using C_HousingCatalog
                        if C_HousingCatalog and C_HousingCatalog.GetCatalogEntryInfoByItem then
                            local catalogInfo = C_HousingCatalog.GetCatalogEntryInfoByItem(itemID)
                            if catalogInfo then
                                -- Use totalNumStored to determine if collected
                                isCollected = catalogInfo.totalNumStored and catalogInfo.totalNumStored > 0
                            else
                                isCollected = false
                            end
                        else
                            isCollected = false
                        end
                    end
                end
            end

            table.insert(recipes, {
                id = recipeID,
                name = recipeInfo.name,
                isLearned = recipeInfo.learned,
                expansion = recipeExpansion,
                reagents = reagents,
                sourceInfo = sourceInfo,
                isCollectible = isCollectible,
                isCollected = isCollected
            })
            end  -- Close if not shouldSkip
        end  -- Close if recipeInfo and recipeInfo.name
    end
    
    -- Cache the recipes in memory and SavedVariables by profession
    self.RecipeCache[professionName] = recipes
    
    -- Save to account-wide database per character
    local characterName = UnitName("player") .. "-" .. GetRealmName()
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.characterRecipes then RPReagentAgentTrackerDB.characterRecipes = {} end
    if not RPReagentAgentTrackerDB.characterRecipes[characterName] then
        RPReagentAgentTrackerDB.characterRecipes[characterName] = {}
    end
    RPReagentAgentTrackerDB.characterRecipes[characterName][professionName] = recipes
    
    -- Also save to per-character database for backwards compatibility
    if not RPReagentAgentDB then RPReagentAgentDB = {} end
    if not RPReagentAgentDB.cachedRecipes then RPReagentAgentDB.cachedRecipes = {} end
    RPReagentAgentDB.cachedRecipes[professionName] = recipes
    
    -- Update GUI
    if RPReagentAgentGUI and RPReagentAgentGUI.PopulateRecipeList then
        RPReagentAgentGUI.PopulateRecipeList(recipes, professionName)
    end
    
    print("|cFF00FF00RPReagentAgent:|r Scanned " .. #recipes .. " " .. professionName .. " recipes!")
    return true, professionName
end

-- Load cached recipes on startup
function RPReagentAgent:LoadCachedRecipes()
    if RPReagentAgentDB and RPReagentAgentDB.cachedRecipes then
        local hasRecipes = false
        local totalRecipes = 0
        
        -- Check if it's the new format (table of professions) or old format (array)
        if type(RPReagentAgentDB.cachedRecipes) == "table" then
            -- Check if it's profession-based (has string keys) or old array format
            local firstKey = next(RPReagentAgentDB.cachedRecipes)
            if type(firstKey) == "string" then
                -- New format: profession-based
                self.RecipeCache = RPReagentAgentDB.cachedRecipes
                for profName, recipes in pairs(self.RecipeCache) do
                    if type(recipes) == "table" and #recipes > 0 then
                        hasRecipes = true
                        totalRecipes = totalRecipes + #recipes
                    end
                end
            elseif type(firstKey) == "number" then
                -- Old format: convert to new format (assume current profession)
                self.RecipeCache = {["Unknown"] = RPReagentAgentDB.cachedRecipes}
                hasRecipes = #RPReagentAgentDB.cachedRecipes > 0
                totalRecipes = #RPReagentAgentDB.cachedRecipes
            end
        end
        
        if hasRecipes then
            -- Update GUI with first available profession
            if RPReagentAgentGUI and RPReagentAgentGUI.LoadAllProfessions then
                RPReagentAgentGUI.LoadAllProfessions(self.RecipeCache)
            end
            
            print("|cFF00FF00RPReagentAgent:|r Loaded " .. totalRecipes .. " cached recipes!")
            return true
        end
    end
    
    -- No cached recipes, show instructional message
    if RPReagentAgentGUI and RPReagentAgentGUI.PopulateRecipeList then
        RPReagentAgentGUI.PopulateRecipeList(nil)
    end
    return false
end

function RPReagentAgent:WithdrawRecipeMaterials(selectedRecipeNames, exactOnly, professionName)
    local selected = {}
    local wanted = {}
    for _, name in ipairs(selectedRecipeNames or {}) do wanted[name] = true end
    for _, recipe in ipairs(self.RecipeCache[professionName] or {}) do
        if wanted[recipe.name] then selected[#selected + 1] = recipe end
    end
    recipeTransfer(self, selected, exactOnly, false, true, {0, 1, 2, 3, 4})
end

-- Register event to scan recipes when profession window opens
local professionFrame = CreateFrame("Frame")
professionFrame:RegisterEvent("TRADE_SKILL_SHOW")
professionFrame:RegisterEvent("NEW_RECIPE_LEARNED")
professionFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "TRADE_SKILL_SHOW" then
        -- Small delay to ensure profession data is loaded
        C_Timer.After(0.5, function()
            RPReagentAgent:ScanRecipes()
        end)
    elseif event == "NEW_RECIPE_LEARNED" then
        local recipeID, recipeLevel, baseRecipeID = ...
        if not recipeID then return end

        local updated = false
        local recipeName = "Unknown Recipe"
        local currentToon = UnitName("player") .. "-" .. GetRealmName()

        -- Bypass C_TradeSkillUI - directly flip the boolean in the account-wide cache
        if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterRecipes and
           RPReagentAgentTrackerDB.characterRecipes[currentToon] then
            for professionName, recipes in pairs(RPReagentAgentTrackerDB.characterRecipes[currentToon]) do
                for _, recipe in ipairs(recipes) do
                    if recipe.id == recipeID then
                        recipe.isLearned = true
                        recipeName = recipe.name or recipeName
                        updated = true
                        break
                    end
                end
                if updated then break end
            end
        end

        -- Also update the in-memory cache
        for professionName, recipes in pairs(RPReagentAgent.RecipeCache) do
            for _, recipe in ipairs(recipes) do
                if recipe.id == recipeID then
                    recipe.isLearned = true
                    recipeName = recipe.name or recipeName
                    break
                end
            end
        end

        -- Update per-character cache as well
        if not RPReagentAgentDB then RPReagentAgentDB = {} end
        RPReagentAgentDB.cachedRecipes = RPReagentAgent.RecipeCache

        -- Update GUI if the addon is open
        if updated then
            if RPReagentAgentGUI and RPReagentAgentGUI.PopulateRecipeList then
                local mainFrame = _G["RPReagentAgentMainFrame"]
                if mainFrame and mainFrame:IsShown() then
                    -- Trigger a recipe list refresh if viewing current character
                    if RPReagentAgentGUI.selectedToon == currentToon or not RPReagentAgentGUI.selectedToon then
                        local currentProfession = RPReagentAgentGUI.currentProfession
                        if currentProfession and RPReagentAgentTrackerDB.characterRecipes[currentToon] and
                           RPReagentAgentTrackerDB.characterRecipes[currentToon][currentProfession] then
                            RPReagentAgentGUI.PopulateRecipeList(RPReagentAgentTrackerDB.characterRecipes[currentToon][currentProfession], currentProfession)
                        end
                    end
                end
            end
            print("|cFF00FF00RPReagentAgent:|r Successfully marked " .. recipeName .. " (" .. recipeID .. ") as Learned!")
        else
            print("|cFFFF0000RPReagentAgent:|r Recipe ID " .. recipeID .. " was learned, but hasn't been cached yet. Open your profession window to scan.")
        end
    end
end)

-- ========== CHARACTER TRACKER FUNCTIONS ==========

function RPReagentAgent:ScanCharacterReagents(silent)
    if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
    if not RPReagentAgentTrackerDB.characterReagents then RPReagentAgentTrackerDB.characterReagents = {} end
    
    local playerName = UnitName("player")
    local realmName = GetRealmName()
    local characterKey = playerName .. "-" .. realmName
    
    -- Initialize character data
    RPReagentAgentTrackerDB.characterReagents[characterKey] = {
        lastScan = time(),
        bags = {},
        reagentBank = {},
        bank = {},
        warbank = {}
    }

    local bagsData = {}
    local reagentBankData = {}
    local bankData = {}
    local warbankData = {}
    
    -- Scan player bags (0-4)
    for bag = 0, 4 do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            for slot = 1, numSlots do
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and IsReagent(itemID) then
                    local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                    local stackCount = itemInfo and itemInfo.stackCount or 1
                    
                    if not bagsData[itemID] then
                        bagsData[itemID] = 0
                    end
                    bagsData[itemID] = bagsData[itemID] + stackCount
                end
            end
        end
    end
    
    -- Scan reagent bag (5)
    local reagentBagNumSlots = C_Container.GetContainerNumSlots(5)
    if reagentBagNumSlots and reagentBagNumSlots > 0 then
        for slot = 1, reagentBagNumSlots do
            local itemID = C_Container.GetContainerItemID(5, slot)
            if itemID and IsReagent(itemID) then
                local itemInfo = C_Container.GetContainerItemInfo(5, slot)
                local stackCount = itemInfo and itemInfo.stackCount or 1
                
                if not reagentBankData[itemID] then
                    reagentBankData[itemID] = 0
                end
                reagentBankData[itemID] = reagentBankData[itemID] + stackCount
            end
        end
    end
    
    -- Scan bank (6-11) if open
    if self:IsBankOpen() then
        for bag = 6, 11 do
            local numSlots = C_Container.GetContainerNumSlots(bag)
            if numSlots and numSlots > 0 then
                for slot = 1, numSlots do
                    local itemID = C_Container.GetContainerItemID(bag, slot)
                    if itemID and IsReagent(itemID) then
                        local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                        local stackCount = itemInfo and itemInfo.stackCount or 1

                        if not bankData[itemID] then
                            bankData[itemID] = 0
                        end
                        bankData[itemID] = bankData[itemID] + stackCount
                    end
                end
            end
        end
    end

    -- Scan warbank (AccountBankTab 1-5)
    for i = 1, 5 do
        local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
        if warbankBag then
            local numSlots = C_Container.GetContainerNumSlots(warbankBag)
            if numSlots and numSlots > 0 then
                for slot = 1, numSlots do
                    local itemID = C_Container.GetContainerItemID(warbankBag, slot)
                    if itemID and IsReagent(itemID) then
                        local itemInfo = C_Container.GetContainerItemInfo(warbankBag, slot)
                        local stackCount = itemInfo and itemInfo.stackCount or 1

                        if not warbankData[itemID] then
                            warbankData[itemID] = 0
                        end
                        warbankData[itemID] = warbankData[itemID] + stackCount
                    end
                end
            end
        end
    end

    -- Save data
    RPReagentAgentTrackerDB.characterReagents[characterKey].bags = bagsData
    RPReagentAgentTrackerDB.characterReagents[characterKey].reagentBank = reagentBankData
    RPReagentAgentTrackerDB.characterReagents[characterKey].bank = bankData
    RPReagentAgentTrackerDB.characterReagents[characterKey].warbank = warbankData
    
    local totalBags = 0
    local totalRPReagentAgent = 0
    local totalBank = 0
    local totalWarbank = 0
    for _ in pairs(bagsData) do totalBags = totalBags + 1 end
    for _ in pairs(reagentBankData) do totalRPReagentAgent = totalRPReagentAgent + 1 end
    for _ in pairs(bankData) do totalBank = totalBank + 1 end
    for _ in pairs(warbankData) do totalWarbank = totalWarbank + 1 end

    if not silent then
        print("|cFF00FF00RPReagentAgent:|r Scanned " .. characterKey)
        print("  - Bags: " .. totalBags .. " unique reagents")
        print("  - Reagent Bank: " .. totalRPReagentAgent .. " unique reagents")
        if self:IsBankOpen() then
            print("  - Bank: " .. totalBank .. " unique reagents")
        else
            print("  - Bank: " .. totalBank .. " unique reagents (cached)")
        end
        print("  - Warbank: " .. totalWarbank .. " unique reagents")
    end
end

function RPReagentAgent:CheckCraftingReagents(recipes)
    if not recipes or #recipes == 0 then
        print("|cFFFF0000RPReagentAgent:|r Invalid recipe data!")
        return
    end
    
    -- Calculate total reagents needed across all recipes
    local reagentsNeeded = {}
    for _, recipe in ipairs(recipes) do
        if recipe.reagents then
            local quantity = recipe.quantity or 1
            for _, reagent in ipairs(recipe.reagents) do
                local itemID = reagent.itemID
                local needed = (reagent.quantity or 1) * quantity
                reagentsNeeded[itemID] = (reagentsNeeded[itemID] or 0) + needed
            end
        end
    end
    
    -- Count reagents in player's inventory (bags + reagent bank + bank)
    local reagentsOwned = {}
    
    -- Scan bags (0-4)
    for bag = 0, 4 do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            for slot = 1, numSlots do
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and reagentsNeeded[itemID] then
                    local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                    local stackCount = itemInfo and itemInfo.stackCount or 1
                    reagentsOwned[itemID] = (reagentsOwned[itemID] or 0) + stackCount
                end
            end
        end
    end
    
    -- Scan reagent bank (5)
    local reagentBagNumSlots = C_Container.GetContainerNumSlots(5)
    if reagentBagNumSlots and reagentBagNumSlots > 0 then
        for slot = 1, reagentBagNumSlots do
            local itemID = C_Container.GetContainerItemID(5, slot)
            if itemID and reagentsNeeded[itemID] then
                local itemInfo = C_Container.GetContainerItemInfo(5, slot)
                local stackCount = itemInfo and itemInfo.stackCount or 1
                reagentsOwned[itemID] = (reagentsOwned[itemID] or 0) + stackCount
            end
        end
    end
    
    -- Scan bank (6-11) - use cached data if bank not open
    if self:IsBankOpen() then
        -- Bank is open, scan directly
        for bag = 6, 11 do
            local numSlots = C_Container.GetContainerNumSlots(bag)
            if numSlots and numSlots > 0 then
                for slot = 1, numSlots do
                    local itemID = C_Container.GetContainerItemID(bag, slot)
                    if itemID and reagentsNeeded[itemID] then
                        local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                        local stackCount = itemInfo and itemInfo.stackCount or 1
                        reagentsOwned[itemID] = (reagentsOwned[itemID] or 0) + stackCount
                    end
                end
            end
        end
    else
        -- Bank is closed, use cached data
        local playerName = UnitName("player")
        local realmName = GetRealmName()
        local characterKey = playerName .. "-" .. realmName
        if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents and RPReagentAgentTrackerDB.characterReagents[characterKey] then
            local cachedBank = RPReagentAgentTrackerDB.characterReagents[characterKey].bank or {}
            for itemID, count in pairs(cachedBank) do
                if reagentsNeeded[itemID] then
                    reagentsOwned[itemID] = (reagentsOwned[itemID] or 0) + count
                end
            end
        end
    end

    -- Scan warbank (AccountBankTab 1-5) - use cached data
    local playerName = UnitName("player")
    local realmName = GetRealmName()
    local characterKey = playerName .. "-" .. realmName
    if RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.characterReagents and RPReagentAgentTrackerDB.characterReagents[characterKey] then
        local cachedWarbank = RPReagentAgentTrackerDB.characterReagents[characterKey].warbank or {}
        for itemID, count in pairs(cachedWarbank) do
            if reagentsNeeded[itemID] then
                reagentsOwned[itemID] = (reagentsOwned[itemID] or 0) + count
            end
        end
    end
    
    -- Calculate missing reagents
    local missingReagents = {}
    local hasMissing = false
    for itemID, needed in pairs(reagentsNeeded) do
        local owned = reagentsOwned[itemID] or 0
        local missing = needed - owned
        if missing > 0 then
            missingReagents[itemID] = missing
            hasMissing = true
        end
    end
    
    -- Display results
    print("|cFF00D4FFRPReagentAgent:|r Checking reagents for " .. #recipes .. " recipe(s)")
    for _, recipe in ipairs(recipes) do
        local quantity = recipe.quantity or 1
        print("  - " .. quantity .. "x " .. recipe.name)
    end
    
    if hasMissing then
        print("|cFFFFAA00Missing reagents:|r")
        for itemID, missing in pairs(missingReagents) do
            local itemName = GetItemInfo(itemID)
            if not itemName then
                C_Item.RequestLoadItemDataByID(itemID)
                -- Retry after a short delay to allow item data to load
                C_Timer.After(0.1, function()
                    local retryName = GetItemInfo(itemID) or "Item #" .. itemID
                    local owned = reagentsOwned[itemID] or 0
                    local needed = reagentsNeeded[itemID]
                    print("  - " .. retryName .. ": |cFFFF0000" .. missing .. "|r needed (have " .. owned .. "/" .. needed .. ")")
                end)
            else
                local owned = reagentsOwned[itemID] or 0
                local needed = reagentsNeeded[itemID]
                print("  - " .. itemName .. ": |cFFFF0000" .. missing .. "|r needed (have " .. owned .. "/" .. needed .. ")")
            end
        end
    else
        print("|cFF00FF00You have all the reagents needed!|r")
    end
end

-- Slash command for macro support
SLASH_RPREAGENTAGENT1 = "/rpreagentagent"
SLASH_RPREAGENTAGENT2 = "/rpa"
SlashCmdList["RPREAGENTAGENT"] = function(msg)
    local cmd, arg1 = msg:match("^(%S*)%s*(.-)$")

    if cmd == "cancel" then
        RPReagentAgent:CancelTransfer()
    elseif cmd == "interval" then
        RPReagentAgent:SetTransferInterval(arg1)
    elseif cmd == "check" then
        -- Trigger the reagent check from the GUI
        if RPReagentAgentGUI and RPReagentAgentGUI.TriggerReagentCheck then
            RPReagentAgentGUI.TriggerReagentCheck()
        else
            print("|cFFFF0000RPReagentAgent:|r GUI not loaded. Please open the addon first.")
        end
    elseif cmd == "selected" then
        -- Show saved selected recipes
        if RPReagentAgentDB and RPReagentAgentDB.selectedRecipes then
            print("|cFF00FF00Saved selected recipes:|r")
            for id, _ in pairs(RPReagentAgentDB.selectedRecipes) do
                print("  Recipe ID: " .. tostring(id))
            end
        else
            print("|cFFFF0000No saved selected recipes|r")
        end
    elseif cmd == "clear" then
        -- Clear saved selected recipes
        if RPReagentAgentDB then
            RPReagentAgentDB.selectedRecipes = {}
            print("|cFF00FF00Cleared all saved selected recipes|r")
            -- Refresh UI checkboxes
            if RPReagentAgentGUI and RPReagentAgentGUI.RefreshCheckboxStates then
                RPReagentAgentGUI.RefreshCheckboxStates()
            end
        end
    elseif cmd == "" or cmd == "help" then
        if cmd == "" then
            -- No command provided, toggle the addon window
            if RPReagentAgentGUI and RPReagentAgentGUI.Toggle then
                RPReagentAgentGUI.Toggle()
            end
        else
            print("|cFF00FF00RPReagentAgent Commands:|r")
            print("  /rpreagentagent check - Check reagents for selected recipes")
            print("  /rpreagentagent selected - Show saved selected recipes")
            print("  /rpreagentagent clear - Clear saved selected recipes")
            print("  /rpa check - Short form")
            print("  /rpa cancel - Stop the transfer queue")
            print("  /rpa interval 500-5000 - Set transfer pacing (ms)")
        end
    else
        print("|cFFFF0000RPReagentAgent:|r Unknown command. Use /rpreagentagent help")
    end
end

-- Initialize scale and minimap button position after addon loads
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "RPReagentAgent" then
        if RPReagentAgentGUI and RPReagentAgentGUI.InitializeScale then
            RPReagentAgentGUI.InitializeScale()
        end

        -- Initialize minimap button position (account-wide)
        if not RPReagentAgentTrackerDB then RPReagentAgentTrackerDB = {} end
        if not RPReagentAgentTrackerDB.minimapButton then
            -- Default position on outside edge (angle calculation: top-left area)
            local angle = math.rad(225) -- 225 degrees = top-left
            local radius = 100 -- Outside the minimap edge
            RPReagentAgentTrackerDB.minimapButton = { x = math.cos(angle) * radius, y = math.sin(angle) * radius }
        end

        -- Restore minimap button position from SavedVariables
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", RPReagentAgentTrackerDB.minimapButton.x, RPReagentAgentTrackerDB.minimapButton.y)

        self:UnregisterEvent("ADDON_LOADED")
    end
end)

print("|cFF00FF00RPReagentAgent|r loaded! Type /rpa to open the manager.")

-- ========== AUTOMATIC TRACKING ==========
-- Throttling to prevent excessive scans
local lastAutoScanTime = 0
local AUTO_SCAN_COOLDOWN = 5 -- seconds between automatic scans
local autoScanTimer = nil

local function TriggerAutoScan()
    local currentTime = GetTime()
    if currentTime - lastAutoScanTime < AUTO_SCAN_COOLDOWN then
        -- Cancel any pending scan and schedule a new one
        if autoScanTimer then
            autoScanTimer:Cancel()
        end
        autoScanTimer = C_Timer.NewTimer(AUTO_SCAN_COOLDOWN - (currentTime - lastAutoScanTime), function()
            RPReagentAgent:ScanCharacterReagents(true)
            lastAutoScanTime = GetTime()
            autoScanTimer = nil
        end)
        return
    end

    -- Safe to scan now
    RPReagentAgent:ScanCharacterReagents(true)
    lastAutoScanTime = currentTime
end

-- Create event frame for automatic tracking
local autoTrackFrame = CreateFrame("Frame")
autoTrackFrame:RegisterEvent("PLAYER_LOGIN")
autoTrackFrame:RegisterEvent("BAG_UPDATE")
autoTrackFrame:RegisterEvent("BANKFRAME_OPENED")
autoTrackFrame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")

autoTrackFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        -- Scan on login after a short delay to ensure all data is loaded
        C_Timer.After(2, function()
            RPReagentAgent:ScanCharacterReagents(true)
            lastAutoScanTime = GetTime()
        end)
    elseif event == "BAG_UPDATE" then
        local bagID = ...
        -- Only scan bags (0-4) and reagent bank (5), ignore bank/warbank to avoid conflicts
        if bagID >= 0 and bagID <= 5 then
            TriggerAutoScan()
        end
    elseif event == "BANKFRAME_OPENED" then
        -- Scan when bank opens
        C_Timer.After(1, function()
            RPReagentAgent:ScanCharacterReagents(true)
            lastAutoScanTime = GetTime()
        end)
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        -- Scan when bank slots change
        TriggerAutoScan()
    end
end)
