"""Public guild data, online favorite navigation, responsive roster."""
from work.guild_fixture import create_guild, lua
from work import guild_overview_chart_cases, guild_overview_favorite_cases, guild_overview_header_cases
from work import guild_overview_model_cases

guild_overview_model_cases.run(lua)
guild_overview_favorite_cases.run(create_guild())
guild_overview_header_cases.run(create_guild())
guild_overview_chart_cases.run(create_guild())

lua.execute("""
local profile=Core.db.profile
profile.messageFontSize,profile.memberListFontSize,profile.windowTitleFontSize=13,13,13
G.room.hub:SetSize(560,245)
do
 local first=G.firstNewButton
 local renderer=first.renderer
 local shown=first:IsShown()
 first.renderer={FirstNewReceipt=function()return 917 end}
 first:Show()
 first:GetScript("OnEnter")(first)
 local before=table.concat(first:GetFontString().textColor,",")
 first:GetScript("OnMouseDown")(first,"LeftButton")
 local held=table.concat(first:GetFontString().textColor,",")
 assert(first.pressedReceipt==917 and held~=before,"First new lost shared press feedback or its intended message")
 first:GetScript("OnMouseUp")(first,"LeftButton")
 assert(table.concat(first:GetFontString().textColor,",")==before,"First new retained pressed style")
 first:GetScript("OnLeave")(first);first:Hide();first.renderer=renderer;first:SetShown(shown)
end
local favorite=G.filtered[1]
G:ToggleMemberFavorite(favorite)
G:FilterRoster()
C_GuildInfo=C_GuildInfo or {}
C_GuildInfo.GetInfoText=function()return "Public notice"end
GetGuildInfoText=function()return "Old notice"end
GetGuildRosterMOTD=function()return "Today"end
G:ShowGuildInfo()
local p=G.infoDrawer
local function find(section,kind)
 for _,spec in ipairs(G.infoDashboardSpecs)do
   if spec.section==section and spec.kind==kind then return spec end
 end
end
local failures={}
local function check(ok,msg)if not ok then failures[#failures+1]=msg end end
local function rgb(label)return label.textColor and table.concat(label.textColor,",",1,3)end
local function hoverText(button,labels,description,steady)
 local before,fonts={},{}
 local tab,mode=G.infoTab,G.infoMode
 for i,label in ipairs(labels)do
  assert(label:IsVisible() and label:GetText()~="",description.." missing visible text")
  before[i],fonts[i]=rgb(label),table.concat({label:GetFont()},",")
 end
 local original=steady and rgb(steady)
 button:GetScript("OnEnter")(button)
 for i,label in ipairs(labels)do
  check(rgb(label)~=before[i],description.." label "..i.." lacks hover")
  check(table.concat({label:GetFont()},",")==fonts[i],description.." hover changed type")
 end
 check(not steady or rgb(steady)==original,description.." replaced identity color")
 button:GetScript("OnLeave")(button)
 for i,label in ipairs(labels)do check(rgb(label)==before[i],description.." retained hover")end
 check(tab==G.infoTab and mode==G.infoMode,description.." hover navigated")
end
do
 local stats=p.summary.stats
 local path,size=stats[1].value:GetFont()
 local namePath,nameSize=p.title:GetFont()
 check(namePath==path and nameSize==math.min(18,size+2),"guild name lacks title emphasis")
 for _,b in ipairs(stats)do
  hoverText(b,{b.value,b.caption},b.caption:GetText())
 end
 local tested={}
 for _,row in ipairs(p.dashboardRows)do
  local kind=row.spec and row.spec.kind
  if (kind=="group" or kind=="zone") and not tested[kind] then
   tested[kind]=true
   hoverText(row,{row.labels[2]},kind,kind=="group" and row.labels[1])
   local addLine,lines=GameTooltip.AddLine,{}
   function GameTooltip:AddLine(label,r,g,b,wrap)
     assert(not wrap,"chart text wraps under a narrow tooltip title")
     lines[#lines+1]=label
   end
   row:ShowDashboardHint()
   GameTooltip.AddLine=addLine
   check(lines[1]==row.spec.label and #lines>=3 and lines[#lines]:find("Show"),"missing chart action")
   GameTooltip:Hide()
  end
 end
 check(tested.group and tested.zone,"expected both chart types")
 local b=stats[1]
 local value,caption=rgb(b.value),rgb(b.caption)
 b:GetScript("OnEnter")(b)
 G:SetGuildDashboardTab("members")
 G:SetGuildDashboardTab("overview")
 check(rgb(b.value)==value and rgb(b.caption)==caption,"hidden stats retained hover")
end
local info=find("description","text")
check(info and info.label=="Public notice","native guild info ignored")
G:SetGuildDashboardTab("activity")
local star=find("favorites","member")
check(star and star.person==favorite,"missing online favorite")
G:SetGuildDashboardTab("members")
check(G.infoDashboardSpecs[3].top+G.infoDashboardSpecs[3].height<=p.viewport:GetHeight(),"third row clipped")
local function fullPage(label)
 local h=G.infoDashboardSpecs[1].height
 local visible=p.scroll:GetHeight()/h
 check(math.abs(visible-math.floor(visible+.5))<.01,label.." shows a partial last name")
 local wheel=p.scroll:GetScript("OnMouseWheel")
 wheel(p.scroll,-1)
 local maximum=math.max(0,p.child:GetHeight()-p.scroll:GetHeight())
 check(math.abs(p.scroll:GetVerticalScroll()-math.min(h,maximum))<.01,label.." scroll step splits an identity")
 wheel(p.scroll,-10000)
 local last=G.infoDashboardSpecs[#G.infoDashboardSpecs]
 check(math.abs(p.scroll:GetVerticalScroll()-maximum)<.01 and
  p.scroll:GetVerticalScroll()+p.scroll:GetHeight()>=last.top+last.height-.01,label.." last member missing")
 wheel(p.scroll,10000)
end
fullPage("short")
do
 local selected,other=p.scopes[1],p.scopes[2]
 local function marked(b)return b.indicator:IsShown() and b.indicator.rgba[4]>0 end
 other:GetScript("OnEnter")(other)
 check(marked(selected) and not marked(other),"hover moved selected underline")
 other:GetScript("OnLeave")(other)
 local clear=p.clearFilter
 local color,alpha=rgb(clear:GetFontString()),clear:GetAlpha()
 clear:GetScript("OnEnter")(clear)
 check(clear.disabled and rgb(clear:GetFontString())==color and clear:GetAlpha()==alpha
  and not marked(clear),"disabled Clear filters became active")
 clear:GetScript("OnLeave")(clear)
 local row=p.dashboardRows[3]
 hoverText(row,{row.sub},"directory member",row.labels[1])
 local detail=rgb(row.sub)
 row:GetScript("OnEnter")(row)
 G:SetGuildDashboardTab("overview")
 assert(not row.hovered and not row.sub.sunderIdleColor,"reused member kept directory hover")
 -- Scroll to the passive description heading in the new two-column layout.
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.kind=="heading" and spec.section=="description" then
   p.scroll:SetVerticalScroll(spec.top)
   G:RenderGuildDashboardRows()
  end
 end
 local heading=p.dashboardRows[1]
 assert(heading.spec.kind=="heading")
 local normal=rgb(heading.labels[1])
 heading:GetScript("OnEnter")(heading)
 check(rgb(heading.labels[1])==normal,"passive heading reacts to hover")
 heading:GetScript("OnLeave")(heading)
 G:SetGuildDashboardTab("members")
 check(rgb(row.sub)==detail,"reused member retained hover")
end
do
 local row=p.dashboardRows[2]
 local line,addLine=nil,GameTooltip.AddLine
 function GameTooltip:AddLine(text)line=(line or "")..text end
 local function search(value)
  p.search:SetText(value);p.search:GetScript("OnTextChanged")(p.search)
 end
 local function hover()
  row:GetScript("OnEnter")(row)
  assert(GameTooltip:IsShown() and GameTooltip:IsOwned(row))
 end
 hover()
 search("zzzzzzzz")
 check(not row:IsVisible() and not row.spec and not GameTooltip:IsShown(),"hidden directory row retained tooltip")
 search("")
 hover()
 local person=row.spec.person
 local color=rgb(row.sub)
 local entry=roster[person.rosterIndex]
 local rank=entry[2]
 entry[2]="New rank"
 line=""
 G:RefreshRoster();drain()
 check(GameTooltip:IsShown() and line:find("New rank",1,true),"member refresh lost current tooltip")
 check(row.hovered and rgb(row.sub)==color,"roster update erased the active member highlight")
 entry[2]=rank;G:RefreshRoster();drain()
 hover()
 p.sortButtons[1]:GetScript("OnClick")()
 check(row.spec.key~=person.key and not GameTooltip:IsShown(),"sort left old identity hovered")
 check(not row.hovered and not row.sub.sunderIdleColor,"sort transferred the highlight to a different member")
 p.sortButtons[1]:GetScript("OnClick")()
 GameTooltip:SetOwner(p.search);GameTooltip:Show()
 row:GetScript("OnLeave")(row)
 search("zzzzzzzz")
 check(GameTooltip:IsShown() and GameTooltip:IsOwned(p.search),"directory dismissed another tooltip")
 GameTooltip:Hide()
 search("")
 local function toggle(button)
  button:GetScript("OnEnter")(button)
  line=""
  button:GetScript("OnClick")(button)
  check(GameTooltip:IsShown() and line==button.tip,"stale filter tooltip for "..button:GetText())
  button:GetScript("OnLeave")(button)
  button:GetScript("OnClick")(button)
 end
 toggle(p.sortButtons[1])
 local zone=G.CurrentZone
 G.CurrentZone=function()return ""end
 toggle(p.myZone)
 G.CurrentZone=zone
 GameTooltip.AddLine=addLine
end
for i,button in ipairs(p.sortButtons)do
 local header=button.points.TOPLEFT.x+button:GetFontString().points.TOPLEFT.x
 local cell=p.viewport.points.TOPLEFT.x+p.dashboardRows[1].labels[i].points.TOPLEFT.x
 assert(math.abs(header-cell)<.01,"wide sort header offset")
end
profile.messageFontSize,profile.memberListFontSize=18,18
G.room.hub:SetSize(348,420)
G.room:LayoutHub()
fullPage("narrow")
G.room.hub:SetSize(348,455)
G.room:LayoutHub()
fullPage("taller")
local first=p.dashboardRows[1]
check(p.sortLabel and p.sortLabel:IsShown() and not first.labels[2]:IsShown()
 and first.sub:GetText():find(tostring(first.spec.person.level),1,true),"stacked rows imply false columns")
assert(#failures==0,table.concat(failures,", "))
p.sortButtons[1]:GetScript("OnClick")()
local sort=p.sortButtons[1]
assert(p.sortLabel:GetText()=="Sort by" and sort:GetText()=="Name" and sort.arrow:IsShown()
 and sort.tip:find("descending") and not sort.plate:IsShown(),"heavy sort caption")
assert(not p.clearFilter.plate:IsShown() and not p.sortButtons[2].arrow:IsShown())
""")
lua.execute("""
local p=G.infoDrawer
local visits={}
for _,person in ipairs(G.members)do visits[#visits+1]={person=person,label="Reached level 60"}end
function G:ObserveGuildVisit()
 assert(self.infoTab=="activity" and p:IsVisible())
 return visits
end
local calls=0
C_GuildInfo.GetGuildTabardInfo=function()return {emblemFileID=42,emblemStyle=0}end
function SetSmallGuildTabardTextures(unit,emblem,background,border,data)
 assert(unit=="player" and data.emblemFileID==42)
 calls=calls+1
end
G.room.hub:SetSize(680,430)
G:SetGuildDashboardTab("overview")
assert(calls>0 and p.tabard:IsShown(),"missing real tabard")
G:SelectGuildTab("chat")
local banner=G.captionHelp.tabard
assert(banner and banner:IsVisible(),"chat caption should share available guild heraldry")
assert(G.conversationLabel.points.TOPLEFT.x>G.motdLabel.points.TOPLEFT.x,"caption tabard overlaps the title")
assert(G.motdLabel.points.TOPLEFT.x==Core:GetModule("Whispers"):BodyPadding(),"tabard shifted the message of the day")
do
 local name=currentGuildName
 currentGuildName=string.rep("Long guild ",16)
 for i=1,2 do
  G.room:LayoutHub()
  assert(not banner:IsVisible() and G.conversationLabel:GetText():match("…$"),"a repeated layout lost the fitted title")
 end
 currentGuildName=name
 G.room:LayoutHub()
 assert(banner:IsVisible() and G.conversationLabel:GetText()==name)
end
G:SelectGuildTab("overview")
assert(not banner:IsVisible() and p.tabard:IsVisible())
C_GuildInfo.GetGuildTabardInfo=function()return nil end
G.room:LayoutHub()
assert(not p.tabard:IsShown(),"stale heraldry")
G:SelectGuildTab("chat")
assert(not banner:IsVisible() and G.conversationLabel.points.TOPLEFT.x==G.motdLabel.points.TOPLEFT.x,"unavailable heraldry kept a gap")
G:SelectGuildTab("overview")
local function visitCount()
 local n=0
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.section=="visits" and spec.kind=="member" then n=n+1 end
 end
 return n
end
G:SetGuildDashboardTab("activity")
assert(visitCount()==3,"missing compact visit section")
local function reveal(kind)
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.kind==kind then
   p.scroll:SetVerticalScroll(spec.top);G:RenderGuildDashboardRows()
   for _,row in ipairs(p.dashboardRows)do if row.spec==spec then return row end end
  end
 end
 error(kind)
end
reveal("visits"):GetScript("OnClick")()
assert(visitCount()==#visits)
reveal("favorites"):GetScript("OnClick")()
assert(G.infoTab=="members" and G.infoFavorites and #G.infoDashboardSpecs==1)
C_GuildInfo.GetInfoText=function()return ""end
G:SetGuildDashboardTab("overview")
for _,spec in ipairs(G.infoDashboardSpecs)do assert(spec.section~="description")end
""")
lua.execute("""
local p=G.infoDrawer
local function bySection(section)
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.section==section and spec.kind=="member" then
   p.scroll:SetVerticalScroll(spec.top);G:RenderGuildDashboardRows()
   for _,r in ipairs(p.dashboardRows)do if r.spec==spec then return r end end
  end
 end
 error(section)
end
local online=p.summary.stats[1]
assert(online.value:GetText()==tostring(G.onlineCount) and online:IsVisible(),"count must match caption")
do
 local line,addLine=nil,GameTooltip.AddLine
 function GameTooltip:AddLine(text)line=text end
 online:GetScript("OnEnter")(online)
 assert(GameTooltip:IsShown() and line==G:GuildCountText())
 G.totalCount=G.totalCount+1;G.room:LayoutHub()
 assert(GameTooltip:IsShown() and line==G:GuildCountText(),"dashboard presence missed total change")
 G.totalCount=G.totalCount-1;G.room:LayoutHub()
 GameTooltip.AddLine=addLine
end
G:SetGuildDashboardTab("activity")
assert(not online:IsVisible() and not GameTooltip:IsShown(),"hidden presence retained tooltip")
local star=bySection("favorites")
assert(star.labels[2]:GetText()==star.spec.person.zone)
assert(star.rule:IsShown(),"long Activity row has no separator to connect member and location")
local color=Core.Components.WindowManager:PersonColor(star.spec.person.name,star.spec.person)
assert(star.star:IsShown() and (not color or star.labels[1].textColor[1]==color.r),"missing favorite cues")
star:GetScript("OnClick")()
assert(G.infoMode=="member" and not online:IsVisible())
local old=Core.db.profile.memberListFontSize
for _,pair in ipairs({{13,15},{17,18},{20,20}})do
 Core.db.profile.memberListFontSize=pair[1];G.room:LayoutHub()
 local heading=select(2,p.title:GetFont())
 assert(heading==pair[2] and p.title.role=="memberListFont","member card lost the member typeface or title emphasis")
 assert(p.title:GetHeight()>=heading+4 and p.detail.points.TOPLEFT.y<=p.title.points.TOPLEFT.y-p.title:GetHeight(),
        "member heading crowds secondary detail")
end
Core.db.profile.memberListFontSize=old;G.room:LayoutHub()
assert(not GameTooltip:IsShown(),"hidden dashboard presence retained tooltip")
G:ReturnToMembers()
assert(G.infoMode=="guild" and G.infoTab=="activity")
local visit=bySection("visits")
assert(not visit.star:IsShown(),"favorite star leaked onto visit row")
assert(visit.rule:IsShown(),"roster change separated from the member")
visit:GetScript("OnClick")()
assert(G.infoMode=="member" and G.directoryAnchor.section=="visits")
G:ReturnToMembers()
local observe=G.ObserveGuildVisit
G.ObserveGuildVisit=function()error("read hidden visit")end
G.room.minimized=true
G:RefreshGuildDashboard()
G.room.minimized=false
p:Hide()
G:RefreshGuildDashboard()
G.ObserveGuildVisit=observe
p:Show()
G:SetGuildDashboardTab("overview")
C_GuildInfo.GetInfoText=function()error("API unavailable")end
G:RefreshGuildDashboard()
local legacy=false
for _,spec in ipairs(G.infoDashboardSpecs)do if spec.label=="Old notice" then legacy=true end end
assert(legacy,"unavailable native info needs legacy fallback")
""")
lua.execute("""
local p=G.infoDrawer
G.room.hub:SetSize(348,430);G.room:LayoutHub()
local failures={}
local function check(ok,msg)if not ok then failures[#failures+1]=msg end end
G:SetGuildDashboardTab("activity")
for _,section in ipairs({"favorites","visits"})do
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.kind=="member" and spec.section==section then
   p.scroll:SetVerticalScroll(spec.top);G:RenderGuildDashboardRows()
   for _,r in ipairs(p.dashboardRows)do
    if r.spec==spec then
     local name,detail=r.labels[1],r.labels[2]
     check(name:GetWidth()>spec.width*.85 and detail.points.TOPLEFT.y<=name.points.TOPLEFT.y-name:GetHeight(),
      "narrow "..section.." clipped")
    end
   end
   break
  end
 end
end
G:SetGuildDashboardTab("overview")
local deny="Blocked text"
issecretvalue=function(v)return v==deny end
canaccessvalue=function(v)return true end
C_GuildInfo.GetInfoText=function()return deny end
G:RefreshGuildDashboard()
for _,spec in ipairs(G.infoDashboardSpecs)do check(spec.section~="description","secret description")end
canaccessvalue=function(v)return v~=deny end
issecretvalue=function()return false end
G:RefreshGuildDashboard()
for _,spec in ipairs(G.infoDashboardSpecs)do check(spec.section~="description","restricted native read fell through to stale data")end
G:SetGuildDashboardTab("members")
local zoneReader=G.CurrentZone
function G:CurrentZone()return deny end
p.myZone:GetScript("OnClick")()
check(not G.infoDashboardStamp:find(deny,1,true) and G.infoDashboardSpecs[1].label:find("unavailable"),
 "inaccessible location treated as usable")
p.search:SetText(deny);p.search:GetScript("OnTextChanged")(p.search)
check(G.infoQuery~=deny,"restricted query retained")
assert(#failures==0,table.concat(failures,", "))
assert(p.myZone.selected and p.myZone.tip:find("unavailable"))
p.myZone:GetScript("OnClick")()
assert(not p.myZone.selected and not p.myZone.tip:find("unavailable"))
G.CurrentZone=zoneReader
local online=G.onlineCount
G.onlineCount=deny
G:SetGuildDashboardTab("overview")
assert(not p.summary.stats[1]:IsVisible(),"restricted count stayed visible")
G.onlineCount=online
canaccessvalue=function()return true end
issecretvalue=function(v)return v==deny end
GetGuildInfoText=function()return deny end
C_GuildInfo.GetInfoText=nil
G:SetGuildDashboardTab("overview")
for _,spec in ipairs(G.infoDashboardSpecs)do assert(spec.section~="description","legacy secret text")end
""")
lua.execute("""
local p=G.infoDrawer
local rank="Officer"
function GetGuildInfo(unit)return currentGuildName,rank end
G.room.hub:SetSize(680,430);G.room:LayoutHub()
local label=assert(p.guildRank,"rank needs a secondary label under the prominent guild name")
assert(p.title:GetText()==currentGuildName and label:IsVisible() and label:GetText():find("Your rank",1,true) and label:GetText():find(rank,1,true),"missing player rank under guild")
assert(label.points.TOPLEFT.relative==p.title and label.points.TOPLEFT.x==0 and label.points.TOPLEFT.y<=0,"rank should align below the guild name")
assert(select(2,label:GetFont())<=select(2,p.title:GetFont()) and label.textColor[1]<p.title.textColor[1])
rank="Recruit";G:RefreshGuildDashboard()
assert(label:GetText():find(rank,1,true) and not label:GetText():find("Officer"),"rank-only update stale")
G.room.hub:SetSize(348,430);currentGuildName="Test Guild with a very long guild name";G.room:LayoutHub()
local function fallback()
 for _,spec in ipairs(G.infoDashboardSpecs)do if spec.section=="rank" then return spec.label end end
end
assert(not label:IsVisible() and p.title:GetText()==currentGuildName and fallback() and fallback():find(rank,1,true),"narrow rank crowds guild name or disappears")
rank="Veteran";G:RefreshGuildDashboard()
assert(fallback():find(rank,1,true),"narrow rank-only update stale")
for _,value in ipairs({"  ","Blocked text","|Khidden|k"})do
 rank=value;G:RefreshGuildDashboard()
 assert(not label:IsVisible() and not fallback() and p.title:GetText()==currentGuildName,"unreadable rank retained")
end
rank=nil;G:RefreshGuildDashboard()
assert(not fallback() and p.title:GetText()==currentGuildName)
""")

