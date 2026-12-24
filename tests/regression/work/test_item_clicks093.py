exec(open('work/test_item_badges091.py',encoding='utf-8').read())
lua.execute('''
Core.db.profile.itemProtection.bagControls=true
Core.db.char.protectedItems={};P:Refresh()
local button=CreateFrame("Button");button:Show()
button.GetBagID=function()return 0 end;button.GetID=function()return 1 end
button.GetFrameStrata=function()return "MEDIUM" end;button.GetFrameLevel=function()return 1 end
button.IsMouseOver=function()return false end
P.badges={};P:AddBadge(button)
local badge=P.badges[button];badge.IsMouseOver=function()return false end
local id=P:ButtonItem(button).guid
local function click()
 badge:GetScript("OnMouseDown")(badge,"LeftButton")
 badge:GetScript("OnClick")(badge,"LeftButton")
end
click();assert(P:Records()[id] and P.owned[id] and locked[id],"badge click did not protect")
local addLine,lines=GameTooltip.AddLine
GameTooltip.AddLine=function(_,line)lines[#lines+1]=line end
local function checkHint(warning)
 lines={}
 badge:GetScript("OnEnter")(badge)
 assert(lines[1]=="Unprotect item" and lines[2]=="Click to remove protection from this copy.",table.concat(lines," / "))
 assert(lines[3]==warning,"badge misreported lock status")
 badge:GetScript("OnLeave")(badge)
end
checkHint(nil)
locked[id]=nil
checkHint("Lock not confirmed")
locked[id]=true
local unlock=C_Item.UnlockItem
C_Item.UnlockItem=function()return false end
click()
assert(P:Records()[id] and P.owned[id] and locked[id],"failed release lost protection")
C_Item.UnlockItem=unlock
click();assert(not P:Records()[id] and not locked[id],"badge click did not unprotect")
local releases=#unlockCalls
locked[id]=true
button.IsMouseOver=function()return true end
P:UpdateBadges()
assert(badge:IsShown(),"missing control on a foreign lock")
click()
assert(P:Records()[id] and not P.owned[id],"claimed an existing lock")
checkHint("Lock not confirmed")
click()
assert(not P:Records()[id] and locked[id] and #unlockCalls==releases,"badge released a foreign lock")
locked[id]=nil
button.IsMouseOver=function()return false end
GameTooltip.AddLine=addLine
local original=GameTooltip
local owner,shown,paints=nil,false,0
GameTooltip={
 SetOwner=function(_,o) owner=o;lines={};paints=paints+1 end,
 AddLine=function(_,line) lines[#lines+1]=line end,
 IsOwned=function(_,o)return owner==o end,
 GetOwner=function()return owner end,
 IsShown=function()return shown end,
 Show=function()shown=true end,
 Hide=function()shown=false;owner=nil end,
}
local slot=2
button.GetID=function()return slot end
local other=P:ButtonItem(button).guid
do
 local second=CreateFrame("Button");second:Show()
 second.GetID=function()return 2 end
 second.GetBagID,second.GetFrameStrata,second.GetFrameLevel=button.GetBagID,button.GetFrameStrata,button.GetFrameLevel
 second.IsMouseOver=function()return false end
 P:AddBadge(second)
 local target=P.badges[second]
 target.IsMouseOver=function()return true end
 P:Protect(id);P:Protect(other);P:UpdateBadges()
 button.IsMouseOver=function()return true end
 slot=1;GameTooltip:SetOwner(button);GameTooltip:Show();P:OnTooltip(GameTooltip,0,1)
 assert(P:Hovered()==id)
 button.IsMouseOver=function()return false end
 target:GetScript("OnEnter")(target)
 P:ToggleHovered()
 assert(locked[id] and P:Records()[id],"shortcut over another badge released the previous tooltip copy")
 assert(not locked[other] and not P:Records()[other],"shortcut missed the actual badge")
 assert(not P:Hovered(),"stale Unprotect action can protect again")
 P:UpdateBadges();assert(P:Hovered()==other)
 items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
 assert(not P:Hovered(),"replacement in a badge slot")
 second.GetID=function()return 1 end
 assert(not P:Hovered(),"badge followed the same copy to another slot")
 items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
 assert(not P:Hovered(),"recycled badge")
 second.GetID=function()return 2 end
 local old=CursorHasItem;CursorHasItem=function()return true end
 P:ToggleHovered();assert(not P:Records()[other],"occupied cursor")
 CursorHasItem=old
 target:Hide();GameTooltip:SetOwner(target);GameTooltip:Show()
 assert(not P:Hovered(),"hidden badge")
 button.IsMouseOver=function()return true end
 GameTooltip:SetOwner(button);P:OnTooltip(GameTooltip,0,1)
 slot=2;assert(not P:Hovered(),"pooled native button")
 slot=1;button:Hide();button:Show()
 assert(not P:Hovered(),"reopened button retained a stale tooltip")
 P:OnTooltip(GameTooltip,0,1);assert(P:Hovered()==id)
 GameTooltip:SetOwner({IsMouseOver=function()return true end})
 assert(not P:Hovered(),"unrelated tooltip")
 P:Unprotect(id);button.IsMouseOver=function()return false end
 target.IsMouseOver=function()return false end
 slot=2
end
P:Protect(other)
badge.IsMouseOver=function()return true end
slot=1;P:UpdateBadges()
badge:GetScript("OnEnter")(badge)
assert(lines[1]=="Protect item")
slot=2;P:UpdateBadges()
assert(owner==badge and shown and lines[1]=="Unprotect item" and not lines[3],"bag reflow left the previous action on screen")
local count=paints
P:UpdateBadges()
assert(count==paints,"unchanged badge redrew its tooltip")
locked[other]=nil;P:UpdateBadges()
assert(lines[3]=="Lock not confirmed","lost lock did not refresh warning")
locked[other]=true;P:UpdateBadges()
assert(not lines[3],"lock recovery left stale warning")
badge:GetScript("OnMouseDown")(badge,"LeftButton")
P:Unprotect(other);P:UpdateBadges()
assert(lines[1]=="Protect item","saved state changed without updating the hint")
badge:GetScript("OnClick")(badge,"LeftButton")
assert(not P:Records()[other],"release reversed an intervening action")
badge:GetScript("OnEnter")(badge)
slot=1;click()
assert(not P:Records()[id],"stale hint allowed a click on a different copy")
badge:GetScript("OnEnter")(badge)
P:Records()[id]={itemID=100}
click()
assert(P:Records()[id],"stale protect hint allowed removal")
P:Records()[id]=nil;P:UpdateBadges()
badge:GetScript("OnMouseDown")(badge,"LeftButton")
P:Records()[id]={itemID=100}
badge:GetScript("OnClick")(badge,"LeftButton")
assert(P:Records()[id],"release acted on a changed action before the next refresh")
P:Records()[id]=nil;P:UpdateBadges()
badge:GetScript("OnEnter")(badge)
button:Hide()
assert(not shown and not badge:IsShown(),"hidden item button retained its sibling badge")
button:Show();P:UpdateBadges()
badge:GetScript("OnEnter")(badge)
badge:GetScript("OnMouseDown")(badge,"LeftButton")
slot=4;P:UpdateBadges()
assert(not shown and not badge:IsShown(),"empty slot retained a hint")
slot=1;P:UpdateBadges()
badge:GetScript("OnClick")(badge,"LeftButton")
assert(not P:Records()[id],"retired press survived reuse")
badge:GetScript("OnEnter")(badge)
GameTooltip:SetOwner(button);GameTooltip:Show()
slot=2;P:UpdateBadges()
badge:GetScript("OnLeave")(badge)
slot=4;P:UpdateBadges()
assert(owner==button and shown,"badge stole or hid an unrelated tooltip")
GameTooltip=original
badge.IsMouseOver=function()return false end
button.GetID=function()return 1 end
badge:GetScript("OnMouseDown")(badge,"LeftButton")
button.GetID=function()return 2 end
badge:GetScript("OnClick")(badge,"LeftButton")
assert(not next(P:Records()),"pooled slot changed during click and locked the wrong copy")
button.GetID=function()return 1 end
local oldCursor=CursorHasItem;CursorHasItem=function()return true end
click();assert(not next(P:Records()),"changed protection while holding an item")
CursorHasItem=oldCursor
local oldCombat=InCombatLockdown;InCombatLockdown=function()return true end
click();assert(not next(P:Records()),"changed protection during combat")
InCombatLockdown=oldCombat
Core.db.profile.itemProtection.alwaysShowControls=true
P:UpdateBadges();assert(badge:IsShown(),"always-visible quick control missing")
Core.db.profile.itemProtection.alwaysShowControls=false
P:UpdateBadges();assert(not badge:IsShown(),"always-visible setting did not turn off")
''')
print('Click controls passed: protect, unprotect, changed-slot rejection, occupied cursor, combat and always-visible mode.')

