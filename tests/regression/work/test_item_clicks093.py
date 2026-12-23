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
click();assert(not P:Records()[id] and not locked[id],"badge click did not unprotect")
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