lua.execute("""
G:CloseGuildInfo()
G.ObserveGuildVisit=nil
currentGuildName="Test Guild"
function GetGuildInfo()return currentGuildName end
G:ToggleMemberFavorite(G.filtered[1])
Core.db.profile.messageFontSize,Core.db.profile.memberListFontSize=13,13
""")
lua.execute("""
function GetGuildRosterMOTD()return string.rep("Welcome! ",40)end
function GetGuildInfoText()return "Guild website"end
G.room.hub:SetSize(640,300)
G:ShowGuildInfo()
p=G.infoDrawer
function hit(b)assert(b and b:IsVisible());b:GetScript("OnClick")(b)end
function find(kind,key)
 for _,row in ipairs(p.dashboardRows)do
  local s=row.spec
  if row:IsVisible() and s and s.kind==kind and (not key or s.entry.key==key)then return row end
 end
end
assert(p.summary:IsVisible() and find("group") and find("zone"),"summary and both charts must precede full announcement")
assert(not p.tabs)
local mage=find("group","MAGE")
assert(mage.bar:IsShown() and mage.spec.count=="2 / 3")
hit(mage)
assert(G.infoTab=="overview" and find("zone","Field") and not find("zone","Forest"))
assert(find("zone","City").spec.entry.count==1)
hit(find("zone","City"))
assert(G.infoTab=="members" and G.infoResultCount==1 and G.infoDashboardSpecs[1].person.name=="Zara Ember")
G:SetGuildDashboardTab("overview")
hit(find("zone","City"))
assert(find("group","WARRIOR") and not find("group","PRIEST") and find("group","MAGE").spec.count=="1")
hit(find("selection"))
assert(find("group","PRIEST") and not G.infoZone)
hit(find("zone","City"));hit(find("group","WARRIOR"))
assert(G.infoTab=="members" and G.infoResultCount==1 and G.infoDashboardSpecs[1].person.name=="Bob Stone")
G:SetGuildDashboardTab("overview")
hit(find("motd"))
assert(G.infoExpandedMOTD and find("text").spec.raw==GetGuildRosterMOTD())
""")

