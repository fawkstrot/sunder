"""Character-level grants and event/timer behavior without a running client."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
groups = {}
core = {db={char={}}}
function core:GetModule(id)
  if id=="GroupAccess" then return groups end
  return {Print=function(_,text) notice=text end}
end
function core:RegisterFeature(id, spec) assert(id=="whitelist"); feature=spec end
function CreateFrame()
  return {SetScript=function(_,_,fn) event=fn end, RegisterEvent=function()end, UnregisterAllEvents=function()end}
end
function GetNormalizedRealmName() return "Home" end
function InCombatLockdown() return combat end
function IsInInstance() return inside end
function UnitIsDeadOrGhost() return false end
function IsInGroup(cat) return cat==nil or instance end
LE_PARTY_CATEGORY_INSTANCE=2
function IsInRaid() return raid end
function GetNumGroupMembers() return 2 end
function UnitGUID() return member end
function GetUnitName() return "Ada Vale" end
function UnitIsGroupLeader(unit) return (unit=="player")==leader end
function UnitIsConnected() return online end
function canaccessvalue(value) return value~="secret" end
function AcceptGroup() invites=invites+1 end
function StaticPopup_Hide(which) assert(which=="PARTY_INVITE"); hidden=true end
function GetTime() return now end
serverOrigin=1728000000
function GetServerTime() return serverOrigin+now end
function GetGameTime() return (math.floor(GetServerTime()/3600)+11)%24,math.floor(GetServerTime()/60)%60 end
function SendChatMessage(msg,channel,language,target)
  -- GroupAccess uses pcall, so assert transport errors outside the mock.
  local reachable=false
  for i=1,GetNumGroupMembers()-1 do
    local unit="party"..i
    local _,name=core.Whitelist:UnitIdentity(unit)
    if name and msg:find(name..": ",1,true)==1 and UnitIsConnected(unit)==true then reachable=true end
  end
  if #msg>255 or channel~="PARTY" or language~=nil or target~=nil or not reachable then
    badSend=channel.." / "..tostring(target).." / "..msg
  end
  table.insert(sent,msg)
end
function ResetInstances()
  assert(online==false and leader and not combat and not inside)
  local h,m=GetGameTime()
  lastStamp=string.format("%02d:%02d:%02d server time",h,m,GetServerTime()%60)
  resets=resets+1
end
INSTANCE_RESET_SUCCESS="%1$s wurde zurÃ¼ckgesetzt."
INSTANCE_RESET_FAILED="Cannot reset %s."
C_Timer={After=function(delay,fn)
  assert(delay==1)
  local previous=timer
  timer=previous and function() previous(); fn() end or fn
end}
function step(n)
  for i=1,n do now=now+1; local fn=timer; timer=nil; if fn then fn() end end
end
function ask(msg,id)
  event(nil,"CHAT_MSG_PARTY_LEADER",msg or "Sunder Reset","Ada Vale-Home",3,4,5,6,7,8,9,10,11,id or "A")
end
function fresh()
  if groups.events then groups:OnDisable() end; groups:OnEnable()
  now=now+400; sent={}; notice=nil; timer=nil; online=true; member="A"; leader=true; resets=0
  combat=false; inside=false; raid=false; instance=false
end
now=0; invites=0; vars={core}
""")
for module in ("Whitelist", "Modules/GroupResetReport", "Modules/GroupAccess"):
    lua.execute((root / (module + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
fresh()
local a=feature.buildOptions().args
local function removeSelected()
  local info={}
  local label=a.person.values()[a.person.get()]
  assert(a.remove.confirm(info):find(label,1,true))
  a.remove.func(info)
end
local function invite(name,native) event(nil,"PARTY_INVITE_REQUEST",name,false,false,false,native) end
assert(a.grants.hidden() and a.acceptInvite.hidden() and a.resetInstancesHelp.hidden() and a.remove.hidden())
assert(a.acceptInvite.disabled() and a.add.validate(nil,"Ada Vale")==true)
assert(a.add.validate(nil,"Bad#123")=="Enter a character name or Name-Realm.")
a.add.set(nil,"Ada Vale")
invite("Ada Vale"); assert(invites==0)
a.acceptInvite.set(nil,true)
invite("Ada Vale-Other"); invite("Ada Vale",false); invite("secret"); assert(invites==0)
invite("ada vale-Home"); assert(invites==1 and not hidden)
event(nil,"GROUP_JOINED"); assert(hidden)
ask(); assert(#sent==0)
a.resetInstances.set(nil,true); a.acceptInvite.set(nil,false); invite("Ada Vale"); assert(invites==1)
a.add.set(nil,"Ada Vale-Other"); assert(not a.resetInstances.get())
a.person.set(nil,"ada vale-home")
-- Both hosts pass the original info from confirm to func. Reusing a stale
-- prompt cannot revoke either character, even after switching back.
assert(a.remove.arg=="destructive" and a.remove.confirm and a.person.order<a.grants.order and a.resetInstances.order<a.remove.order)
assert(a.remove.order<a.intro.order and a.intro.order<a.add.order)
assert(a.intro.name:find("Tab",1,true) and a.intro.name:find("Enter",1,true)
       and a.intro.name:find("no permissions",1,true), "Distinguish name completion from confirmation")
local stale, returned={}, {}
assert(a.remove.confirm(stale):find("Ada Vale-Home",1,true))
a.remove.confirm(returned)
a.person.set(nil,"ada vale-other")
assert(a.grants.name():find("Ada Vale-Other",1,true))
a.remove.func(stale)
assert(a.person.get()=="ada vale-other")
a.person.set(nil,"ada vale-home")
a.remove.func(returned)
a.remove.func({})
local replaced={}
a.remove.confirm(replaced)
core.db.char.whitelist["ada vale-home"]={name="Ada Vale-Home",grants={resetInstances=true}}
a.remove.func(replaced)
assert(a.resetInstances.get() and #a.person.sorting()==2)
local edited={}
a.remove.confirm(edited)
a.acceptInvite.set(nil,true)
a.acceptInvite.set(nil,false)
a.remove.func(edited)
assert(a.resetInstances.get() and #a.person.sorting()==2, "stale removal survived an edit to grants")
assert(not a.resetInstances.hidden() and not a.resetInstancesHelp.hidden() and not a.remove.hidden())
ask("Sunder Reset!"); ask(nil,"B"); ask("secret"); assert(#sent==0)
leader=false; ask(); ask(); step(8)
assert(#sent==1 and sent[1]:find("^Ada Vale%-Home: ") and sent[1]:find("party lead") and not sent[1]:find("offline") and resets==0)
online=false; step(2); assert(resets==0)
leader=true; event(nil,"GROUP_ROSTER_UPDATE"); assert(resets==1)
for _,line in ipairs({"Maraudon was reset.","Maraudon was reset.","unrelated","Test wurde zurÃ¼ckgesetzt.","Cannot reset Keep."}) do
  event(nil,"CHAT_MSG_SYSTEM",line)
end
step(6); assert(resets==1 and #sent==1)
event(nil,"CHAT_MSG_SYSTEM","Late was reset.")
online=true; event(nil,"UNIT_CONNECTION"); step(2); assert(#sent==1)
-- A brief connection during loading must not lose the report.
online=false; event(nil,"UNIT_CONNECTION"); step(5); assert(#sent==1 and resets==1)
online=true; event(nil,"UNIT_CONNECTION"); step(2); assert(#sent==1)
step(1); assert(#sent==2 and sent[2]=="Ada Vale-Home: Maraudon was reset at "..lastStamp..". Test wurde zurÃ¼ckgesetzt. ("..lastStamp..") Cannot reset Keep.")
assert(not core.db.char.groupResetHistory)
event(nil,"GROUP_ROSTER_UPDATE"); step(5); assert(resets==1 and #sent==2 and not timer)
fresh(); ask(); step(59); assert(#sent==1 and resets==0)
step(1); online=false; step(2)
assert(#sent==2 and sent[2]=="Ada Vale-Home: Reset canceled. You were still online after 60 seconds." and not notice and resets==0 and not timer)
fresh(); ask(); online=nil; step(6); assert(resets==0)
-- Don't answer an unverified or offline sender in party chat.
fresh(); online=false; ask()
assert(#sent==0 and not timer and resets==0 and notice:find("online when requesting",1,true))
local function checkTimeout(reason)
  assert(#sent==1 and resets==0 and timer)
  step(1)
  if online~=true then
    assert(#sent==1 and not notice and resets==0 and timer,"Announced a timeout while the requester was away")
    leader=true; event(nil,"PARTY_LEADER_CHANGED"); step(2)
    assert(#sent==1 and resets==0)
    online=true; event(nil,"UNIT_CONNECTION"); step(2)
    assert(#sent==1 and not notice)
    online=false; event(nil,"UNIT_CONNECTION"); step(2)
    online=true; event(nil,"UNIT_CONNECTION"); step(2)
    assert(#sent==1 and not notice)
    step(1)
  end
  local expected="Ada Vale-Home: Reset canceled. "..reason
  assert(sent[2]==expected, tostring(sent[2]).." / expected "..expected)
  assert(not notice and not badSend,badSend or "Unexpected local cancellation")
  online=false; leader=true; event(nil,"PARTY_LEADER_CHANGED"); step(2)
  assert(#sent==2 and resets==0 and not timer)
end
local missedLead="I wasn't party leader when you went offline."
fresh(); leader=false; ask(); online=false; step(59)
checkTimeout(missedLead)
-- A reconnect or a later promotion must not obscure the missed opportunity.
fresh(); leader=false; ask(); online=false; step(5); online=true; step(54)
checkTimeout(missedLead)
fresh(); leader=false; ask(); online=false; step(5); online=true; leader=true; step(54)
checkTimeout(missedLead)
fresh(); leader=false; ask(); step(59)
checkTimeout("I wasn't party leader when the request timed out.")
fresh(); ask(); step(59)
checkTimeout("You were still online after 60 seconds.")
fresh(); ask(); online=nil; step(59)
checkTimeout("I couldn't confirm you went offline in time.")
-- Returning one second before expiry still requires the full reconnect grace.
fresh(); leader=false; ask(); online=false; step(59); online=true
event(nil,"UNIT_CONNECTION"); step(2); assert(#sent==1 and not notice and resets==0)
step(1); assert(#sent==2 and sent[2]=="Ada Vale-Home: Reset canceled. "..missedLead)
local function offlineTimeout()
  fresh(); leader=false; ask(); online=false; step(60)
  assert(#sent==1 and not notice and resets==0 and timer)
end
offlineTimeout(); step(299); online=true; event(nil,"UNIT_CONNECTION"); step(3)
assert(#sent==2 and sent[2]=="Ada Vale-Home: Reset canceled. "..missedLead and not timer)
offlineTimeout(); step(300); online=true; event(nil,"UNIT_CONNECTION"); step(5)
assert(#sent==1 and not notice and not timer)
for _,stop in ipairs({
  function() member="B" end,
  function() a.resetInstances.set(nil,false); a.resetInstances.set(nil,true) end,
  function() event(nil,"GROUP_LEFT") end, function() event(nil,"PLAYER_LEAVING_WORLD") end,
  function() groups:OnDisable() end,
}) do
  offlineTimeout(); stop(); online=true; event(nil,"UNIT_CONNECTION"); step(6)
  assert(#sent==1 and resets==0 and not timer)
end
offlineTimeout(); local originalName=GetUnitName
GetUnitName=function() return "Ada Reed" end
online=true; step(6); GetUnitName=originalName
assert(#sent==1 and not timer and resets==0)
-- Retrying supersedes this person's old reply and cannot trigger two resets.
offlineTimeout(); online=true; leader=true; ask()
assert(#sent==2 and sent[2]=="Ada Vale-Home: Reset request active for 60s.")
step(5); assert(#sent==2 and resets==0)
online=false; step(1); online=true; step(5)
assert(#sent==3 and sent[3]=="Ada Vale-Home: No instance reset was confirmed." and resets==1 and not timer)
-- An unreadable role must never authorize a reset or get reported as missing.
local savedLeader=UnitIsGroupLeader
fresh(); UnitIsGroupLeader=function() return false end; ask()
assert(#sent==1 and sent[1]:find("^Ada Vale%-Home: Reset unavailable%. ") and sent[1]:find("Make me party leader") and not timer and not notice)
fresh(); UnitIsGroupLeader=function() return "secret" end; ask()
assert(#sent==1 and sent[1]:find("^Ada Vale%-Home: Reset unavailable%. ") and sent[1]:find("confirm party leadership") and not timer and not notice)
UnitIsGroupLeader=savedLeader
fresh(); ask(); online=false
UnitIsGroupLeader=function() return "secret" end
step(59)
checkTimeout("I couldn't confirm party leadership in time.")
UnitIsGroupLeader=savedLeader
-- Remembering an earlier disconnect is only for feedback. A later reset still
-- requires both live conditions and may run once before the deadline.
fresh(); leader=false; ask(); online=false; step(2)
online=true; leader=true; event(nil,"PARTY_LEADER_CHANGED"); step(55)
assert(#sent==1 and resets==0)
online=false; event(nil,"UNIT_CONNECTION"); step(4)
assert(resets==1 and #sent==1)
online=true; step(4); assert(resets==1 and #sent==2 and not timer)
-- Both conditions first hold at the deadline. The strict cutoff still wins.
fresh(); ask(); step(59); online=false
checkTimeout("The 60-second window expired.")
fresh(); ask(); online=false; step(1); online=true; step(4)
assert(resets==1 and sent[2]=="Ada Vale-Home: No instance reset was confirmed.")
fresh(); ask(); online=false; step(306); online=true; event(nil,"UNIT_CONNECTION"); assert(#sent==1 and not timer)
fresh(); ask(); online=false; step(5); member="B"; online=true; step(6)
assert(resets==1 and #sent==1 and not timer)
fresh(); ask(); online=false; step(1)
for i=1,20 do event(nil,"CHAT_MSG_SYSTEM","Dungeon "..i.." was reset.") end
online=true; step(4); assert(#sent==2 and #sent[2]<=255 and sent[2]:find("Additional"))
fresh(); local original=ResetInstances; ResetInstances=function() error("blocked") end
ask(); online=false; step(5); online=true; step(4)
assert(#sent==2 and sent[2]=="Ada Vale-Home: The client could not run Reset All Instances." and not notice); ResetInstances=original
-- Instant logout and return: still collect later notices before reporting.
fresh(); ask(); online=false; event(nil,"UNIT_CONNECTION","party1",false)
assert(resets==1 and #sent==1)
online=true; event(nil,"UNIT_CONNECTION","party1",true); step(3)
assert(#sent==1); event(nil,"CHAT_MSG_SYSTEM","Another Keep was reset.")
step(1); assert(#sent==2 and sent[2]=="Ada Vale-Home: Another Keep was reset at "..lastStamp..".")
fresh(); ask(); online=false; step(299); online=true; event(nil,"UNIT_CONNECTION")
step(3); assert(#sent==2 and not timer)
fresh(); ask(); online=false; step(6); online=true; step(2)
a.resetInstances.set(nil,false); step(4); assert(#sent==1 and resets==1 and not timer)
a.resetInstances.set(nil,true)
-- A rejected acknowledgement must never arm a reset or switch channels.
fresh(); local send=SendChatMessage
local attempts={}
SendChatMessage=function(text,channel,language,target)
  attempts[#attempts+1]=channel=="PARTY" and language==nil and target==nil and text or false
  return false
end
ask(); online=false; step(5)
assert(not timer and resets==0 and #sent==0 and not notice)
assert(#attempts==1 and attempts[1]=="Ada Vale-Home: Reset request active for 60s.")
SendChatMessage=send
-- A rejected cancellation cannot be rerouted or sent twice.
offlineTimeout()
local rejected=0
SendChatMessage=function(text,channel,language,target)
  rejected=rejected+1
  if channel=="PARTY" and text=="Ada Vale-Home: Reset canceled. "..missedLead and language==nil and target==nil then return false end
  rejected=rejected+100
end
online=true; event(nil,"UNIT_CONNECTION"); step(4); event(nil,"GROUP_ROSTER_UPDATE"); step(3)
assert(rejected==1 and #sent==1 and not timer and not notice and resets==0)
SendChatMessage=send
for _,stop in ipairs({
  function() member="B" end, function() combat=true end, function() raid=true end,
  function() instance=true end, function() inside=true end, function() event(nil,"GROUP_LEFT") end,
  function() a.resetInstances.set(nil,false); a.resetInstances.set(nil,true) end,
  function() groups:OnDisable() end
}) do
  fresh(); ask(); step(2); assert(#sent==1); stop(); online=false; step(10)
  assert(resets==0 and #sent==1)
  if combat or inside then
    assert(timer)
    online=true; step(4)
    assert(#sent==2 and sent[2]:find("^Ada Vale%-Home: Reset canceled%. ") and not notice and resets==0)
  end
  assert(not timer)
end
-- A failed request releases the reset slot. A second player can ask while the
-- first is away, and both replies must still name the right character after a slot swap.
do
  fresh()
  a.add.set(nil,"Ben Lake-Other"); a.resetInstances.set(nil,true); notice=nil
  local count,guid,name,connected=GetNumGroupMembers,UnitGUID,GetUnitName,UnitIsConnected
  local members={party1="A",party2="B"}
  GetNumGroupMembers=function() return 3 end
  UnitGUID=function(unit) return members[unit] end
  GetUnitName=function(unit) return members[unit]=="A" and "Ada Vale" or "Ben Lake-Other" end
  UnitIsConnected=function(unit) return members[unit]=="B" or online end
  leader=false; ask(); online=false; step(60)
  assert(#sent==1 and timer and not notice and resets==0)
  leader=true
  event(nil,"CHAT_MSG_PARTY","Sunder Reset","Ben Lake-Other",3,4,5,6,7,8,9,10,11,"B")
  assert(#sent==2 and sent[2]=="Ben Lake-Other: Reset request active for 60s.")
  members.party1,members.party2="B","A"
  event(nil,"GROUP_ROSTER_UPDATE"); step(1)
  online=true; event(nil,"UNIT_CONNECTION","party2",true); step(3)
  assert(#sent==3 and sent[3]=="Ada Vale-Home: Reset canceled. "..missedLead)
  step(56)
  assert(#sent==4 and sent[4]=="Ben Lake-Other: Reset canceled. You were still online after 60 seconds.")
  assert(not timer and not notice and resets==0)
  GetNumGroupMembers,UnitGUID,GetUnitName,UnitIsConnected=count,guid,name,connected
  removeSelected(); a.person.set(nil,"ada vale-home")
end
removeSelected(); assert(not core.Whitelist:Allows("Ada Vale","resetInstances"))
function GetNormalizedRealmName() return "" end
function GetRealmName() return "Home" end
assert(core.Whitelist:Identity("Ada Vale")=="ada vale-home")
function GetRealmName() return "" end
function RegionalUniqueNamesEnabled() return true end
assert(a.add.validate(nil,"Ada Vale")==true)
a.add.set(nil,"Ada Vale")
assert(a.person.values()[a.person.get()]=="Ada Vale" and notice:find("Added Ada Vale"))
a.acceptInvite.set(nil,true)
a.add.set(nil,"ada vale")
assert(notice:find("Selected Ada Vale") and a.acceptInvite.get())
assert(not core.Whitelist:Allows("Ada","acceptInvite"))
assert(not core.Whitelist:Allows("Ada Vale-Other","acceptInvite"))
assert(core.Whitelist:Allows("Ada Vale-","acceptInvite"))
fresh(); invite("Ada Vale"); assert(invites==2)
a.resetInstances.set(nil,true)
event(nil,"CHAT_MSG_PARTY","Sunder Reset","Ada Vale",3,4,5,6,7,8,9,10,11,"A")
assert(#sent==1)

-- A previously saved -Forever grant must work before opening settings, even
-- if the client omits its regional API and only exposes the project ID.
RegionalUniqueNamesEnabled=nil
WOW_PROJECT_CAMELOT=18; WOW_PROJECT_ID=18
core.db.char={whitelist={
  ["ada vale-forever"]={name="Ada Vale-Forever",grants={resetInstances=true,acceptInvite=true}},
  ["ada vale-other"]={name="Ada Vale-Other",grants={}},
}}
local function command(channel, text, name, guid)
  event(nil,channel,text,name,"Common","","","",0,0,"",1,114,guid,0,false,false,false,false,{})
end
fresh(); invite("Ada Vale",false); assert(invites==3)
assert(not core.Whitelist:Allows("Ada","resetInstances"))
assert(not core.Whitelist:Allows("Ada Vale-Other","resetInstances"))
assert(not core.Whitelist:Allows("Ada Field","resetInstances"))
assert(core.Whitelist:Identity("Ada Vale-Other-Forever")=="ada vale-other-forever")
assert(core.Whitelist:Identity("Ada Vale-fOrEvEr")=="ada vale")
assert(core.Whitelist:Identity("Ada Vale--")==nil)
fresh()
event(nil,"CHAT_MSG_PARTY","sunder reset","Ada Vale","Common","","","",0,0,"",1,115,"A",0,false,false,false,false,{userID=123})
assert(#sent==0 and not timer and notice:find("in%-game party member"))
local requests = 0
for _, text in ipairs({"sunder reset","Sunder Reset","  SuNdEr   ReSet "}) do
  for _, channel in ipairs({"CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER"}) do
    fresh()
    command(channel,text,"Ada Vale","A")
    assert(#sent==1 and not badSend and not sent[1]:find("log off") and not sent[1]:find("offline"),badSend)
    if requests<4 then assert(sent[1]=="Ada Vale: Reset request active for 60s.")
    else
      assert(sent[1]:find("^Ada Vale: ") and sent[1]:find(requests.."/5") and sent[1]:find("Maraudon"))
      assert(sent[1]:find("recommend waiting") and sent[1]:match("%d+m %d+s"))
    end
    step(1); assert(#sent==1 and resets==0)
    online=false; event(nil,"UNIT_CONNECTION","party1",false); assert(resets==1)
    event(nil,"CHAT_MSG_SYSTEM","Maraudon was reset.")
    step(5); assert(#sent==1)
    online=true; event(nil,"UNIT_CONNECTION","party1",true)
    step(2); assert(#sent==1)
    step(1); requests=requests+1
    local result="Ada Vale: Maraudon was reset at "..lastStamp.."."
    assert(#sent==2 and sent[2]:sub(1,#result)==result)
    assert(sent[2]==result and not badSend,badSend)
  end
end
assert(not core.db.char.whitelist["ada vale-forever"])
a.add.set(nil,"Ada Vale-Forever")
assert(a.person.get()=="ada vale" and a.resetInstances.get() and a.acceptInvite.get())
assert(#a.person.sorting()==2)
fresh(); command("CHAT_MSG_PARTY","sunder reset","Ada Vale-Other","A")
assert(#sent==0 and notice:find("permission"))
fresh(); command("CHAT_MSG_PARTY","Sunder Reset","Ada Vale-Forever","B")
assert(#sent==0 and notice:find("verified"))
fresh(); command("CHAT_MSG_PARTY","Sunder Reset","Ada Vale","")
assert(#sent==0 and notice:find("player ID"))
fresh(); command("CHAT_MSG_PARTY","sunder reset now","Ada Vale","A")
command("CHAT_MSG_RAID","sunder reset","Ada Vale","A")
command("CHAT_MSG_WHISPER","sunder reset","Ada Vale","A")
assert(#sent==0 and not timer)
fresh(); inside=true; command("CHAT_MSG_PARTY","sunder reset","Ada Vale","A")
assert(#sent==1 and sent[1]=="Ada Vale: Reset unavailable. I must be outside the instance." and not notice and not timer)
-- Modern chat API must use the full regional name, even when it receives a suffix.
fresh(); leader=false
C_ChatInfo={SendChatMessage=SendChatMessage}
command("CHAT_MSG_PARTY_LEADER","Sunder Reset","Ada Vale-Forever","A")
online=false; step(61); assert(#sent==1 and not notice)
online=true; step(4)
assert(#sent==2 and sent[2]=="Ada Vale: Reset canceled. "..missedLead and not notice and not timer)
C_ChatInfo=nil
fresh(); NameUtil={GetUnmodifiedUnitFullName=function() return "Ada Reed" end}
command("CHAT_MSG_PARTY","sunder reset","Ada Vale","A")
assert(#sent==0 and notice:find("roster name"))
fresh(); NameUtil.GetUnmodifiedUnitFullName=function() return "Ada Vale" end
leader=false
command("CHAT_MSG_PARTY_LEADER","sunder reset","Ada Vale-Forever","A")
step(6); assert(#sent==1 and sent[1]:find("party lead") and not sent[1]:find("offline") and resets==0)
online=false; step(1); assert(resets==0)
leader=true; event(nil,"PARTY_LEADER_CHANGED"); assert(resets==1)
fresh(); removeSelected()
assert(not core.Whitelist:Allows("Ada Vale-Forever","resetInstances"))
assert(not core.Whitelist:Allows("Ada Vale","acceptInvite"))
core.db.char.whitelist={
  ["ada vale-forever"]={name="Ada Vale-Forever",grants={resetInstances=true}},
  ["ada vale"]={name="Ada Vale",grants={acceptInvite=true}},
}
assert(#a.person.sorting()==1 and core.Whitelist:Allows("Ada Vale","resetInstances"))
assert(core.Whitelist:Allows("Ada Vale-Forever","acceptInvite"))
assert(not badSend,badSend)
""")

# Clock, rolling windows and reconnect behavior through the real event handler.
lua.execute("""
fresh()
local originalChar,originalServer,originalName=core.db.char,serverOrigin,NameUtil.GetUnmodifiedUnitFullName
core.db.char={}
local a=feature.buildOptions().args
for _,name in ipairs({"Ada Vale","Ada Reed"}) do
  a.add.set(nil,name); a.resetInstances.set(nil,true)
end
local player
NameUtil.GetUnmodifiedUnitFullName=function()return player end
local base=now+20
serverOrigin=1728000000+13*3600-3-base
local mara="Maraudon was reset."
local function run(offset,id,name,lines,away,prior,wait)
  assert(not timer and base+offset-2>=now)
  now=base+offset-2; sent={}; online=true; player=name; member=id
  local before=resets
  event(nil,"CHAT_MSG_PARTY","sunder reset",name.."-Forever",3,4,5,6,7,8,9,10,11,id)
  assert(#sent==1 and online and not badSend,badSend)
  assert(not sent[1]:lower():find("log%s*out") and not sent[1]:lower():find("log%s*off") and not sent[1]:find("offline"))
  if prior then
    assert(sent[1]:find(name..": ",1,true)==1 and sent[1]:find(prior,1,true),sent[1])
    assert(sent[1]:find("Maraudon") and sent[1]:find("recommend waiting") and sent[1]:find(wait,1,true),sent[1])
  else assert(sent[1]==name..": Reset request active for 60s.",sent[1]) end
  step(2); assert(resets==before)
  online=false; event(nil,"UNIT_CONNECTION","party1",false)
  assert(resets==before+1)
  step(2)
  for _,line in ipairs(lines) do event(nil,"CHAT_MSG_SYSTEM",line) end
  step((away or 5)-2)
  event(nil,"CHAT_MSG_SYSTEM","Late was reset.")
  assert(#sent==1)
  online=true; event(nil,"UNIT_CONNECTION","party1",true)
  step(2); assert(#sent==1)
  step(1); assert(#sent==2 and not timer and resets==before+1)
  assert(not sent[2]:find("tracked") and not sent[2]:find("waiting") and not badSend,badSend)
  return sent[2]
end
local first=run(0,"A","Ada Vale",{mara,mara,"Maraudon has been reset.","secret","|cffff0000Fake was reset."},75)
assert(first=="Ada Vale: Maraudon was reset at 23:59:57 server time.")
local history=core.db.char.groupResetHistory
assert(#history==1 and history[1].at==serverOrigin+base and history[1].guid=="A")
assert(history[1].dungeons.maraudon and not history[1].dungeons.late)
for key in pairs(history[1]) do assert(key=="at" or key=="guid" or key=="dungeons") end
-- A second player, a different GUID with the same name and another dungeon
-- must never inflate the first requester's count.
assert(run(120,"B","Ada Reed",{mara})=="Ada Reed: Maraudon was reset at 00:01:57 server time.")
run(180,"C","Ada Vale",{mara})
run(240,"A","Ada Vale",{"Blackrock Depths was reset."})
assert(run(300,"A","Ada Vale",{"Cannot reset Maraudon."})=="Ada Vale: Cannot reset Maraudon.")
assert(run(360,"A","Ada Vale",{})=="Ada Vale: No instance reset was confirmed.")
assert(#history==4)
local second=run(600,"A","Ada Vale",{mara,"Blackrock Depths was reset."})
assert(not second:find("tracked") and #history==5 and history[5].dungeons["blackrock depths"])
assert(not run(1200,"A","Ada Vale",{mara}):find("tracked"))
-- Cycling the module preserves completed timestamps without replaying a job.
groups:OnDisable(); groups:OnEnable()
local fourth=run(1800,"A","Ada Vale",{mara})
assert(fourth=="Ada Vale: Maraudon was reset at 00:29:57 server time.")
assert(not run(1860,"B","Ada Reed",{mara}):find("tracked"))
-- Advice uses request time, two seconds before the reset. It never blocks the action.
local fifth=run(2400,"A","Ada Vale",{mara},nil,"4/5","20m 02s")
assert(fifth=="Ada Vale: Maraudon was reset at 00:39:57 server time.")
local sixth=run(3000,"A","Ada Vale",{mara},nil,"5/5","10m 02s")
assert(sixth=="Ada Vale: Maraudon was reset at 00:49:57 server time.")
-- Above five, the second oldest must expire to get back below five.
local over=groups:ResetConfirmation("A","Ada Vale",false,60)
assert(over:find("6 resets") and over:find("19m 52s"),over)
-- Expire the first record exactly at 3600s. Other records remain.
now=base+3599; event(nil,"PLAYER_LOGOUT"); assert(history[1].at==serverOrigin+base)
now=base+3600; event(nil,"PLAYER_LOGOUT"); assert(history[1].guid=="B")
assert(#history==9)
-- A near-limit count that falls below four before the next request stays quiet.
local late=run(5350,"A","Ada Vale",{mara},60)
assert(late=="Ada Vale: Maraudon was reset at 01:29:07 server time.")
now=base+9000; event(nil,"PLAYER_LOGOUT"); assert(not core.db.char.groupResetHistory)
-- A synchronous success survives a canceled report. A rejected call and
-- later unrelated success must not enter the count.
local native=ResetInstances
ResetInstances=function() native(); event(nil,"CHAT_MSG_SYSTEM",mara) end
sent={}; player="Ada Vale"; member="A"; online=true
event(nil,"CHAT_MSG_PARTY","sunder reset",player,3,4,5,6,7,8,9,10,11,member)
online=false; step(1); event(nil,"GROUP_LEFT"); step(20)
assert(#sent==1 and #core.db.char.groupResetHistory==1)
ResetInstances=function() event(nil,"CHAT_MSG_SYSTEM",mara); return false end
sent={}; online=true
event(nil,"CHAT_MSG_PARTY","sunder reset",player,3,4,5,6,7,8,9,10,11,member)
online=false; step(1); event(nil,"CHAT_MSG_SYSTEM",mara); online=true; step(4)
assert(#sent==2 and sent[2]:find("could not run") and #core.db.char.groupResetHistory==1)
ResetInstances=native
local oldGame=GetGameTime; GetGameTime=function()return -1,-1 end
local report=groups:NewResetReport("A","Ada Vale")
report:FinishCall(true); report:Capture("Krol'dok Stronghold was reset.")
assert(report:Summary():find("UTC"))
GetGameTime=oldGame
-- A long notice cannot hide results that fit. Advice belongs in the next request.
for i=1,4 do
  step(20)
  local results=groups:NewResetReport("D","Tala Stone")
  results:FinishCall(true)
  if i==4 then
    results:Capture("Cannot reset "..string.rep("a",215)..".")
    results:Capture("Bastion was reset.")
  end
  results:Capture(mara)
  if i==4 then
    local msg=results:Summary()
    assert(#msg<=255 and msg:find("^Tala Stone: ") and msg:find("Maraudon was reset at ") and not msg:find("tracked"))
    assert(msg:find("Bastion was reset") and msg:find("Additional"))
    local nextReply=groups:ResetConfirmation("D","Tala Stone",false,60)
    assert(nextReply:find("4/5") and nextReply:find("Maraudon") and not nextReply:find("Bastion"))
  end
end
-- Legacy keys, independent counts, ties, long labels, and the exact one-hour boundary.
local function confirmation(name,lead) return groups:ResetConfirmation("A",name or "Ada Vale",lead,60) end
local t=GetServerTime()
local rows={}
for i=1,5 do
  local dungeons={keep=true,["the vault"]=true}
  if i>1 then dungeons.bastion=true end
  rows[i]={guid="A",at=t-3600+i*60,dungeons=dungeons}
end
core.db.char={groupResetHistory=rows}
local firstRisk=confirmation(nil,true)
assert(firstRisk:find("5/5") and firstRisk:find("Keep") and firstRisk:find("1m 00s") and firstRisk:find("party lead"),firstRisk)
assert(not firstRisk:find("log off") and not firstRisk:find("offline") and not firstRisk:find("log out"))
assert(groups:ResetConfirmation("B","Ada Reed",false,60)=="Ada Reed: Reset request active for 60s.")
-- Prefer the longer wait for two at-limit dungeons. A near-limit one cannot mask either.
rows[1].dungeons.keep=nil
rows[6]={guid="A",at=t-60,dungeons={keep=true}}
local longest=confirmation()
assert(longest:find("Keep") and longest:find("2m 00s") and longest:find("5/5"),longest)
step(60)
assert(#rows==6)
local after=confirmation()
assert(#rows==5 and after:find("Keep") and after:find("1m 00s"))
step(240)
assert(confirmation()=="Ada Vale: Reset request active for 60s.")
for i=1,4 do rows[i]={guid="A",at=GetServerTime()-i*60,dungeons={[string.rep("x",250)]=true}} end
local bounded=confirmation(string.rep("A",128),true)
assert(#bounded<=255 and bounded:find("4/5") and bounded:find("56m 00s") and bounded:find("party lead"),bounded)
assert(not badSend,badSend)
-- Use only bounded valid history on login, without carrying actions between local characters.
local rows={}
for i=1,250 do rows[i]={guid="A",at=GetServerTime()-251+i,dungeons={keep=true}} end
core.db.char={groupResetHistory=rows}; groups:OnEnable()
assert(#rows==240 and rows[1].at==GetServerTime()-240)
rows[1].at=GetServerTime()+60; rows[2].at=GetServerTime()-3600; rows[3].dungeons=nil
groups:OnEnable(); assert(#rows==237)
core.db.char={}; groups:OnEnable(); assert(not core.db.char.groupResetHistory)
core.db.char,serverOrigin,NameUtil.GetUnmodifiedUnitFullName=originalChar,originalServer,originalName
""")

# Native referral data belongs to the recommender. A join request can also
# carry a referral, so never grant on that field alone.
lua.execute("""
local a=feature.buildOptions().args
assert(a.acceptSuggestions,"Missing independent Whitelist suggestion grant")
local oldChar,oldTimer,oldHide=core.db.char,C_Timer,StaticPopup_Hide
local oldName=NameUtil.GetUnmodifiedUnitFullName
local rosterName="Ada Vale"
NameUtil.GetUnmodifiedUnitFullName=function() return rosterName end
core.db.char={}
local callbacks,scheduled={},{}
local kind="GROUP_INVITE_CONFIRMATION"
PopupEventManager={
  RegisterCallback=function(_,eventName,fn,owner)
    assert(not callbacks[eventName])
    callbacks[eventName]=function(...) return fn(owner,...) end
  end,
  UnregisterCallback=function(_,eventName,owner)
    assert(owner==groups)
    callbacks[eventName]=nil
  end
}
C_Timer={After=function(delay,fn) assert(delay==0); scheduled[#scheduled+1]=fn end}
local function flush()
  local now=scheduled; scheduled={}
  for _,fn in ipairs(now) do fn() end
end
LE_INVITE_CONFIRMATION_SUGGEST=7
LE_INVITE_CONFIRMATION_REQUEST=9
local seq,answers,closed=0,{},{}
local dialog,head,info
function StaticPopup_FindVisible(which)
  -- Blizzard may return another invite even when the caller passed data.
  if dialog and dialog.which==which and dialog.shown then return dialog end
end
function StaticPopup_Hide(which,id)
  closed[#closed+1]={which,id}
  if dialog and dialog.which==which and dialog.data==id then dialog.shown=false end
end
function GetNextPendingInviteConfirmation() return head end
function GetInviteConfirmationInfo(id)
  assert(id==head)
  return info.kind,info.target,info.guid,info.roles,info.convert
end
C_QuestSession={HasJoined=function() return info.quest end}
C_PartyInfo={
  GetInviteReferralInfo=function(id) assert(id==head); return info.by,info.name,0,info.quick end,
  GetInviteConfirmationInvalidQueues=function(id) assert(id==head); return info.queues end
}
function RespondToInviteConfirmation(id,approved)
  answers[#answers+1]={id,approved}
  if info.during then info.during() end
  if info.err then error("synthetic refusal") end
  return info.result
end
local function nextDialog()
  seq=seq+1; head="Invite-"..seq
  dialog={which=kind,data=head,shown=true,IsShown=function(self)return self.shown end,
    IsVisible=function(self)return self.shown end}
  info={kind=LE_INVITE_CONFIRMATION_SUGGEST,target="Roan Lake",guid="R",by="A",name="Ada Vale-Forever",
    quick=false,roles=false,convert=false,queues={},quest=false}
end
local function open() callbacks.PopupOpened(dialog) end
fresh()
local priorInvites=invites
a.add.set(nil,"Ada Vale")
assert(not a.acceptSuggestions.get())
a.acceptInvite.set(nil,true); a.resetInstances.set(nil,true)
nextDialog(); open(); flush()
assert(#answers==0 and #closed==0)
a.acceptInvite.set(nil,false); a.resetInstances.set(nil,false)
a.acceptSuggestions.set(nil,true)
assert(not a.acceptInvite.get() and not a.resetInstances.get())
assert(not core.Whitelist:Allows("Roan Lake","acceptSuggestions"))
nextDialog(); local acceptedID=head
open(); open()
assert(#answers==0 and #closed==0)
flush()
assert(#answers==1 and answers[1][1]==acceptedID and answers[1][2]==true)
assert(#closed==1 and closed[1][1]==kind and closed[1][2]==acceptedID and not dialog.shown)
-- A duplicate event for the same outstanding dialog cannot approve twice.
dialog.shown=true; open(); flush(); assert(#answers==1 and #closed==1)
local function mustStayManual(change,afterOpen)
  nextDialog()
  if afterOpen then open() end
  change()
  if not afterOpen then open() end
  flush()
  assert(#answers==1 and #closed==1,"Unsafe approval on test "..seq)
  leader=true; combat=false; online=true; raid=false; instance=false
  member="A"; rosterName="Ada Vale"
end
for _,change in ipairs({
  function() info.kind=LE_INVITE_CONFIRMATION_REQUEST end,
  function() info.kind="secret" end, function() info.kind=nil end,
  function() info.quick=true end, function() info.quest=true end,
  function() info.queues={{}} end, function() info.convert=true end, function() info.roles=true end,
  function() info.name="Ada Reed" end, function() info.name="Ada" end,
  function() info.name="Ada Vale-Other" end, function() info.name="secret" end,
  function() info.by="secret" end, function() info.by="B" end, function() info.by=nil end,
  function() info.guid="secret" end, function() info.target="secret" end,
  -- Whitelisting the proposed player must never authorize the member suggesting them.
  function() info.target="Ada Vale"; info.name="Roan Lake"; rosterName="Roan Lake" end,
  function() combat=true end, function() instance=true end, function() raid=true end,
  function() leader=false end, function() online=false end, function() rosterName="Ada Reed" end,
  function() dialog.which="PARTY_INVITE" end, function() dialog.data="stale" end,
  function() member="B" end, function() dialog.shown=false end
}) do
  mustStayManual(change,false)
  mustStayManual(change,true)
end
mustStayManual(function() nextDialog() end,true)
mustStayManual(function() callbacks.PopupClosed(dialog) end,true)
mustStayManual(function() head="different" end,true)
mustStayManual(function() info.guid="different" end,true)
mustStayManual(function() event(nil,"GROUP_LEFT") end,true)
mustStayManual(function() a.acceptSuggestions.set(nil,false);a.acceptSuggestions.set(nil,true) end,true)
local count=GetNumGroupMembers
mustStayManual(function() GetNumGroupMembers=function() return 5 end end,true)
GetNumGroupMembers=count
local referral=C_PartyInfo.GetInviteReferralInfo
mustStayManual(function() C_PartyInfo.GetInviteReferralInfo=nil end,false)
mustStayManual(function() C_PartyInfo.GetInviteReferralInfo=function() error("unavailable") end end,true)
C_PartyInfo.GetInviteReferralInfo=referral
nextDialog();open(); groups:OnDisable(); flush()
assert(not callbacks.PopupOpened and not callbacks.PopupClosed and #answers==1 and #closed==1)
groups:OnEnable()
-- A failed response leaves the original prompt visible. No declines or retries.
nextDialog(); info.result=false; open(); flush(); open(); flush()
assert(#answers==2 and answers[2][2] and dialog.shown and #closed==1)
nextDialog(); info.err=true; open(); flush()
assert(#answers==3 and dialog.shown and #closed==1)
-- The game can display a new confirmation synchronously during acceptance.
nextDialog(); info.during=nextDialog; open(); flush()
assert(#answers==4 and dialog.shown and #closed==1)
-- A fresh suggestion can still proceed. An empty queue warning list can be nil.
nextDialog(); info.queues=nil; open(); flush()
assert(#answers==5 and #closed==2 and not dialog.shown)
assert(#sent==0 and resets==0 and invites==priorInvites and #scheduled==0)
groups:OnDisable()
core.db.char,C_Timer,StaticPopup_Hide=oldChar,oldTimer,oldHide
NameUtil.GetUnmodifiedUnitFullName=oldName
PopupEventManager,C_PartyInfo,C_QuestSession=nil,nil,nil
GetNextPendingInviteConfirmation,GetInviteConfirmationInfo,RespondToInviteConfirmation,StaticPopup_FindVisible=nil,nil,nil,nil
LE_INVITE_CONFIRMATION_SUGGEST,LE_INVITE_CONFIRMATION_REQUEST=nil,nil
""")

# Exercise the real input row and Accept button, rather than calling the setter.
lua.execute("""
core.db.char={whisperPersonDetails={cached={name="Ada Reed"}}}
local gui={WidgetRegistry={}}
function gui:GetWidgetVersion() end
function gui:RegisterWidgetType(key,make) self.WidgetRegistry[key]=make end
function gui:ClearFocus() self.focus:ClearFocus() end
function gui:RegisterAsWidget(widget)
  function widget:SetHeight(value) self.frame:SetHeight(value) end
  function widget:SetWidth(value)
    self.frame:SetWidth(value)
    if self.OnWidthSet then self:OnWidthSet(value) end
  end
  widget.events={}
  function widget:SetCallback(event,callback) if type(callback)=="function" then self.events[event]=callback end end
  function widget:Fire(event,...)
    if self.events[event] then return self.events[event](self,event,...) end
  end
  return widget
end
function gui:GetNextWidgetNum() return 1 end
function LibStub() return gui end
core.Libs={AceGUI=gui}
function core:GetModule()
  return {Print=function(_,msg) notice=msg end,ApplyLabel=function()end}
end
function PlaySound() end
local methods={}
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k,f)
  local old=self.scripts[k]
  self.scripts[k]=function(...) if old then old(...) end; f(...) end
end
function methods:SetText(value,user)
  self.value=value
  if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self,user) end
end
function methods:GetText() return self.value end
function methods:ClearFocus() self.scripts.OnEditFocusLost(self) end
function methods:IsVisible() return self.shown==true end
function methods:SetHeight(value) self.h=value end
function methods:SetPoint(point,relative,anchor,x,y) if point=="TOPLEFT" then self.top=y end end
function methods:GetStringHeight() return rawget(self,"naturalHeight") or 14 end
function methods:SetFontObject(font) self.fontObject=font end
GameFontNormal={}
function methods:GetWidth() return 860 end
function methods:CreateFontString() return CreateFrame("Label") end
function methods:CreateTexture() return CreateFrame("Texture") end
function methods:SetShown(shown) self.shown=shown end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetFrameStrata(strata) if strata=="TOOLTIP" then popup=self end end
function CreateFrame(kind,_,parent,template)
  local f=setmetatable({scripts={}}, {__index=function(_,k) return methods[k] or function()end end})
  return f
end
Enum={AutoCompletePriority={Other=0}}
AUTOCOMPLETE_LIST={WHISPER_EXTRACT={include=12,exclude=4}}
C_AutoComplete={GetAutoCompleteResults=function(text,n,pos,full,inc,exc)
  assert(inc==12 and exc==4)
  return {{name="Ada Vale",priority=1},{name="Ada#1234"},{name="Ada Vale",priority=1}}
end}
""")
for path in (root.parent / "libs/AceGUI-3.0/widgets/AceGUIWidget-EditBox.lua",
             root / "Components/OptionText.lua",
             root / "CharacterInput.lua"):
    lua.execute(path.read_text(encoding="utf-8-sig"), "Sunder", lua.globals().vars)
lua.execute("""
local group=feature.buildOptions()
local registry=core.Libs.AceGUI.WidgetRegistry
local widget=registry[group.args.add.dialogControl]()
assert(widget.type=="SunderCharacterInput" and widget.editbox.scripts.OnHide)
assert(widget.label.fontObject==GameFontNormal, "Character caption must match other input labels")
assert(not registry.SunderInput().editbox.scripts.OnHide)
assert(not registry.EditBox().editbox.scripts.OnHide)
local input,accept=widget.editbox,widget.button
local changes,submitted=0,nil
widget:SetLabel(group.args.add.name)
core.Libs.AceGUI.focus=widget
widget:SetCallback("OnEnterPressed",function(_,_,value)
  changes=changes+1
  submitted=value
end)
local function commit(expected)
  assert(submitted==expected and group.args.add.validate(nil,submitted)==true)
  group.args.add.set(nil,submitted)
  widget:SetText(group.args.add.get())
  submitted=nil
end
input:SetText("Ad",true)
assert(popup.shown and #popup.matches==2 and popup.matches[2]=="Ada Reed")
input.scripts.OnEnterPressed(input)
assert(input:GetText()=="Ada Vale" and changes==0)
assert(group.args.person.hidden and group.args.person.hidden(), "Completing a suggestion must not reveal the picker")
input:ClearFocus(); assert(changes==0)
accept.scripts.OnClick(accept)
commit("Ada Vale")
assert(not group.args.person.hidden() and group.args.grants.name():find("Ada Vale",1,true))
assert(input:GetText()=="" and changes==1 and group.args.person.get()=="ada vale")
assert(group.args.add.validate(nil,"Bad#123"):find("Enter a character") and group.args.person.get()=="ada vale")
local warning=group.args.add.validate(nil,"Bad#123")
input:SetText("Bad#123",true)
accept.scripts.OnClick(accept)
local caption=group.args.add.name
local function rejected()
  local text=widget.label:GetText()
  assert(text:find(caption,1,true) and text:find(warning,1,true), "Keep both the caption and local error")
  assert(changes==1 and input:GetText()=="Bad#123" and accept.shown and group.args.person.get()=="ada vale")
  assert(not group.args.acceptInvite.get() and not group.args.acceptSuggestions.get() and not group.args.resetInstances.get())
  return text
end
local first=rejected()
input.scripts.OnTextChanged(input,true)
assert(rejected()==first,"Deferred input notification retired the warning")
assert(warning=="Enter a character’s full name.")
input.scripts.OnEnterPressed(input)
assert(rejected()==first, "Repeated rejection duplicated the warning")
widget.label.naturalHeight=32
widget:SetWidth(300)
assert(widget.label.h>=32 and widget.frame.h>=58 and input.top<=-32, "Wrapped warning collided with the field")
widget.label.naturalHeight=14
widget:SetWidth(650)
assert(widget.label.h==18 and widget.frame.h==44 and input.top==-18 and rejected()==first)
widget.label.naturalHeight="secret"
widget:SetWidth(300)
assert(widget.label.h>=32 and input.top<=-32)
input.scripts.OnEscapePressed(input)
assert(widget.frame.h==44 and input.top==-18)
assert(widget.label:GetText()==caption and input:GetText()=="Bad#123" and changes==1)
local layouts=0
widget.frame:Show()
widget.parent={DoLayout=function() layouts=layouts+1; widget:SetWidth(300) end}
widget.label.naturalHeight=32
input.scripts.OnEnterPressed(input)
rejected()
assert(layouts==1 and widget.frame.h>=58)
input:SetText("Bad#",true)
assert(layouts==2 and widget.frame.h==44)
widget.label.naturalHeight=14
assert(widget.label:GetText()==caption)
input.scripts.OnEnterPressed(input)
assert(changes==1 and widget.label:GetText():find(warning,1,true) and accept.shown)
input.scripts.OnHide(input)
assert(widget.label:GetText()==caption)
input:SetText("Zed Wind",true); input.scripts.OnEnterPressed(input)
commit("Zed Wind")
assert(changes==2 and group.args.person.get()=="zed wind")
input:ClearFocus()
-- No native autocomplete globals. Use direct saved contacts, never account
-- labels, hidden tokens, or text from the conversation.
C_AutoComplete=nil; AUTOCOMPLETE_LIST=nil; Enum=nil
core.db.char.whisperArchive={
  ["WHISPER:roan lake"]={kind="WHISPER",target="Roan Lake",lines={{"Roan Transcript"}}},
  ["BN_WHISPER:roan"]={kind="BN_WHISPER",displayName="Roan Account",target="Roan Account"},
}
core.db.char.whisperFavorites={one="Roan Lake-Forever",two="Roan Oak"}
input:SetText("R",true); input:SetText("roan ",true)
assert(popup.shown and #popup.matches==2 and popup.matches[1]=="Roan Lake")
input.scripts.OnTabPressed(input)
assert(input:GetText()=="Roan Lake" and changes==2)
input.scripts.OnTabPressed(input); assert(input:GetText()=="Roan Oak")
IsShiftKeyDown=function()return true end
input.scripts.OnTabPressed(input); assert(input:GetText()=="Roan Lake")
IsShiftKeyDown=nil
input.scripts.OnEnterPressed(input)
commit("Roan Lake")
assert(changes==3 and group.args.person.get()=="roan lake" and not popup.shown)
assert(not group.args.acceptInvite.get() and not group.args.resetInstances.get())
input:SetText("Roan ",true)
input.scripts.OnArrowPressed(input,"DOWN")
input.scripts.OnEnterPressed(input)
assert(input:GetText()=="Roan Oak" and changes==3)
input:SetText("Roan L",true); popup.rows[1].scripts.OnClick()
assert(input:GetText()=="Roan Lake" and changes==3 and not popup.shown)
input:SetText("Ro",true); input:ClearFocus(); assert(not popup.shown and changes==3)
input:SetText("Ro",true); input.scripts.OnHide(input)
assert(not popup.shown and changes==3)
core.db.char.whisperFavorites={}
input:SetText("roan l",true)
assert(#popup.matches==1)
input.scripts.OnTabPressed(input)
assert(input:GetText()=="Roan Lake" and not popup.shown)
accept.scripts.OnClick(accept)
commit("Roan Lake")
assert(changes==4 and group.args.person.get()=="roan lake")
input:SetText("Roan Lake-Forever",true); accept.scripts.OnClick(accept)
commit("Roan Lake-Forever")
assert(group.args.person.get()=="roan lake" and #group.args.person.sorting()==3)
-- A current group member is available even with the Party Chat room closed.
GetNumSubgroupMembers=function()return 1 end
NameUtil.GetUnmodifiedUnitFullName=function(unit) assert(unit=="party1"); return "Tala Stone" end
input:SetText("tal",true)
assert(popup.shown and #popup.matches==1 and popup.matches[1]=="Tala Stone")
input.scripts.OnTabPressed(input); input.scripts.OnEnterPressed(input)
commit("Tala Stone")
assert(group.args.person.get()=="tala stone" and not group.args.resetInstances.get())
-- An exact typed name takes priority over a similar native suggestion.
AUTOCOMPLETE_LIST={WHISPER={include=6,exclude=4}}
C_AutoComplete={GetAutoCompleteResults=function(text,n,pos,full,inc,exc)
  assert(inc==6 and exc==4 and full and n==5)
  return {{name="Tala Stoner"}}
end}
input:SetText("Tala Stone",true)
assert(popup.matches[1]=="Tala Stone" and popup.matches[2]=="Tala Stoner")
input.scripts.OnEnterPressed(input)
commit("Tala Stone")
assert(input:GetText()=="" and group.args.person.get()=="tala stone" and #group.args.person.sorting()==4)
C_AutoComplete=nil; AUTOCOMPLETE_LIST=nil
widget.editbox:SetText("Roan L",true)
widget.editbox.scripts.OnTabPressed(widget.editbox)
assert(widget.editbox:GetText()=="Roan Lake" and not submitted)
-- AceGUI hides the owner and clears its events on release.
input:SetText("Bad#123",true)
input.scripts.OnEnterPressed(input)
input.scripts.OnHide(input)
widget:OnRelease()
widget.events={}
widget:SetCallback("OnEnterPressed",nil)
widget:SetLabel("Reused caption")
input:SetText("Roan Lake",true)
accept.scripts.OnClick(accept)
assert(not submitted and widget.label:GetText()=="Reused caption")
widget:SetCallback("OnEnterPressed",function(_,_,value) submitted=value end)
input:SetText("Bad#",true)
accept.scripts.OnClick(accept)
assert(not submitted and widget.label:GetText():find("Reused caption",1,true))
input:SetText("Roan Oak",true)
input.scripts.OnEnterPressed(input)
assert(submitted=="Roan Oak" and widget.label:GetText()=="Reused caption")
""")
