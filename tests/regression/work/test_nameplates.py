"""Native nameplate preference lifecycle; source-backed presentation check when reference is present."""
import os
import re
from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(os.environ['SUNDER_ADDON_ROOT'])
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute('''
N={}; callbacks={}; combat=false; instance="none"; writes=0
config={enabled=false,mode="bars",instanceMode="inherit",nameColor="class",barColor="class",size=0}
Core={db={char={},profile={nameplates=config},RegisterCallback=function(_,e,f) callbacks[e]=f end}}
function Core:GetModule()return N end
function InCombatLockdown()return combat end
function IsInInstance()return instance~="none",instance end
function CreateFrame()
 local f={events={}}
 function f:SetScript(k,v)self[k]=v end
 function f:RegisterEvent(e)self.events[e]=true end
 function f:UnregisterAllEvents()self.events={} end
 return f
end
Enum={NamePlateSize={Small=1,Medium=2,Large=3,ExtraLarge=4,Huge=5}}
v="nameplateShowFriendlyPlayers"; n="nameplateShowOnlyNameForFriendlyPlayerUnits"
nc="nameplateUseClassColorForFriendlyPlayerUnitNames"; bc="nameplateShowFriendlyClassColor"; sz="nameplateSize"
cvars={[v]="0",[n]="1",[nc]="0",[bc]="0",[sz]="2",nameplateShowEnemies="1"}
function GetCVar(k)return cvars[k] end
function SetCVar(k,value)
 assert(not combat,"CVar mutation in combat");assert(cvars[k]~=nil,"unsupported CVar write")
 if failKey==k then error("rejected") end
 cvars[k]=tostring(value);writes=writes+1
 if N.events then N.events.OnEvent(N.events,"CVAR_UPDATE",k,value) end
end
''')
lua.execute('assert(loadstring(...))("Sunder",{Core})', (root/'Sunder/Features.lua').read_text(encoding='utf-8-sig'))
source = (root/'Sunder/Modules/Nameplates.lua').read_text(encoding='utf-8-sig')
lua.execute('assert(loadstring(...))("Sunder",{Core})', source)
lua.execute('''
feature=assert(Core.features.nameplates)
N:OnEnable();assert(writes==0 and not next(N:Ledger()))
config.enabled=true;N:Refresh();assert(cvars[v]=="1" and cvars[n]=="0" and cvars[nc]=="1" and cvars[bc]=="1")
assert(cvars.nameplateShowEnemies=="1" and cvars[sz]=="2")
local count=writes;N:Refresh();assert(writes==count)
-- Reload/login retains the original baseline rather than capturing our own values.
N:OnEnable();assert(N:Ledger()[v].original=="0" and writes==count)
config.instanceMode="names";instance="party";combat=true;N:OnEvent("PLAYER_ENTERING_WORLD")
assert(N.pending and cvars[n]=="0" and writes==count)
instance="raid";config.instanceMode="bars";N:Refresh();combat=false;N:OnEvent("PLAYER_REGEN_ENABLED")
assert(not N.pending and cvars[n]=="0")
config.instanceMode="names";N:Refresh();assert(cvars[n]=="1")
instance="none";N:OnEvent("ZONE_CHANGED_NEW_AREA");assert(cvars[n]=="0")
instance="pvp";N:Refresh();assert(cvars[n]=="0")
-- Native size is opt-in, reversible, and includes every native enum choice.
config.size=4;N:Refresh();assert(cvars[sz]=="4");config.size=0;N:Refresh();assert(cvars[sz]=="2")
assert(feature.buildOptions().args.friendly.args.size.values()[4]=="Extra large")
assert(feature.buildOptions().args.friendly.args.sizeSource.name():find("Medium",1,true),
  "the original size option must remain available to the moved live description")
-- External ownership, no automatic reassertion loops, explicit reacquisition.
local changes=0
function Core:RefreshFeatureOptions(section) assert(section=="nameplates");changes=changes+1 end
SetCVar(nc,"0");N:Refresh();assert(cvars[nc]=="0" and N.blocked[nc] and not N:Ledger()[nc])
assert(changes==1,"External CVar updates should refresh only the nameplate page")
N.blocked=nil;N:OnEnable();assert(cvars[nc]=="0" and N.blocked[nc])
assert(N:Status():match("another addon"));N:Reapply();assert(cvars[nc]=="1" and N:Ledger()[nc].original=="0")
config.nameColor="keep";N:Refresh();assert(cvars[nc]=="0")
-- Disable in combat restores only owned settings when combat ends.
combat=true;config.enabled=false;N:Refresh();assert(cvars[v]=="1")
combat=false;N:OnEvent("PLAYER_REGEN_ENABLED");assert(cvars[v]=="0" and cvars[n]=="1" and cvars[bc]=="0")
assert(not next(N:Ledger()))
-- Unsupported clients and write errors are visible and do not crash startup.
config.enabled=true;cvars[bc]=nil;failKey=n;N:Refresh();assert(N.missing[bc] and N.failed[n])
failKey=nil;cvars[bc]="0";N:Refresh();assert(cvars[n]=="0")
config.enabled=false;failKey=v;N:Refresh();assert(N.failed[v] and N:Ledger()[v])
failKey=nil;N:Refresh();assert(cvars[v]=="0" and not N:Ledger()[v])
-- Profile resets release old overrides, while changes made during unload survive.
config.enabled=true;N:Refresh();cvars[v]="0";callbacks.OnProfileChanged();assert(cvars[v]=="0" and N.blocked[v])
config.enabled=false;callbacks.OnProfileReset();assert(cvars[v]=="0")
config.enabled=true;N:Reapply();combat=true;N:OnDisable();assert(N.pending)
combat=false;N:OnEvent("PLAYER_REGEN_ENABLED");assert(not next(N.events.events) and cvars[v]=="0")
N:OnEnable();assert(cvars[v]=="1")
config.mode="off";N:Refresh();assert(cvars[v]=="0" and cvars[n]=="1" and cvars[bc]=="0")
config.enabled=false;N:Refresh()
local range, graphics = "nameplateMaxDistance", "graphicsViewDistance"
cvars[range]="45.000000";cvars[graphics]="3"
local playerRange, vertical = "nameplatePlayerMaxDistance", "nameplateMaxVerticalDistance"
cvars[playerRange]="30"
function GetCVarDefault(key)
 if key==range then return "45.000000" end
 if key==playerRange then return "40.000000" end
end
function IsAddOnLoaded(name) return name=="EllesmereUINameplates" and ellesmereLoaded end
local args=feature.buildOptions().args
local advanced=assert(args.advanced,"Plate overrides must be separate from world graphics").args
assert(args.friendly.order < args.advanced.order and args.advanced.order < args.world.order)
assert(args.friendly.args.reapply and not advanced.reapply and not args.world.args.advancedEnabled)
local count=writes
local friendly=args.friendly.args
assert(friendly.barWidth.width=="full" and friendly.barHeight.width=="full","Separate 220 and 4 on the bar sliders")
assert(friendly.sizeSource.hidden() and friendly.overlap.hidden())
ellesmereLoaded=true; assert(not friendly.overlap.hidden()); ellesmereLoaded=false
assert(friendly.report.name()=="Friendly display is off.")
local savedMode,savedInstance,savedArea=config.mode,config.instanceMode,instance
config.enabled=true; config.mode="group";config.instanceMode="bars";instance="party";ellesmereLoaded=true
local here=friendly.report.name()
assert(here:find("Dungeon override",1,true) and here:find("Blizzard bars for everyone",1,true), here)
assert(here:find("WoW controls",1,true) and not here:find("attached",1,true))
assert(not friendly.overlap.hidden() and friendly.overlap.name:find("Ellesmere Nameplates",1,true))
assert(not here:find("Ellesmere",1,true),"Keep only one conflict explanation")
assert(args.world.args.status.hidden(),"Avoid claiming overrides are active on a disabled world tab")
N.pending=true
assert(not friendly.status.hidden() and friendly.status.name():find("combat"))
N.pending=nil
instance="raid";config.instanceMode="inherit"
here=friendly.report.name()
assert(here:find("Raid",1,true) and here:find("Default display",1,true) and here:find("Party and raid bars",1,true))
assert(here:find("attached: 0",1,true) and here:find("Try Blizzard bars for everyone",1,true))
config.instanceMode="names"
assert(friendly.report.name():find("Raid override",1,true) and friendly.report.name():find("Names only",1,true))
instance="none"
assert(friendly.report.name():find("Default display",1,true) and not friendly.report.name():find("Raid override",1,true))
assert(writes==count and config.mode=="group" and config.instanceMode=="names")
config.enabled=false;config.mode=savedMode;config.instanceMode=savedInstance;instance=savedArea;ellesmereLoaded=false
friendly.showSources.func();assert(not friendly.sizeSource.hidden())
assert(advanced.distance.hidden() and advanced.visibility.hidden() and advanced.fade.hidden())
advanced.showDistance.func()
assert(not advanced.distance.hidden() and advanced.visibility.hidden() and count==writes and not config.advancedEnabled)
local distance=advanced.distance.args[range]
local distanceOverride=advanced.distance.args[range.."Override"]
local distanceSource=advanced.distance.args[range.."Source"]
local view=args.world.args[graphics]
local viewOverride=args.world.args[graphics.."Override"]
local world=args.world.args
local jump=assert(world.openOverrides,"World settings must lead to their shared switch")
local path
function N:OpenSettings(a,b) path=a.."/"..b end
assert(jump.arg=="navigation" and not jump.hidden())
jump.func()
assert(path=="nameplates/advanced" and writes==count and not config.advancedEnabled)
assert(viewOverride.hidden() and world[graphics.."Source"].name():find("View distance",1,true))
local summary=assert(world.inherited,"World defaults should share one readable source heading")
assert(summary.arg=="liveDescription" and summary.fontSize=="medium")
local oldDefaults=GetCVarDefault
local clutter="graphicsGroundClutter"
cvars[clutter]="5"
function GetCVarDefault(key)
  if key==graphics then return "3" end
  if key==clutter then return "5" end
  return oldDefaults(key)
end
local report=summary.name()
assert(not summary.hidden() and world[graphics.."Source"].hidden())
assert(report:find("View distance · 3",1,true) and report:find("Ground clutter · 5",1,true))
local _, headings=report:gsub("Matches Blizzard default","")
assert(headings==1 and writes==count)
cvars[clutter]="7"
report=summary.name()
assert(report:find("Current: 7",1,true) and report:find("source unknown",1,true))
assert(not report:find("Ground clutter · 7",1,true))
cvars[clutter]=nil
GetCVarDefault=oldDefaults
config.overrides={[graphics]="6"}
assert(not world[graphics.."Source"].hidden() and not summary.name():find("View distance",1,true))
assert(not viewOverride.hidden() and viewOverride.disabled() and not view.hidden() and view.get()==6)
config.overrides=nil
local enemies=advanced.visibility.args.nameplateShowEnemies
assert(distance.type=="range" and distance.min==10 and distance.max==45 and distance.step==1)
assert(distance.disabled() and distanceOverride.disabled() and distance.get()==45)
assert(distanceSource.name():find("Blizzard default",1,true))
local verticalOption=advanced.distance.args[vertical]
assert(verticalOption.hidden and verticalOption.hidden() and advanced.distance.args[vertical.."Source"].hidden(),
  "missing client controls and blank source rows should stay out of the active list")
assert(not distanceOverride.hidden() and not distanceSource.hidden())
-- A native value beyond Sunder's limits must not look clamped before opting in.
cvars[range]="60"
assert(distance.hidden() and distanceSource.name():find("Current: 60",1,true),
  "inactive slider contradicts the actual inherited distance")
config.overrides={[range]="80"}
assert(distance.hidden() and distanceSource.name():find("80") and not advanced.distance.args[range.."Clear"].hidden())
distance.set(nil,30);assert(config.overrides[range]=="80" and writes==count)
advanced.distance.args[range.."Clear"].func();assert(not config.overrides[range])
cvars[range]="45.000000"
distanceOverride.set(nil,true)
assert(not distanceOverride.get(), "a stale callback enabled an override with advanced overrides off")
advanced.advancedEnabled.set({"advancedEnabled"},true)
assert(summary.hidden() and not world[graphics.."Source"].hidden() and not viewOverride.hidden())
assert(jump.hidden() and not viewOverride.hidden() and not viewOverride.disabled())
assert(not distanceOverride.disabled() and distance.disabled())
distanceOverride.set(nil,true)
assert(not distance.hidden() and not distance.disabled())
distance.set(nil,40)
assert(cvars[range]=="40" and N:Ledger()[range].original=="45.000000")
assert(view.type=="range" and view.min==0 and view.max==9 and view.step==1)
distance.set(nil,"46");assert(cvars[range]=="40")
assert(advanced.distance.args.nameplateMaxVerticalDistance.disabled())
local player=advanced.distance.args[playerRange]
assert(player.type=="select" and player.values().default=="Blizzard default (40)")
player.set(nil,"50");assert(cvars[playerRange]=="30")
player.set(nil,"default");assert(tonumber(cvars[playerRange])==40)
player.set(nil,"");assert(cvars[playerRange]=="30")
C_CVar={GetCVarInfo=function(key) return cvars[key],GetCVarDefault(key),false,true,key==playerRange,true,false end}
assert(player.disabled())
player.set(nil,"default");assert(cvars[playerRange]=="30" and not config.overrides[playerRange])
C_CVar=nil
cvars[playerRange]="35";config.overrides[playerRange]="35"
N:Ledger()[playerRange]={applied="35",original="30"}
N:Refresh();assert(cvars[playerRange]=="30" and config.overrides[playerRange]=="35" and player.get()=="")
player.set(nil,"")
cvars[vertical]="25"
assert(not verticalOption.hidden())
verticalOption.set(nil,"0");assert(cvars[vertical]=="0")
advanced.distance.args[vertical].set(nil,"");assert(cvars[vertical]=="25")
assert(distanceSource.name():find("Current: 40",1,true) and distanceSource.name():find("Inherited: 45",1,true))
enemies.set(nil,"0");assert(cvars.nameplateShowEnemies=="0")
viewOverride.set(nil,true)
combat=true;view.set(nil,"8");view.set(nil,"7");assert(cvars[graphics]=="3")
combat=false;N:OnEvent("PLAYER_REGEN_ENABLED");assert(cvars[graphics]=="7")
SetCVar(range,"40.000000");N:Refresh();assert(not N.blocked[range] and N:Ledger()[range])
local legacySet=SetCVar
C_CVar={SetCVar=function(key,value) legacySet(key,value=="43" and "42" or value);return true end}
distance.set(nil,43);assert(cvars[range]=="42" and N.failed[range])
local afterAdjustment=writes;N:Refresh();assert(writes==afterAdjustment)
assert(distanceSource.name():find("Adjusted by the client",1,true))
distanceOverride.set(nil,false);assert(cvars[range]=="45.000000" and not N:Ledger()[range])
C_CVar=nil
-- The game accepts an override but the immediate readback is unavailable.
-- On recovery the pre-write value must still be the restoration baseline.
local unreadable,hiddenValue
C_CVar={
  GetCVar=function(key)
    if key==range and unreadable then return hiddenValue end
    return GetCVar(key)
  end,
  SetCVar=function(key,value)
    SetCVar(key,value)
    unreadable=key==range and value=="35"
    return true
  end,
}
config.overrides[range]="35"
N:Refresh()
assert(cvars[range]=="35" and N.failed[range])
unreadable=false;N:OnEnable()
distanceOverride.set(nil,false)
assert(cvars[range]=="45.000000" and not N:Ledger()[range],
  "a failed first readback made the override its own restoration baseline")
local savedAccess=canaccessvalue
hiddenValue={}
canaccessvalue=function(value) return value~=hiddenValue end
distanceOverride.set(nil,true);distance.set(nil,35)
assert(unreadable and N.failed[range])
unreadable=false;N:Refresh()
distanceOverride.set(nil,false)
assert(cvars[range]=="45.000000","changing an existing override lost its inherited value")
canaccessvalue=savedAccess;hiddenValue=nil
config.overrides[range]="35"
N:Refresh()
assert(unreadable)
unreadable=false;SetCVar(range,"40")
N:Refresh()
assert(N.blocked[range] and not N:Ledger()[range] and cvars[range]=="40",
  "a pending override took over an outside change")
distanceOverride.set(nil,false)
assert(cvars[range]=="40" and not N.blocked[range])
C_CVar=nil;SetCVar(range,"45.000000")
ellesmereLoaded=true;SetCVar("nameplateShowEnemies","1");N:OnEvent("ADDON_LOADED","EllesmereUINameplates")
assert(distance.disabled() and not distanceOverride.disabled() and not enemies.disabled() and not view.disabled())
assert(distanceSource.name():find("Ellesmere Nameplates",1,true))
distanceOverride.set(nil,true);distance.set(nil,35)
assert(cvars[range]=="35" and distanceSource.name():find("Ellesmere Nameplates",1,true))
distanceOverride.set(nil,false);assert(cvars[range]=="45.000000")
distanceOverride.set(nil,true);distance.set(nil,40)
SetCVar(range,"44");N:OnEvent("ZONE_CHANGED_NEW_AREA");assert(cvars[range]=="44" and N.blocked[range])
distanceOverride.set(nil,false);assert(cvars[range]=="44")
assert(not Core.db.char.nameplateYielded[range] and not distanceSource.name():find("Apply preferences",1,true),
  "removed slider still asks to take back an external setting")
assert(N.blocked.nameplateShowEnemies, "removing one override cleared another owner's change")
enemies.set(nil,"0");assert(cvars.nameplateShowEnemies=="0")
enemies.set(nil,"");assert(cvars.nameplateShowEnemies=="1")
assert(not N:Status():find("Apply preferences",1,true))
distanceOverride.set(nil,true);distance.set(nil,35)
SetCVar(range,"40")
distanceOverride.set(nil,false)
N:OnEnable()
assert(cvars[range]=="40" and not N.blocked[range] and not N:Ledger()[range])
assert(not N:Status():find("Apply preferences",1,true) and not distanceSource.name():find("Apply preferences",1,true))
-- A temporarily unavailable setting cannot be written. A saved override
-- remains reviewable and clearable without claiming an unknown value.
distanceOverride.set(nil,true);distance.set(nil,35)
local priorWrites=writes
C_CVar={GetCVar=function(key) if key==range then error("unavailable") end return GetCVar(key) end}
N:OnEvent("CVAR_UPDATE",range)
N:Refresh()
assert(N:Ledger()[range] and N:Ledger()[range].original=="40" and not N.blocked[range])
assert(distance.hidden() and distance.disabled() and not distanceSource.hidden())
local clear=advanced.distance.args[range.."Clear"]
assert(clear and not clear.hidden())
clear.func()
assert(not config.overrides[range] and writes==priorWrites and clear.hidden())
C_CVar=nil;N:Refresh()
assert(cvars[range]=="40" and not N:Ledger()[range])
-- An unknown default must never be offered as a usable preset.
C_CVar={GetCVarDefault=function() error("no metadata") end}
assert(player.hidden() and not player.values().default and not distanceOverride.hidden())
C_CVar=nil
SetCVar(graphics,"8");N:Refresh();assert(N.blocked[graphics] and cvars[graphics]=="8")
N:Reapply();assert(cvars[graphics]=="7")
advanced.advancedEnabled.set({"advancedEnabled"},false);assert(cvars[graphics]=="8")
local master=advanced.advancedEnabled
local info={"advancedEnabled"}
assert(master.confirm(info,true):find("world") and not master.confirm({},false))
config.overrides[graphics]="6"
master.set(info,true);assert(not config.advancedEnabled and cvars[graphics]=="8")
local other={"advancedEnabled"}
assert(master.confirm(other,true))
Core.db.profile.nameplates={overrides={[graphics]="6"}}
master.set(other,true)
assert(not Core.db.profile.nameplates.advancedEnabled and cvars[graphics]=="8")
Core.db.profile.nameplates=config
local fresh={"advancedEnabled"}
assert(master.confirm(fresh,true))
master.set(fresh,true);assert(config.advancedEnabled and cvars[graphics]=="6")
master.set({"advancedEnabled"},false);assert(cvars[graphics]=="8")
assert(master.confirm(fresh,true))
master.set(fresh,true);assert(config.advancedEnabled and cvars[graphics]=="6")
local restore=args.friendly.args.reapply
local snapshot={}
assert(restore.confirm(snapshot):find("world"))
SetCVar(graphics,"7")
config.overrides[graphics]="5"
restore.func(snapshot)
assert(cvars[graphics]=="7","A stale confirmation took over world settings from Friendly display")
config.overrides[graphics]="6"
local final={}
assert(restore.confirm(final))
restore.func(final)
assert(cvars[graphics]=="6","Confirmed reapplication did not reclaim the user's preference")
master.set({"advancedEnabled"},false);assert(cvars[graphics]=="7")
ellesmereLoaded=false;config.enabled=true
''')

