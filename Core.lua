ReagentBank = {}

ReagentBankDB = ReagentBankDB or {}

-- Recipe cache per profession
ReagentBank.RecipeCache = {}  -- Format: {["Leatherworking"] = {recipes}, ["Alchemy"] = {recipes}, ...}

ReagentBank.ExpansionData = {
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

ReagentBank.TradeGoodsData = {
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
ReagentBank.ProfessionData = ReagentBank.TradeGoodsData

-- Recipe source database (recipeID -> source info)
-- This will be populated over time with community contributions
-- Community members can contribute by adding entries in this format
ReagentBank.RecipeSources = {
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
    for key, data in pairs(ReagentBank.TradeGoodsData) do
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

function ReagentBank:DepositReagents(selectedExpansions, professionFilter, excludedProfessions, bankType)
    if not self:IsBankOpen() then
        print("|cFFFF0000ReagentBank:|r Bank must be open to deposit reagents!")
        return
    end
    
    selectedExpansions = selectedExpansions or {}
    professionFilter = professionFilter or "All"
    excludedProfessions = excludedProfessions or {}
    bankType = bankType or "Bank"
    
    local deposited = 0
    local depositedItems = {}
    local bankFull = false
    local usedSlots = {}
    
    -- Determine which bank bags to deposit to based on bankType
    local bankBagsToUse = {}
    
    if bankType == "Both" then
        -- Deposit to regular bank (6-11) and warbank
        for bag = 6, 11 do
            table.insert(bankBagsToUse, bag)
        end
        if Enum and Enum.BagIndex then
            for i = 1, 5 do
                local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
                if warbankBag then
                    table.insert(bankBagsToUse, warbankBag)
                end
            end
        end
    elseif bankType == "Bank" then
        -- Only deposit to regular bank (6-11)
        for bag = 6, 11 do
            table.insert(bankBagsToUse, bag)
        end
    elseif bankType == "Warbank" then
        -- Only deposit to warbank tabs
        if Enum and Enum.BagIndex then
            for i = 1, 5 do
                local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
                if warbankBag then
                    table.insert(bankBagsToUse, warbankBag)
                end
            end
        end
    end
    
    
    -- Scan player bags 0-5 (backwards to avoid slot shifting)
    for bag = 5, 0, -1 do
        if bankFull then break end
        
        local numSlots = C_Container.GetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            for slot = numSlots, 1, -1 do
                if bankFull then break end
                
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and IsReagent(itemID) then
                    local matchesExp = MatchesExpansionFilter(itemID, selectedExpansions)
                    local matchesProf = MatchesProfessionFilter(itemID, professionFilter)
                    local shouldExclude = ShouldExcludeItem(itemID, excludedProfessions)
                    
                    if matchesExp and matchesProf and not shouldExclude then
                        local itemName = C_Item.GetItemInfo(itemID)
                        
                        -- Pick up item from player bag
                        C_Container.PickupContainerItem(bag, slot)
                        
                        -- Try to find empty slot in selected bank bags
                        local placed = false
                        local emptySlotFound = false
                        for _, bankBag in ipairs(bankBagsToUse) do
                            if not placed then
                                local bagSlots = C_Container.GetContainerNumSlots(bankBag)
                                if bagSlots then
                                    for bagSlot = 1, bagSlots do
                                        local slotKey = bankBag .. "_" .. bagSlot
                                        local slotItemID = C_Container.GetContainerItemID(bankBag, bagSlot)
                                        if not slotItemID and not usedSlots[slotKey] then
                                            -- Empty slot found
                                            C_Container.PickupContainerItem(bankBag, bagSlot)
                                            ClearCursor()  -- Ensure cursor is clear after placement
                                            usedSlots[slotKey] = true
                                            placed = true
                                            deposited = deposited + 1
                                            if itemName then
                                                table.insert(depositedItems, itemName)
                                            end
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        
                        -- If couldn't place, put it back and stop
                        if not placed then
                            C_Container.PickupContainerItem(bag, slot)
                            bankFull = true
                        end
                    end
                end
            end
        end
    end
    
    -- Print results
    local filterText = "All Expansions"
    if selectedExpansions and next(selectedExpansions) then
        local expNames = {}
        for exp, _ in pairs(selectedExpansions) do
            table.insert(expNames, self.ExpansionData[exp].name)
        end
        filterText = table.concat(expNames, ", ")
    end
    
    if excludedProfessions and next(excludedProfessions) then
        local profNames = {}
        for prof, _ in pairs(excludedProfessions) do
            table.insert(profNames, self.TradeGoodsData[prof].name)
        end
        filterText = filterText .. " - " .. table.concat(profNames, ", ")
    end
    
    -- Determine bank type text
    local bankTypeText = "Bank"
    if bankType == "Warbank" then
        bankTypeText = "Warbank"
    elseif bankType == "Both" then
        bankTypeText = "Bank/Warbank"
    end
    
    if deposited > 0 then
        local itemList = table.concat(depositedItems, ", ")
        print("|cFF00FF00ReagentBank:|r Deposited " .. deposited .. " item(s) (" .. filterText .. ") to " .. bankTypeText .. " - " .. itemList)
    elseif bankFull then
        print("|cFFFF0000ReagentBank:|r " .. bankTypeText .. " is full! Deposited " .. deposited .. " item(s) before running out of space.")
    else
        print("|cFFFFFF00ReagentBank:|r No items found to deposit (" .. filterText .. ")")
    end
end

function ReagentBank:WithdrawReagents(selectedExpansions, professionFilter, excludedProfessions, bankType)
    if not self:IsBankOpen() then
        print("|cFFFF0000ReagentBank:|r Bank must be open to withdraw reagents!")
        return
    end
    
    selectedExpansions = selectedExpansions or {}
    professionFilter = professionFilter or "All"
    excludedProfessions = excludedProfessions or {}
    bankType = bankType or "Bank"
    
    local withdrawn = 0
    local withdrawnItems = {}
    local bagsFull = false
    local usedSlots = {} -- Track which slots we've already filled
    
    -- Determine which bags to scan based on bankType
    local bagsToScan = {}
    
    if bankType == "Both" then
        -- Scan regular bank (6-11) and warbank (Enum.BagIndex)
        for bag = 6, 11 do
            table.insert(bagsToScan, bag)
        end
        if Enum and Enum.BagIndex then
            for i = 1, 5 do
                local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
                if warbankBag then
                    table.insert(bagsToScan, warbankBag)
                end
            end
        end
    elseif bankType == "Bank" then
        -- Only scan regular bank (6-11, excluding warbank which starts at 12)
        for bag = 6, 11 do
            table.insert(bagsToScan, bag)
        end
    elseif bankType == "Warbank" then
        -- Only scan warbank tabs
        if Enum and Enum.BagIndex then
            for i = 1, 5 do
                local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
                if warbankBag then
                    table.insert(bagsToScan, warbankBag)
                end
            end
        end
    end
    
    -- Scan bags and withdraw matching items (backwards to avoid slot shifting)
    for i = #bagsToScan, 1, -1 do
        if bagsFull then break end
        
        local bag = bagsToScan[i]
        local numSlots = C_Container.GetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            for slot = numSlots, 1, -1 do
                if bagsFull then break end
                
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and IsReagent(itemID) then
                    -- Check if item is soulbound using tooltip
                    local isSoulbound = false
                    local tooltipData = C_TooltipInfo.GetBagItem(bag, slot)
                    if tooltipData and tooltipData.lines then
                        for _, line in ipairs(tooltipData.lines) do
                            if line.leftText then
                                local text = line.leftText
                                if text == ITEM_SOULBOUND or text == ITEM_BIND_ON_PICKUP or text == "Soulbound" then
                                    isSoulbound = true
                                    break
                                end
                            end
                        end
                    end
                    
                    -- Skip soulbound items
                    if not isSoulbound then
                        local matchesExp = MatchesExpansionFilter(itemID, selectedExpansions)
                        local matchesProf = MatchesProfessionFilter(itemID, professionFilter)
                        local shouldExclude = ShouldExcludeItem(itemID, excludedProfessions)
                        
                        if matchesExp and matchesProf and not shouldExclude then
                            -- Get item name before moving
                            local itemName = C_Item.GetItemInfo(itemID)
                        
                        -- Pick up item from bank
                        C_Container.PickupContainerItem(bag, slot)
                        
                        -- Try to find empty slot - prioritize reagent bag (5) first, then regular bags (0-4)
                        local placed = false
                        local bagOrder = {5, 0, 1, 2, 3, 4}  -- Reagent bag first, then regular bags
                        
                        for _, playerBag in ipairs(bagOrder) do
                            if not placed then
                                local bagSlots = C_Container.GetContainerNumSlots(playerBag)
                                if bagSlots then
                                    for bagSlot = 1, bagSlots do
                                        local slotKey = playerBag .. "_" .. bagSlot
                                        local slotItemID = C_Container.GetContainerItemID(playerBag, bagSlot)
                                        if not slotItemID and not usedSlots[slotKey] then
                                            -- Empty slot found and not already used
                                            C_Container.PickupContainerItem(playerBag, bagSlot)
                                            ClearCursor()  -- Ensure cursor is clear after placement
                                            usedSlots[slotKey] = true
                                            placed = true
                                            withdrawn = withdrawn + 1
                                            if itemName then
                                                table.insert(withdrawnItems, itemName)
                                            end
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        
                        -- If couldn't place, put it back and stop all scanning
                        if not placed then
                            C_Container.PickupContainerItem(bag, slot)
                            bagsFull = true
                        end
                        end
                    end
                end
            end
        end
    end
    
    -- Print results
    local filterText = "All Expansions"
    if selectedExpansions and next(selectedExpansions) then
        local expNames = {}
        for exp, _ in pairs(selectedExpansions) do
            table.insert(expNames, self.ExpansionData[exp].name)
        end
        filterText = table.concat(expNames, ", ")
    end
    
    if excludedProfessions and next(excludedProfessions) then
        local profNames = {}
        for prof, _ in pairs(excludedProfessions) do
            table.insert(profNames, self.TradeGoodsData[prof].name)
        end
        filterText = filterText .. " - " .. table.concat(profNames, ", ")
    end
    
    -- Determine bank type text
    local bankTypeText = "Bank"
    if bankType == "Warbank" then
        bankTypeText = "Warbank"
    elseif bankType == "Both" then
        bankTypeText = "Bank/Warbank"
    end
    
    if withdrawn > 0 then
        local itemList = table.concat(withdrawnItems, ", ")
        print("|cFF00FF00ReagentBank:|r Withdrew " .. withdrawn .. " item(s) (" .. filterText .. ") from " .. bankTypeText .. " - " .. itemList)
    else
        print("|cFFFFFF00ReagentBank:|r No items found in " .. bankTypeText .. " (" .. filterText .. ")")
    end
end

function ReagentBank:IsBankOpen()
    return BankFrame and BankFrame:IsShown()
end

SLASH_REAGENTBANK1 = "/rb"
SLASH_REAGENTBANK2 = "/reagentbank"
SlashCmdList["REAGENTBANK"] = function(msg)
    local command, arg1, arg2 = strsplit(" ", msg)
    command = command and command:lower() or ""
    
    if command == "deposit" then
        ReagentBank:DepositReagents(arg1, arg2)
    elseif command == "withdraw" then
        ReagentBank:WithdrawReagents(arg1, arg2)
    elseif command == "clearrecipes" then
        ReagentBank.RecipeCache = {}
        if ReagentBankDB then
            ReagentBankDB.cachedRecipes = nil
        end
        if ReagentBankGUI and ReagentBankGUI.PopulateRecipeList then
            ReagentBankGUI.PopulateRecipeList(nil)
        end
        print("|cFF00FF00ReagentBank:|r Recipe cache cleared!")
    else
        if ReagentBankGUI and ReagentBankGUI.Toggle then
            ReagentBankGUI.Toggle()
        end
    end
end

local minimapButton = CreateFrame("Button", "ReagentBankMinimapButton", Minimap)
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
icon:SetTexture("Interface\\AddOns\\ReagentBankManager\\assets\\RBM_64x64")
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

    if not ReagentBankTrackerDB then ReagentBankTrackerDB = {} end
    ReagentBankTrackerDB.minimapButton = { x = x, y = y }
end)

minimapButton:SetScript("OnClick", function(self, button)
    if button == "LeftButton" then
        if ReagentBankGUI and ReagentBankGUI.Toggle then
            ReagentBankGUI.Toggle()
        end
    elseif button == "RightButton" then
        if ReagentBankGUI and ReagentBankGUI.ToggleSettings then
            ReagentBankGUI.ToggleSettings()
        end
    end
end)

minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("ReagentBank", 1, 1, 1)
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
        if ReagentBankTrackerDB and ReagentBankTrackerDB.autoOpen and ReagentBankGUI then
            ReagentBankGUI:Show()
        end
    end
end)

-- ========== RECIPE SYSTEM ==========

function ReagentBank:WithdrawAllRecipeReagents(recipeList)
    if not self:IsBankOpen() then
        print("|cFFFF0000ReagentBank:|r Bank must be open to withdraw reagents!")
        return
    end
    
    if not recipeList or #recipeList == 0 then
        print("|cFFFF0000ReagentBank:|r No recipes selected!")
        return
    end
    
    -- Collect all unique reagent itemIDs from selected recipes
    local reagentItemIDs = {}
    
    for _, recipe in ipairs(recipeList) do
        if recipe.reagents then
            for _, reagent in ipairs(recipe.reagents) do
                reagentItemIDs[reagent.itemID] = true
            end
        end
    end
    
    -- Determine which bags to scan
    local bagsToScan = {}
    for bag = 6, 11 do
        table.insert(bagsToScan, bag)
    end
    if Enum and Enum.BagIndex then
        for i = 1, 5 do
            local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
            if warbankBag then
                table.insert(bagsToScan, warbankBag)
            end
        end
    end
    
    -- Withdraw ALL of each reagent type
    local withdrawnItems = {}
    local withdrawnCount = 0
    local usedSlots = {}
    local bagsFull = false
    
    for itemID, _ in pairs(reagentItemIDs) do
        if bagsFull then break end
        
        -- Scan bank for this item and withdraw everything (backwards to avoid slot shifting)
        for i = #bagsToScan, 1, -1 do
            if bagsFull then break end
            
            local bag = bagsToScan[i]
            local numSlots = C_Container.GetContainerNumSlots(bag)
            if numSlots and numSlots > 0 then
                for slot = numSlots, 1, -1 do
                    if bagsFull then break end
                    
                    local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                    if itemInfo and itemInfo.itemID == itemID then
                        local stackCount = itemInfo.stackCount or 1
                        local itemName = C_Item.GetItemInfo(itemID) or "Unknown"
                        
                        -- Pick up item from bank
                        C_Container.PickupContainerItem(bag, slot)
                        
                        -- Try to find empty slot - prioritize reagent bag (5) first, then regular bags (0-4)
                        local placed = false
                        local bagOrder = {5, 0, 1, 2, 3, 4}  -- Reagent bag first, then regular bags
                        
                        for _, playerBag in ipairs(bagOrder) do
                            if not placed then
                                local bagSlots = C_Container.GetContainerNumSlots(playerBag)
                                if bagSlots then
                                    for bagSlot = 1, bagSlots do
                                        local slotKey = playerBag .. "_" .. bagSlot
                                        local slotItemID = C_Container.GetContainerItemID(playerBag, bagSlot)
                                        if not slotItemID and not usedSlots[slotKey] then
                                            -- Empty slot found
                                            C_Container.PickupContainerItem(playerBag, bagSlot)
                                            ClearCursor()  -- Ensure cursor is clear after placement
                                            usedSlots[slotKey] = true
                                            placed = true
                                            
                                            -- Track withdrawn items
                                            if not withdrawnItems[itemName] then
                                                withdrawnItems[itemName] = 0
                                            end
                                            withdrawnItems[itemName] = withdrawnItems[itemName] + stackCount
                                            withdrawnCount = withdrawnCount + 1
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        
                        -- If couldn't place, put it back and stop
                        if not placed then
                            C_Container.PickupContainerItem(bag, slot)
                            bagsFull = true
                        end
                    end
                end
            end
        end
    end
    
    -- Print summary
    if withdrawnCount > 0 then
        print("|cFF00D4FFReagentBank:|r Withdrew all reagents for selected recipes:")
        for itemName, count in pairs(withdrawnItems) do
            print("  " .. itemName .. " x" .. count)
        end
    else
        print("|cFFFFFF00ReagentBank:|r No reagents found in bank!")
    end
end

function ReagentBank:WithdrawExactRecipeAmounts(recipeList)
    if not self:IsBankOpen() then
        print("|cFFFF0000ReagentBank:|r Bank must be open to withdraw reagents!")
        return
    end
    
    if not recipeList or #recipeList == 0 then
        print("|cFFFF0000ReagentBank:|r No recipes selected!")
        return
    end
    
    -- Calculate total reagents needed
    local totalReagents = {}  -- {[itemID] = quantity}
    
    print("|cFF00D4FFReagentBank:|r Processing " .. #recipeList .. " recipe(s)...")
    
    for _, recipe in ipairs(recipeList) do
        local quantity = recipe.quantity or 1
        print("  Recipe: " .. (recipe.name or "Unknown") .. " x" .. quantity)
        
        if recipe.reagents then
            for _, reagent in ipairs(recipe.reagents) do
                local itemID = reagent.itemID
                local needed = (reagent.quantity or 1) * quantity
                
                local itemName = C_Item.GetItemInfo(itemID) or "ItemID:" .. itemID
                print("    Needs: " .. itemName .. " x" .. needed)
                
                if totalReagents[itemID] then
                    totalReagents[itemID] = totalReagents[itemID] + needed
                else
                    totalReagents[itemID] = needed
                end
            end
        else
            print("    No reagents found for this recipe!")
        end
    end
    
    -- Determine which bags to scan based on bank type
    local bagsToScan = {}
    local bankType = "Bank"  -- Default to regular bank
    
    for bag = 6, 11 do
        table.insert(bagsToScan, bag)
    end
    if Enum and Enum.BagIndex then
        for i = 1, 5 do
            local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
            if warbankBag then
                table.insert(bagsToScan, warbankBag)
            end
        end
    end
    
    -- Withdraw exact amounts
    local withdrawnItems = {}
    local withdrawnCount = 0
    local usedSlots = {}
    local bagsFull = false
    
    for itemID, neededAmount in pairs(totalReagents) do
        if bagsFull then break end
        
        local remainingToWithdraw = neededAmount
        
        -- Check how much we already have in bags
        local inBags = C_Item.GetItemCount(itemID, false, false, false) or 0
        remainingToWithdraw = math.max(0, remainingToWithdraw - inBags)
        
        if remainingToWithdraw > 0 then
            -- Scan bank for this item (backwards to avoid slot shifting)
            for i = #bagsToScan, 1, -1 do
                if remainingToWithdraw <= 0 or bagsFull then break end
                
                local bag = bagsToScan[i]
                local numSlots = C_Container.GetContainerNumSlots(bag)
                if numSlots and numSlots > 0 then
                    for slot = numSlots, 1, -1 do
                        if remainingToWithdraw <= 0 or bagsFull then break end
                        
                        local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                        if itemInfo and itemInfo.itemID == itemID then
                            local stackCount = itemInfo.stackCount or 1
                            local toWithdraw = math.min(stackCount, remainingToWithdraw)
                            local itemName = C_Item.GetItemInfo(itemID) or "Unknown"
                            
                            -- Withdraw the item
                            if toWithdraw == stackCount then
                                -- Pick up entire stack
                                C_Container.PickupContainerItem(bag, slot)
                            else
                                -- Split stack
                                C_Container.SplitContainerItem(bag, slot, toWithdraw)
                            end
                            
                            -- Try to find empty slot - prioritize reagent bag (5) first, then regular bags (0-4)
                            local placed = false
                            local bagOrder = {5, 0, 1, 2, 3, 4}  -- Reagent bag first, then regular bags
                            
                            for _, playerBag in ipairs(bagOrder) do
                                if not placed then
                                    local bagSlots = C_Container.GetContainerNumSlots(playerBag)
                                    if bagSlots then
                                        for bagSlot = 1, bagSlots do
                                            local slotKey = playerBag .. "_" .. bagSlot
                                            local slotItemID = C_Container.GetContainerItemID(playerBag, bagSlot)
                                            if not slotItemID and not usedSlots[slotKey] then
                                                -- Empty slot found
                                                C_Container.PickupContainerItem(playerBag, bagSlot)
                                                ClearCursor()  -- Ensure cursor is clear after placement
                                                usedSlots[slotKey] = true
                                                placed = true
                                                
                                                remainingToWithdraw = remainingToWithdraw - toWithdraw
                                                
                                                -- Track withdrawn items
                                                if not withdrawnItems[itemName] then
                                                    withdrawnItems[itemName] = 0
                                                end
                                                withdrawnItems[itemName] = withdrawnItems[itemName] + toWithdraw
                                                withdrawnCount = withdrawnCount + 1
                                                break
                                            end
                                        end
                                    end
                                end
                            end
                            
                            -- If couldn't place, put it back and stop
                            if not placed then
                                if toWithdraw == stackCount then
                                    C_Container.PickupContainerItem(bag, slot)
                                else
                                    -- Can't put split stack back easily, just stop
                                    ClearCursor()
                                end
                                bagsFull = true
                            end
                        end
                    end
                end
            end
        end
    end
    
    -- Print summary
    if withdrawnCount > 0 then
        print("|cFF00D4FFReagentBank:|r Withdrew exact amounts for selected recipes:")
        for itemName, count in pairs(withdrawnItems) do
            print("  " .. itemName .. " x" .. count)
        end
    else
        print("|cFFFFFF00ReagentBank:|r All required reagents already in bags!")
    end
end

function ReagentBank:ScanRecipes()
    if not C_TradeSkillUI or not C_TradeSkillUI.IsTradeSkillReady() then
        print("|cFFFF0000ReagentBank:|r Please open your profession window first!")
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
        print("|cFFFFFF00ReagentBank:|r No recipes found. Make sure a profession window is open.")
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
    if not ReagentBankTrackerDB then ReagentBankTrackerDB = {} end
    if not ReagentBankTrackerDB.characterRecipes then ReagentBankTrackerDB.characterRecipes = {} end
    if not ReagentBankTrackerDB.characterRecipes[characterName] then
        ReagentBankTrackerDB.characterRecipes[characterName] = {}
    end
    ReagentBankTrackerDB.characterRecipes[characterName][professionName] = recipes
    
    -- Also save to per-character database for backwards compatibility
    if not ReagentBankDB then ReagentBankDB = {} end
    if not ReagentBankDB.cachedRecipes then ReagentBankDB.cachedRecipes = {} end
    ReagentBankDB.cachedRecipes[professionName] = recipes
    
    -- Update GUI
    if ReagentBankGUI and ReagentBankGUI.PopulateRecipeList then
        ReagentBankGUI.PopulateRecipeList(recipes, professionName)
    end
    
    print("|cFF00FF00ReagentBank:|r Scanned " .. #recipes .. " " .. professionName .. " recipes!")
    return true, professionName
end

-- Load cached recipes on startup
function ReagentBank:LoadCachedRecipes()
    if ReagentBankDB and ReagentBankDB.cachedRecipes then
        local hasRecipes = false
        local totalRecipes = 0
        
        -- Check if it's the new format (table of professions) or old format (array)
        if type(ReagentBankDB.cachedRecipes) == "table" then
            -- Check if it's profession-based (has string keys) or old array format
            local firstKey = next(ReagentBankDB.cachedRecipes)
            if type(firstKey) == "string" then
                -- New format: profession-based
                self.RecipeCache = ReagentBankDB.cachedRecipes
                for profName, recipes in pairs(self.RecipeCache) do
                    if type(recipes) == "table" and #recipes > 0 then
                        hasRecipes = true
                        totalRecipes = totalRecipes + #recipes
                    end
                end
            elseif type(firstKey) == "number" then
                -- Old format: convert to new format (assume current profession)
                self.RecipeCache = {["Unknown"] = ReagentBankDB.cachedRecipes}
                hasRecipes = #ReagentBankDB.cachedRecipes > 0
                totalRecipes = #ReagentBankDB.cachedRecipes
            end
        end
        
        if hasRecipes then
            -- Update GUI with first available profession
            if ReagentBankGUI and ReagentBankGUI.LoadAllProfessions then
                ReagentBankGUI.LoadAllProfessions(self.RecipeCache)
            end
            
            print("|cFF00FF00ReagentBank:|r Loaded " .. totalRecipes .. " cached recipes!")
            return true
        end
    end
    
    -- No cached recipes, show instructional message
    if ReagentBankGUI and ReagentBankGUI.PopulateRecipeList then
        ReagentBankGUI.PopulateRecipeList(nil)
    end
    return false
end

function ReagentBank:WithdrawRecipeMaterials(selectedRecipeNames, exactOnly, professionName)
    if not self:IsBankOpen() then
        print("|cFFFF0000ReagentBank:|r Bank must be open to withdraw reagents!")
        return
    end
    
    if not selectedRecipeNames or #selectedRecipeNames == 0 then
        print("|cFFFFFF00ReagentBank:|r No recipes selected!")
        return
    end
    
    if not professionName then
        print("|cFFFF0000ReagentBank:|r No profession specified!")
        return
    end
    
    -- Get recipes from the profession cache
    local professionRecipes = self.RecipeCache[professionName]
    if not professionRecipes then
        print("|cFFFF0000ReagentBank:|r No recipes cached for " .. professionName .. "!")
        return
    end
    
    -- Build list of reagents to withdraw
    local reagentsToWithdraw = {}
    
    for _, recipeName in ipairs(selectedRecipeNames) do
        -- Find recipe in cache
        for _, recipe in ipairs(professionRecipes) do
            if recipe.name == recipeName then
                for _, reagent in ipairs(recipe.reagents) do
                    if not reagentsToWithdraw[reagent.itemID] then
                        reagentsToWithdraw[reagent.itemID] = 0
                    end
                    reagentsToWithdraw[reagent.itemID] = reagentsToWithdraw[reagent.itemID] + reagent.quantity
                end
                break
            end
        end
    end
    
    if not next(reagentsToWithdraw) then
        print("|cFFFFFF00ReagentBank:|r No reagents found for selected recipes!")
        return
    end
    
    -- Withdraw reagents from bank/warbank
    local withdrawn = 0
    local withdrawnItems = {}
    local usedSlots = {}  -- Track which slots we've already used
    
    -- Scan all bank bags
    local bagsToScan = {}
    for bag = 6, 11 do
        table.insert(bagsToScan, bag)
    end
    if Enum and Enum.BagIndex then
        for i = 1, 5 do
            local warbankBag = Enum.BagIndex["AccountBankTab_" .. i]
            if warbankBag then
                table.insert(bagsToScan, warbankBag)
            end
        end
    end
    
    for _, bag in ipairs(bagsToScan) do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        if numSlots and numSlots > 0 then
            for slot = 1, numSlots do
                local itemID = C_Container.GetContainerItemID(bag, slot)
                if itemID and reagentsToWithdraw[itemID] then
                    -- Check if soulbound
                    local isSoulbound = false
                    local tooltipData = C_TooltipInfo.GetBagItem(bag, slot)
                    if tooltipData and tooltipData.lines then
                        for _, line in ipairs(tooltipData.lines) do
                            if line.leftText then
                                local text = line.leftText
                                if text == ITEM_SOULBOUND or text == ITEM_BIND_ON_PICKUP or text == "Soulbound" then
                                    isSoulbound = true
                                    break
                                end
                            end
                        end
                    end
                    
                    if not isSoulbound then
                        local itemName = C_Item.GetItemInfo(itemID)
                        local itemInfo = C_Container.GetContainerItemInfo(bag, slot)
                        local stackCount = itemInfo and itemInfo.stackCount or 1
                        
                        -- Find an empty slot in player bags (0-4)
                        local targetBag, targetSlot = nil, nil
                        for playerBag = 0, 4 do
                            local numPlayerSlots = C_Container.GetContainerNumSlots(playerBag)
                            if numPlayerSlots then
                                for playerSlot = 1, numPlayerSlots do
                                    local slotKey = playerBag .. "_" .. playerSlot
                                    local slotItemID = C_Container.GetContainerItemID(playerBag, playerSlot)
                                    -- Check if slot is empty AND not already used
                                    if not slotItemID and not usedSlots[slotKey] then
                                        targetBag = playerBag
                                        targetSlot = playerSlot
                                        usedSlots[slotKey] = true  -- Mark as used
                                        break
                                    end
                                end
                            end
                            if targetBag then break end
                        end
                        
                        if targetBag then
                            if exactOnly then
                                -- Withdraw exact amount needed
                                local needed = reagentsToWithdraw[itemID]
                                if needed > 0 then
                                    local amountToWithdraw = math.min(stackCount, needed)
                                    
                                    if amountToWithdraw < stackCount then
                                        -- Split the stack
                                        C_Container.SplitContainerItem(bag, slot, amountToWithdraw)
                                        -- The split puts the items on the cursor, now place them
                                        C_Container.PickupContainerItem(targetBag, targetSlot)
                                    else
                                        -- Take the whole stack
                                        C_Container.PickupContainerItem(bag, slot)
                                        C_Container.PickupContainerItem(targetBag, targetSlot)
                                    end
                                    
                                    if itemName then
                                        table.insert(withdrawnItems, itemName .. " x" .. amountToWithdraw)
                                    end
                                    
                                    withdrawn = withdrawn + 1
                                    reagentsToWithdraw[itemID] = math.max(0, needed - amountToWithdraw)
                                end
                        else
                            -- Withdraw all
                            C_Container.PickupContainerItem(bag, slot)
                            C_Container.PickupContainerItem(targetBag, targetSlot)
                            
                            if itemName then
                                table.insert(withdrawnItems, itemName .. " x" .. stackCount)
                            end
                            
                            withdrawn = withdrawn + 1
                        end
                        else
                            print("|cFFFFFF00ReagentBank:|r No empty bag slots available, skipping", itemName or itemID)
                        end
                    end
                end
            end
        end
    end
    
    if withdrawn > 0 then
        print("|cFF00FF00ReagentBank:|r Withdrew " .. withdrawn .. " reagent stack(s) for recipes:")
        for _, itemName in ipairs(withdrawnItems) do
            print("  - " .. itemName)
        end
    else
        print("|cFFFFFF00ReagentBank:|r No reagents found in bank for selected recipes!")
    end
end

-- Register event to scan recipes when profession window opens
local professionFrame = CreateFrame("Frame")
professionFrame:RegisterEvent("TRADE_SKILL_SHOW")
professionFrame:RegisterEvent("NEW_RECIPE_LEARNED")
professionFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "TRADE_SKILL_SHOW" then
        -- Small delay to ensure profession data is loaded
        C_Timer.After(0.5, function()
            ReagentBank:ScanRecipes()
        end)
    elseif event == "NEW_RECIPE_LEARNED" then
        local recipeID, recipeLevel, baseRecipeID = ...
        if not recipeID then return end

        local updated = false
        local recipeName = "Unknown Recipe"
        local currentToon = UnitName("player") .. "-" .. GetRealmName()

        -- Bypass C_TradeSkillUI - directly flip the boolean in the account-wide cache
        if ReagentBankTrackerDB and ReagentBankTrackerDB.characterRecipes and 
           ReagentBankTrackerDB.characterRecipes[currentToon] then
            for professionName, recipes in pairs(ReagentBankTrackerDB.characterRecipes[currentToon]) do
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
        for professionName, recipes in pairs(ReagentBank.RecipeCache) do
            for _, recipe in ipairs(recipes) do
                if recipe.id == recipeID then
                    recipe.isLearned = true
                    recipeName = recipe.name or recipeName
                    break
                end
            end
        end

        -- Update per-character cache as well
        if not ReagentBankDB then ReagentBankDB = {} end
        ReagentBankDB.cachedRecipes = ReagentBank.RecipeCache

        -- Update GUI if the addon is open
        if updated then
            if ReagentBankGUI and ReagentBankGUI.PopulateRecipeList then
                local mainFrame = _G["ReagentBankMainFrame"]
                if mainFrame and mainFrame:IsShown() then
                    -- Trigger a recipe list refresh if viewing current character
                    if ReagentBankGUI.selectedToon == currentToon or not ReagentBankGUI.selectedToon then
                        local currentProfession = ReagentBankGUI.currentProfession
                        if currentProfession and ReagentBankTrackerDB.characterRecipes[currentToon] and 
                           ReagentBankTrackerDB.characterRecipes[currentToon][currentProfession] then
                            ReagentBankGUI.PopulateRecipeList(ReagentBankTrackerDB.characterRecipes[currentToon][currentProfession], currentProfession)
                        end
                    end
                end
            end
            print("|cFF00FF00ReagentBank:|r Successfully marked " .. recipeName .. " (" .. recipeID .. ") as Learned!")
        else
            print("|cFFFF0000ReagentBank:|r Recipe ID " .. recipeID .. " was learned, but hasn't been cached yet. Open your profession window to scan.")
        end
    end
end)

-- ========== CHARACTER TRACKER FUNCTIONS ==========

function ReagentBank:ScanCharacterReagents(silent)
    if not ReagentBankTrackerDB then ReagentBankTrackerDB = {} end
    if not ReagentBankTrackerDB.characterReagents then ReagentBankTrackerDB.characterReagents = {} end
    
    local playerName = UnitName("player")
    local realmName = GetRealmName()
    local characterKey = playerName .. "-" .. realmName
    
    -- Initialize character data
    ReagentBankTrackerDB.characterReagents[characterKey] = {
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
    ReagentBankTrackerDB.characterReagents[characterKey].bags = bagsData
    ReagentBankTrackerDB.characterReagents[characterKey].reagentBank = reagentBankData
    ReagentBankTrackerDB.characterReagents[characterKey].bank = bankData
    ReagentBankTrackerDB.characterReagents[characterKey].warbank = warbankData
    
    local totalBags = 0
    local totalReagentBank = 0
    local totalBank = 0
    local totalWarbank = 0
    for _ in pairs(bagsData) do totalBags = totalBags + 1 end
    for _ in pairs(reagentBankData) do totalReagentBank = totalReagentBank + 1 end
    for _ in pairs(bankData) do totalBank = totalBank + 1 end
    for _ in pairs(warbankData) do totalWarbank = totalWarbank + 1 end

    if not silent then
        print("|cFF00FF00ReagentBank:|r Scanned " .. characterKey)
        print("  - Bags: " .. totalBags .. " unique reagents")
        print("  - Reagent Bank: " .. totalReagentBank .. " unique reagents")
        if self:IsBankOpen() then
            print("  - Bank: " .. totalBank .. " unique reagents")
        else
            print("  - Bank: " .. totalBank .. " unique reagents (cached)")
        end
        print("  - Warbank: " .. totalWarbank .. " unique reagents")
    end
end

function ReagentBank:CheckCraftingReagents(recipes)
    if not recipes or #recipes == 0 then
        print("|cFFFF0000ReagentBank:|r Invalid recipe data!")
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
        if ReagentBankTrackerDB and ReagentBankTrackerDB.characterReagents and ReagentBankTrackerDB.characterReagents[characterKey] then
            local cachedBank = ReagentBankTrackerDB.characterReagents[characterKey].bank or {}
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
    if ReagentBankTrackerDB and ReagentBankTrackerDB.characterReagents and ReagentBankTrackerDB.characterReagents[characterKey] then
        local cachedWarbank = ReagentBankTrackerDB.characterReagents[characterKey].warbank or {}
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
    print("|cFF00D4FFReagentBank:|r Checking reagents for " .. #recipes .. " recipe(s)")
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
SLASH_REAGENTBANK1 = "/reagentbank"
SLASH_REAGENTBANK2 = "/rb"
SlashCmdList["REAGENTBANK"] = function(msg)
    local cmd, arg1 = msg:match("^(%S*)%s*(.-)$")

    if cmd == "check" then
        -- Trigger the reagent check from the GUI
        if ReagentBankGUI and ReagentBankGUI.TriggerReagentCheck then
            ReagentBankGUI.TriggerReagentCheck()
        else
            print("|cFFFF0000ReagentBank:|r GUI not loaded. Please open the addon first.")
        end
    elseif cmd == "selected" then
        -- Show saved selected recipes
        if ReagentBankDB and ReagentBankDB.selectedRecipes then
            print("|cFF00FF00Saved selected recipes:|r")
            for id, _ in pairs(ReagentBankDB.selectedRecipes) do
                print("  Recipe ID: " .. tostring(id))
            end
        else
            print("|cFFFF0000No saved selected recipes|r")
        end
    elseif cmd == "clear" then
        -- Clear saved selected recipes
        if ReagentBankDB then
            ReagentBankDB.selectedRecipes = {}
            print("|cFF00FF00Cleared all saved selected recipes|r")
            -- Refresh UI checkboxes
            if ReagentBankGUI and ReagentBankGUI.RefreshCheckboxStates then
                ReagentBankGUI.RefreshCheckboxStates()
            end
        end
    elseif cmd == "" or cmd == "help" then
        if cmd == "" then
            -- No command provided, toggle the addon window
            if ReagentBankGUI and ReagentBankGUI.Toggle then
                ReagentBankGUI.Toggle()
            end
        else
            print("|cFF00FF00ReagentBank Commands:|r")
            print("  /reagentbank check - Check reagents for selected recipes")
            print("  /reagentbank selected - Show saved selected recipes")
            print("  /reagentbank clear - Clear saved selected recipes")
            print("  /rb check - Short form")
        end
    else
        print("|cFFFF0000ReagentBank:|r Unknown command. Use /reagentbank help")
    end
end

-- Initialize scale and minimap button position after addon loads
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, addonName)
    if addonName == "ReagentBankManager" then
        if ReagentBankGUI and ReagentBankGUI.InitializeScale then
            ReagentBankGUI.InitializeScale()
        end

        -- Initialize minimap button position (account-wide)
        if not ReagentBankTrackerDB then ReagentBankTrackerDB = {} end
        if not ReagentBankTrackerDB.minimapButton then
            -- Default position on outside edge (angle calculation: top-left area)
            local angle = math.rad(225) -- 225 degrees = top-left
            local radius = 100 -- Outside the minimap edge
            ReagentBankTrackerDB.minimapButton = { x = math.cos(angle) * radius, y = math.sin(angle) * radius }
        end

        -- Restore minimap button position from SavedVariables
        minimapButton:ClearAllPoints()
        minimapButton:SetPoint("CENTER", Minimap, "CENTER", ReagentBankTrackerDB.minimapButton.x, ReagentBankTrackerDB.minimapButton.y)

        self:UnregisterEvent("ADDON_LOADED")
    end
end)

print("|cFF00FF00ReagentBank|r loaded! Type /rb to open the manager.")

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
            ReagentBank:ScanCharacterReagents(true)
            lastAutoScanTime = GetTime()
            autoScanTimer = nil
        end)
        return
    end

    -- Safe to scan now
    ReagentBank:ScanCharacterReagents(true)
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
            ReagentBank:ScanCharacterReagents(true)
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
            ReagentBank:ScanCharacterReagents(true)
            lastAutoScanTime = GetTime()
        end)
    elseif event == "PLAYERBANKSLOTS_CHANGED" then
        -- Scan when bank slots change
        TriggerAutoScan()
    end
end)
