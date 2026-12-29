-- Load the actual TOC in order with a small WoW frame stub.
-- This catches missing dependencies and tests application behavior without a client.
local log = print
print = function() end
local frames = {}
local displayScale = 1
local displayTimers = {}
local MT = {}
local methods = {}
MT.__index = function(_, key)
    if methods[key] then return methods[key] end
    if type(key) == "string" and (key:match("^Set") or key:match("^Enable") or key:match("^Register")
            or key:match("^Unregister") or key:match("^Clear") or key == "StartMoving"
            or key == "StopMovingOrSizing" or key == "LockHighlight" or key == "UnlockHighlight") then
        return function() end
    end
    return nil
end
local function object(kind, name, parent, region)
    local o = setmetatable({kind=kind, name=name, scripts={}, children={}, regions={},
        shown=true, text="", checked=false, width=320, height=180, value=0, min=0, max=100}, MT)
    if parent then
        local dest = region and parent.regions or parent.children
        dest[#dest+1] = o
    end
    o.parent = parent
    if name then _G[name] = o end
    if not region then frames[#frames+1] = o end
    return o
end
function methods:CreateFontString(name) return object("FontString", name, self, true) end
function methods:CreateTexture(name) return object("Texture", name, self, true) end
function methods:SetScript(key, fn) self.scripts[key] = fn end
function methods:GetScript(key) return self.scripts[key] end
function methods:HookScript(key, fn)
    local old = self.scripts[key]
    self.scripts[key] = function(...) if old then old(...) end; fn(...) end
end
function methods:SetSize(w,h) self.width=w; self.height=h end
function methods:SetPoint(...) self.point={...} end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(n) self.level=n end
function methods:SetText(text) self.text=text end
function methods:GetText() return self.text end
function methods:SetChecked(checked) self.checked=not not checked end
function methods:GetChecked() return self.checked end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown end
function methods:SetBackdrop(backdrop) self.backdrop=backdrop end
function methods:SetBackdropColor(...) self.fill={...} end
function methods:SetBackdropBorderColor(...) self.border={...} end
function methods:SetTextColor(...) self.textColor={...} end
function methods:SetTexture(path) self.texture=path end
function methods:SetVertexColor(...) self.vertexColor={...} end
function methods:ClearAllPoints() self.point=nil end
-- Model the cached glyph scale: an identical SetFont call leaves stale glyphs.
function methods:GetFont()
    return unpack(self.font or {"Fonts\\FRIZQT__.TTF",12,""})
end
function methods:SetFont(file,size,flags)
    local oldFile,oldSize,oldFlags = self:GetFont()
    flags = flags or ""
    if oldFile~=file or oldSize~=size or (oldFlags or "")~=flags or not self.glyphScale then
        self.glyphScale = displayScale
        self.fontChanges = (self.fontChanges or 0) + 1
    end
    self.font={file,size,flags}
    return true
end
function methods:SetFontObject()
    self:SetFont("Fonts\\FRIZQT__.TTF",12,"")
end
function methods:GetChildren() return unpack(self.children) end
function methods:GetRegions() return unpack(self.regions) end
function methods:GetObjectType() return self.kind end
function methods:GetValue() return self.value end
function methods:SetValue(v) self.value=v end
function methods:GetMinMaxValues() return self.min,self.max end
function methods:SetMinMaxValues(a,b) self.min=a;self.max=b end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:SetVerticalScroll(v) self.scroll=v end
function methods:GetCenter() return 0,0 end
function methods:GetEffectiveScale() return 1 end
function methods:SetScale(s) self.scale=s end
function methods:GetName() return self.name end
function methods:GetStringHeight() return 16 end
function methods:GetStringWidth() return #self.text * 6 end
function methods:SetParent(p) self.parent=p end
function methods:RegisterEvent(event)
    self.events=self.events or {}; self.events[event]=true
end
function methods:UnregisterEvent(event) if self.events then self.events[event]=nil end end
function CreateFrame(kind, name, parent) return object(kind,name,parent) end
UIParent=CreateFrame("Frame","UIParent")
Minimap=CreateFrame("Frame","Minimap")
GameTooltip=CreateFrame("Frame","GameTooltip")
UISpecialFrames={}
SlashCmdList={}
StaticPopupDialogs={}
RPReagentAgentDB={}
RPReagentAgentTrackerDB={}
function UnitName() return "Test" end
function GetRealmName() return "Realm" end
function GetTime() return 1 end
C_Timer={After=function(delay,callback)
    if delay==0 then displayTimers[#displayTimers+1]=callback end
end}
local function flushDisplayTimers()
    local count=0
    while #displayTimers>0 do
        count=count+1
        assert(count<20,"font refresh did not settle")
        table.remove(displayTimers,1)()
    end
end
local itemNames={[10]="Silverleaf",[20]="Copper Ore"}
local requested={}
C_Item={RequestLoadItemDataByID=function(id) requested[#requested+1]=id end,
    GetItemInfo=function(id) return itemNames[id] end}
date=os.date

local n=0
for line in io.lines("RPReagentAgent/RPReagentAgent.toc") do
    local path=line:match("^%s*([^#%s][^%s]*%.lua)%s*$")
    if path then
        assert(loadfile("RPReagentAgent/"..path))()
        n=n+1
    end
end
assert(n==8,"Unexpected TOC module count: "..n)
local Agent=RPReagentAgent
local Controller=assert(Agent.Controller)
local Theme=assert(Agent.Theme)
local Widgets=assert(Agent.Widgets)
local main=assert(RPReagentAgentMainFrame)
local minimap=assert(RPReagentAgentMinimapButton)
local settings=assert(RPReagentAgentSettingsFrame)

assert(not main:IsShown())
assert(Controller.NotifyView("Show") and main:IsShown())
assert(Controller.NotifyView("Hide") and not main:IsShown())
minimap.scripts.OnClick(minimap,"LeftButton")
assert(main:IsShown())
minimap.scripts.OnClick(minimap,"RightButton")
assert(settings:IsShown())
assert(Controller.NotifyView("Hide"))
assert(not Controller.NotifyView("NoSuchMethod"))
Agent.OnTransferProgress(true,"Deposit: 2/3 stacks")
Agent.OnTransferProgress(false,"Done")

-- Fire initial load handlers to catch bad dependencies or saved state access.
for _, frame in ipairs(frames) do
    if frame.events and frame.events.ADDON_LOADED and frame.scripts.OnEvent then
        frame.scripts.OnEvent(frame,"ADDON_LOADED","RPReagentAgent")
    end
end
flushDisplayTimers()
-- The two switches keep their order and drive the same persisted preferences.
-- Native checkboxes still exist for multiple-item selection.
local autoOpen, excludeBound, selectionCheckbox
for _, frame in ipairs(frames) do
    if frame.kind=="CheckButton" then selectionCheckbox=frame end
    for _, region in ipairs(frame.regions) do
        if region.text=="Auto-open with Bank" then autoOpen=frame end
        if region.text=="Exclude Soulbound and Warbound" then excludeBound=frame end
    end
end
assert(selectionCheckbox and autoOpen and excludeBound and excludeBound.point[2]==autoOpen)
assert(autoOpen.kind=="Button" and excludeBound.kind=="Button")
assert(not autoOpen:GetChecked() and not RPReagentAgentTrackerDB.autoOpen)
assert(excludeBound:GetChecked() and Controller.GetExcludeBoundItems())
local track=assert(excludeBound.children[1])
local thumb=assert(track.regions[1])
assert(track.width==44 and track.height==20 and thumb.width==16)
assert(track.fill[1]==Theme.Colors.ActiveTabFill[1] and thumb.point[1]=="RIGHT")
assert(thumb.vertexColor[1]==1)
excludeBound.scripts.OnClick(excludeBound)
assert(not excludeBound:GetChecked() and not Controller.GetExcludeBoundItems() and RPReagentAgentDB.excludeBoundItems==false)
assert(track.fill[1]==Theme.Colors.InputFill[1] and thumb.point[1]=="LEFT")
assert(thumb.vertexColor[1]==Theme.Colors.InactiveText[1])
excludeBound.scripts.OnClick(excludeBound)
assert(excludeBound:GetChecked() and Controller.GetExcludeBoundItems() and RPReagentAgentDB.excludeBoundItems==true)
autoOpen.scripts.OnClick(autoOpen)
assert(autoOpen:GetChecked() and RPReagentAgentTrackerDB.autoOpen==true)
autoOpen.scripts.OnClick(autoOpen)
assert(not autoOpen:GetChecked() and RPReagentAgentTrackerDB.autoOpen==false)

-- Initializing a switch updates the visual state but must not change saved values.
local changes=0
local toggle=Widgets.CreateToggle(main,"Demo preference",true,function(value)
    changes=changes+1
    assert(value==false)
end)
assert(toggle:GetChecked() and changes==0)
toggle:SetChecked(false)
toggle:SetChecked(true)
assert(toggle:GetChecked() and changes==0)
toggle.scripts.OnClick(toggle)
assert(not toggle:GetChecked() and changes==1)
toggle.scripts.OnEnter(toggle)
assert(toggle.children[1].border[1]==Theme.Colors.ControlHoverBorder[1])
toggle.scripts.OnLeave(toggle)
assert(toggle.children[1].border[1]==Theme.Colors.ControlBorder[1])

assert(Controller.GetMinimapPosition().x < 0)
Controller.SaveMinimapPosition(3,4)
assert(Controller.GetMinimapPosition().x==3 and RPReagentAgentTrackerDB.minimapButton.y==4)

-- The transfer profession dropdown resolves the saved "All" key to its label.
local professions
for _, frame in ipairs(frames) do
    if frame.options and frame.options[1] and frame.options[1].text=="All Professions" then
        professions=frame
        break
    end
end
assert(professions and professions.selectedText:GetText()=="All Professions")
assert(not RPReagentAgentDB.selectedProfession)
professions.scrollChild.children[2].scripts.OnClick(professions.scrollChild.children[2])
assert(professions.selectedText:GetText()=="Alchemy" and RPReagentAgentDB.selectedProfession=="Alchemy")
professions.scrollChild.children[1].scripts.OnClick(professions.scrollChild.children[1])
assert(professions.selectedText:GetText()=="All Professions" and RPReagentAgentDB.selectedProfession=="All")

-- Shared widget appearance and a callback independent of application state.
assert(Theme.MarkupText("@{Accent}@Example|r")=="|cFFFFD100Example|r")
assert(Theme.Font=="Fonts\\FRIZQT__.TTF")
local active=false
local clicked=false
local tab=Widgets.CreateTab(main,"Demo",0,function() clicked=true;active=true end,function() return active end)
tab:UpdateAppearance(false)
assert(tab.border[1]==0.45 and tab.fill[1]==0.22 and tab.fill[4]==1)
assert(tab.backdrop.edgeSize==1)
tab.scripts.OnEnter(tab)
assert(tab.fill[1]==0.32)
tab.scripts.OnClick(tab)
assert(clicked and active)
tab.scripts.OnLeave(tab)
assert(tab.border[2]==0.45 and tab.fill[1]==75.09375/255 and tab.fill[2]==59.0625/255 and tab.fill[3]==39.65625/255)
assert(tab.regions[1].textColor[1]==1 and tab.regions[1].textColor[2]==1 and tab.regions[1].textColor[3]==1)
assert(main.backdrop.edgeSize==1 and settings.backdrop.edgeSize==1)
assert(main.fill[1]==settings.fill[1] and main.border[1]==0.45)
local action=Widgets.CreateModernButton(main,"Save",Theme.Actions.Positive)
assert(action.fill[1]==0.22 and action.border[1]==0.45 and action.backdrop.edgeSize==1)
assert(action.regions[1].textColor[1]==1 and action.regions[1].font[2]==12)
action.scripts.OnEnter(action)
assert(action.fill[1]==0.32 and action.border[1]==0.62)
action.scripts.OnLeave(action)
assert(action.fill[1]==0.22 and action.border[1]==0.45)
-- The settings tabs share the same selection and hover palette.
local settingsTabs={}
for _, child in ipairs(settings.children) do
    if child.UpdateAppearance then settingsTabs[#settingsTabs+1]=child end
end
assert(#settingsTabs==3 and settingsTabs[1].fill[2]==59.0625/255)
settingsTabs[2].scripts.OnClick(settingsTabs[2])
assert(settingsTabs[1].fill[2]==0.22 and settingsTabs[2].fill[2]==59.0625/255)
settingsTabs[1].scripts.OnClick(settingsTabs[1])
assert(settingsTabs[1].fill[2]==59.0625/255 and settingsTabs[2].fill[2]==0.22)

-- Domain queries do not need a frame. Match the original Boolean combinations.
local recipe={recipeName="Silverleaf Tonic",expansion="Classic",isLearned=true,isCollectible=true,isCollected=false}
local filters={showLearned=true,showUnlearned=true,showCollected=false,showNotCollected=false,
    expansion="Classic",searchText="",showSelectedOnly=false}
assert(Controller.RecipeMatches(recipe,filters,true))
filters.showUnlearned=false; assert(Controller.RecipeMatches(recipe,filters,true))
filters.showLearned=false; assert(not Controller.RecipeMatches(recipe,filters,true))
filters.showUnlearned=true; assert(not Controller.RecipeMatches(recipe,filters,true))
filters.showLearned=true;filters.showCollected=true;assert(not Controller.RecipeMatches(recipe,filters,true))
filters.showNotCollected=true;assert(Controller.RecipeMatches(recipe,filters,true))
filters.showCollected=false;assert(Controller.RecipeMatches(recipe,filters,true))
recipe.isCollectible=false;assert(not Controller.RecipeMatches(recipe,filters,true))
filters.showNotCollected=false;assert(Controller.RecipeMatches(recipe,filters,true))
filters.searchText="silverleaf";assert(Controller.RecipeMatches(recipe,filters,true))
filters.searchText="no match";assert(not Controller.RecipeMatches(recipe,filters,true))
filters.searchText="";filters.expansion="Midnight";assert(not Controller.RecipeMatches(recipe,filters,true))
filters.expansion="Classic";assert(not Controller.RecipeMatches(recipe,filters,false))

local entries=Controller.BuildRecipeSelection({
    {id=1,quantityText="",name="Default"},
    {id=2,quantityText="4",name="Four"},
    {id=3,quantityText="0"},
    {id=4,quantityText="-1"}
})
assert(#entries==2 and entries[1].quantity==1 and entries[2].quantity==4)
local result
Agent.CheckCraftingReagents=function(_, selected) result=selected end
Agent.WithdrawExactRecipeAmounts=function(_, selected) result="exact"..#selected end
Agent.WithdrawAllRecipeReagents=function(_, selected) result="all"..#selected end
assert(not Controller.CheckRecipes({}))
assert(Controller.CheckRecipes(entries) and result==entries)
assert(Controller.WithdrawRecipes(entries,true) and result=="exact2")
assert(Controller.WithdrawRecipes(entries,false) and result=="all2")
assert(not Controller.WithdrawRecipes({},false))

local data={bags={[10]=5},reagentBank={[20]=2},bank={[30]=1}}
assert(Controller.TrackerCharacterMatches(data,"silverleaf"))
assert(Controller.TrackerCharacterMatches(data,"copper"))
assert(not Controller.TrackerCharacterMatches(data,"unknown"))
assert(Controller.TrackerCharacterMatches(data,""))
local bags,reagents,bank=Controller.GetTrackerTotals(data)
assert(bags==1 and reagents==1 and bank==1)
assert(Controller.GetTrackerItemName(123)=="Item #123")
assert(Controller.GetTrackerCharacterKeys({z={},A={}})[1]=="A")

RPReagentAgentTrackerDB.characterRecipes={
    ["Zephyr-Realm"]={Alchemy={}, Blacksmithing={}},
    ["Ana-Realm"]={Mining={}}
}
local toons=Controller.GetAllToonsWithProfessions()
assert(#toons==3 and toons[1].value=="Ana-Realm" and toons[2].value=="Test-Realm")
local professions=Controller.GetProfessionsForToon("Zephyr-Realm")
assert(#professions==3 and professions[2].value=="Alchemy")

-- Ensure the real recipe viewer can build a row and dispatch the original public callback.
RPReagentAgentGUI.PopulateRecipeList({{name="Silverleaf Tonic",id=1,isLearned=true,
    expansion="Classic",reagents={}}},"Alchemy")
local recipeRow
for _, frame in ipairs(frames) do
    if frame.recipeID==1 then
        recipeRow=frame
        assert(frame.label:GetText()=="Silverleaf Tonic")
        frame.checkbox:SetChecked(true)
        frame.quantityBox:SetText("3")
    end
end
assert(recipeRow)
RPReagentAgentGUI.TriggerReagentCheck()
assert(type(result)=="table" and result[1].id==1 and result[1].quantity==3)
-- Display changes invalidate actual glyph caches, including hidden pages,
-- dropdown menus, dynamic recipe rows, and their editable quantity fields.
local watcher, mainTitle, settingsTitle, helpTitle
for _, frame in ipairs(frames) do
    if frame.events and frame.events.DISPLAY_SIZE_CHANGED and frame.events.UI_SCALE_CHANGED then watcher=frame end
    for _, region in ipairs(frame.regions) do
        if region.text==Theme.MarkupText("@{Accent}@RP Reagent Agent|r") then mainTitle=region end
        if region.text=="RPReagentAgent" then settingsTitle=region end
        if region.text=="How to Use RPReagentAgent" then helpTitle=region end
    end
end
assert(watcher and mainTitle and settingsTitle and helpTitle)
local templateButton=CreateFrame("Button",nil,settings)
local templateFont=object("FontString",nil,nil,true)
templateFont:SetFont(Theme.Font,13,"OUTLINE")
templateButton.GetFontString=function() return templateFont end
local unrelated=UIParent:CreateFontString()
unrelated:SetFont(Theme.Font,12,"")
local slider=RPReagentAgentGUI.scaleSlider
slider:SetValue(1.25)
slider.scripts.OnValueChanged(slider,1.25)
flushDisplayTimers()
assert(main.scale==1.25 and RPReagentAgentTrackerDB.scale==1.25)
main:Hide()
settings:Hide()
local originalPoint, originalWidth, originalHeight=main.point,main.width,main.height
local editBox=recipeRow.quantityBox
local watchedFonts={mainTitle,settingsTitle,helpTitle,recipeRow.label,editBox,templateFont,professions.selectedText}
local baseline={}
for i,font in ipairs(watchedFonts) do
    local file,size,flags=font:GetFont()
    baseline[i]={file,size,flags,font:GetText(),font.textColor,font.fontChanges}
end
local function assertRefresh(previous)
    for i,font in ipairs(watchedFonts) do
        assert(font.glyphScale==displayScale,"stale font: "..i)
        local file,size,flags=font:GetFont()
        local expected=baseline[i]
        assert(file==expected[1] and size==expected[2] and flags==expected[3],"font definition changed: "..i)
        assert(font:GetText()==expected[4] and font.textColor==expected[5],"font text/color changed: "..i)
        assert(font.fontChanges==previous[i]+2,"font not refreshed exactly once: "..i)
    end
    assert(main.point==originalPoint and main.width==originalWidth and main.height==originalHeight)
    assert(not main:IsShown() and not settings:IsShown())
    assert(main.scale==1.25 and RPReagentAgentTrackerDB.scale==1.25 and slider:GetValue()==1.25)
    assert(unrelated.glyphScale==1,"unrelated UI font was modified")
end
for _,event in ipairs({"DISPLAY_SIZE_CHANGED","UI_SCALE_CHANGED"}) do
    local previous={}
    for i,font in ipairs(watchedFonts) do previous[i]=font.fontChanges end
    displayScale=displayScale+0.2
    watcher.scripts.OnEvent(watcher,event)
    watcher.scripts.OnEvent(watcher,"UI_SCALE_CHANGED")
    assert(#displayTimers==1,"display events not coalesced")
    assert(mainTitle.glyphScale~=displayScale,"font refresh was not deferred")
    flushDisplayTimers()
    assertRefresh(previous)
end
log("PASS display/UI-scale changes refresh hidden windows and recipe edit fields without altering settings.")
log("All layer tests passed: TOC, theme, widgets, typography, minimap, view routing, recipe selection and tracker queries.")
