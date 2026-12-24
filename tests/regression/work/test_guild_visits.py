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
 local changes=G:ObserveGuildVisit()
 assert(changes==G:ObserveGuildVisit(),"layout rebuilt changes")
 return changes
end
roster[4][4]=19
roster[5][4]=29
scan()
assert(not char.guildVisit,"hidden visit")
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
local rows=visit()
assert(#rows==3,"missing changes or alias counted twice")
local labels={}
for _,row in ipairs(rows)do
 assert(G.memberByName[row.person.key]==row.person)
 labels[row.person.name]=row.label
end
assert(labels["Cara Rune-Other"]=="New member")
assert(labels["Offline Leader"]=="Reached level 30")
assert(labels["Cara Rune-Forever"]:find("Promoted") and labels["Cara Rune-Forever"]:find("30"))
local baseline=char.guildVisit
G:SetGuildDashboardTab("members")
G:SetGuildDashboardTab("overview")
scan()
rows=G:ObserveGuildVisit()
assert(#rows==3 and char.guildVisit==baseline)
for _,row in ipairs(rows)do assert(G.memberByName[row.person.key]==row.person)end
G:CloseGuildInfo()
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
currentGuildName="Other Guild"
scan()
currentGuildName=old
roster[5][4]=50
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
for i=1,20 do assert(G:ObserveGuildVisit()==many)end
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
G:OnEnable();drain()
local function update()
 G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE")
 drain()
end
roster[10][4]=60
update();G:ShowGuildInfo();G:ObserveGuildVisit()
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
 update();G:ShowGuildInfo();G:ObserveGuildVisit()
 assert(not G.completeRoster and char.guildVisit==baseline,"secret data became a baseline")
 G:CloseGuildInfo()
 issecretvalue=secret
 update()
end
-- Even a previously complete table cannot supply secret fields at capture time.
for _,value in ipairs({roster[1][1],roster[1][2],60})do
 issecretvalue=function(v)return v==value end
 G:ShowGuildInfo();G:ObserveGuildVisit()
 assert(char.guildVisit==baseline,"secret cached field persisted")
 G:CloseGuildInfo()
 issecretvalue=secret
end
currentGuildName=nil
IsInGuild=function()return false end
update()
assert(not char.guildVisit,"confirmed departure kept baseline")
""")
