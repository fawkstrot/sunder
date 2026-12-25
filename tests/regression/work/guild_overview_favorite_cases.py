"""Guild Overview favorites use a bounded viewport and recheck actions."""


def run(lua):
    lua.execute("""
local profile=Core.db.profile
profile.memberListFontSize,profile.messageFontSize=13,13
G:EnsureGuildInfo()
local p=G.infoDrawer
local people={}
for _,person in ipairs(G.members)do
 if person.online then
  G:ToggleMemberFavorite(person)
  people[#people+1]=person
 end
end
assert(#people==4)
G.infoTab,G.infoMode,G.infoOverviewPane="overview","guild","favorites"
p:Show()
local spec={people=people,x=206,top=20,width=180,height=84}
assert(G.LayoutOverviewFavorites,"Online favorites are missing from Overview")
local reads=rosterReads
G:LayoutOverviewFavorites(p,spec)
local list=p.overviewList
assert(#list.rows==2 and list.scrollRail.maximum==2,"Favorites must use complete pooled rows")
local row=list.rows[1]
local button=row.whisper
assert(row.person==people[1] and button:GetWidth()==24 and button:GetHeight()==24)
local function click(b)b:GetScript("OnClick")(b,"LeftButton")end
local function down(b)b:GetScript("OnMouseDown")(b,"LeftButton")end
local function wheel(delta)list:GetScript("OnMouseWheel")(list,delta)end
local opened={}
function W:OpenSavedFavorite(contact)opened[#opened+1]=contact.target end
down(row);down(button)
wheel(-1)
assert(rosterReads==reads and row.person==people[2] and #list.rows==2,"Scrolling reread the roster or failed to reuse slots")
click(row);click(button)
assert(#opened==0 and G.infoMode=="guild","A stale press targeted the next favorite")
click(button)
assert(#opened==1 and opened[1]==people[2].name and G.infoMode=="guild","Whisper must open only the chosen favorite")
local old=people[2].rosterIndex
roster[old][9]=false
click(button);click(row)
assert(#opened==1 and G.infoMode=="guild","Offline favorite accepted a stale action")
roster[old][9]=true
down(button)
list:Hide()
spec.people={people[1],people[3],people[2],people[4]}
G:LayoutOverviewFavorites(p,spec)
assert(row.person==people[2] and list.rows[2].person==people[4],"Roster refresh lost the current favorite")
click(button)
assert(#opened==1,"Press survived hiding the favorite panel")
combat=true
G:LayoutOverviewFavorites(p,spec)
click(button)
assert(not button:IsEnabled() and #opened==1,"Combat shortcut must be disabled")
combat=false
G:LayoutOverviewFavorites(p,spec)
assert(button:IsEnabled())
-- The shared mutation redraws this slot with the next person. A held
-- press must not move with it. Also check a stale snapshot before redraw.
down(row);down(button)
G:ToggleMemberFavorite(people[2])
click(row);click(button)
assert(#opened==1 and G.infoMode=="guild","Release targeted the newly assigned favorite")
spec.people={people[2]}
G:LayoutOverviewFavorites(p,spec)
assert(row.person==people[2])
click(row);click(button)
assert(#opened==1 and G.infoMode=="guild","Removed favorite remained actionable")
spec.people={}
G:LayoutOverviewFavorites(p,spec)
assert(not row:IsShown() and not row.person and list.empty:IsShown(),"Empty page retained stale favorites")
local wheelScript=p.scroll:GetScript("OnMouseWheel")
local received
p.scroll:SetScript("OnMouseWheel",function(_,delta)received=delta end)
wheel(-1)
assert(received==-1,"Empty list swallowed the Overview wheel")
p.scroll:SetScript("OnMouseWheel",wheelScript)
spec.people={people[1]};spec.width=133
G:LayoutOverviewFavorites(p,spec)
assert(not list.empty:IsShown() and row.person==people[1] and row.name:GetWidth()+24<=spec.width)
assert(row.name:GetStringWidth()<=row.name:GetWidth() and row.detail:GetStringWidth()<=row.detail:GetWidth())
assert(row.description:find(people[1].zone,1,true))
row:GetScript("OnEnter")(row)
assert(GameTooltip:IsShown() and row.detail.sunderIdleColor,"Member context did not appear on hover")
-- A roster refresh replaces the member table even if the hovered
-- guildmate stays in the same slot. Refresh their details under the
-- pointer. A different guid in that slot must clear the hover instead.
local original=people[1]
local function reloadPerson(zone,guid)
 local person={}
 for k,v in pairs(original)do person[k]=v end
 person.zone,person.guid=zone,guid
 G.memberByName[person.key]=person
 spec.people={person}
 G:LayoutOverviewFavorites(p,spec)
end
local added=GameTooltip.AddLine
local tip=""
function GameTooltip:AddLine(line)tip=tip..line end
reloadPerson("New zone",original.guid)
assert(GameTooltip:IsShown() and GameTooltip:IsOwned(row) and row.detail.sunderIdleColor and tip:find("New zone",1,true),"roster refresh dropped the member hover")
row:GetScript("OnLeave")(row)
button:GetScript("OnEnter")(button)
reloadPerson("Second zone",original.guid)
assert(GameTooltip:IsOwned(button) and GameTooltip:IsShown() and button.hovered,"roster refresh dropped the Whisper hover")
reloadPerson("Third zone","Player-99-other")
assert(not GameTooltip:IsShown() and not button.hovered,"new member inherited the old hover")
GameTooltip.AddLine=added
G.memberByName[original.key]=original
spec.people={original}
G:LayoutOverviewFavorites(p,spec)
row:GetScript("OnEnter")(row)
row:GetScript("OnLeave")(row)
assert(not GameTooltip:IsShown() and not row.detail.sunderIdleColor)
-- Keep the action unobstructed when the list reaches the screen edge.
-- Full-width names and details already on screen need no duplicate lines.
local owner,add=GameTooltip.SetOwner,GameTooltip.AddLine
local placement,tipLines
function GameTooltip:SetOwner(control,anchor)
 placement,tipLines=anchor,{}
 owner(self,control,anchor)
end
function GameTooltip:AddLine(label,...)tipLines[#tipLines+1]=label;add(self,label,...)end
spec.width=520
G:LayoutOverviewFavorites(p,spec)
row:GetScript("OnEnter")(row)
assert(placement=="ANCHOR_TOP","a right-anchored tooltip can cover the Whisper action")
assert(#tipLines==1 and tipLines[1]=="View member card","hover duplicated the entire row")
row:GetScript("OnLeave")(row)
spec.width=68
G:LayoutOverviewFavorites(p,spec)
row:GetScript("OnEnter")(row)
assert(#tipLines==3 and tipLines[2]:find(original.name,1,true) and tipLines[3]:find(original.zone,1,true),"shortened name or location is missing on hover")
row:GetScript("OnLeave")(row)
GameTooltip.SetOwner,GameTooltip.AddLine=owner,add
spec.width=133
G:LayoutOverviewFavorites(p,spec)
click(row)
assert(G.infoMode=="member" and G.infoMember==people[1].key and #opened==1,"Name click must open a member card only")
G:ResetOverviewFavorites(p)
assert(not list:IsShown() and not list.people and not row.person and not list.guild,"Guild changed but the favorite list kept roster data")
""")