lua.execute('''
-- Even with GUID lock APIs available, startup must not wrap bag use/pickup
-- or introduce a path that releases locks for a cursor operation.
local use=function()end;local pickup=function()end
C_Container.UseContainerItem=use;C_Container.PickupContainerItem=pickup
C_Item.LockItemByGUID=function(id)locked[id]=true end
P:OnDisable();P:OnEnable();drain()
assert(C_Container.UseContainerItem==use and C_Container.PickupContainerItem==pickup,"unsafe use/pickup adapter installed")
assert(not P.WithBagAction and not P.InstallBagActions,"cursor unlock exception returned")
''')
print('Strict-lock regression passed: GUID API availability never installs use/pickup unlock exceptions.')

lua.execute('''
local options=Core.features.itemProtection.buildOptions().args
assert(options.protect and options.saved and options.enabled,"established item locks removed")
assert(not options.previewMode and not options.previewHeader and not options.testItem and not options.test,"developer testing controls exposed")
-- Any saved experiment marker is inert: its protected GUID still acquires a strict lock.
Core.db.char.protectedItems["Item-A"]={itemID=100,mode="disposal-preview"}
items={["0:1"]={guid="Item-A",itemID=100}};P:Refresh()
assert(locked["Item-A"] and P.owned["Item-A"],"legacy experiment marker bypassed strict lock")
''')

