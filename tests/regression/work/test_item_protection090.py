exec(open('work/test_whispers.py',encoding='utf-8').read())
lua.execute('''
local m=getmetatable(UIParent).__index
function m:RegisterEvent(event) self.events=self.events or {};self.events[event]=true end
function m:UnregisterAllEvents() self.events={} end
P={};local get=Core.GetModule
function Core:GetModule(name,...) if name=="ItemProtection" then return P end return get(self,name,...) end
Core.features=Core.features or {}
function Core:RegisterFeature(id,feature) Core.features[id]=feature end
items={ ["0:1"]={guid="Item-A",itemID=100,hyperlink="[Useful sword]"},["0:2"]={guid="Item-B",itemID=100,hyperlink="[Another sword]"} }
locked={};unlockCalls={};lockCalls=0
C_Container={GetContainerNumSlots=function(bag)return bag==0 and 4 or 0 end,
 GetContainerItemInfo=function(bag,slot)return items[bag..":"..slot] end}
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot)return {key=bag..":"..slot}end}
C_Item={GetItemGUID=function(loc)return items[loc.key] and items[loc.key].guid end,
 LockItem=function(loc)local id=C_Item.GetItemGUID(loc);locked[id]=true;lockCalls=lockCalls+1 end,
 UnlockItem=function(loc)local id=C_Item.GetItemGUID(loc);unlockCalls[#unlockCalls+1]=id;locked[id]=nil end,
 UnlockItemByGUID=function(id)unlockCalls[#unlockCalls+1]=id;locked[id]=nil end,
 IsLocked=function(loc)return locked[C_Item.GetItemGUID(loc)] or false end}
''')
lua.execute(root.joinpath('Modules/ItemProtection.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
Core.db.profile.itemProtection=clone(Core.defaults.profile.itemProtection)
P:OnEnable();drain()
local scans=0
EnumerateFrames=function()scans=scans+1 end
local fire=P.events:GetScript("OnEvent")
for i=1,50 do fire(P.events,"ITEM_LOCK_CHANGED")end
drain()
assert(scans==0 and not P.badgeDriver:IsShown(),"lock events enumerated frames or left an idle driver")
for i=1,20 do fire(P.events,"BAG_OPEN")end
drain();assert(scans==1,"bag discovery was not coalesced")
EnumerateFrames=nil
local settings=Core.features.itemProtection.buildOptions().args
assert(settings.saved.hidden() and not settings.empty.hidden())
local lockAPI=C_Item.LockItem
C_Item.LockItem=nil
assert(settings.overview.hidden and settings.overview.hidden(),"Unsupported client promises item protection")
assert(settings.enabled.get() and settings.enabled.name():find("Unavailable") and not settings.enabled.disabled())
C_Item.LockItem=lockAPI
assert(not settings.overview.hidden() and settings.enabled.name()=="Enable item protection")
local combatState=InCombatLockdown
InCombatLockdown=function()return true end
assert(settings.enabled.disabled() and settings.protect.disabled() and settings.saved.disabled())
InCombatLockdown=combatState
-- Retry only a missing confirmation after a known-unlocked first read. Do
-- not retry the native write or claim a lock on a different copy.
local nativeRead,canAccess=C_Item.IsLocked,canaccessvalue
local opaque={}
canaccessvalue=function(value) return value~=opaque end
for _,missing in ipairs({"error","nil","opaque"}) do
  local reads,attempts=0,lockCalls
  C_Item.IsLocked=function(loc)
    reads=reads+1
    if reads==2 then
      if missing=="error" then error("temporary failure") end
      if missing=="opaque" then return opaque end
      return nil
    end
    return nativeRead(loc)
  end
  P:Protect("Item-A")
  assert(locked["Item-A"] and P.owned["Item-A"] and lockCalls==attempts+1,
    "a missing lock confirmation stranded our own item as busy")
  C_Item.IsLocked=nativeRead
  P:Unprotect("Item-A")
  assert(not locked["Item-A"] and not P:Records()["Item-A"])
end
-- A failed first read and a second unavailable confirmation are both
-- inconclusive. Neither grants permission to own or release a lock.
for _,missing in ipairs({"nil","opaque"}) do
  local attempts,releases=lockCalls,#unlockCalls
  C_Item.IsLocked=function() if missing=="opaque" then return opaque end end
  locked["Item-A"]=true
  P:Protect("Item-A")
  assert(not P.owned["Item-A"] and lockCalls==attempts)
  P:Unprotect("Item-A")
  assert(locked["Item-A"] and #unlockCalls==releases)
  locked["Item-A"]=nil
end
local reads=0
C_Item.IsLocked=function()
  reads=reads+1
  if reads==1 then return false end
end
P:Protect("Item-A")
assert(not P.owned["Item-A"] and reads==3, "lock confirmation retry was not bounded")
assert(P.status["Item-A"]=="Native lock status unavailable",
  "reported an unconfirmed lock as a known failure")
C_Item.IsLocked=nativeRead
P:Unprotect("Item-A")
assert(locked["Item-A"])
locked["Item-A"]=nil
canaccessvalue=canAccess
P:Protect("Item-A")
assert(not settings.saved.hidden() and settings.empty.hidden())
assert(P:Records()["Item-A"] and P.owned["Item-A"] and locked["Item-A"])
assert(not P:Records()["Item-B"] and not locked["Item-B"],"protection spread to another copy")
local temp=items["0:1"];items["0:1"]=items["0:2"];items["0:2"]=temp
-- Removal can run before the queued bag refresh. A moved copy still needs a
-- verified release, even on clients where the GUID call has no return value.
local byGUID,beforeMove=C_Item.UnlockItemByGUID,#unlockCalls
C_Item.UnlockItemByGUID=function() end
locked["Item-B"]=true
P:Unprotect("Item-A")
assert(locked["Item-A"] and P:Records()["Item-A"] and P.owned["Item-A"],
  "ineffective GUID unlock lost protection on a moved copy")
assert(locked["Item-B"] and #unlockCalls==beforeMove, "released the busy replacement")
C_Item.UnlockItemByGUID=byGUID
local nativeGUID=C_Item.GetItemGUID
C_Item.GetItemGUID=function(loc) if loc.key~="0:2" then return nativeGUID(loc) end end
P:Unprotect("Item-A")
assert(locked["Item-A"] and #unlockCalls==beforeMove and P:Records()["Item-A"],
  "an unreadable moved slot was treated as an absent item")
C_Item.GetItemGUID=nativeGUID
C_Item.GetItemLocation=function(id) assert(id=="Item-A");return {key="0:2"} end
C_Item.IsLocked=function(loc) if loc.key~="0:2" then return nativeRead(loc) end end
P:Unprotect("Item-A")
assert(locked["Item-A"] and P.owned["Item-A"] and #unlockCalls==beforeMove,
  "released a moved item without a readable lock state")
C_Item.GetItemLocation=nil
C_Item.IsLocked=nativeRead
P:Refresh();assert(P.owned["Item-A"].slot==2,"protection followed the slot instead of GUID")
-- Without the GUID API, a newly resolved slot can only be used if it still
-- contains the target immediately before the release.
items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
C_Item.UnlockItemByGUID=nil
C_Item.IsLocked=function(loc)
  local result=nativeRead(loc)
  items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
  return result
end
P:Unprotect("Item-A")
assert(locked["Item-A"] and locked["Item-B"] and #unlockCalls==beforeMove and P.owned["Item-A"],
  "unlocked a replacement after re-resolving a moved item")
items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
C_Item.IsLocked=nativeRead
P:Unprotect("Item-A")
assert(not locked["Item-A"] and locked["Item-B"] and not P:Records()["Item-A"],
  "could not release a moved item by verified location")
C_Item.UnlockItemByGUID=byGUID
items["0:1"],items["0:2"]=items["0:2"],items["0:1"]
P:Protect("Item-A")
locked["Item-B"]=nil
P:Unprotect("Item-A");assert(not locked["Item-A"] and unlockCalls[#unlockCalls]=="Item-A" and not P:Records()["Item-A"])
-- Foreign locks must never be adopted or released.
locked["Item-B"]=true;P:Protect("Item-B")
assert(not P.owned["Item-B"] and P.status["Item-B"]=="Item busy; waiting for our lock")
local count=#unlockCalls;P:Unprotect("Item-B");assert(#unlockCalls==count and locked["Item-B"])
-- An inaccessible first read must not authorize a lock or turn a foreign
-- lock into a session-owned one when the second read happens to work.
local readLock,attempts=C_Item.IsLocked,lockCalls
local first=true
C_Item.IsLocked=function(loc)
 if first then first=false;error("read failed") end
 return readLock(loc)
end
P:Protect("Item-B")
assert(lockCalls==attempts and not P.owned["Item-B"] and P.status["Item-B"]=="Native lock status unavailable",
 "adopted a foreign lock after a failed read")
C_Item.IsLocked=readLock
P:Unprotect("Item-B");assert(#unlockCalls==count and locked["Item-B"])
-- Deferred acquisition and relocking after an external unlock.
P:Protect("Item-B");locked["Item-B"]=nil;P:Refresh();assert(P.owned["Item-B"])
locked["Item-B"]=nil;P:Refresh();assert(locked["Item-B"])
-- Disable releases only our locks and preserves saved intent; enable reapplies.
Core.db.profile.itemProtection.enabled=false;P:Refresh()
assert(not locked["Item-B"] and P:Records()["Item-B"])
Core.db.profile.itemProtection.enabled=true;P:Refresh();assert(locked["Item-B"])
-- A stale tooltip must never toggle another item that replaced the hovered copy.
local hovered=CreateFrame("Button");hovered:Show()
hovered.GetBagID=function()return 0 end
hovered.GetID=function()return 1 end
hovered.IsMouseOver=function()return true end
GameTooltip.GetOwner=function()return hovered end
GameTooltip:Show();P:OnTooltip(GameTooltip,0,1)
assert(P:Hovered()=="Item-B")
items["0:1"]={guid="Item-C",itemID=200,hyperlink="[Replacement]"}
assert(P:Hovered()==nil)
C_Item.UnlockItemByGUID=function()return false end
P:Unprotect("Item-B")
assert(P:Records()["Item-B"] and P.owned["Item-B"] and locked["Item-B"],
  "a rejected release for an absent copy cleared its protection")
C_Item.UnlockItemByGUID=byGUID
P:Unprotect("Item-B");assert(unlockCalls[#unlockCalls]=="Item-B" and not locked["Item-C"])
-- Failed native lock is displayed honestly, never reported as active.
local lock=C_Item.LockItem;C_Item.LockItem=function()end
P:Protect("Item-C");assert(not P.owned["Item-C"] and P.status["Item-C"]=="Not locked")
C_Item.LockItem=lock;P:Refresh();assert(P.owned["Item-C"])
-- A successful Lua call does not prove this copy was unlocked.
local unlock=C_Item.UnlockItem
C_Item.UnlockItem=function()end
P:Unprotect("Item-C")
assert(P:Records()["Item-C"] and P.owned["Item-C"] and locked["Item-C"],"lost intent on ineffective unlock")
C_Item.UnlockItem=unlock
-- Losing the read API cannot authorize an unlock and then report failure.
local read=C_Item.IsLocked
C_Item.IsLocked=nil
local releases=#unlockCalls
P:Unprotect("Item-C")
assert(locked["Item-C"] and P:Records()["Item-C"] and releases==#unlockCalls)
C_Item.IsLocked=read
-- No automated pickup of the user's item, even on lock failures or refresh.
local pickups=0
C_Container.PickupContainerItem=function() pickups=pickups+1 end
P:Refresh();P:Unprotect("Item-C");P:Protect("Item-C")
assert(pickups==0 and locked["Item-C"] and P.owned["Item-C"])
local original=C_Item.LockItem
C_Item.LockItem=nil;P:Refresh()
assert(not P:SavedValues()["Item-C"]:find("Native lock active",1,true),"stale lock status")
assert(locked["Item-C"],"temporary API loss released a lock")
C_Item.LockItem=original;P:Refresh()
local slotCount=C_Container.GetContainerNumSlots
C_Container.GetContainerNumSlots=function() error("temporary bag failure") end
P:Schedule();drain()
assert(P.lastError and not P.refreshing,"a temporary scan failure wedged future refreshes")
C_Container.GetContainerNumSlots=slotCount
P:Schedule();drain()
assert(not P.lastError and P.status["Item-C"]=="Native lock active","stale error after recovery")
-- Saved identity survives a reload; native ownership is reacquired.
local snapshot=clone(Core.db.char.protectedItems)
P.events:GetScript("OnEvent")(P.events,"PLAYER_LOGOUT")
assert(not locked["Item-C"] and snapshot["Item-C"] and Core.db.char.protectedItems["Item-C"])
P.shuttingDown=nil;P:OnEnable();drain();assert(locked["Item-C"] and P.owned["Item-C"])
P:Schedule(true)
P:OnDisable();drain()
assert(not locked["Item-C"] and not P.badgeDriver:IsShown(),"queued refresh reacquired a lock after shutdown")
-- Missing API degrades cleanly without creating fake protections.
C_Item.LockItem=nil;assert(not P:Available());P:Refresh()
assert(settings.protect.disabled() and settings.status.name():find("unavailable",1,true))
assert(not settings.overview.hidden() and settings.overview.name():find("Active locks: 0",1,true))
assert(settings.enabled.get() and settings.enabled.name():find("Unavailable"))
assert(not settings.saved.disabled() and settings.saved.get(nil,"Item-C"))
''')
print('Item protection checks passed: exact-copy GUID persistence, slot reuse/sorting, native lock readback/failure, foreign ownership, deferred acquisition/relock, disable/re-enable/logout/reload, stale tooltip rejection, and no automated pickup, unlock readback, event coalescing and combat state.')
