-- Run from the repository root: lua tests/transfer_queue_test.lua
local function read(file)
    local f = assert(io.open(file, "rb"))
    local s = f:read("*a"); f:close(); return s
end
local core = read("RPReagentAgent/core/Core.lua")
local a = assert(core:find("SLASH_RPREAGENTAGENT1", 1, true))
local b = assert(core:find("local function recipeNeeds(", 1, true))
local c = assert(core:find("function RPReagentAgent:ScanRecipes()", b, true))
assert(loadstring(core:sub(1, a-1) .. core:sub(b,c-1)))()
local Agent = RPReagentAgent
local now, timers, bags, capacities, cursor, open, accessible, eventHandler, messages, attempts, accepted, clearCount, failAfter, failMode, delay, accountBoundLinks, untilEquipLinks
local reagentFlags, reagentRejections, attemptBags, bagFamilies
local function schedule(dt, cb)
    local timer = {at=now+dt, callback=cb}
    function timer:Cancel() self.cancelled=true end
    timers[#timers+1]=timer
    return timer
end
local function advance(untilTime)
    local count = 0
    while true do
        local idx, first
        for i,t in ipairs(timers) do
            if t.at <= untilTime and (not first or t.at < first.at) then idx,first=i,t end
        end
        if not first then break end
        table.remove(timers,idx)
        now=first.at
        if not first.cancelled then first.callback() end
        count=count+1; assert(count<10000,"timer runaway")
    end
    now=untilTime
end
local function reset()
    now=0; timers={}; bags={[5]={},[6]={},[12]={},[13]={},[0]={},[1]={},[2]={},[3]={},[4]={}}
    capacities={[5]=100,[0]=100,[6]=98,[12]=98,[13]=98}
    cursor=nil; open=true; accessible=true; messages={}; attempts={}; accepted=0; clearCount=0
    failAfter=math.huge; failMode="error"; delay=0.2
    RPReagentAgentTrackerDB={}
    RPReagentAgentDB={}
    accountBoundLinks={}; untilEquipLinks={}
    reagentFlags={}; reagentRejections={}; attemptBags={}; bagFamilies={}
end
local function stack(id,count)
    return {itemID=id,stackCount=count,hyperlink="item:"..id,isLocked=false}
end
function GetTime() return now end
function GetCursorInfo() if cursor then return "item",cursor.id end end
function InCombatLockdown() return false end
function ClearCursor()
    clearCount=clearCount+1
    if cursor then bags[cursor.bag][cursor.slot].isLocked=false; cursor=nil end
end
function CreateFrame()
    return {RegisterEvent=function() end,SetScript=function(_,name,fn) if name=="OnEvent" then eventHandler=fn end end}
end
BankFrame={IsShown=function() return open end}
Enum={BankType={Account=2,Character=0},BagIndex={ReagentBag=5,CharacterBankTab_1=6,AccountBankTab_1=12,AccountBankTab_2=13}}
C_Bank={CanUseBank=function(bank) return bank==0 or accessible end,FetchPurchasedBankTabIDs=function(bank) return bank==0 and {6} or {12,13} end}
C_Timer={NewTimer=schedule}
C_Item={
    GetItemInfo=function(id)
        id=tonumber(tostring(id):match("item:(%d+)")) or id
        return "Reagent"..id,nil,nil,nil,nil,"Trade Goods","Herb",1000,"",nil,nil,7,9,nil,nil,nil,reagentFlags[id]
    end,
    GetItemCount=function(id)
        local n=0
        for bag=0,5 do for _,s in pairs(bags[bag]) do if s.itemID==id then n=n+s.stackCount end end end
        return n
    end
}
-- Mock live item location and localization, not only static bind types.
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_Item.IsBound=function(loc) return bags[loc.bag][loc.slot].apiBound or false end
C_Item.IsBoundToAccountUntilEquip=function(loc) return bags[loc.bag][loc.slot].untilEquip or false end
C_Item.IsItemBindToAccount=function(link) return accountBoundLinks[link] or false end
C_Item.IsItemBindToAccountUntilEquip=function(link) return untilEquipLinks[link] or false end
ERR_REAGENTBAG_ITEM_TYPE="Localized reagent bag refusal"
ITEM_ACCOUNTBOUND="Localized Warbound"
ITEM_ACCOUNTBOUND_UNTIL_EQUIP="Localized Warbound until equipped"
C_TooltipInfo={GetBagItem=function(bag,slot)
    local s=bags[bag] and bags[bag][slot]
    return {lines=s and s.bindingTooltip and {{leftText=s.bindingTooltip}} or {}}
end}
C_Container={
    GetContainerItemInfo=function(bag,slot) return bags[bag] and bags[bag][slot] end,
    GetContainerItemID=function(bag,slot) local i=bags[bag] and bags[bag][slot]; return i and i.itemID end,
    GetContainerNumSlots=function(bag) return capacities[bag] or 0 end,
    GetContainerNumFreeSlots=function(bag)
        local n=capacities[bag] or 0
        for _ in pairs(bags[bag] or {}) do n=n-1 end
        return n,bagFamilies[bag] or 0
    end
}
local function pick(bag,slot,amount)
    assert(not cursor,"unexpected existing cursor")
    local s=assert(bags[bag][slot])
    assert(not s.isLocked,"picked locked source")
    s.isLocked=true
    cursor={bag=bag,slot=slot,id=s.itemID,count=amount or s.stackCount}
end
function C_Container.SplitContainerItem(bag,slot,amount) pick(bag,slot,amount) end
function C_Container.PickupContainerItem(bag,slot)
    if not cursor then pick(bag,slot); return end
    assert(not bags[bag][slot],"overwriting destination")
    local move=cursor
    attempts[#attempts+1]=now
    attemptBags[#attemptBags+1]=bag
    if bag==5 and reagentRejections[move.id] then
        if reagentRejections[move.id]=="released" then
            -- Ambiguous outcome: the cursor disappeared. Do not attempt another move.
            bags[move.bag][move.slot].isLocked=false
            cursor=nil
        end
        local message=reagentRejections[move.id]=="english" and
            "Only Reagents can be placed in Reagent Bags." or ERR_REAGENTBAG_ITEM_TYPE
        eventHandler(nil,"UI_ERROR_MESSAGE",0,message)
        return
    end
    if accepted>=failAfter then
        if failMode=="error" then eventHandler(nil,"UI_ERROR_MESSAGE",0,"Internal Bag Error")
        elseif failMode=="silent" then
            -- Client appears to accept the request, but server never confirms.
            bags[move.bag][move.slot].isLocked=false; cursor=nil
        end
        return
    end
    accepted=accepted+1; cursor=nil
    schedule(delay,function()
        local src=assert(bags[move.bag][move.slot])
        if src.stackCount==move.count then bags[move.bag][move.slot]=nil
        else src.stackCount=src.stackCount-move.count; src.isLocked=false end
        bags[bag][slot]=stack(move.id,move.count)
    end)
end
local log=print
print=function(m) messages[#messages+1]=tostring(m) end
reset()
dofile("RPReagentAgent/core/TransferQueue.lua")
local function result(needle)
    for _,message in ipairs(messages) do if message:find(needle,1,true) then return true end end
    error("Missing result: "..needle.." messages: "..table.concat(messages," | "))
end
local function fill(n) for i=1,n do bags[5][i]=stack(1000+i,10) end end
local function test(name,fn)
    reset()
    fn()
    assert(not Agent.TransferQueue.active,"queue left active")
    log("PASS "..name)
end
test("100 stacks, asynchronously confirmed, paced",function()
    fill(100); Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(120)
    assert(accepted==100 and #attempts==100 and clearCount==0)
    for i=2,#attempts do assert(attempts[i]-attempts[i-1]>=0.499) end
    result("100/100 stacks confirmed (1000 items)")
end)
test("server error stops immediately, reports 20 confirmed",function()
    fill(100); failAfter=20; Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(120)
    assert(accepted==20 and #attempts==21 and clearCount==1)
    result("20/100 stacks confirmed"); result("Internal Bag Error")
end)
test("silent server rejection times out without retry",function()
    fill(5); failAfter=1; failMode="silent"; Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(30)
    assert(accepted==1 and #attempts==2); result("confirmation timeout")
    result("1/5 stacks confirmed")
end)
test("cancel pending and refuse overlap",function()
    fill(5); Agent:DepositReagents({},"Alchemy",{},"Warbank")
    Agent:DepositReagents({},"Alchemy",{},"Warbank"); Agent:CancelTransfer(); advance(30)
    assert(#attempts==1); result("already running"); result("cancelled"); result("not confirmed")
end)
test("bank closing cancels scheduled transfers",function()
    fill(5); Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(0.4)
    open=false; eventHandler(nil,"BANKFRAME_CLOSED"); advance(30)
    assert(#attempts==1); result("bank closed")
end)
test("locked source stops before pickup",function()
    fill(3); bags[5][3].isLocked=true; Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(30)
    assert(#attempts==0); result("source stack locked")
end)
test("nonempty cursor untouched",function()
    fill(3); cursor={id=777}; Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(30)
    assert(#attempts==0 and clearCount==0); result("cursor already occupied")
end)
test("destination full, no pickup",function()
    fill(3); capacities[12]=1; capacities[13]=1; bags[12][1]=stack(1,1); bags[13][1]=stack(2,1)
    Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(30)
    assert(#attempts==0); result("no eligible empty destination slot")
end)
test("access lost after one transfer",function()
    fill(5); Agent:DepositReagents({},"Alchemy",{},"Warbank"); advance(0.4); accessible=false; advance(30)
    assert(#attempts==1); result("destination bank unavailable")
end)
test("withdraw grouped matching stacks",function()
    bags[12][1]=stack(555,5); bags[12][2]=stack(556,6)
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20); assert(accepted==2); result("2/2 stacks confirmed (11 items)")
end)
test("exact recipe amount subtracts existing items and splits",function()
    bags[12][1]=stack(555,20); bags[5][1]=stack(555,2)
    Agent:WithdrawExactRecipeAmounts({{quantity=1,reagents={{itemID=555,quantity=7}}}})
    advance(20); assert(accepted==1 and bags[12][1].stackCount==15); result("1/1 stacks confirmed (5 items)")
end)
test("all recipe withdrawal",function()
    bags[12][1]=stack(555,20); bags[12][2]=stack(556,20)
    Agent:WithdrawAllRecipeReagents({{reagents={{itemID=555,quantity=1}}}})
    advance(20); assert(accepted==1 and bags[12][2]); result("1/1 stacks confirmed (20 items)")
end)
test("configuration clamps lower limit and uses valid setting",function()
    Agent:SetTransferInterval(100); assert(Agent:TransferInterval()==0.5)
    Agent:SetTransferInterval(750); assert(Agent:TransferInterval()==0.75)
end)
test("checked binding filter excludes soulbound and Warbound variants on deposit",function()
    fill(9)
    bags[5][1].isBound=true
    bags[5][2].apiBound=true
    bags[5][3].bindingTooltip=ITEM_ACCOUNTBOUND
    bags[5][4].untilEquip=true
    bags[5][5].bindingTooltip=ITEM_ACCOUNTBOUND_UNTIL_EQUIP
    bags[5][6].bindingTooltip="Warbound"
    -- Items 1007 and 1008 are recognized by the static account APIs.
    accountBoundLinks["item:1007"]=true; untilEquipLinks["item:1008"]=true
    assert(Agent:GetExcludeBoundItems())
    Agent:DepositReagents({},"Alchemy",{},"Warbank")
    advance(20)
    assert(accepted==1)
    for i=1,8 do assert(bags[5][i],"bound stack moved: "..i) end
    assert(not bags[5][9])
end)
test("checked binding filter skips bound withdrawal but allows unbound",function()
    bags[6][1]=stack(501,5); bags[6][1].isBound=true
    bags[6][2]=stack(502,6); bags[6][2].bindingTooltip="Warbound"
    bags[6][3]=stack(503,7); bags[6][3].bindingTooltip="Binds when picked up"
    Agent:WithdrawReagents({},"Alchemy",{},"Bank")
    advance(20)
    assert(accepted==1 and bags[6][1] and bags[6][2] and not bags[6][3])
end)
test("unchecked binding filter allows both bound types in character bank",function()
    Agent:SetExcludeBoundItems(false)
    assert(not Agent:GetExcludeBoundItems() and RPReagentAgentDB.excludeBoundItems==false)
    fill(2); bags[5][1].isBound=true; bags[5][2].bindingTooltip="Warbound"
    Agent:DepositReagents({},"Alchemy",{},"Bank"); advance(20)
    assert(accepted==2 and not bags[5][1] and not bags[5][2])
    -- Mock the binding metadata on the stacks in their new slots.
    bags[6][1].isBound=true; bags[6][2].bindingTooltip="Warbound"
    Agent:WithdrawReagents({},"Alchemy",{},"Bank"); advance(40)
    assert(accepted==4 and not bags[6][1] and not bags[6][2])
end)
test("recipe withdrawal remains unaffected by general binding filter",function()
    assert(Agent:GetExcludeBoundItems())
    bags[6][1]=stack(555,20); bags[6][1].isBound=true
    Agent:WithdrawAllRecipeReagents({{reagents={{itemID=555,quantity=1}}}})
    advance(20)
    assert(accepted==1)
end)
test("known non-crafting trade goods bypass the reagent bag",function()
    bags[12][1]=stack(555,5); reagentFlags[555]=false
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==1 and #attempts==1 and attemptBags[1]==0 and bags[0][1].itemID==555)
    result("1/1 stacks confirmed (5 items)")
end)
test("crafting reagents still prefer the reagent bag",function()
    bags[12][1]=stack(555,5); reagentFlags[555]=true
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==1 and #attempts==1 and attemptBags[1]==5 and bags[5][1].itemID==555)
end)
test("full reagent bag falls back to the first normal bag",function()
    bags[12][1]=stack(555,5); reagentFlags[555]=true
    capacities[5]=1; bags[5][1]=stack(1,1)
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==1 and #attempts==1 and attemptBags[1]==0)
end)
test("explicit reagent bag refusal falls back once and remembers the rejected item",function()
    bags[12][1]=stack(555,5); bags[12][2]=stack(555,7)
    reagentFlags[555]=true; reagentRejections[555]=true
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==2 and #attempts==3 and clearCount==0)
    assert(attemptBags[1]==5 and attemptBags[2]==0 and attemptBags[3]==0)
    assert(not bags[12][1] and not bags[12][2] and bags[0][1].stackCount==7 and bags[0][2].stackCount==5)
    assert(attempts[3]-attempts[2]>=0.499)
    result("2/2 stacks confirmed (12 items)")
end)
test("recipe split withdrawal falls back to a normal bag and skips specialty bags",function()
    bags[12][1]=stack(555,20); reagentRejections[555]="english"
    capacities[0]=1; bags[0][1]=stack(1,1)
    capacities[1]=10; bagFamilies[1]=32; capacities[2]=10
    Agent:WithdrawExactRecipeAmounts({{reagents={{itemID=555,quantity=7}}}}); advance(20)
    assert(accepted==1 and #attempts==2 and attemptBags[1]==5 and attemptBags[2]==2)
    assert(bags[12][1].stackCount==13 and bags[2][1].stackCount==7 and clearCount==0)
    result("1/1 stacks confirmed (7 items)")
end)
test("reagent rejection with no normal bag space returns cursor to source",function()
    bags[12][1]=stack(555,5); reagentRejections[555]=true
    capacities[0]=1; bags[0][1]=stack(1,1)
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==0 and #attempts==1 and clearCount==1 and not cursor)
    assert(bags[12][1].stackCount==5 and not bags[12][1].isLocked)
    result("no eligible empty destination slot")
end)
test("reagent refusal without the original cursor is not retried",function()
    bags[12][1]=stack(555,5); reagentRejections[555]="released"
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==0 and #attempts==1 and clearCount==0 and bags[12][1].stackCount==5)
    result("0/1 stacks confirmed"); result(ERR_REAGENTBAG_ITEM_TYPE)
end)
test("other errors while placing into reagent bag still stop immediately",function()
    bags[12][1]=stack(555,5); failAfter=0
    Agent:WithdrawReagents({},"Alchemy",{},"Warbank"); advance(20)
    assert(accepted==0 and #attempts==1 and attemptBags[1]==5 and clearCount==1)
    result("Internal Bag Error")
end)
log("All 25 transfer queue tests passed.")
