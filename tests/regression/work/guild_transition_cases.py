"""Exercise a guild change before native membership notifications catch up."""


def check_guild_transition(lua):
    lua.execute("""
if not G.events then G:OnEnable() end
local originalRoster=roster
roster={{"Previous Member","Member",1,60,"Mage","City","Public note","",true,0,"MAGE"}}
G:Open();drain()
do
 local saved,frame=Core.db.char.guildChat,G.frame
 local info=FCF_GetChatWindowInfo
 local guild,joined,combat,opens=currentGuildName,IsInGuild,InCombatLockdown,openCalls
 local event=G.events:GetScript("OnEvent")
 G:CloseRoom()
 assert(saved.open==false and saved.frameID==frame:GetID())
 FCF_GetChatWindowInfo=function(id)if id==saved.frameID then return "Guild Chat" end end
 saved.open=nil
 G:RestoreWindow();drain()
 assert(not G:IsReceiveRoomOpen() and openCalls==opens,"cold Guild auto-opened")
 saved.open=false
 InCombatLockdown=function()return true end
 G:RestoreWindow()
 G:OnDisable()
 InCombatLockdown=combat
 event(nil,"PLAYER_REGEN_ENABLED");drain()
 assert(not G:IsReceiveRoomOpen(),"stale combat restore reopened a disabled room")
 local subscribe,onConfig=Core.Subscribe,nil
 function Core:Subscribe(key,fn,...)
   if key==Constants.EVENTS.UPDATE_CONFIG then onConfig=fn end
   return subscribe(self,key,fn,...)
 end
 G:OnEnable();event=G.events:GetScript("OnEvent")
 Core.Subscribe=subscribe
 currentGuildName=nil;IsInGuild=function()return true end
 G:RestoreWindow();drain()
 assert(not G:IsReceiveRoomOpen(),"unknown guild activated a closed slot")
 currentGuildName=guild;InCombatLockdown=function()return true end
 event(nil,"PLAYER_GUILD_UPDATE","player")
 assert(not G:IsReceiveRoomOpen(),"combat exposed a floating Guild room")
 InCombatLockdown=combat
 event(nil,"PLAYER_REGEN_ENABLED");drain()
 assert(G:IsReceiveRoomOpen() and G.room.tabMinimized and not G.room.hub:IsShown(),
   "saved closed Guild did not return to General after membership and combat resolved")
 assert(saved.open and saved.tabMinimized and G.frame==frame and openCalls==opens)
 currentGuildName=nil;IsInGuild=function()return false end
 event(nil,"PLAYER_GUILD_UPDATE","player");drain()
 assert(not G:IsReceiveRoomOpen(),"leaving kept a live Guild tab")
 currentGuildName=guild;IsInGuild=joined
 event(nil,"GUILD_ROSTER_UPDATE");drain()
 assert(G.room.tabMinimized and not G.room.hub:IsShown(),"rejoining did not restore Guild in General")
 -- Changing a profile bypasses the individual option setter.
 Core.Components.WindowManager:SetTabMinimized(G.room,false)
 G:Open();drain()
 assert(G.room.hub:IsShown())
 gp.enabled=false;onConfig("font");drain()
 assert(not G.room.hub:IsShown() and not G.room.tabMinimized and not G:IsReceiveRoomOpen(),
   "switching to a disabled profile left Guild onscreen")
 gp.enabled=true;onConfig("font");drain()
 assert(G:IsReceiveRoomOpen() and G.room.tabMinimized and not G.room.hub:IsShown(),
   "switching back did not restore the permanent Guild tab")
 local history,wasRemembered=Core.db.char.guildRoomHistory,gp.remember
 gp.remember=true
 for _,pause in ipairs({"profile","membership"})do
   G.frame.history={}
   for i=1,36 do G.frame.history[i]={text="recall "..i,typeID=40} end
   G:SaveHistory()
   G.frame:Clear();G.restoredFrame=nil;G:RestoreHistory()
   assert(G.restoringHistory and G.frame:GetNumMessages()==12)
   if pause=="profile" then
     gp.enabled=false;onConfig("font");drain()
     gp.enabled=true;onConfig("font");drain()
   else
     currentGuildName=nil;IsInGuild=function()return true end
     event(nil,"GUILD_ROSTER_UPDATE");drain()
     currentGuildName=guild;IsInGuild=joined
     event(nil,"GUILD_ROSTER_UPDATE");drain()
   end
   G:SaveHistory()
   local recall=Core.db.char.guildRoomHistory.lines
   assert(#recall==36 and G.frame:GetNumMessages()==36 and not G.restoringHistory,pause.." interrupted guild recall")
   for i=1,36 do assert(recall[i][1]=="recall "..i,pause.." duplicated or reordered recalled lines")end
 end
 gp.remember,Core.db.char.guildRoomHistory=wasRemembered,history
 FCF_GetChatWindowInfo=info
 Core.Components.WindowManager:SetTabMinimized(G.room,false)
 G:Open();drain()
end
local originalGuild,originalHistory=currentGuildName,Core.db.char.guildRoomHistory
local oldRoster=GetGuildRosterInfo
local oldRemember=gp.remember
gp.remember=true
G:RefreshRoster();drain()
local old=assert(G.members[1])
G:ShowGuildInfo();G:OpenGuildDirectory(nil,nil,"all")
G:ShowMemberCard(old)
G.frame.history={}
for i=1,20 do G.frame.history[i]={text="previous guild only "..i,typeID=40} end
G:SaveHistory()
G.frame:Clear();G.restoredFrame=nil;G:RestoreHistory()
assert(G.restoringHistory and G.frame:GetNumMessages()>0,"missing in-flight guild recall")
currentGuildName="Next Guild"
assert(not G:IsCurrentMember(old),"previous guild card still actionable before native notification")
local party,group,invites=C_PartyInfo,IsInGroup,0
C_PartyInfo={InviteUnit=function()invites=invites+1 end};IsInGroup=function()return false end
G.infoDrawer.invite:GetScript("OnClick")(G.infoDrawer.invite)
G.infoDrawer.favorite:GetScript("OnClick")(G.infoDrawer.favorite)
C_PartyInfo,IsInGroup=party,group
assert(invites==0 and not W:IsPersonFavorite(old.key),"retired card invited or starred a previous guild member")
G:Open()
assert(G.frame:GetNumMessages()==0,"early Open exposed the previous guild's transcript")
assert(not G.infoMode and not G.infoMember and not G.memberByName[old.key] and #G.members==0)
G.events:GetScript("OnEvent")(nil,"PLAYER_GUILD_UPDATE","player")
drain();G:SaveHistory()
assert(not G.restoringHistory and G.frame:GetNumMessages()==0 and #Core.db.char.guildRoomHistory.lines==0)
G:RefreshRoster();drain()
assert(not G.completeRoster and #G.members==0,"old native roster was relabeled for the new guild")
roster={{"Next Member","Member",1,60,"Mage","City","","",true,0,"MAGE"}}
G.events:GetScript("OnEvent")(nil,"GUILD_ROSTER_UPDATE");drain()
assert(G.completeRoster and G.members[1].name=="Next Member")
assert(not G:IsCurrentMember(old) and G:IsCurrentMember(G.members[1]))
local person=G.members[1]
G:RefreshRoster();drain()
assert(not G:IsCurrentMember(person),"retired native roster entry still actionable")
G:ShowGuildInfo();G:OpenGuildDirectory(nil,nil,"all")
assert(G.infoResultCount>0)
GetGuildRosterInfo=nil
G:RefreshRoster()
assert(G.infoResultCount==0 and #G.members==0,"unavailable roster left old directory results")
GetGuildRosterInfo=oldRoster
G.frame.history={{text="guild before leaving",typeID=40}}
currentGuildName=nil
G:Open(true)
assert(G.frame:GetNumMessages()==0 and not G.infoMode and not G.currentGuild,"leave kept the old guild visible")
currentGuildName=originalGuild
G.events:GetScript("OnEvent")(nil,"PLAYER_GUILD_UPDATE","player")
drain()
assert(not G.completeRoster and #G.members==0,"missing name bypassed the guild change guard")
gp.remember=oldRemember
roster={{"Restored Member","Member",1,60,"Mage","City","","",true,0,"MAGE"}}
G.events:GetScript("OnEvent")(nil,"GUILD_ROSTER_UPDATE");drain()
roster=originalRoster
Core.db.char.guildRoomHistory=originalHistory
""")


