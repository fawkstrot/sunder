"""Complete, visible Guild visits only. No activity history or private fields."""
from work.guild_fixture import lua, root

lua.execute("""
function RegionalUniqueNamesEnabled()return true end
Core.RegisterFeature=Core.RegisterFeature or function()end
""")
for module in ("Whitelist.lua", "Modules/GuildVisits.lua"):
    lua.execute((root / module).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)

lua.execute("""
local char=Core.db.char
local function scan()
 G:RefreshRoster()
 drain()
end
local function visit()
 G:ShowGuildInfo()
 G.infoTab="activity"
 local changes=G:ObserveGuildVisit()
 assert(changes==G:ObserveGuildVisit(),"layout rebuilt changes")
 return changes
end
roster[4][4]=19
roster[5][4]=29
scan()
assert(not char.guildVisit,"hidden visit")
assert(not G:HasGuildChanges() and not char.guildVisit)
G:ShowGuildInfo()
assert(#G:ObserveGuildVisit()==0 and not char.guildVisit,"Overview consumed baseline")
assert(#visit()==0,"first visit must be quiet")
G:CloseGuildInfo()
local saved=clone(char.guildVisit)
assert(saved.count==5 and saved.guild==G.currentGuild)
for key in pairs(saved)do assert(key=="guild" or key=="members" or key=="count")end
for key,entry in pairs(saved.members)do
 assert(type(key)=="string" and #entry==3)
 for i in pairs(entry)do assert(i==1 or i==2 or i==3)end
end
assert(saved.members["offline leader"][1]==19)
char.guildVisit=saved
roster[4][4]=32
roster[5][1]="Cara Rune-Forever"
roster[5][2],roster[5][3],roster[5][4]="Officer",1,30
roster[6]={"Cara Rune-Other","Member",9,60,"Mage","","","",false}
scan()
assert(G:HasGuildChanges() and G:HasGuildChanges() and char.guildVisit==saved)
G:ShowGuildInfo()
assert(#G:ObserveGuildVisit()==0 and G:HasGuildChanges() and char.guildVisit==saved)
G.infoTab="activity"
G.infoDrawer:Hide()
assert(#G:ObserveGuildVisit()==0 and G:HasGuildChanges() and char.guildVisit==saved)
G.infoDrawer:Show()
G.room.minimized=true
assert(#G:ObserveGuildVisit()==0 and G:HasGuildChanges() and char.guildVisit==saved)
G.room.minimized=false
local complete=G.completeRoster
G.completeRoster=nil
assert(#G:ObserveGuildVisit()==0 and G:HasGuildChanges() and char.guildVisit==saved)
G.completeRoster=complete
local rows=visit()
assert(not G:HasGuildChanges())
assert(#rows==3,"missing changes or alias counted twice")
local labels={}
for _,row in ipairs(rows)do
 assert(G.memberByName[row.person.key]==row.person)
 labels[row.person.name]=row.label
end
assert(labels["Cara Rune-Other"]=="New member")
assert(labels["Offline Leader"]=="Reached level 30")
assert(labels["Cara Rune-Forever"]=="Promoted · Reached level 30",labels["Cara Rune-Forever"])
local baseline=char.guildVisit
G:ShowMemberCard(rows[1].person)
assert(G.infoMode=="member")
roster[4][4]=40
scan()
assert(G:HasGuildChanges() and #G:ObserveGuildVisit()==0)
G:ReturnToMembers()
assert(G.infoMode=="guild" and G.infoTab=="activity")
scan()
rows=G:ObserveGuildVisit()
assert(#rows==3 and char.guildVisit==baseline)
for _,row in ipairs(rows)do assert(G.memberByName[row.person.key]==row.person)end
G:CloseGuildInfo()
scan()
assert(G:HasGuildChanges() and #visit()==1 and not G:HasGuildChanges())
G:CloseGuildInfo()
scan()
assert(#visit()==0)
G:CloseGuildInfo()

-- Swapping the rank ladder, demotion, minor gains and departures are quiet.
roster[6]=nil
for i=1,5 do roster[i][3]=1-roster[i][3] end
roster[4][4]=39
scan()
assert(#visit()==0)
G:CloseGuildInfo()
baseline=char.guildVisit
roster[6]=clone(roster[5])
roster[6][1]="Cara Rune"
scan()
assert(#visit()==0 and baseline==char.guildVisit,"duplicate regional alias")
roster[6]=nil
local original=GetGuildRosterInfo
function GetGuildRosterInfo(i)
 local r=roster[i]
 return r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9],r[10],r[11],nil,nil,nil,nil,nil,"Player-duplicate"
end
scan()
assert(#G:ObserveGuildVisit()==0 and baseline==char.guildVisit,"duplicate guid")
GetGuildRosterInfo=original
local access=canaccessvalue
canaccessvalue=function(v)return v~="Officer" end
scan()
assert(not G.completeRoster and #G:ObserveGuildVisit()==0 and char.guildVisit==baseline)
canaccessvalue=access
for i=6,1100 do roster[i]=clone(roster[1]) end
G:RefreshRoster()
assert(not G.completeRoster and #G:ObserveGuildVisit()==0)
G:ScheduleRoster(false)
drain()
assert(not G.completeRoster and char.guildVisit==baseline,"partial scan became baseline")
G:CloseGuildInfo()
for i=6,1100 do roster[i]=nil end
baseline.members["anne vale"]=false
scan()
assert(#visit()==0 and char.guildVisit~=baseline,"bad save should reset quietly")
G:CloseGuildInfo()
local old=currentGuildName
G:OnEnable();drain()
currentGuildName="Other Guild"
scan()
assert(#visit()==0 and not char.guildVisit,"previous roster saved against replacement guild")
G:CloseGuildInfo()
currentGuildName=old
roster[5][4]=50
G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE");drain()
scan()
assert(#visit()==0,"guild change reused prior history")
G:CloseGuildInfo()
char.guildVisit=nil
scan()
assert(#visit()==0,"missing character snapshot")

G:CloseGuildInfo()
-- A complete large roster, then repeated layouts and a replacement member.
local function name(i)
 return "Tara "..string.char(65+math.floor(i/676),65+math.floor(i/26)%26,65+i%26)
end
for i=6,1100 do
 roster[i]=clone(roster[1])
 roster[i][1]=name(i)
end
scan()
local many=visit()
assert(#many==1095)
local identity=Core.Whitelist.Identity
Core.Whitelist.Identity=function()error("layout scanned roster")end
for i=1,20 do assert(G:ObserveGuildVisit()==many and not G:HasGuildChanges())end
Core.Whitelist.Identity=identity
local savedLarge=char.guildVisit
roster[1100]=nil
scan()
assert(#G:ObserveGuildVisit()==1094 and char.guildVisit==savedLarge)
G:CloseGuildInfo()
-- Don't reinterpret the existing members of a renamed rank as promotions.
roster[1][2],roster[1][3]="New officer",0
roster[2][2]="New officer"
roster[3][2]="New officer"
roster[5][2]="New officer"
scan()
assert(#visit()==0)
G:CloseGuildInfo()
local prior=char.guildVisit
G:EndGuildVisit(false)
G:RefreshRoster()
assert(not G.completeRoster)
roster[10][4]=0
G:ScheduleRoster(false)
drain()
assert(#visit()==0 and char.guildVisit==prior)
""")


