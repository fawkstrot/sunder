"""Member card navigation and session-only Guild return notices."""
from work.guild_fixture import lua, root

lua.execute("function RegionalUniqueNamesEnabled()return true end")
lua.execute((root / "Whitelist.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)

lua.execute("""
G:OnEnable();drain()
local notices={}
function G:Report(message)notices[#notices+1]=message end
local function update(event)
 G.events:GetScript("OnEvent")(G.events,event or "GUILD_ROSTER_UPDATE")
 drain()
end
local entry=roster[4]
entry[1]="Offline Leader-Other"
for i=12,16 do entry[i]=0 end
entry[17]="Player-1-CAFE"
G:RefreshRoster();drain()
assert(G.completeRoster==G.members,"complete roster not available to visits")
entry[9]="unknown"
G:ScheduleRoster(false)
assert(not G.completeRoster)
drain();assert(not G.completeRoster,"uncertain presence marked complete")
entry[9]=false
local level=entry[4]
entry[4]=0;G:RefreshRoster();drain();assert(not G.completeRoster)
entry[4]=level
local rank=entry[2];entry[2]="";G:RefreshRoster();drain();assert(not G.completeRoster)
entry[2]=rank;G:RefreshRoster();drain();assert(G.completeRoster==G.members)
local function member()return assert(G.memberByName[entry[1]:lower()])end
assert(not G.guildBook and G.guildTabs.chat:IsVisible() and G.guildTabs.chat.selected)
assert(G.conversationLabel:GetWidth()<=G.conversationLabel:GetStringWidth()+1)
local num=GetNumGuildMembers
GetNumGuildMembers=function()return #roster,0 end
G:RefreshRoster();drain()
assert(not G.completeRoster,"conflicting native online count marked complete")
GetNumGuildMembers=num
G:RefreshRoster();drain()
G:SelectGuildTab("overview")
G:ShowMemberCard(member())
assert(G.directoryAnchor.tab=="overview" and G.guildTabs.overview.selected)
G:ReturnToMembers()
assert(G.infoMode=="guild" and G.infoTab=="overview")
G:SelectGuildTab("activity")
G:ShowMemberCard(member(),{key=member().key,top=92,section="visits"})
assert(G.directoryAnchor.section=="visits" and G.directoryAnchor.offset==92)
local p=G.infoDrawer
assert(p.back:IsShown() and G:GuildInfoFullWidth(),"Activity card lost its origin")
G:SelectGuildTab("activity")
assert(G.infoMode=="guild" and G.infoTab=="activity" and G.guildTabs.activity.selected)
G:OpenGuildDirectory(nil,nil,"all")
G:ShowMemberCard(member())
assert(p.remind and p.remind:IsVisible(),"confirmed offline member needs a reminder")
assert(not p.whisper:IsVisible() and not p.invite:IsVisible())
assert(p.memberRule and p.memberRule:IsShown() and p.remind:GetWidth()<300,"missing identity rule or oversized action")
assert(p.favorite.points.LEFT.relative==p.remind,"favorite overlaps resize area")

assert(not p.body:GetText():find("City",1,true),"stale zone on Offline card")
local function click()p.remind:GetScript("OnClick")(p.remind)end
local start=p.remind:GetText()
p.remind:GetScript("OnMouseDown")(p.remind,"LeftButton")
G:ReturnToMembers();G:ShowMemberCard(member());click()
assert(p.remind:GetText()==start,"previous card armed a return notice")
entry[17]="Player-1-BEEF";click()
entry[17]="Player-1-CAFE";G:RefreshGuildInfo()
assert(p.remind:GetText()==start,"recycled character armed an alert")
local line,addLine=nil,GameTooltip.AddLine
function GameTooltip:AddLine(text)line=text end
p.remind:GetScript("OnEnter")(p.remind)
assert(GameTooltip:IsShown() and line==start)
click();assert(p.remind:GetText()~=start)
assert(GameTooltip:IsShown() and line=="Cancel alert","hovered reminder tooltip missed activation")
click();assert(p.remind:GetText()==start)
assert(GameTooltip:IsShown() and line==start,"hovered reminder tooltip missed cancellation")
p.remind:GetScript("OnLeave")(p.remind)
GameTooltip.AddLine=addLine
entry[9]=true;update();assert(#notices==0 and not p.remind:IsVisible())
entry[9]=false;update();click()
G:ReturnToMembers();assert(G.infoTab=="members" and not p.remind:IsVisible())
G:CloseRoom();drain()
local reads=rosterReads
entry[9]="unknown";update();assert(#notices==0)
assert(rosterReads-reads<=2,"closed room rebuilt the full roster")
local oldAccess=canaccessvalue
local hidden={}
canaccessvalue=function(value)return value~=hidden end
entry[9]=hidden;update();assert(#notices==0)
entry[9]=true;entry[17]=hidden;update();assert(#notices==0)
entry[17]=nil;update();assert(#notices==0)
entry[17]="Player-1-CAFE";canaccessvalue=oldAccess
local secret=issecretvalue
issecretvalue=function(v)return v==entry[17] end
update();assert(#notices==0,"secret GUID armed a return")
issecretvalue=secret
entry[9]=true
GetNumGuildMembers=function()return #roster,0 end
update();assert(#notices==0,"online notice contradicted native zero")
GetNumGuildMembers=num
entry[9]=true;roster[4],roster[1]=roster[1],entry
update();update()
assert(#notices==1 and notices[1]:find(entry[1],1,true),"missed or duplicated closed-room return")
assert(not G.room.hub:IsVisible())
local function arm()
 entry[9]=false;G:Open();drain();G:RefreshRoster();drain()
 G:ShowMemberCard(member());click();assert(p.remind:GetText()~=start)
 G:CloseRoom();drain()
end
arm()
local reads=rosterReads
for n=1,100 do G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE") end
drain();assert(rosterReads-reads==1,"burst scanned the same slot repeatedly")
local get=GetGuildRosterInfo
roster[1],roster[4]=roster[4],entry
GetGuildRosterInfo=function(index)if index~=2 then return get(index) end end
entry[9]=true;update();assert(#notices==1,"unreliable reordered roster")
GetGuildRosterInfo=get;update();assert(#notices==2)
roster[1],roster[4]=entry,roster[1]
arm();entry[17]="Player-1-BEEF";entry[9]=true;update()
entry[17]="Player-1-CAFE";update();assert(#notices==2,"replacement identity")
arm();table.remove(roster,1);update();table.insert(roster,1,entry)
entry[9]=true;update();assert(#notices==2,"confirmed departure retained alert")
arm();currentGuildName="Different Guild";entry[9]=true;update();assert(#notices==2)
arm();gp.enabled=false;update();gp.enabled=true;entry[9]=true;update();assert(#notices==2,"disable retained pending reminder")
-- A reordered hidden roster must yield, and another event must cancel stale chunks.
entry[17]=nil
arm()
for i=#roster+1,225 do roster[i]={"Spare "..string.char(65+math.floor(i/26),65+i%26),"Member",1,60,"Mage","","","",true,0,"MAGE"} end
roster[1],roster[225]=roster[225],entry
entry[9]=true
reads=rosterReads
G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE")
table.remove(timers,1)()
assert(rosterReads-reads==1 and #notices==2,"direct reads overlapped hidden scan")
table.remove(timers,1)()
assert(rosterReads-reads==101 and #notices==2,"closed roster search did not yield")
entry[9]=false;update();assert(#notices==2)
entry[9]=true;update();assert(#notices==3 and notices[3]:find(entry[1],1,true),"exact identity fallback")
entry[17]="Player-1-CAFE";entry[1]="Offline Leader"
arm();entry[1]="Offline Leader-Forever";entry[9]=true;update()
assert(#notices==4,"missed Forever regional alias")
arm();entry[1]="Offline Leader-Other";entry[9]=true;update()
assert(#notices==4,"foreign realm crossed reminder identity")
entry[1]="Offline Leader"
local guild=currentGuildName
local joined=true
function IsInGuild()return joined end
local function interrupt()
 arm()
 -- A pending callback must not compare two nil guild keys and scan.
 G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE")
 local reads=rosterReads
 currentGuildName=nil;entry[9]=true;update();update()
 assert(rosterReads==reads and #notices==4 and not G.returnScan and not G.returnScheduled,"scanned an unknown guild")
end
interrupt();gp.enabled=false;update();gp.enabled=true
currentGuildName=guild;update();assert(#notices==4,"disable during guild lookup retained reminder")
interrupt();joined=false;update()
joined=true;currentGuildName=guild;update();assert(#notices==4,"confirmed leave kept a reminder")
interrupt();currentGuildName="Another Guild";update()
currentGuildName=guild;update();assert(#notices==4,"guild change kept a reminder")
interrupt();currentGuildName=guild;entry[17]="Player-1-BEEF";update()
entry[17]="Player-1-CAFE";update();assert(#notices==4,"resumed without GUID validation")
interrupt();currentGuildName=guild;update();update()
assert(#notices==5,"temporary guild lookup failure lost the one-shot reminder")
arm();update("PLAYER_LOGOUT");entry[9]=true;update();assert(#notices==5)
""")


lua.execute("""
roster={}
for i=1,1100 do
 local suffix=string.char(65+math.floor(i/676),65+math.floor(i/26)%26,65+i%26)
 roster[i]={"Member "..suffix,"Member",1,60,"Mage","","","",false,0,"MAGE"}
end
G:Open();drain();G:RefreshRoster();drain()
for _,person in ipairs(G.members)do G:ToggleGuildReminder(person) end
G:CloseRoom();drain()
local reports=0
function G:Report(message) reports=reports+1 end
local function batch()
 local reads=rosterReads
 table.remove(timers,1)()
 assert(rosterReads-reads<=100,"too many synchronous reminder reads: "..(rosterReads-reads))
end
local function event()
 G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE")
end
event();batch()
local first=table.remove(roster,1);table.insert(roster,first)
for _,row in ipairs(roster)do row[9]=true end
event()
local loops=0
while #timers>0 do batch();loops=loops+1;assert(loops<50,"runaway reminder scan") end
assert(reports==1100 and not G.guildReminders,"missed or stale displaced reminders")
local old=GetGuildRosterMOTD
GetGuildRosterMOTD=function()return "secret title" end
issecretvalue=function(v)return v=="secret title" end
assert(G:GuildAnnouncement()=="","secret announcement read")
GetGuildRosterMOTD=old
GetRealZoneText=function()return "secret title" end
GetZoneText=function()return "City" end
assert(G:CurrentZone()=="","secret zone reached roster filter")
GetRealZoneText=function()return nil end
assert(G:CurrentZone()=="City","lost legacy zone fallback")
GetZoneText=function()return "secret title" end
assert(G:CurrentZone()=="","secret legacy zone reached roster filter")
""")