# Exercise actual StatusBar calls and event registration on public plate doubles.
lua.execute('''
local secret, plates, units, bars = {}, {}, {}, {}
function issecretvalue(value) return value == secret end
local function add(unit, data)
  data.unit=unit
  function data:IsForbidden() return self.forbidden == true end
  function data:GetUnit() assert(not self.forbidden); return self.unit end
  units[unit]=data
  plates[#plates+1]=data
  return data
end
local ally=add("nameplate1",{party=true, class="MAGE", hp=300, max=500})
local other=add("nameplate2",{class="DRUID", hp=110, max=200})
add("nameplate3",{party=true, forbidden=true})
add("nameplate4",{party=true, enemy=true})
add("nameplate5",{party=true, npc=true})
add("nameplate6",{party=true, self=true})
add("nameplate7",{party=secret, class="MAGE", hp=400, max=500})
C_NamePlate={
  GetNamePlates=function() return plates end,
  GetNamePlateForUnit=function(unit,includeForbidden)
    assert(not includeForbidden)
    return units[unit]
  end,
}
local raid=false
function UnitIsPlayer(u) return not units[u].npc end
function UnitIsUnit(a,b) return a==b or (units[a=="player" and b or a].self==true) end
function UnitIsFriend(_,u) return not units[u].enemy end
function UnitCanAttack(_,u) return units[u].enemy==true end
function UnitInParty(u) return units[u].party or false end
function UnitInRaid(u) return units[u].raid end
function IsInRaid() return raid end
function UnitInSubgroup(u) return units[u].subgroup or false end
function UnitClass(u) return "Class",units[u].class end
function UnitHealth(u) return units[u].hp end
function UnitHealthMax(u) return units[u].max end
RAID_CLASS_COLORS={MAGE={r=.2,g=.5,b=.9},DRUID={r=1,g=.5,b=0}}
UIParent={}
local oldCreate=CreateFrame
local function noop() end
function N.events:UnregisterEvent(event) self.events[event]=nil end
function CreateFrame(kind,_,parent)
  local f=oldCreate()
  f.parent=parent
  if kind=="StatusBar" then bars[#bars+1]=f end
  function f:SetParent(p) assert(not p.forbidden); self.parent=p end
  function f:SetSize(w,h) self.w,self.h=w,h end
  function f:SetStatusBarColor(r,g,b) self.r,self.g,self.b=r,g,b end
  function f:SetMinMaxValues(low,high) self.low,self.high=low,high end
  function f:SetValue(value) self.value=value end
  function f:Hide() self.shown=false end
  function f:Show() self.shown=true end
  function f:CreateTexture(_,layer)
    local texture={layer=layer,SetPoint=noop}
    function texture:SetColorTexture(r,g,b,a) self.r,self.g,self.b,self.a=r,g,b,a end
    function texture:SetAllPoints() f.track=self end
    return texture
  end
  f.SetStatusBarTexture=noop; f.EnableMouse=noop; f.SetPoint=noop; f.ClearAllPoints=noop
  return f
end
local function fire(event,unit)
  assert(N.events.events[event], "missing event "..event)
  N.events:OnEvent(event,unit)
end
local function visible(plate)
  local count,match=0
  for _,bar in ipairs(bars) do
    if bar.shown then
      count=count+1
      if bar.parent==plate then match=bar end
    end
  end
  return count,match
end
instance="none"; config.mode="group"; config.instanceMode="inherit"
config.barWidth=126; config.barHeight=9; config.barColor="class"
N:Reapply()
assert(cvars[v]=="1" and cvars[n]=="1","group bars require native names only")
local count,bar=visible(ally)
assert(count==1 and bar, "only the public party player should have a bar")
assert(bar.w==126 and bar.h==9 and bar.r==.2 and bar.g==.5 and bar.b==.9)
local track=bar.track
assert(track and track.layer=="BACKGROUND" and track.r*track.a>=.16 and track.g*track.a>=.16,
  "Missing visible full-width health track on dark ground")
local friendly=feature.buildOptions().args.friendly.args
assert(friendly.report.name():find("attached: 1",1,true))
EllesmereNameplates_NS={friendlyPlates={[ally.unit]={}}}
friendly.check.func()
assert(visible()==0)
EllesmereNameplates_NS=nil; friendly.check.func()
assert(visible()==1)
assert(bar.low==0 and bar.high==500 and bar.value==300)
ally.hp=210; fire("UNIT_HEALTH",ally.unit)
ally.max=600; fire("UNIT_MAXHEALTH",ally.unit)
assert(bar.value==210 and bar.high==600)
assert(bar.track==track,"Health updates replaced the track")
config.barColor="native"; config.barWidth=90; config.barHeight=6; N:Refresh()
count,bar=visible(ally)
assert(bar.g>bar.r and bar.g>bar.b and bar.w==90 and bar.h==6)
combat=true
raid=true; ally.raid=1; other.raid=7; other.subgroup=true
fire("GROUP_ROSTER_UPDATE")
assert(visible()==2)
combat=false; fire("PLAYER_REGEN_ENABLED")
config.mode="subgroup"; config.barColor="class"; N:Refresh()
count,bar=visible(other)
assert(count==1 and bar and bar.r==1 and bar.b==0)
fire("NAME_PLATE_UNIT_REMOVED",other.unit)
assert(visible()==0)
other.subgroup=false; fire("NAME_PLATE_UNIT_ADDED",other.unit)
assert(#bars<=2)
assert(visible()==0,"recycled plate retained subgroup membership")
other.subgroup=true; fire("GROUP_ROSTER_UPDATE")
assert(visible()==1)
SetCVar(n,"0")
assert(visible()==0 and N.blocked[n],"external native bars must retire custom bars")
N:Reapply(); assert(visible()==1)
raid=false; instance="party"; config.instanceMode="group"; fire("ZONE_CHANGED_NEW_AREA")
assert(cvars[n]=="1" and visible()==1)
ally.forbidden=true; fire("GROUP_ROSTER_UPDATE")
assert(visible()==0 and cvars[n]=="1","inaccessible plates must not broaden the group filter")
config.instanceMode="bars"; N:Refresh()
assert(cvars[n]=="0" and visible()==0)
ally.forbidden=false; instance="none"; config.mode="group"; fire("ZONE_CHANGED_NEW_AREA")
assert(visible()==1)
combat=true;config.enabled=false; N:Refresh()
assert(visible()==0 and not N.events.events.UNIT_HEALTH)
combat=false;fire("PLAYER_REGEN_ENABLED")
CreateFrame=oldCreate; C_NamePlate=nil; config.enabled=true
''')