lua.execute("""
local level=57
function UnitLevel()return level end
function GetMaxPlayerLevel()return 60 end
function GetRealZoneText()return "City"end
roster[1][4]=54;roster[2][4]=53;roster[4][4]=0
G:RefreshRoster();drain()
G:SetGuildDashboardTab("members")
hit(p.levelFilter)
assert(G.infoResultCount==3 and p.levelFilter:GetText()=="Near my level")
assert(p.levelFilter.tip=="Levels 54–60" and p.myZone.tip=="Online in your zone",
 "compact member filter hints must fit and show the active range")
hit(p.myZone)
assert(G.infoResultCount==2)
level=59;G:RefreshGuildDashboard()
assert(p.levelFilter.tip=="Levels 56–60","level hint advertised unavailable levels")
level=60;G:RefreshGuildDashboard()
assert(p.levelFilter:GetText()=="Max level" and G.infoResultCount==1)
assert(p.levelFilter.tip=="Members at level 60")
hit(p.clearFilter)
assert(G.infoResultCount==5 and not G.infoLevel)
""")

lua.execute("""
local trade,prior={},Core.GetModule
function Core:GetModule(name,...)
 if name=="TradeChat" then return trade end
 return prior(self,name,...)
end
function trade:GuildOfferCount()return 2 end
function trade:OpenGuildOffers()self.opened=true end
local person=G.memberByName["zara ember"]
G:ToggleMemberFavorite(person)
G:SetGuildDashboardTab("activity")
local offers=find("trade")
assert(offers and offers.labels[1]:GetText()=="2 guildmates in Trade" and offers.labels[2]:GetText()=="View offers")
hit(offers)
assert(trade.opened)
local favorite=find("member")
assert(favorite and favorite.spec.person==person)
hit(favorite)
assert(G.infoMode=="member")
hit(p.back)
assert(G.infoTab=="activity" and find("member").spec.person==person)
hit(find("favorites"))
assert(G.infoTab=="members" and G.infoFavorites and G.infoResultCount==1)
hit(p.levelFilter)
assert(G.infoResultCount==0,"level ignored when favorites active")
hit(p.clearFilter)
p.search:SetText("Zara");p.search:GetScript("OnTextChanged")(p.search)
hit(p.levelFilter)
assert(G.infoResultCount==0,"level ignored during search")
hit(p.clearFilter)
G:SetGuildDashboardTab("overview")
assert(not find("trade") and not find("favorites"))
""")

lua.execute("""
local mage=find("group","MAGE")
assert(mage.track.points.TOPLEFT and mage.track.points.TOPLEFT.x>mage.labels[1]:GetWidth(),"bar should sit between name and counts")
assert(math.abs(mage.bar:GetWidth()/mage.track:GetWidth()-2/3)<.001)
local trade=Core:GetModule("TradeChat")
function trade:GuildOfferCount()return 0 end
trade.opened=false
G:SetGuildDashboardTab("activity")
assert(not find("trade"),"cannot offer a dead view action")
assert(G.infoDashboardSpecs[1].kind=="favorites","empty offers must not precede online favorites")
""")
