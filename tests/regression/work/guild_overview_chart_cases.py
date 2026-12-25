"""Drive the Overview using the same buttons as a player at two window sizes."""


def run(lua):
    lua.execute("""
local profile=Core.db.profile
profile.messageFontSize,profile.memberListFontSize,profile.windowTitleFontSize=13,13,13
local cap=60
function UnitLevel()return 54 end
function GetMaxPlayerLevel()return cap end
function GetGuildRosterMOTD()return "Raid at seven" end
local originalClass=CLASS_ICON_TCOORDS
local methods=getmetatable(UIParent).__index
function methods:SetTexCoord(...)self.coords={...}end
CLASS_ICON_TCOORDS={MAGE={0,.25,0,.25},WARRIOR={.25,.5,0,.25}}
roster[1][4],roster[2][4],roster[3][4],roster[4][4],roster[5][4]=60,57,50,42,56
roster[4][2],roster[4][3]="Inactive",7
G:RefreshRoster();drain()
G:ToggleMemberFavorite(G.memberByName["zara ember"])
G:ToggleMemberFavorite(G.memberByName["offline leader"])
G.room.hub:SetSize(490,253)
G:ShowGuildInfo("overview")
local p=G.infoDrawer
assert(p.overviewGroups and p.overviewPanes,"Overview needs both sets of controls")
local group,pane=p.overviewGroups,p.overviewPanes
local function hit(b)
 assert(b and b:IsVisible(),"unreachable control")
 b:GetScript("OnClick")(b,"LeftButton")
end
local function find(kind,key)
 for _,r in ipairs(p.dashboardRows) do
  local s=r.spec
  if r:IsVisible() and s and s.kind==kind and (key==nil or s.entry.key==key)then return r end
 end
end
local function verifyControls()
 for _,b in ipairs({group.class,group.level,group.rank,pane.locations,pane.favorites})do
  local label=b:GetFontString()
  local body={label:GetFont()}
  local before=table.concat(label.textColor,",")
  assert(b:IsVisible() and b:GetWidth()>24 and b:GetHeight()>=20)
  assert(body[2]==Core.Components.WindowManager:WindowTitleSize(),"chart selector changed title size")
  assert(b.normalFont=="windowTitleFont:"..body[2] and b.highlightFont==b.normalFont and b.disabledFont==b.normalFont,
    "native button would reapply a different font during hover")
  assert(label:GetWidth()<=b:GetWidth() and label:GetWidth()>0,"selector lost its measured width")
  b:GetScript("OnEnter")(b)
  assert(table.concat(label.textColor,",")~=before,"selector lacked hover feedback")
  b:GetScript("OnMouseDown")(b,"LeftButton")
  b:GetScript("OnMouseUp")(b,"LeftButton")
  b:GetScript("OnLeave")(b)
  assert(table.concat(label.textColor,",")==before and table.concat(body,",")==table.concat({label:GetFont()},","),"selector font changed or hover stuck")
 end
end
profile.windowTitleFontSize=18
G.room:LayoutHub()
verifyControls()
profile.windowTitleFontSize=13
G.room:LayoutHub()
verifyControls()
assert(group.class.selected and pane.locations.selected)
-- Extreme widths can shorten a button's font string. Repeated layout
-- must still supply its complete name to the native hover hint.
local button=pane.favorites
local nativeText=button.GetText
button.GetText=function(b)return b:GetFontString():GetText()end
local paneSpec=p.chartLayout.locationsHeader
local paneWidth=paneSpec.width
paneSpec.width=116
G:PresentGuildCharts(p);G:PresentGuildCharts(p)
assert(button.tip=="Favorites (1)" and button:GetText()~=button.tip,"selector hint lost its full text")
paneSpec.width=paneWidth
G:PresentGuildCharts(p)
assert(not button.tip and button:GetText()=="Favorites (1)","truncated label was reused on a wider screen")
button.GetText=nativeText
assert(pane.favorites:GetText()=="Favorites (1)","only online favorites count")
local mage=find("group","MAGE")
local city=find("zone","City")
assert(city.spec.x>mage.spec.x+mage.spec.width and mage.spec.top==city.spec.top,"common short layout lost side-by-side charts")
local reads=rosterReads
hit(group.level)
assert(G.infoGrouping=="level" and not G.infoLevel and not G.infoGroup and group.level.selected)
assert(find("group","50–59").spec.count=="3 / 3")
assert(find("group","40–49").spec.count=="0 / 1")
hit(find("group","40–49"))
assert(G.infoTab=="members" and G.infoResultCount==1 and G.infoDashboardSpecs[1].person.name=="Offline Leader")
assert(not group.rank:IsVisible() and not pane.locations:IsVisible(),"stale chart controls on Members")
hit(G.guildTabs.overview)
hit(find("group","50–59"))
assert(G.infoGroup=="50–59" and find("zone","City").spec.entry.count==1)
hit(group.rank)
assert(not G.infoGroup and find("zone","City").spec.entry.count==2)
hit(find("zone","City"))
assert(find("group",0).spec.count=="1")
hit(group.level)
assert(G.infoZone=="City" and find("group","60").spec.count=="1" and group.level.selected)
hit(find("group","50–59"))
assert(G.infoResultCount==1 and G.infoDashboardSpecs[1].person.name=="Bob Stone")
assert(p.directorySummary:GetText():find("50–59",1,true) and p.directorySummary:GetText():find("City",1,true),"directory lost chart context")
hit(G.guildTabs.overview)
hit(group.rank)
hit(find("group",0))
assert(G.infoGroup==0 and not find("zone","Forest"))
hit(find("zone","City"))
assert(G.infoResultCount==1 and G.infoDashboardSpecs[1].person.name=="Zara Ember")
hit(G.guildTabs.overview)
hit(group.level)
hit(find("group","50–59"))
cap=70;G:RefreshGuildDashboard()
assert(find("group","60–69"),"cap change left stale chart")
assert(rosterReads==reads,"chart selection re-read live roster slots")
hit(group.class)
local compact=find("group","MAGE")
local top,x=compact.spec.top,compact.spec.x
hit(pane.favorites)
assert(p.overviewList:IsVisible() and not find("zone") and pane.favorites.selected)
assert(find("group","MAGE").spec.top==top and find("group","MAGE").spec.x==x)
local first=p.overviewList.rows[1]
assert(first.person.name=="Zara Ember")
hit(first)
assert(G.infoMode=="member" and not p.overviewList:IsVisible() and not group.class:IsVisible())
hit(p.back)
assert(p.overviewList:IsVisible() and first.person.name=="Zara Ember" and pane.favorites.selected)
hit(find("group","MAGE"))
assert(find("zone") and not p.overviewList:IsVisible() and pane.locations.selected,"group selection must reveal matching locations")
hit(find("selection"))
G.room.hub:SetSize(760,462);G.room:LayoutHub()
mage=find("group","MAGE")
local notice=find("motd")
assert(notice.sub:GetText()=="Guild message" and notice.sub:IsVisible())
assert(notice.labels[1].points.TOPLEFT.x>=notice.sub:GetWidth(),"MOTD covered its label")
assert(mage.classIcon and mage.classIcon:IsVisible() and mage.classIcon.coords[2]==.25 and mage.track:IsShown(),"wide class icon missing")
verifyControls()
local prior=mage
prior:GetScript("OnMouseDown")(prior,"LeftButton")
hit(group.rank)
assert(not prior.classIcon:IsVisible(),"class icon leaked into ranks")
prior:GetScript("OnClick")(prior)
assert(not G.infoGroup and G.infoTab=="overview","stale chart click changed the selection")
hit(pane.favorites)
W:SetPersonFavorite("zara ember","Zara Ember",false)
G:RefreshGuildDashboard()
assert(pane.favorites:GetText()=="Favorites (0)" and not first:IsVisible(),"unstar left an Online favorite")
-- A card may stay open across a roster refresh. Keep the clicked
-- favorite in the same slot even when another name sorts in above it.
G:DismissGuildInfo(true)
roster={}
Core.db.char.whisperFavorites={}
for n=1,10 do
 local name="Alva "..(100+n)
 roster[n]={name,"Member",1,60,"Mage","Ironforge","","",n~=5,0,"MAGE"}
 Core.db.char.whisperFavorites[name:lower()]=name
end
cap=60
roster[1][2]="Scout | Pathfinder"
G:RefreshRoster();drain()
G.room.hub:SetSize(490,253);G:ShowGuildInfo("overview")
hit(group.rank)
hit(find("group",1))
assert(find("selection").labels[1]:GetText()=="Scout || Pathfinder","selection escaped its label twice")
hit(find("selection"))
hit(group.level)
hit(find("group","60"));hit(find("group","60"))
assert(G.infoTab=="members" and G.infoResultCount==9)
cap=70;G:RefreshGuildDashboard()
assert(G.infoResultCount==9 and p.directorySummary:GetText():find("60",1,true),"Level filter drifted after a cap change")
hit(p.clearFilter)
assert(G.infoResultCount==10 and not G.infoGroup)
hit(G.guildTabs.overview)
hit(group.class);hit(pane.favorites)
local list=p.overviewList
local wheel=list:GetScript("OnMouseWheel")
wheel(list,-1);wheel(list,-1)
assert(list.page==3 and list.offset==2,"need a partial page for card return")
local target=list.rows[3].person
assert(target.name=="Alva 106")
assert(list.rows[3].detail:GetText():find("Ironforge",1,true) and not list.rows[3].detail:GetText():find("Mage"),"use a consistent level and location in compact lists")
hit(list.rows[3])
roster[5][9]=true
G:RefreshRoster();drain()
hit(p.back)
assert(list.rows[3].person.name==target.name,"Back lost clicked favorite on roster refresh")
hit(list.rows[3])
roster[6][9]=false
G:RefreshRoster();drain()
hit(p.back)
assert(list.rows[3].person.name~=target.name and list.rows[3].person.online,"Back used an offline member")
hit(list.rows[2])
table.remove(roster,list.rows[2].person.rosterIndex)
G:RefreshRoster();drain()
hit(p.back)
assert(G.infoTab=="overview" and list:IsVisible() and #list.people==8)
-- Below the two-column minimum the shared viewport must own the
-- entire list. A second one-row scroll rail would trap the wheel.
profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize=18,18,18
G.room.hub:SetSize(348,253);G.room:LayoutHub()
assert(not p.chartLayout.split)
local section=p.chartLayout.list
assert(section and section.height>=#list.people*43 and not list.scrollRail:IsShown(),"stacked favorites still have their own scroll rail")
local y=section.top+section.stride*3
p.scroll:SetVerticalScroll(y);G:RenderGuildDashboardRows()
local viewed=list.rows[1].person
assert(viewed==section.people[4] and #list.rows<#list.people,"stacked list did not recycle at the viewport")
hit(list.rows[1])
hit(p.back)
G:RenderGuildDashboardRows()
assert(list.rows[1].person.key==viewed.key and math.abs(p.scroll:GetVerticalScroll()-y)<1,"stacked list lost return position")
-- A long description allows a stale scroll offset to move the whole
-- favorites panel off screen after a width change on a card.
profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize=13,13,13
local description=string.rep("A long public description. ",32)
function GetGuildInfoText()return description end
if C_GuildInfo then C_GuildInfo.GetInfoText=GetGuildInfoText end
G.room.hub:SetSize(348,253);G.room:LayoutHub()
assert(list.flow)
local sect=p.chartLayout.list
p.scroll:SetVerticalScroll(sect.top+sect.stride*3);G:RenderGuildDashboardRows()
local key=list.rows[1].person.key
hit(list.rows[1])
G.room.hub:SetSize(490,253);G.room:LayoutHub()
hit(p.back);G:RenderGuildDashboardRows()
assert(not list.flow and list.rows[1].person.key==key)
assert(p.scroll:GetVerticalScroll()<=list.top and list.top+list.stride<=p.scroll:GetVerticalScroll()+p.scroll:GetHeight(),"Back skipped the clicked favorite after widening the card")
-- Keep an outer scroll that already leaves the same target visible.
p.scroll:SetVerticalScroll(22);G:RenderGuildDashboardRows()
hit(list.rows[2]);hit(p.back);G:RenderGuildDashboardRows()
assert(p.scroll:GetVerticalScroll()==22,"Back reset the outer split viewport")
-- The reverse transition must bound the offset of a low split row.
G.room.hub:SetSize(760,462);G.room:LayoutHub()
p.scroll:SetVerticalScroll(0);G:RenderGuildDashboardRows()
local lastSlot=list.rows[list.page]
local wanted=lastSlot.person.key
hit(lastSlot)
G.room.hub:SetSize(348,253);G.room:LayoutHub()
hit(p.back);G:RenderGuildDashboardRows()
local function onScreen(target)
 for _,r in ipairs(list.rows)do
  if r.person and r.person.key==target and r:IsVisible() then
   local y=r.favoriteTop-p.scroll:GetVerticalScroll()
   return y>=-0.5 and y+list.stride<=p.scroll:GetHeight()+0.5
  end
 end
end
assert(list.flow and onScreen(wanted),"Back hid a low favorite after narrowing the card")
-- A disappearing last member must leave the nearest online favorite
-- visible, even if a long guild description follows the list.
sect=p.chartLayout.list
p.scroll:SetVerticalScroll(sect.top+(#list.people-1)*list.stride)
G:RenderGuildDashboardRows()
local gone=list.rows[1].person
local neighbor=list.people[#list.people-1].key
assert(gone==list.people[#list.people])
hit(list.rows[1])
roster[gone.rosterIndex][9]=false
G:RefreshRoster();drain()
hit(p.back);G:RenderGuildDashboardRows()
assert(onScreen(neighbor),"Back scrolled beyond the last remaining favorite")
-- The empty caption should also stay in view when nobody is left.
local last=list.rows[1].person
assert(last and last.key==neighbor)
hit(list.rows[1])
for _,member in ipairs(roster)do member[9]=false end
G:RefreshRoster();drain()
hit(p.back);G:RenderGuildDashboardRows()
assert(list.empty:IsVisible() and p.scroll:GetVerticalScroll()<=list.top,"empty caption fell above the viewport")
for _,member in ipairs(roster)do member[9]=true end
G:RefreshRoster();drain()
G.room.hub:SetSize(490,253);G.room:LayoutHub()
p.scroll:SetVerticalScroll(0);G:RenderGuildDashboardRows()
assert(list.scrollRail:IsShown() and p.chartLayout.split,"two-column list did not recover its own wheel")
local held=find("group","MAGE")
held:GetScript("OnMouseDown")(held,"LeftButton")
G:DismissGuildInfo(true)
assert(not p.summary.roster and not p.summary.guild and not p.chartLayout and not list.people,"new guild inherited the previous roster")
assert(not held.spec and type(held.pressedSpec)~="table" and not G.infoVisitRows,"old row retained a guild entry")
assert(not G.infoGrouping and not G.infoOverviewPane and not G.infoGroup and not G.infoZone)
CLASS_ICON_TCOORDS=originalClass
""")