# Execute Blizzard's actual method, without importing its entire UI or claiming
# engine simulation. A fresh CI checkout does not require a network download.
project = Path(__file__).resolve().parents[3]
reference = project/'.local/references/wow-ui-source-forever/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlateUnitFrame.lua'
if reference.exists():
    native = re.search(r'function NamePlateUnitFrameMixin:UpdateShowOnlyName\(\).*?\nend', reference.read_text(encoding='utf-8'), re.S).group()
    lua.execute('''
    NamePlateUnitFrameMixin={};NamePlateConstants={SHOW_ONLY_NAME_FOR_FRIENDLY_PLAYER_UNITS_CVAR=n}
    CVarCallbackRegistry={GetCVarValueBool=function(_,k)return cvars[k]=="1" end}
    function CompactUnitFrame_UpdatePlayerLevelDiff()end
    function part()return {SetShowOnlyName=function(self,v)self.namesOnly=v end}end
    nativePlate={HealthBarsContainer={healthBar=part()},CastBarsContainer={castBar=part()},AurasFrame=part(),ClassificationFrame=part(),RaidTargetFrame=part(),
      IsFriend=function()return true end,IsPlayer=function()return true end,UpdateAnchors=function()end,UpdateHitTestArea=function()end}
    ''')
    lua.execute(native)
    lua.execute('''
    instance="party";config.mode="bars";config.instanceMode="bars";N:Reapply()
    NamePlateUnitFrameMixin.UpdateShowOnlyName(nativePlate);assert(nativePlate.HealthBarsContainer.healthBar.namesOnly==false)
    config.instanceMode="names";N:Refresh();NamePlateUnitFrameMixin.UpdateShowOnlyName(nativePlate)
    assert(nativePlate.HealthBarsContainer.healthBar.namesOnly==true and nativePlate.CastBarsContainer.castBar.namesOnly==true)
    ''')
    print('PASS optional Blizzard source integration: UpdateShowOnlyName with simulated dungeon preferences')
else:
    print('SKIP optional Blizzard source integration: local reference not downloaded')
print('PASS nameplate ownership, restoration, combat, location, profile, unsupported API and settings workflows')
