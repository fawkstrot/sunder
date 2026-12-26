"""Fishing lifecycle contract. Secure snippets run explicitly, not as live engine proof."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime
from work.settings_fixture import settings_runtime
settings = settings_runtime()
lua=LuaRuntime(unpack_returned_tuples=True)
lua.globals().fishingDefaults = lua.table_from(dict(settings.globals().core.defaults.profile.fishing))
lua.globals().defaultChatHeight = settings.globals().core.defaults.profile.frameHeight
lua.execute('''
F={}; config={key="SPACE",autoPole=false}; callbacks={}; permanent={SPACE="JUMP",F8="ACTIONBUTTON1"}
Core={defaults={profile={fishing=fishingDefaults,frameHeight=defaultChatHeight}},db={char={},profile={fishing=config},RegisterCallback=function(_,event,fn) callbacks[event]=fn end}}
function Core:GetModule(name)
 if name=="Fishing" then return F end
 if name=="Fonts" then return {ApplyLabel=function(_,label,size) label.size=size end} end
 return {Print=function(_,s) lastNotice=s end,OpenSettings=function()end}
end
function Core:RegisterFeature(id,feature) assert(id=="fishing"); self.feature=feature end
combat=false; secure=false; channel=nil; pole=false; unknown=false; conflict=false; learned=true
function InCombatLockdown() return combat end
function CreateFrame(kind,name,parent,template)
 assert(not combat)
 local f={attrs={},bindings={},events={}}
 function f:SetAttribute(k,v) assert(not combat);self.attrs[k]=v end
 function f:RegisterForClicks(...) self.clicks={...} end
 function f:RegisterEvent(e) self.events[e]=true end
 function f:UnregisterAllEvents() self.events={} end
 function f:SetScript(k,v) self[k]=v end
 function f:ClearBindings() assert(secure);self.bindings={} end
 if name then _G[name]=f end
 return f
end
function RegisterStateDriver(f,id,condition) assert(not combat);f.condition=condition end
function ClearOverrideBindings(f) assert(not combat);f.bindings={} end
function SetOverrideBinding(f,priority,key,action) assert(not combat);f.bindings[key]=action end
function SetOverrideBindingClick(f,priority,key,name,button) SetOverrideBinding(f,priority,key,"CLICK "..name..":"..button) end
function SetBinding() error("permanent binding mutation") end
function SaveBindings() error("permanent binding save") end
cvars={SoftTargetInteract="0",SoftTargetInteractArc="0",SoftTargetInteractRange="10",ActionButtonUseKeyDown="1"}
function GetCVar(k) return cvars[k] end
function SetCVar(k,v) assert(not combat);cvars[k]=v end
C_AddOns={IsAddOnLoaded=function()return conflict end}
C_SpellBook={IsSpellKnown=function(id)return learned and id==7731 end}
C_Spell={GetSpellName=function()return "Fishing" end}
function UnitChannelInfo() if channel then return channel,nil,nil,nil,nil,nil,nil,channel=="Fishing" and 7731 or 999 end end
function GetInventoryItemID() return pole and 100 or nil end
C_Item={GetItemInfoInstant=function()if not unknown then return 100,nil,nil,nil,nil,2,20 end end}
function stateCombat()
 combat=true;secure=true
 local fn=assert(loadstring("return function(self,newstate) "..F.owner.attrs["_onstate-combat"].." end"))()
 fn(F.owner,"combat");secure=false
 F:OnEvent("PLAYER_REGEN_DISABLED")
end
function peace() combat=false; F:OnEvent("PLAYER_REGEN_ENABLED") end
function action(key) return F.owner and F.owner.bindings[key] or permanent[key] end
''')
features=(Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder/Features.lua').read_text(encoding='utf-8-sig')
lua.execute('local owner={};assert(loadstring(...))("Sunder",{owner});Core.AddDisclosure=owner.AddDisclosure',features)
source=(Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder/Modules/Fishing.lua').read_text(encoding='utf-8-sig')
lua.execute('local chunk=assert(loadstring(...));chunk("Sunder",{Core})',source)
lure_source=(Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder/Modules/FishingLures.lua').read_text(encoding='utf-8-sig')
lua.execute('local chunk=assert(loadstring(...));chunk("Sunder",{Core})',lure_source)
macro_source=(Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder/Modules/FishingMacro.lua').read_text(encoding='utf-8-sig')
lua.execute('local chunk=assert(loadstring(...));chunk("Sunder",{Core})',macro_source)
lua.execute('''
F:OnEnable();assert(not F.owner and not F.wanted)
local page=Core.feature.buildOptions().args
assert(page.mode.order<page.intro.order and page.status.order<page.autoPole.order and page.key.order<page.intro.order,
       "Show mode and key state before setup instructions")
assert(page.status.name():find("SPACE") and page.status.name():find("off"))
conflict=true;assert(page.status.name():find("Better Fishing"));conflict=false
learned=false
assert(page.status.order<page.mode.order and page.status.name():find("Learn Fishing") and page.status.name():find("SPACE"),
       "Show prerequisite and key state before requesting Fishing")
page.mode.set(nil,true)
assert(page.mode.get() and page.status.name():find("inactive") and page.status.name():find("Learn Fishing"))
assert(action("SPACE")=="JUMP" and not config.autoPole)
page.mode.set(nil,false)
assert(not page.mode.get())
local caption
function Core:RefreshFeatureOptions(section,valuesOnly)
 assert(section=="fishing" and valuesOnly)
 caption=page.status.name()
end
learned=true
F:OnEvent("SPELLS_CHANGED")
assert(caption and not caption:find("Learn Fishing"),"Idle Fishing prerequisite stayed stale after training")
Core.RefreshFeatureOptions=nil
assert(page.gearStatus.hidden() and page.macro.hidden() and page.equipment.hidden())
page.gearSetup.func()
assert(not page.gearStatus.hidden() and not page.macro.hidden() and not page.equipment.hidden())
assert(page.fishingSet.get()=="none" and page.normalSet.values().none and page.gearStatus.name())
assert(not Core.db.char.fishingGear and not F.owner and not F.macroScheduled,"Inspection must be read-only")
local refreshed=0
Core.Libs={AceConfigRegistry={NotifyChange=function(_,name) assert(name=="Sunder");refreshed=refreshed+1 end}}
F:Command("on");assert(action("SPACE")=="CLICK SunderFishingButton:LeftButton")
assert(refreshed==1,"Mode commands should refresh settings")
Core.Libs=nil
assert(page.mode.get() and page.status.name():find("cast"))
assert(F.button.attrs.spell==7731 and F.button.attrs.useOnKeyDown==true)
assert(#F.button.clicks==2 and F.owner.condition=="[combat] combat; peace")
channel="Fishing";F:OnEvent("UNIT_SPELLCAST_CHANNEL_START","target");assert(F.applied=="Cast")
F:OnEvent("UNIT_SPELLCAST_CHANNEL_START","player");assert(action("SPACE")=="INTERACTTARGET" and cvars.SoftTargetInteract=="3")
assert(page.status.name():find("splash"))
stateCombat();assert(action("SPACE")=="JUMP")
assert(page.mode.get() and page.status.name():find("combat") and page.status.name():find("SPACE"))
F:SetKey("F8");F:SetMode(false);assert(action("F8")=="ACTIONBUTTON1")
channel=nil;peace();assert(action("SPACE")=="JUMP" and cvars.SoftTargetInteract=="0")
F:SetMode(true);assert(action("F8"):match("CLICK"));F:SetKey("SHIFT-F");assert(action("F8")=="ACTIONBUTTON1")
for _,k in ipairs({"", "ENTER", "CTRL-ESCAPE", "BUTTON1", "garbage", "CTRL-SHIFT-ENTER"}) do assert(not F:SetKey(k), k) end
assert(F:SetKey("SPACE"));F:Command("toggle");assert(action("SPACE")=="JUMP")
F:Command("auto on");pole=true;F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16);assert(F.wanted)
unknown=true;F:OnEvent("GET_ITEM_INFO_RECEIVED");assert(F.wanted)
unknown=false;pole=false;F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16);assert(not F.wanted)
pole=true;stateCombat();F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16);assert(F.wanted and action("SPACE")=="JUMP")
peace();assert(F.applied=="Cast")
channel="Fishing";F:Refresh();cvars.SoftTargetInteractRange="25";F:SetMode(false)
assert(cvars.SoftTargetInteract=="0" and cvars.SoftTargetInteractRange=="25")
channel="Other";F:SetMode(true);assert(F.applied=="Cast")
channel="Fishing";F:Refresh();channel=nil;F:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP","player");assert(F.applied=="Cast" and cvars.SoftTargetInteract=="0")
conflict=true;F:Refresh();assert(not F.applied and F.problem:match("Better Fishing"));conflict=false
learned=false;F:Refresh();assert(not F.applied);learned=true
local saved=cvars.SoftTargetInteract;cvars.SoftTargetInteract=nil;F:Refresh();assert(not F.applied);cvars.SoftTargetInteract=saved
F:Refresh();stateCombat();F:OnDisable();assert(action("SPACE")=="JUMP")
combat=false;F.events.OnEvent();assert(not next(F.events.events) and not next(F.owner.bindings))
F:OnEnable();assert(F.wanted);callbacks.OnProfileReset();assert(F.wanted)
-- Imported settings are type-checked, but a saved string can still name a
-- reserved binding. Validate it before cast and interaction, without rewriting it.
permanent.ENTER="OPENCHAT"
local imported={autoPole=true,key="ENTER"}
Core.db.profile.fishing=imported;callbacks.OnProfileChanged()
assert(F.wanted and not F.applied and action("ENTER")=="OPENCHAT" and action("SPACE")=="JUMP",
  "a loaded profile took over the chat key")
assert(imported.key=="ENTER" and F:Status():find("reserved",1,true))
channel="Fishing";F:OnEvent("UNIT_SPELLCAST_CHANNEL_START","player")
assert(not F.applied and action("ENTER")=="OPENCHAT" and cvars.SoftTargetInteract=="0")
assert(F:SetKey("SPACE") and action("SPACE")=="INTERACTTARGET" and not F.problem)
channel=nil;F:OnEvent("UNIT_SPELLCAST_CHANNEL_STOP","player")
assert(action("SPACE")=="CLICK SunderFishingButton:LeftButton" and action("ENTER")=="OPENCHAT")
Core.db.profile.fishing=config;callbacks.OnProfileChanged()
F:Command("auto off");callbacks.OnProfileChanged();assert(not F.wanted and action("SPACE")=="JUMP")
F:SetMode(true);F:OnEvent("PLAYER_LOGOUT");assert(not F.wanted and action("SPACE")=="JUMP")
F:OnEnable()
Core.db.profile.fishing=nil
F:OnEvent("PLAYER_LOGOUT")
assert(not Core.db.profile.fishing and not F.lurePanel)
Core.db.profile.fishing=config
F:OnEnable()
local key=Core.feature.buildOptions().args.key
assert(key.validate, "Fishing key input cannot report errors before accepting changes")
F:SetMode(true)
for _,bad in ipairs({"", "ENTER", "CTRL-ESCAPE", "SHIFT-BUTTON2", "garbage", "CTRL-CTRL-F", "F01"}) do
  local errorText=key.validate(nil,bad)
  assert(type(errorText)=="string" and #errorText>0,bad)
  key.set(nil,bad)
  assert(lastNotice==errorText and config.key=="SPACE" and action("SPACE"):match("CLICK"))
  F:Command("key "..bad)
  assert(lastNotice==errorText and config.key=="SPACE" and action("SPACE"):match("CLICK"))
end
assert(key.validate(nil," shift-f ")==true and action("SPACE"):match("CLICK"))
key.set(nil," shift-f ")
assert(config.key=="SHIFT-F" and action("SHIFT-F"):match("CLICK") and action("SPACE")=="JUMP")
F:Command("key space")
assert(config.key=="SPACE" and action("SPACE"):match("CLICK"))
local collected={};local fishLoot=true
function IsFishingLoot()return fishLoot end
function GetNumLootItems()return 3 end
function LootSlot(slot)collected[#collected+1]=slot end
F:SetMode(true);F:OnEvent("LOOT_READY");assert(#collected==3 and collected[1]==3 and collected[3]==1)
collected={};fishLoot=false;F:OnEvent("LOOT_READY");assert(#collected==0)
fishLoot=true;config.autoLoot=false;F:LootReady();assert(#collected==0)
config.autoLoot=true;conflict=true;F:LootReady();assert(#collected==0)
conflict=false;stateCombat();F:LootReady();assert(#collected==0);peace()
F:SetMode(false);F:LootReady();assert(#collected==0)
F:SetMode(true);IsFishingLoot=nil;F:LootReady();assert(#collected==0)
F:SetMode(false)
assert(permanent.SPACE=="JUMP" and permanent.F8=="ACTIONBUTTON1")
''')
print('PASS Fishing: cast/interact, combat snippet, deferral, equipment, cleanup, profiles, conflicts and keys')
lua.execute('''
-- Auto means following equipment, not forcing fishing mode on.
pole=false;F:Command("auto on");assert(lastNotice:find("detection on",1,true) and lastNotice:find("equip a fishing pole",1,true))
pole=true;F:Command("auto on");assert(F.applied=="Cast" and lastNotice:find("Fishing Mode on",1,true))
unknown=true;F:OnEvent("PLAYER_EQUIPMENT_CHANGED",16);assert(F.pendingPole and F.wanted)
F.applied=nil;assert(F:Status():find("Waiting",1,true));unknown=false;F:OnEvent("GET_ITEM_INFO_RECEIVED");assert(F.applied=="Cast")
''')
lua.execute("UIParent={GetHeight=function() return 768 end}")
lua.execute(Path('work/fishing_lures.lua').read_text(encoding='utf-8-sig'))
lua.execute('''
-- Reuse the real countdown panel while changing the available UI height.
local oldTimer, oldEnchant, oldParent = C_Timer, C_PaperDollInfo, UIParent
local panel, height, cancelled = F.lurePanel, 1080, 0
UIParent={GetHeight=function() return height end}
function panel:SetPoint(anchor,parent,relative,x,y)
 assert(anchor=="CENTER" and parent==UIParent and relative=="CENTER" and x==0)
 self.y=y
end
C_Timer={NewTicker=function(_,tick)
 return {tick=tick,Cancel=function() cancelled=cancelled+1 end}
end}
C_PaperDollInfo={GetTemporaryEnchantmentInfo=function() return {remainingTimeMs=22000,hasExpirationTime=true} end}
config.autoLure, config.lureDisplay = true, true
for _,lockdown in ipairs({false,true}) do
 F:SetMode(true)
 assert(panel.visible and panel.warning.visible and F.lureClock)
 assert(panel.y==-155,"Preserve full-height lure placement")
 height=768
 local clock=F.lureClock
 clock.tick()
 assert(panel.y<0 and -panel.y+panel.height/2<=130,"Lure overlaps compact General header")
 for _,short in ipairs({720,640,530,768}) do
   height=short
   clock.tick()
   assert(height/2+panel.y-panel.height/2>=Core.defaults.profile.frameHeight+6,
     "Lure warning touches General at "..height)
 end
 assert(panel.y==-115,"The existing 768 placement already clears General")
 Core.db.profile.fishing=nil
 combat=lockdown
 F:OnEvent("PLAYER_LOGOUT")
 clock.tick()
 assert(F.disabled and not next(F.events.events) and not F.pendingPole)
 assert(not F.wanted and not F.applied and not F.lureExpires and not F.lureClock)
 assert(not panel.visible and not panel.warning.visible and not Core.db.profile.fishing)
 combat=false
 Core.db.profile.fishing=config
 F:OnEnable()
 height=1080
end
assert(cancelled==2)
config.autoLure=false
F:Refresh()
C_Timer,C_PaperDollInfo,UIParent=oldTimer,oldEnchant,oldParent
''')
print('PASS Fishing lure selection, countdown, inventory, secure attributes and cleanup')
lua.execute(Path('work/fishing_sets.lua').read_text(encoding='utf-8-sig'))
print('PASS Fishing equipment-set macro lifecycle')

settings.execute('''
local fish = options.args.fishing.args
assert(fish.lureChoice.hidden() and fish.lureDetail.hidden() and fish.lureDisplay.hidden() and fish.lureAlerts.hidden())
fish.gearSetup.func()
assert(not fish.equipment.hidden() and fish.gearHelp.hidden() and fish.macroHelp.hidden())
fish.autoLure.set(nil,true)
assert(not fish.lureChoice.hidden() and not fish.lureDisplay.hidden() and not fish.lureAlerts.hidden())
assert(fish.fishingSet.disabled() and fish.normalSet.disabled() and fish.macro.disabled() and fish.equipment.disabled(),
       "no equipment-set API but setup actions look available")
assert(options.args.fishing.order < options.args.nameplates.order)
for _,id in ipairs({"6533","6811"}) do
  fish.lureChoice.set(nil,id)
  local choice=fish.lureChoice.values()[id]
  assert(fish.lureDetail and not fish.lureDetail.hidden(), "long lure names need a readable selected-item description")
  local detail=fish.lureDetail.name()
  assert(detail:find("Aquadynamic",1,true) and detail:find(id=="6533" and "+100" or "+50",1,true))
  assert(choice and choice~=fish.lureChoice.values().best)
end
fish.lureDisplay.set(nil,false)
fish.autoLure.set(nil,false)
assert(fish.lureChoice.hidden() and fish.lureDetail.hidden() and fish.lureDisplay.hidden())
fish.autoLure.set(nil,true)
assert(fish.lureChoice.get()=="6811" and not fish.lureDisplay.get() and not fish.lureDetail.hidden())
fish.lureChoice.set(nil,"best")
assert(fish.lureDetail.hidden())
local key=fish.key
key.set(nil,"ENTER")
assert(notice==key.validate(nil,"ENTER") and key.get()=="SPACE" and not modules.Fishing.owner)
assert(key.validate(nil,"ctrl-f8")==true)
key.set(nil,"ctrl-f8")
assert(key.get()=="CTRL-F8" and not modules.Fishing.owner)

local reset=fish.resetFeature
assert(reset.hidden())
fish.manageSettings.func()
assert(not reset.hidden())
local pending={}
assert(reset.confirm(pending))
local original=core.db:GetCurrentProfile()
core.db:SetProfile("Another")
assert(key.get()=="SPACE")
key.set(nil,"F9")
reset.func(pending)
assert(key.get()=="F9","A pending reset affected the new profile")
core.db:SetProfile(original)
reset.func(pending)
assert(key.get()=="CTRL-F8","A stale reset survived the return to the original profile")
local current={}
assert(reset.confirm(current))
reset.func(current)
assert(key.get()=="SPACE")
key.set(nil,"F5")
reset.func(current)
assert(key.get()=="F5","A confirmation was reused")

-- Live events update the visible status while an unsubmitted key remains in place.
local updates=0
local F=modules.Fishing
F.wanted=true; F.applied="Cast"
local ace=core.Libs.AceConfigDialog
local editing=true
local desc={GetUserDataTable=function()return {"fishing","status",option=fish.status} end,
  SetText=function(_,text) updates=updates+1;aceCaption=text end}
local draft={GetUserDataTable=function()return {"fishing","key",option=fish.key} end,
  button={IsShown=function() return editing end},editbox={HasFocus=function()return false end}}
local visible=true
ace.OpenFrames={Sunder={frame={IsVisible=function() return visible end},children={desc,draft}}}
local notifications=0
function core.Libs.AceConfigRegistry:NotifyChange(name)
  assert(name=="Sunder");notifications=notifications+1
end
function InCombatLockdown() return true end
F:OnEvent("PLAYER_REGEN_DISABLED")
assert(aceCaption==fish.status.name() and aceCaption:find("combat"),"Standalone caption stayed stale")
assert(notifications==0 and key.get()=="F5","Combat interrupted a pending edit")
editing=false
F:RefreshFishingOptions()
assert(notifications==1)
F:RefreshFishingOptions(true)
assert(notifications==1 and updates>=3,"A timer tick rebuilt the settings")
-- Controls can change while the key has focus, even if the value is unchanged.
local fieldInfo={"fishing","key",option=fish.key}
function draft:GetUserDataTable()return fieldInfo end
local focused=true
local onBlur
function draft.editbox:HasFocus()return focused end
function draft.editbox:HookScript(script,handler)
  assert(script=="OnEditFocusLost" and not onBlur)
  onBlur=handler
end
F:RefreshFishingOptions()
F:RefreshFishingOptions()
assert(notifications==1 and onBlur,"Missing refresh of focused key")
focused=false; onBlur(draft.editbox)
assert(notifications==2,"An unchanged key kept equipment controls stale")
focused=true; F:RefreshFishingOptions(true)
focused=false; onBlur(draft.editbox)
assert(notifications==2,"A caption tick rebuilt controls on blur")
focused=true; F:RefreshFishingOptions()
editing=true;focused=false;onBlur(draft.editbox)
assert(notifications==2,"A pending edit was discarded on blur")
editing=false
focused=true;F:RefreshFishingOptions()
focused=false;visible=false;onBlur(draft.editbox)
assert(notifications==2,"A released field refreshed a hidden panel")
-- A pooled widget can acquire unrelated option metadata before its late blur.
visible=true;focused=true;F:RefreshFishingOptions()
fieldInfo={"other","name",option={type="input"}}
focused=false;onBlur(draft.editbox)
assert(notifications==2 and key.get()=="F5","A recycled field delivered a stale refresh")
local last=updates
visible=false
F:RefreshFishingOptions()
assert(updates==last and notifications==2,"Hidden fish options took over another page")
''')