def check_roster_actions(lua):
    lua.execute("""
-- Native data can change while a card or context menu remains on screen.
local previous,original=roster,GetGuildRosterInfo
local entry={"Tara Moss","Member",1,60,"Mage","City","","",true,0,"MAGE"}
roster={entry}
G:Open();G:SetRosterShown(true);G:SetRosterFilter("all");G.query="";G:RefreshRoster();drain()
local person=assert(G.rows[1].member)
assert(person.name==entry[1])
local party,group,whisper=C_PartyInfo,IsInGroup,W.OpenSavedFavorite
local getName,canInspect,connected,distance,inspect=GetUnitName,CanInspect,UnitIsConnected,CheckInteractDistance,InspectUnit
local actions,hits={},{}
local function record(key)hits[key]=(hits[key] or 0)+1 end
C_PartyInfo={InviteUnit=function(name)assert(name==entry[1]);record("invite")end}
W.OpenSavedFavorite=function(_,contact)assert(contact.target==entry[1]);record("whisper")end
IsInGroup=function()return false end
GetUnitName=function(unit)if unit=="target" then return entry[1] end end
CanInspect=function()return true end;UnitIsConnected=CanInspect;CheckInteractDistance=CanInspect
InspectUnit=function(unit)assert(unit=="target");record("inspect")end
local menu=MenuUtil
MenuUtil={CreateContextMenu=function(owner,build)
  build(owner,{CreateTitle=function()end,CreateButton=function(_,title,action)actions[title]=action end})
end}
G.rows[1]:GetScript("OnClick")(G.rows[1],"RightButton")
MenuUtil=menu
G:ShowGuildInfo();G:OpenGuildDirectory(nil,nil,"all");G:ShowMemberCard(person)
local function attempt()
  G.infoDrawer.invite:GetScript("OnClick")(G.infoDrawer.invite)
  actions["Open whisper"]()
  actions.Inspect()
end
local function expect(count,reason)
  for _,key in ipairs({"invite","whisper","inspect"})do
    assert(hits[key]==count,reason.." ("..key..")")
  end
end
local before=rosterReads
attempt();expect(1,"current Online member should be actionable")
assert(rosterReads-before==3,"expected one slot check each for Invite, Whisper and Inspect")
roster={}
G.events:GetScript("OnEvent")(nil,"GUILD_ROSTER_UPDATE")
assert(G.rosterDirty,"missing pending update")
attempt();expect(1,"stale action during roster delay")
G.infoDrawer.favorite:GetScript("OnClick")(G.infoDrawer.favorite)
G:ToggleMemberPin(person)
assert(not G:IsMemberPinned(person) and not W:IsPersonFavorite(person.key))
roster[1]=entry;entry[9]=false
attempt();expect(1,"now Offline member")
entry[9]=true
GetGuildRosterInfo=function()return "Tara Moss-OtherRealm",nil,nil,nil,nil,nil,nil,nil,true end
attempt();expect(1,"wrong realm")
GetGuildRosterInfo=function()return "|Kprivate|k",nil,nil,nil,nil,nil,nil,nil,true end
attempt();expect(1,"unreadable identity")
local access=canaccessvalue
local hidden={}
canaccessvalue=function(value)return value~=hidden and (not access or access(value)) end
GetGuildRosterInfo=function()return hidden,nil,nil,nil,nil,nil,nil,nil,true end
attempt();expect(1,"restricted identity")
GetGuildRosterInfo=function()return entry[1],nil,nil,nil,nil,nil,nil,nil,hidden end
attempt();expect(1,"restricted presence")
canaccessvalue=access
GetGuildRosterInfo=nil
attempt();expect(1,"missing roster API")
GetGuildRosterInfo=original
attempt();expect(2,"unchanged slot during delay")
for i=1,201 do roster[i]={"Replacement "..i,"Member",1,60,"Mage","City","","",true,0,"MAGE"} end
G:RefreshRoster()
assert(not G.rosterDirty and G.memberByName[person.key]==person,"expected a chunked scan")
attempt();expect(2,"replaced slot during chunked scan")
drain()
assert(not G:IsCurrentMember(person))
attempt();expect(2,"retired member menu after scan")
roster={entry};G:RefreshRoster();drain()
assert(G:IsCurrentMember(G.members[1]) and not G:IsCurrentMember(person))
actions.Inspect();actions["Open whisper"]()
expect(2,"stale menu reached a new record with the old name")
G.infoDrawer.invite:GetScript("OnClick")(G.infoDrawer.invite)
assert(hits.invite==3,"refreshed card did not resolve the current member")
C_PartyInfo,IsInGroup,W.OpenSavedFavorite=party,group,whisper
GetUnitName,CanInspect,UnitIsConnected,CheckInteractDistance,InspectUnit=getName,canInspect,connected,distance,inspect
roster=previous;G:CloseGuildInfo();G:RefreshRoster();drain()
""")