lua.execute("""
local options=Core.features.itemProtection.buildOptions().args
local display=options.bagControls
assert(display.type=="select" and not options.alwaysShowControls,"expected one padlock display choice")
assert(display.values.off=="Off" and display.values.hover=="On hover" and display.values.always=="Always")
local settings=Core.db.profile.itemProtection
settings.bagControls=false;settings.alwaysShowControls=true
assert(display.get()=="off" and settings.alwaysShowControls,"reading a disabled preference lost its saved value")
local attempts,releases=0,#unlockCalls
local lock=C_Item.LockItem
C_Item.LockItem=function(...) attempts=attempts+1;return lock(...) end
display.set(nil,"hover")
assert(display.get()=="hover" and settings.bagControls and not settings.alwaysShowControls)
display.set(nil,"always")
assert(display.get()=="always" and settings.bagControls and settings.alwaysShowControls)
display.set(nil,"off")
assert(display.get()=="off" and not settings.bagControls and settings.alwaysShowControls)
options.tooltip.set(nil,false)
assert(not options.tooltip.get() and display.get()=="off")
Core.db.profile.itemProtection={enabled=true,bagControls=true}
assert(display.get()=="hover","padlock choice held onto previous profile")
Core.db.profile.itemProtection=settings
local view,review=options.savedView,options.attention
assert(view and view.hidden() and review.hidden() and not options.saved.hidden(),"healthy copies need no review")
assert(not options.overview.name():find("Needs attention",1,true))
-- Missing links during loading must not collapse two copies into one label.
local records=P:Records()
records["Item-Z"]={itemID=100}
local labels=options.saved.values()
assert(labels["Item-A"]:find("Item 100 #1",1,true) and labels["Item-Z"]:find("Item 100 #2",1,true),
  "identical saved items need distinct labels before links load")
assert(review.name():find(labels["Item-Z"],1,true) and not review.name():find("#1",1,true),
  "filtering out an active lock renumbered the other copy")
records["Item-A"].link="|Hitem:100:1|h[Copper Ore]|h"
records["Item-Z"].link="|Hitem:100:2|h[Copper Ore]|h"
local getGUID=C_Item.GetItemGUID
C_Item.GetItemGUID=nil
labels=options.saved.values()
assert(labels["Item-A"]:find("#1",1,true) and labels["Item-Z"]:find("#2",1,true))
local lines=review.name()
assert(lines:find(labels["Item-A"],1,true)<lines:find(labels["Item-Z"],1,true))
assert(not lines:find("Item-",1,true) and not lines:find("bag 0",1,true))
C_Item.GetItemGUID=function()return nil end
P:Refresh()
local uncertain=options.saved.values()["Item-A"]
assert(uncertain:find("Checking item location",1,true) and not uncertain:find("bag 0",1,true),
  "unreadable GUID reported as absent")
assert(review.name():find(uncertain,1,true) and not review.name():find("Not currently in your bags",1,true),
  "incomplete scan reported a missing copy in Needs attention")
assert(P.owned["Item-A"] and locked["Item-A"],"incomplete scan changed the active lock")
C_Item.GetItemGUID=getGUID
P:Refresh()
assert(options.saved.values()["Item-A"]:find("Native lock active",1,true))
assert(review.name():find("Not currently in your bags",1,true) and not review.name():find("#1",1,true))
items["0:2"],items["0:1"]=items["0:1"],nil
assert(not options.saved.values()["Item-A"]:find("bag 0",1,true),"stale location after moving")
P:Refresh()
assert(options.saved.values()["Item-A"]:find("#1 (bag 0, slot 2)",1,true))
local readLock=C_Item.IsLocked
C_Item.IsLocked=function(location)
  local result=readLock(location)
  items["0:1"],items["0:2"]=items["0:2"],{guid="Replacement",itemID=100}
  return result
end
local stale=options.saved.values()["Item-A"]
assert(stale:find("#1",1,true) and not stale:find("bag 0",1,true),"slot changed during lock read")
C_Item.IsLocked=readLock
items["0:2"]=nil
records["Item-Z"],records["Item-A"].link=nil,nil
P:Refresh()
P:Records()["Missing"]={itemID=100,link="[Missing sword]"}
assert(not view.hidden() and view.get()=="all" and review.hidden())
assert(view.values().all=="All copies (2)" and view.values().attention=="Needs attention (1)")
view.set(nil,"attention")
assert(options.saved.hidden() and not review.hidden() and review.type=="description" and not review.set)
assert(review.name():find("[Missing sword]",1,true) and not review.name():find("Native lock active",1,true))
options.saved.set(nil,"Item-A",false)
assert(P:Records()["Item-A"] and locked["Item-A"],"stale management callback removed a reviewed copy")
assert(options.overview.name():find("Saved copies: 2. Active locks: 1. Needs attention: 1.",1,true))
locked["Item-A"]=nil
assert(review.name():find("Lock not confirmed",1,true) and view.values().attention=="Needs attention (2)")
assert(options.overview.name():find("Active locks: 0",1,true))
assert(not options.saved.values()["Item-A"]:find("Native lock active",1,true))
locked["Item-A"]=true
local copy=items["0:1"]
items["0:1"]={guid="Replacement",itemID=100}
locked["Replacement"]=true
assert(review.name():find("Checking item location",1,true) and not review.name():find("bag 0",1,true))
assert(options.overview.name():find("Active locks: 0",1,true),"counted another copy in a stale slot")
assert(not options.saved.values()["Item-A"]:find("bag 0",1,true),"reported a replacement as the saved copy")
items["0:1"]=copy
locked["Replacement"]=nil
local read=C_Item.IsLocked;C_Item.IsLocked=nil
assert(options.protect.disabled() and options.status.name():find("unavailable"))
assert(not options.saved.values()["Item-A"]:find("Native lock active",1,true))
C_Item.IsLocked=read
settings.enabled=false
assert(view.hidden() and review.hidden() and not options.saved.hidden(),"disabled protection raised a false warning")
settings.enabled=true
assert(view.get()=="all")
view.set(nil,"attention")
P:Records()["Missing"]=nil
assert(review.hidden() and view.hidden() and view.get()=="all" and not options.saved.hidden())
P:Records()["Missing"]={itemID=100,link="[Missing sword]"}
C_Item.LockItem=lock
assert(attempts==0 and #unlockCalls==releases and locked["Item-A"],"settings inspection or display changed locks")
local refreshed=0
function Core:RefreshFeatureOptions(section)
  assert(section=="itemProtection")
  refreshed=refreshed+1
end
P:Schedule();P:Schedule();drain()
assert(refreshed==1,"Inventory changes should refresh the open Item Protection page once")
view.set(nil,"attention")
assert(review.name():find("Not currently in your bags",1,true))
view.set(nil,"all")
assert(not options.saved.hidden() and review.hidden())
P:Unprotect("Item-A");drain()
assert(refreshed>1 and not locked["Item-A"],"An outside action left the protection page stale")
options.saved.set(nil,"Missing",false)
assert(view.hidden() and review.hidden() and options.saved.hidden() and not options.empty.hidden())
""")
