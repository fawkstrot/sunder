"""Exercise a guild change before native membership notifications catch up."""


def check_guild_transition(lua):
    lua.execute("""
if not G.events then G:OnEnable() end
local originalRoster=roster
roster={{"Previous Member","Member",1,60,"Mage","City","Public note","",true,0,"MAGE"}}
G:Open();drain()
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
gp.remember=oldRemember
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