lua.execute("""
G:CloseGuildInfo()
for i=11,#roster do roster[i]=nil end
local function update()
 G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE")
 drain()
end
roster[10][4]=60
-- New milestones while reading a card must not rewrite the held visit.
-- An explicit click on its lit tab should reach the next visit directly.
local oldLevel=roster[2][4]
roster[2][4]=19
update()
G:SelectGuildTab("activity")
G:SelectGuildTab("overview")
roster[2][4]=20
update()
local activity=G.guildTabs.activity
assert(activity.dot:IsShown())
local function selectActivity()activity:GetScript("OnClick")(activity,"LeftButton")end
selectActivity()
assert(not activity.dot:IsShown() and G.guildVisit.rows[1].label=="Reached level 20")
G:ShowMemberCard(G.guildVisit.rows[1].person)
roster[2][4]=30
update()
assert(G.infoMode=="member" and activity.dot:IsShown())
G:ReturnToMembers()
assert(G.guildVisit.rows[1].label=="Reached level 20" and activity.dot:IsShown())
selectActivity()
assert(not activity.dot:IsShown() and G.guildVisit.rows[1].label=="Reached level 30","lit Activity tab ignored a fresh visit")
local held=G.guildVisit
selectActivity()
assert(G.guildVisit==held,"quiet Activity re-click consumed the held changes")
G:ShowMemberCard(G.guildVisit.rows[1].person)
roster[2][4]=40
update()
selectActivity()
assert(not activity.dot:IsShown() and G.guildVisit.rows[1].label=="Reached level 40","card intercepted the lit Activity tab")
G:CloseGuildInfo()
roster[2][4]=oldLevel
update();G:ShowGuildInfo();G.infoTab="activity";G:ObserveGuildVisit()
local char=Core.db.char
local baseline=assert(char.guildVisit)
local guild=currentGuildName
local person=G.members[1]
local access=canaccessvalue
canaccessvalue=function(v)return v~=guild end
update()
assert(char.guildVisit==baseline,"unreadable guild erased saved visit")
assert(not G:IsCurrentMember(person) and not G.completeRoster and not G.infoMode)
canaccessvalue=access
currentGuildName=nil;update()
assert(char.guildVisit==baseline,"startup without identity erased saved visit")
currentGuildName=guild;update()
assert(char.guildVisit==baseline,"matching identity erased saved visit")
local secret=issecretvalue
for _,value in ipairs({roster[1][2],60,guild,"Forever"})do
 issecretvalue=function(v)return v==value end
 update();G:ShowGuildInfo();G.infoTab="activity";G:ObserveGuildVisit()
 assert(not G.completeRoster and char.guildVisit==baseline,"secret data became a baseline")
 G:CloseGuildInfo()
 issecretvalue=secret
 update()
end
-- Even a previously complete table cannot supply secret fields at capture time.
for _,value in ipairs({roster[1][1],roster[1][2],60})do
 issecretvalue=function(v)return v==value end
 G:ShowGuildInfo();G.infoTab="activity";G:ObserveGuildVisit()
 assert(char.guildVisit==baseline,"secret cached field persisted")
 G:CloseGuildInfo()
 issecretvalue=secret
end
currentGuildName=nil
IsInGuild=function()return false end
update()
assert(not char.guildVisit,"confirmed departure kept baseline")
-- Forever can return a readable empty realm. Keep the historical trailing @.
currentGuildName=guild
function IsInGuild()return true end
function GetRealmName()return "" end
roster[2][4]=19
update()
assert(G.completeRoster and G.currentGuild==guild.."@","regional guild roster missing")
assert(G:Open(),"could not reopen the parked room after rejoining")
drain()
G:SelectGuildTab("activity")
local regional=assert(char.guildVisit,"regional visit missing")
assert(regional.guild==guild.."@" and regional.count==10 and #G.guildVisit.rows==0)
G:CloseGuildInfo()
roster[2][4]=20
update()
assert(G:HasGuildChanges() and char.guildVisit==regional)
G:ShowGuildInfo()
G.infoTab="activity"
currentGuildName="Other Guild"
assert(#G:ObserveGuildVisit()==0 and char.guildVisit==regional,"stale regional roster consumed")
currentGuildName=guild
local changes=G:ObserveGuildVisit()
assert(#changes==1 and changes[1].label=="Reached level 20" and not G:HasGuildChanges())
-- Even if the guild name lingers, a confirmed leave ends the regional visit.
IsInGuild=function()return false end
update()
assert(not char.guildVisit and not G:IsReceiveRoomOpen(),"regional membership survived departure")
""")
