-- One in-flight bank transfer at a time. Never retry an unconfirmed transaction.
local Agent = RPReagentAgent
local Q = {}
Agent.TransferQueue = Q
local PREFIX = "|cFF00D4FFRP Reagent Agent:|r "
local function say(message) print(PREFIX .. message) end
local function info(bag, slot)
    return C_Container.GetContainerItemInfo(bag, slot)
end
local function cursorItem(id)
    local kind, cursorID = GetCursorInfo()
    return kind == "item" and cursorID == id
end
local function bankTypeForBag(bag)
    for i = 1, 5 do
        if bag == Enum.BagIndex["AccountBankTab_" .. i] then return Enum.BankType.Account end
    end
    for i = 1, 6 do
        if bag == (Enum.BagIndex["CharacterBankTab_" .. i] or (5 + i)) then
            return Enum.BankType.Character
        end
    end
end
local function usable(bag)
    local bank = bankTypeForBag(bag)
    return not bank or C_Bank.CanUseBank(bank)
end
function Agent:TransferBankBags(which)
    local bags = {}
    local function add(bank, prefix, count)
        if not C_Bank.CanUseBank(bank) then return end
        local purchased = C_Bank.FetchPurchasedBankTabIDs(bank)
        if purchased then
            for _, bag in ipairs(purchased) do bags[#bags + 1] = bag end
        else
            for i = 1, count do
                local bag = Enum.BagIndex[prefix .. i]
                if bag and C_Container.GetContainerNumSlots(bag) > 0 then bags[#bags + 1] = bag end
            end
        end
    end
    if which == "Bank" or which == "Both" then add(Enum.BankType.Character, "CharacterBankTab_", 6) end
    if which == "Warbank" or which == "Both" then add(Enum.BankType.Account, "AccountBankTab_", 5) end
    return bags
end

function Agent:TransferInterval()
    local value = tonumber(RPReagentAgentTrackerDB and RPReagentAgentTrackerDB.transferIntervalMs) or 500
    return math.max(500, math.min(5000, value)) / 1000
end
function Agent:SetTransferInterval(ms)
    ms = tonumber(ms)
    if not ms or ms < 500 or ms > 5000 or ms ~= math.floor(ms) then
        say("Use /rpra interval 500-5000 (milliseconds).")
        return
    end
    RPReagentAgentTrackerDB = RPReagentAgentTrackerDB or {}
    RPReagentAgentTrackerDB.transferIntervalMs = ms
    say("Transfer interval set to " .. ms .. " ms.")
end

local function report(job, reason)
    local message = job.label .. ": " .. job.completed .. "/" .. #job.tasks .. " stacks confirmed (" .. job.units .. " items)"
    if reason then message = message .. "; stopped: " .. reason end
    if job.pending then message = message .. ". Last attempted transfer not confirmed; inspect your bags." end
    say(message .. ".")
    if Agent.OnTransferProgress then Agent.OnTransferProgress(false, message) end
end
local function stop(job, reason)
    if Q.active ~= job then return end
    Q.active = nil
    if job.timer then job.timer:Cancel(); job.timer = nil end
    report(job, reason)
end
function Agent:CancelTransfer()
    if Q.active then stop(Q.active, "cancelled") else say("No transfer running.") end
end
local function progress(job)
    if Agent.OnTransferProgress then
        Agent.OnTransferProgress(true, job.label .. ": " .. job.completed .. "/" .. #job.tasks .. " stacks")
    end
end
local function later(job, delay, fn)
    if Q.active ~= job then return end
    job.timer = C_Timer.NewTimer(delay, function()
        if Q.active ~= job then return end
        job.timer = nil
        fn(job)
    end)
end
local function ready(job, task)
    if not Agent:IsBankOpen() then stop(job, "bank closed"); return false end
    if InCombatLockdown and InCombatLockdown() then stop(job, "combat started"); return false end
    if not usable(task.bag) then stop(job, "source bank unavailable"); return false end
    return true
end
local function isReagentBag(bag)
    return bag == (Enum.BagIndex.ReagentBag or 5)
end
local function isPlayerBagSlot(bag)
    return bag >= 0 and bag <= 4
end
local function isNormalPlayerBag(bag)
    if not isPlayerBagSlot(bag) then return false end
    -- A specialty bag in a normal inventory slot is not a general-purpose bag.
    if C_Container.GetContainerNumFreeSlots then
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if family and family ~= 0 then return false end
    end
    return true
end
local function reagentKey(task)
    return task.link or task.id
end
local function reagentBagAllowed(job, task)
    if job.rejectedReagentItems[reagentKey(task)] then return false end
    -- GetItemInfo's isCraftingReagent flag is stricter than the addon's
    -- general trade-goods filter. If item data is unavailable, let the game
    -- decide; only an explicit reagent-bag rejection can trigger the fallback.
    if C_Item and C_Item.GetItemInfo then
        return select(17, C_Item.GetItemInfo(task.link or task.id)) ~= false
    end
    return true
end
local function reagentBagError(message)
    return type(message) == "string" and
        (message == ERR_REAGENTBAG_ITEM_TYPE or
         message:lower():gsub("%.$", "") == "only reagents can be placed in reagent bags")
end
local function findDestination(job, task, normalOnly)
    local unavailable = false
    local location = ItemLocation and ItemLocation:CreateFromBagAndSlot(task.bag, task.slot)
    for _, bag in ipairs(job.destinations) do
        local eligible = (not normalOnly or isNormalPlayerBag(bag)) and
            (not isPlayerBagSlot(bag) or isNormalPlayerBag(bag)) and
            (not isReagentBag(bag) or reagentBagAllowed(job, task))
        if eligible and not usable(bag) then unavailable = true
        elseif eligible then
            local bank = bankTypeForBag(bag)
            local allowed = not bank or not location or not C_Bank.IsItemAllowedInBankType or C_Bank.IsItemAllowedInBankType(bank, location)
            if allowed then
                for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                    if not info(bag, slot) and not C_Container.GetContainerItemID(bag, slot) then
                        return bag, slot
                    end
                end
            end
        end
    end
    return nil, unavailable and "destination bank unavailable" or "no eligible empty destination slot"
end
local function place(job, bag, slot)
    job.placing = true
    C_Container.PickupContainerItem(bag, slot)
    job.placing = false
end
local step
local function confirm(job)
    local p = job.pending
    if not p or not ready(job, p.task) then return end
    if not usable(p.bag) then stop(job, "destination bank unavailable"); return end
    local source = info(p.task.bag, p.task.slot)
    local dest = info(p.bag, p.slot)
    local remaining = p.task.count - p.task.amount
    local srcOK = (remaining == 0 and not source) or
        (remaining > 0 and source and source.itemID == p.task.id and source.stackCount == remaining and not source.isLocked)
    local destOK = dest and dest.itemID == p.task.id and dest.stackCount == p.task.amount and not dest.isLocked
    if srcOK and destOK then
        job.pending = nil
        job.completed = job.completed + 1
        job.units = job.units + p.task.amount
        progress(job)
        if job.completed == #job.tasks then stop(job); return end
        later(job, Agent:TransferInterval(), step)
    elseif GetTime() - p.started >= 5 then
        stop(job, "confirmation timeout")
    else
        later(job, 0.1, confirm)
    end
end
step = function(job)
    local task = job.tasks[job.completed + 1]
    if not task then stop(job); return end
    if not ready(job, task) then return end
    if GetCursorInfo() then stop(job, "cursor already occupied"); return end
    local source = info(task.bag, task.slot)
    if not source or source.itemID ~= task.id or source.stackCount ~= task.count or
       (task.link and source.hyperlink ~= task.link) then
        stop(job, "source stack changed"); return
    end
    if source.isLocked then stop(job, "source stack locked"); return end
    local bag, slot = findDestination(job, task)
    if not bag then stop(job, slot); return end
    -- Set pending before issuing calls: a UI_ERROR_MESSAGE may arrive synchronously.
    job.pending = {task = task, bag = bag, slot = slot, started = GetTime()}
    job.issuing = true
    if task.amount < task.count then
        C_Container.SplitContainerItem(task.bag, task.slot, task.amount)
    else
        C_Container.PickupContainerItem(task.bag, task.slot)
    end
    if not job.error and cursorItem(task.id) and Agent:IsBankOpen() and usable(bag) then
        place(job, bag, slot)
        -- The client explicitly refused this destination and the original
        -- item is still on our cursor. No move is in flight, so we may choose
        -- one normal bag without picking up/splitting the source a second time.
        if job.reagentRejected and cursorItem(task.id) and
           not info(bag, slot) and not C_Container.GetContainerItemID(bag, slot) and
           Agent:IsBankOpen() and usable(task.bag) and
           not (InCombatLockdown and InCombatLockdown()) then
            job.rejectedReagentItems[reagentKey(task)] = true
            local fallbackBag, fallbackSlot = findDestination(job, task, true)
            if fallbackBag then
                job.error, job.reagentRejected = nil, false
                job.pending.bag, job.pending.slot = fallbackBag, fallbackSlot
                job.pending.started = GetTime()
                place(job, fallbackBag, fallbackSlot)
            else
                job.error = "reagent bag rejected item; " .. fallbackSlot
            end
        end
    end
    -- Return only our own cursor item if placement failed. Do not clear unrelated items.
    if cursorItem(task.id) then
        ClearCursor()
        job.error = job.error or "pickup or placement rejected"
    end
    job.issuing = false
    if Q.active ~= job then return end
    if job.error then stop(job, job.error); return end
    later(job, 0.1, confirm)
end
function Agent:StartTransfer(label, tasks, destinations)
    if Q.active then say("A transfer is already running; cancel it first."); return false end
    if not self:IsBankOpen() then say("Open the bank first."); return false end
    if #tasks == 0 then say("No matching reagent stacks found."); return false end
    if #destinations == 0 then say("No accessible destination bank tabs."); return false end
    local job = {label = label, tasks = tasks, destinations = destinations, completed = 0, units = 0,
        rejectedReagentItems = {}}
    Q.active = job
    say(label .. ": " .. #tasks .. " stacks queued.")
    progress(job)
    step(job)
    return true
end
-- A bank/UI error stops the queue, except a definitive reagent-bag placement refusal.
local events = CreateFrame("Frame")
events:RegisterEvent("BANKFRAME_CLOSED")
events:RegisterEvent("UI_ERROR_MESSAGE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event, _, message)
    local job = Q.active
    if not job then return end
    local reason = event == "BANKFRAME_CLOSED" and "bank closed" or
                   event == "PLAYER_REGEN_DISABLED" and "combat started" or
                   tostring(message or "game returned an error")
    if job.issuing then
        local rejected = event == "UI_ERROR_MESSAGE" and job.placing and job.pending and
            isReagentBag(job.pending.bag) and reagentBagError(message)
        -- Never replace a different (possibly more serious) error with a bag-type refusal.
        if not job.error or not rejected then
            job.error = reason
            job.reagentRejected = rejected
        end
    else
        stop(job, reason)
    end
end)
