"""Measure sidebar search independently of the cost of a roster update."""


def check_roster_costs(lua):
    lua.execute("""
G:Open();G:SetRosterShown(true);drain()
local members={}
for i=1,1000 do
  local name=string.format("Person %04d",i)
  members[i]={name=name,key=name:lower(),rank="Recruit",rankIndex=i%5,class="Mage",
    zone=i==1 and "Forest" or "City",note="Public [note]",guildKey=G.currentGuild,online=true}
end
local profile=Core.db.profile.guildChat
profile.sort="rank";profile.offline=false;profile.publicNotes=true
G.members=members;G.query="";G.rosterFilter="all"
local previous=useGuildRosterFixture(members)
G:FilterRoster(false)
assert(G.panel:IsVisible() and not G.compact)
local index=G.memberByName
local zones,stars,pins,renders,refreshes,sorts=0,0,0,0,0,0
local zone,star,pin,render,refresh,sort=GetRealZoneText,G.IsMemberFavorite,G.IsMemberPinned,G.RenderRoster,W.QueuePersonRefresh,table.sort
local here="Forest"
GetRealZoneText=function()zones=zones+1;return here end
function G:IsMemberFavorite(member)stars=stars+1;return star(self,member)end
function G:IsMemberPinned(member)pins=pins+1;return pin(self,member)end
function G:RenderRoster()renders=renders+1;return render(self)end
function W:QueuePersonRefresh()refreshes=refreshes+1 end
table.sort=function(list,...)if #list>=1000 then sorts=sorts+1 end;return sort(list,...)end
local reads=rosterReads
G.query="P";G:FilterRoster()
assert(rosterReads==reads,"ordinary search read the native roster")
local stats=string.format("zones=%d stars=%d pins=%d renders=%d refreshes=%d sorts=%d sameIndex=%s",
  zones,stars,pins,renders,refreshes,sorts,tostring(index==G.memberByName))
assert(#G.filtered==1000 and zones==0 and stars<100 and pins<100 and renders==1 and
  refreshes==0 and sorts==0 and index==G.memberByName,stats)
G.IsMemberFavorite,G.IsMemberPinned,G.RenderRoster,W.QueuePersonRefresh,table.sort=star,pin,render,refresh,sort
G.query="";G:SetRosterFilter("zone")
assert(zones==1 and #G.filtered==1 and G.filtered[1]==members[1])
here="City";G:FilterRoster()
assert(zones==2 and #G.filtered==999)
GetRealZoneText=zone
G:SetRosterFilter("all")
assert(G.filtered[1]==members[5])
profile.sort="name";G:FilterRoster()
assert(G.filtered[1]==members[1])
G:ToggleMemberPin(members[2]);assert(G.filtered[1]==members[2])
W:SetPersonFavorite(members[3].key,members[3].name,true)
assert(G.filtered[1]==members[3])
G:SetRosterFilter("favorites");assert(#G.filtered==1)
W:SetPersonFavorite(members[3].key,members[3].name,false)
assert(#G.filtered==0)
G:ToggleMemberPin(members[2]);G:SetRosterFilter("all")
for _,query in ipairs({"MAGE","recruit","[note]"})do
  G.query=query;G:FilterRoster();assert(#G.filtered==1000,query)
end
profile.publicNotes=false;G:FilterRoster();assert(#G.filtered==0)
G.query="forest";G:FilterRoster();assert(#G.filtered==1)
local guild=G.currentGuild
G:ToggleMemberPin(members[2]);assert(G.filtered[1]==members[1])
G.query="";G:FilterRoster();assert(G.filtered[1]==members[2])
G.currentGuild=guild.."-OtherRealm";G:FilterRoster()
assert(G.filtered[1]==members[1] and G.rosterOrder.guild==G.currentGuild)
G.currentGuild=guild;G:FilterRoster()
G.scroll:SetVerticalScroll(150);G.panel:Hide()
G.query="forest";G:FilterRoster()
assert(G.scroll:GetVerticalScroll()==150,"hidden search reset sidebar scroll")
G.panel:Show()
G.members={members[2]};G:FilterRoster()
assert(#G.filtered==0 and not G.memberByName[members[1].key])
print("Guild sidebar search (1000 members): "..stats)
roster=previous
""")
