"""Shared design and Guild dashboard regression cases."""

def run(lua):
    lua.execute("""
local wm=Core.Components.WindowManager
local linked=cfg.hubMatchChat
local width,height=G.room.hub:GetWidth(),G.room.hub:GetHeight()
G.room.hub:SetSize(380,height);G:LayoutRoomChrome()
assert(G.room.hub:GetWidth()==380 and G.room.minimumWorkspaceWidth<=380,"Guild title actions imposed an unnecessary 400px minimum")
G.room.hub:SetSize(width,height)
cfg.hubMatchChat=false
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(600,320)
local header=CreateFrame("Frame",nil,root);header:SetHeight(wm:HeaderHeight())
local surface=wm:ApplyNativeSurface(root,header)
assert(surface.bodyTop==28 and surface.bodyFrame.points.TOPLEFT.y==-28)
assert(W:HeaderHeight()==28 and G.room:HeaderHeight()==28,"room used a different header height")
G.room:ApplyHubAppearance();assert(G.room.roomStructure.bodyTop==28)
local ui=Core:GetModule("UIManager")
G:LayoutWindow(ui:GetChatWindow(G.frame))
assert(-G.panel.points.TOPLEFT.y==G.room:HeaderHeight()+G.guildNavigation:GetHeight(),"Guild roster did not meet the shared navigation")
assert(G.room.unreadBadge:GetHeight()==22 and G.room.unreadBadge.points.LEFT.y==0)
assert(G.room.hubTitle.points.LEFT.y==0 and G.room.hubTitle.justifyV=="MIDDLE")
assert(G.room.hubActionButtons.Roster.countLabel:GetHeight()==22 and G.room.hubActionButtons.Roster.countLabel.justifyV=="MIDDLE")
cfg.hubMatchChat=linked
local members,filtered,index=G.members,G.filtered,G.memberByName
local query=G.query
G.members={};G.memberByName={};G.infoQuery="";G.query="unchanged roster query"
for i=1,1000 do
 local name=string.format("Person %04d",i)
 local person={name=name,key=name:lower(),class=i%2==0 and "Mage" or "Warrior",classFile=i%2==0 and "MAGE" or "WARRIOR",level=i%60+1,
 rank="Rank "..i%5,rankIndex=i%5,zone=i%3==0 and "City" or "Forest",online=i%4~=0,note=i==8 and "Archivist" or "Public note",guildKey=G.currentGuild}
 G.members[i]=person;G.memberByName[person.key]=person
end
local previousRoster=useGuildRosterFixture(G.members)
local profile=Core.db.profile
local oldTitle,oldMessage,oldMember=profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize
profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize=16,13,19
G.infoTab="overview";G.room.hub:SetSize(800,500);G:ShowGuildInfo()
local p=G.infoDrawer;local model=G:GuildDashboardModel()
-- Mirror native scroll dispatch for user input and programmatic Back alike.
local setScroll=p.scroll.SetVerticalScroll
function p.scroll:SetVerticalScroll(value)
 local previous=self:GetVerticalScroll()
 setScroll(self,value)
 if self:GetVerticalScroll()~=previous then
  self:GetScript("OnVerticalScroll")(self,self:GetVerticalScroll())
 end
end
assert(model.total==1000 and model.online==750 and #model.groups==2 and #model.zones==2)
assert(p.insetFill.rgba[4]==0 and not p.insetRule:IsShown(),"dashboard painted over the root fade")
assert(not G.column:IsShown() and G.guildTabs.overview.selected)
assert(p.title.role=="windowTitleFont" and select(2,p.title:GetFont())==23)
local function stableFont(button,size)
 local label=button:GetFontString()
 local path,initial,flags=label:GetFont()
 assert(initial==size and button.normalFont and button.normalFont==button.highlightFont and button.normalFont==button.disabledFont)
 for _,event in ipairs({"OnEnter","OnMouseDown","OnMouseUp","OnLeave"})do
  button:GetScript(event)(button,"LeftButton")
  local face,points,style=label:GetFont()
  assert(face==path and points==initial and style==flags,"font changed during "..event)
 end
end
for _,tab in pairs(G.guildTabs)do stableFont(tab,16)end
-- Resolve the bottom-up anchor geometry rather than merely echoing an offset.
local padding=Core.db.profile.bodyPadding
for _,pad in ipairs({0,8,19})do
 Core.db.profile.bodyPadding=pad
 for _,tab in ipairs({"overview","members"})do
  G:SetGuildDashboardTab(tab)
  assert(p.viewport.points.BOTTOMRIGHT.x==0 and p.viewport.points.TOPLEFT.x==pad,"keep padding inside the dashboard rail")
  local bottom=p.viewport.points.BOTTOMRIGHT.y
  local top=-p.viewport.points.TOPLEFT.y
  local viewportBottom=p:GetHeight()-top-p.viewport:GetHeight()
  assert(bottom>=0 and math.abs(viewportBottom-bottom)<.01,"scroll viewport extends below the drawer")
  assert(p.viewport:GetHeight()<=p:GetHeight()-top,"viewport exceeds available drawer height")
 end
 G:SetGuildDashboardTab("overview")
end
Core.db.profile.bodyPadding=padding;G.room:LayoutHub()

assert(p.viewport.clipsChildren and p.scroll:GetParent()==p.viewport and p.viewport:GetParent()==p,"dashboard rows must be inside a dedicated clipped viewport")
assert(p.viewport.points.BOTTOMRIGHT.y==W:BodyPadding(),"dashboard clip must stop above the window bottom")
local function reveal(kind,section)
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.kind==kind and (not section or spec.section==section)then
   p.scroll:SetVerticalScroll(spec.top)
   for _,row in ipairs(p.dashboardRows)do if row.spec==spec then return row end end
  end
 end
 error("missing dashboard row "..kind)
end
local summary=p.summary
local _,valueSize=summary.stats[1].value:GetFont()
assert(valueSize==math.min(23,wm:WindowTitleSize()+7),"summary ignored title font")
for _,b in ipairs(summary.stats)do assert(b.value:GetHeight()>=wm:WindowTitleSize() and b.caption:GetText()~="" and b.value.points.TOPLEFT and b.caption.points.TOPLEFT and -b.caption.points.TOPLEFT.y>=b.value:GetHeight(),"summary needs separate prominent value and caption")end
local heading=p.groupBar
local classRow
for _,row in ipairs(p.dashboardRows)do if row.spec and row.spec.kind=="group" then classRow=row;break end end
assert(heading:IsVisible() and heading.metric:IsVisible() and heading.metric:GetText()=="Online / total")
assert(p.overviewGroups.class:GetText()=="Classes" and p.overviewGroups.class.selected)
assert(-heading.points.TOPLEFT.y+heading:GetHeight()<=classRow.spec.top)
assert(classRow.track:IsShown() and not classRow.rule:IsShown(),"class presence retained spreadsheet rules")
local _,headingSize=heading.metric:GetFont();assert(headingSize==wm:WindowTitleSize(),"heading ignored title font")
stableFont(p.overviewGroups.level,16)
assert(classRow and classRow.bar:IsShown());classRow:GetScript("OnClick")()
assert(G.infoTab=="overview" and G.infoGroup)
local chosen=reveal("group")
assert(chosen.spec.selected)
chosen:GetScript("OnClick")()
assert(G.infoTab=="members" and G.infoGroup)
for _,row in ipairs(G.infoDashboardSpecs)do assert(row.kind=="member" and row.person.classFile==G.infoGroup and row.person.online)end
p.clearFilter:GetScript("OnClick")();assert(#G.infoDashboardSpecs==1000)
p.sortButtons[2]:GetScript("OnClick")();assert(G.infoDashboardSpecs[1].person.level==1)
p.sortButtons[2]:GetScript("OnClick")();assert(G.infoDashboardSpecs[1].person.level==60)
p.search:SetText("Person 0007");p.search:GetScript("OnTextChanged")(p.search);assert(#G.infoDashboardSpecs==1 and G.infoDashboardSpecs[1].person.name=="Person 0007")
assert(p.dashboardRows[1].labels[1]:GetText():find("|cff",1,true))
assert(p.directorySummary:IsShown() and p.directorySummary:GetText():find("1 result",1,true),"filtered directory lost its result count")
local row=p.dashboardRows[1];local person=G.infoDashboardSpecs[1].person
assert(select(2,row.labels[1]:GetFont())==19 and select(2,p.search:GetFont())==13)
for _,button in ipairs(p.scopes)do stableFont(button,select(2,button:GetFontString():GetFont()))end
G.memberByName[person.key]=nil;row:GetScript("OnClick")();assert(G.infoMode=="guild","stale table row selected a replacement")
G.memberByName[person.key]=person
local whisper=W.OpenSavedFavorite;W.OpenSavedFavorite=function()error("table selection sent a whisper")end
row:GetScript("OnClick")();assert(G.infoMode=="member" and p.body:IsShown() and not p.search:IsShown())
assert(select(2,p.title:GetFont())==19 and select(2,p.body:GetFont())==13)
assert(p.detail.role=="memberListFont" and select(2,p.detail:GetFont())==wm:MemberDetailSize(),"card detail used the old dock font")
assert(p.viewport.points.BOTTOMRIGHT.x==0,"member card rail left the drawer edge")
local footer=p.viewport.points.BOTTOMRIGHT.y
assert(footer>=p.invite:GetHeight()+W:BodyPadding() and p.viewport:GetHeight()<=p:GetHeight()+p.viewport.points.TOPLEFT.y-footer,"member scroll overlaps its footer")
p.back:GetScript("OnClick")();assert(G.infoMode=="guild" and G.infoTab=="members")
W.OpenSavedFavorite=whisper
p.clearFilter:GetScript("OnClick")()
p.scroll:SetVerticalScroll(12000)
local readback=p.scroll:GetVerticalScroll()
local target
for _,visible in ipairs(p.dashboardRows)do
 if visible.spec and visible.spec.top>=readback and visible.spec.top<readback+p.viewport:GetHeight() then target=visible;break end
end
assert(target and readback>0)
local key,offset=target.spec.person.key,target.spec.top-readback
target:GetScript("OnClick")(target)
assert(G.infoMode=="member" and p.back:IsShown())
assert(p:GetWidth()==G.room.hub:GetWidth() and not G.column:IsShown() and not G.panel:IsVisible())
G:OnGuildMessage("Test Guild Member")
assert(G.unread==1 and G.room.unreadBadge:IsShown(),"member card hid an incoming message without feedback")
p.back:GetScript("OnClick")(p.back)
assert(G.infoMode=="guild" and G.infoTab=="members" and p.scroll:GetVerticalScroll()==readback,
 "Back lost the directory scroll position")
local function anchoredMember()
 for _,visible in ipairs(p.dashboardRows)do
  if visible:IsShown() and visible.spec and visible.spec.person.key==key then
   assert(visible.spec.top-p.scroll:GetVerticalScroll()==offset,"Back changed the member's viewport position")
   return visible
  end
 end
 error("Back lost the clicked member")
end
local returned=anchoredMember()
assert(G.unread==1 and G.guildTabs.chat.counter:IsShown() and G.guildTabs.chat.counter:GetText():find("1",1,true),"Back to Members prematurely acknowledged Guild chat")
-- A roster refresh can shift the selected member while its card is open.
local source=G.members
local removed=G.infoDashboardSpecs[1].person
returned:GetScript("OnClick")(returned)
assert(G.infoMode=="member")
G.members={}
for _,person in ipairs(source)do
 if person~=removed then G.members[#G.members+1]=person end
end
G:FilterRoster(false)
p.back:GetScript("OnClick")(p.back)
assert(p.scroll:GetVerticalScroll()<readback,"Back restored a stale offset after roster removal")
anchoredMember()
G.members=source;G:FilterRoster(false);G:RefreshGuildDashboard()
local specs=G.infoDashboardSpecs
p.scroll:SetVerticalScroll(14000)
assert(G.infoDashboardSpecs==specs and #p.dashboardRows<40,"scroll rebuilt data or created a full roster of controls")
assert(not p:GetScript("OnUpdate") and not p.scroll:GetScript("OnUpdate"))
G:SetGuildDashboardTab("overview")
local stats=p.summary;stats.stats[3]:GetScript("OnClick")()
assert(G.infoScope==nil and #G.infoDashboardSpecs==1000,"total card incorrectly applied online-only filtering")
G:SetGuildDashboardTab("overview")
local headings={}
for _,spec in ipairs(G.infoDashboardSpecs)do if spec.kind=="selectors" then headings[spec.section]=spec end end
assert(headings.groups and headings.locations and headings.locations.x>0 and headings.locations.top==headings.groups.top,"wide overview did not form two sections")
assert(headings.groups.width<headings.locations.x,"overview columns overlap")
local wideWidth=p.child:GetWidth();p.child:SetWidth(360);G:RefreshGuildDashboard()
local classBottom=0
for _,spec in ipairs(G.infoDashboardSpecs)do
 if spec.section=="groups" then classBottom=math.max(classBottom,spec.top+spec.height)end
 if spec.section=="locations" then assert(spec.x==0 and spec.top>=classBottom,"narrow sections overlap")end
end
p.child:SetWidth(wideWidth);G:RefreshGuildDashboard()
local zoneSpec;for _,spec in ipairs(G.infoDashboardSpecs)do if spec.kind=="zone" then zoneSpec=spec;break end end
p.scroll:SetVerticalScroll(zoneSpec.top)
local zoneRow;for _,r in ipairs(p.dashboardRows)do if r.spec==zoneSpec then zoneRow=r;break end end
assert(zoneRow and zoneRow.sub:IsShown() and zoneRow.sub:GetText():find("|cff",1,true) and not zoneRow.bar:IsShown(),"location card lacks class-colored people preview");zoneRow:GetScript("OnClick")();assert(G.infoZone==zoneSpec.entry.key)
local chosenZone=reveal("zone")
assert(G.infoTab=="overview" and chosenZone.spec.selected)
chosenZone:GetScript("OnClick")()
assert(G.infoTab=="members")
for _,spec in ipairs(G.infoDashboardSpecs)do assert(spec.person.zone==G.infoZone and spec.person.online)end
p.scopes[3]:GetScript("OnClick")(p.scopes[3]);assert(G.infoScope=="offline")
for _,spec in ipairs(G.infoDashboardSpecs)do if spec.kind=="member"then assert(not spec.person.online)end end
local function click(button)
 assert(button:IsShown())
 button:GetScript("OnClick")(button)
end
local function queryDirectory(query,count)
 p.search:SetText(query);p.search:GetScript("OnTextChanged")(p.search)
 assert(#G.infoDashboardSpecs==count,"unexpected number of matches for "..query)
end
click(p.clearFilter)
click(p.scopes[3]);assert(G.infoScope=="offline" and #G.infoDashboardSpecs==250)
click(p.scopes[1]);assert(not G.infoScope and #G.infoDashboardSpecs==1000)
click(p.scopes[2]);assert(G.infoScope=="online" and #G.infoDashboardSpecs==750)
local oldZone=GetRealZoneText
GetRealZoneText=function()return "City"end
click(p.scopes[3]);click(p.myZone)
assert(G.infoMyZone and G.infoScope=="online" and #G.infoDashboardSpecs==250)
for _,spec in ipairs(G.infoDashboardSpecs)do assert(spec.person.online and spec.person.zone=="City")end
click(p.myZone);assert(not G.infoMyZone and G.infoScope=="offline" and #G.infoDashboardSpecs==250)
click(p.myZone);click(p.scopes[1]);assert(not G.infoMyZone and #G.infoDashboardSpecs==1000)
GetRealZoneText=oldZone
queryDirectory("arCHiViSt",1)
assert(G.infoDashboardSpecs[1].person==G.members[8])
profile.guildChat.publicNotes=false
G:RefreshGuildDashboard()
assert(G.infoResultCount==0 and G.infoDashboardSpecs[1].kind=="text","hidden notes still matched")
profile.guildChat.publicNotes=true
G:RefreshGuildDashboard()
assert(G.infoResultCount==1 and G.infoDashboardSpecs[1].person==G.members[8])
queryDirectory("cItY",333)
queryDirectory("mAGe",500)
queryDirectory("",1000)
local favorite=G.members[8]
G:ToggleMemberFavorite(favorite);click(p.favorites)
assert(G.infoFavorites and #G.infoDashboardSpecs==1 and G.infoDashboardSpecs[1].person==favorite)
click(p.clearFilter);G:ToggleMemberFavorite(favorite)
assert(not G.infoFavorites and #G.infoDashboardSpecs==1000)
local motd,info=GetGuildRosterMOTD,GetGuildInfoText
GetGuildRosterMOTD=function()return "Guild announcement"end;GetGuildInfoText=function()return "Public guild information"end
G:SetGuildDashboardTab("overview")
assert(not p.detail:IsShown(),"duplicated MOTD in heading")
local function overviewText()
 local all=""
 for _,spec in ipairs(G.infoDashboardSpecs)do all=all..(spec.label or "") end
 return all
end
assert(p.summary:IsVisible() and G.infoDashboardSpecs[1].kind=="motd" and G.infoDashboardSpecs[1].label=="Guild announcement")
assert(overviewText():find("Public guild information",1,true))
local announcement=string.rep("Announcement text. ",60).."End."
GetGuildRosterMOTD=function()return announcement end
G:RefreshGuildDashboard()
assert(G.infoDashboardSpecs[1].label==announcement and not overviewText():find("Guild announcement",1,true))
assert(select(2,p.dashboardRows[1].labels[1]:GetFont())==13)
assert(not p.dashboardRows[1].labels[1].wrap and p.dashboardRows[1].labels[2]:GetText()=="More")
assert(p.dashboardRows[1].labels[1]:GetText()~=announcement,"announcement should visibly end in a fitted preview")
click(p.dashboardRows[1])
local full=reveal("text","motd")
assert(full.labels[1].wrap and full.spec.height>2*Core.db.profile.messageFontSize and full.spec.label==announcement)
do
 local w,h=G.room.hub:GetWidth(),G.room.hub:GetHeight()
 local title=profile.windowTitleFontSize
 profile.windowTitleFontSize=18
 for _,span in ipairs({348,490,760})do
  G.room.hub:SetSize(span,253);G.room:LayoutHub()
  local notice=reveal("motd")
  local rail=p.scroll.scrollRail
  assert(rail.maximum>0 and notice.labels[2]:GetText()=="Less")
  local viewportWidth=p:GetWidth()-p.viewport.points.TOPLEFT.x+p.viewport.points.BOTTOMRIGHT.x
  local edge=viewportWidth+rail.points.TOPRIGHT.x-rail:GetWidth()
  local action=notice.labels[2]
  local right=notice.points.TOPLEFT.x+action.points.TOPLEFT.x+action:GetWidth()
  assert(edge-right>=W:BodyPadding(),"Less lost the body inset against the scroll target")
 end
 profile.windowTitleFontSize=title
 G.room.hub:SetSize(w,h);G.room:LayoutHub()
end
click(reveal("motd"))
assert(not G.infoExpandedMOTD)
GetGuildRosterMOTD=function()return ""end
G:RefreshGuildDashboard()
assert(not overviewText():find("Announcement text.",1,true),"missing MOTD retained stale text")
GetGuildRosterMOTD,GetGuildInfoText=motd,info
profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize=oldTitle,oldMessage,oldMember
assert(G.query=="unchanged roster query","dashboard modified the live roster search")
G:CloseGuildInfo();assert(G.column:IsShown() and not p:IsShown())
local geometry=G.room:HubSettings()
local originalWidth,originalHeight=G.room.hub:GetWidth(),G.room.hub:GetHeight()
local originalSidebar=geometry.peoplePaneWidth
geometry.peoplePaneWidth=167
G.room.hub:SetSize(380,220);G.room:LayoutHub()
local function compactBounds()
 assert(G.room.hub:GetWidth()==380 and G.room.hub:GetHeight()==220,"info resized the room")
 assert(p:GetWidth()==380 and p.viewport:GetHeight()>0 and not G.panel:IsVisible())
 assert(geometry.peoplePaneWidth==167 and not G.room.peopleDivider:IsShown())
end
G:ShowGuildInfo();compactBounds()
assert(G.infoTab=="overview" and p.scroll:GetVerticalScroll()==0)
click(G.guildTabs.members);compactBounds()
do
 local line,addLine=nil,GameTooltip.AddLine
 function GameTooltip:AddLine(text)line=text end
 click(p.scopes[2])
 local clear=p.clearFilter
 clear:GetScript("OnEnter")(clear)
 assert(GameTooltip:IsShown() and line=="Clear")
 G.room.hub:SetSize(900,360);G.room:LayoutHub()
 assert(clear:GetText()=="Clear filters")
 assert(GameTooltip:IsShown() and line==clear:GetText(),"hovered Clear tooltip missed wider label")
 clear:GetScript("OnLeave")(clear)
 GameTooltip.AddLine=addLine
 click(clear)
 G.room.hub:SetSize(380,220);G.room:LayoutHub();compactBounds()
end
for _,control in ipairs({p.search,p.clearFilter,p.scopes[1],p.scopes[2],p.scopes[3],p.myZone,p.favorites,p.levelFilter})do
 local pos=control.points.TOPLEFT
 assert(control:IsVisible() and pos and pos.x>=0 and pos.x+control:GetWidth()<=p:GetWidth()+.01)
 assert(-pos.y+control:GetHeight()<=-p.viewport.points.TOPLEFT.y+.01,"filter overlaps results")
end
click(p.dashboardRows[1]);compactBounds()
assert(G.infoMode=="member")
click(p.back);compactBounds()
click(G.guildTabs.chat)
assert(geometry.peoplePaneWidth==167 and G.room.hub:GetHeight()==220 and G.room.hub:GetWidth()==380)
geometry.peoplePaneWidth=originalSidebar
p.scroll.SetVerticalScroll=setScroll
G.room.hub:SetSize(originalWidth,originalHeight)
G.members,G.filtered,G.memberByName,G.query=members,filtered,index,query;G:FilterRoster()
roster=previousRoster
""")
    print("Shared design passed: flush native and room headers, transparent Guild dashboard, interactive class/location/stat filters, sorting/search, safe member cards, announcement and guild details, 1000-member virtualization and no idle drivers.")
