"""Public guild data, online favorite navigation, responsive roster."""
from work.guild_fixture import lua

lua.execute("""
local profile=Core.db.profile
profile.messageFontSize,profile.memberListFontSize,profile.windowTitleFontSize=13,13,13
G.room.hub:SetSize(560,245)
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
local info=find("description","text")
check(info and info.label=="Public notice","native guild info ignored")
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
 local entry=roster[person.rosterIndex]
 local rank=entry[2]
 entry[2]="New rank"
 line=""
 G:RefreshRoster();drain()
 check(GameTooltip:IsShown() and line:find("New rank",1,true),"member refresh lost current tooltip")
 entry[2]=rank;G:RefreshRoster();drain()
 hover()
 p.sortButtons[1]:GetScript("OnClick")()
 check(row.spec.key~=person.key and not GameTooltip:IsShown(),"sort left old identity hovered")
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
 assert(self.infoTab=="overview" and p:IsVisible())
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
C_GuildInfo.GetGuildTabardInfo=function()return nil end
G.room:LayoutHub()
assert(not p.tabard:IsShown(),"stale heraldry")
local function visitCount()
 local n=0
 for _,spec in ipairs(G.infoDashboardSpecs)do
  if spec.section=="visits" and spec.kind=="member" then n=n+1 end
 end
 return n
end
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
local star=bySection("favorites")
assert(star.labels[2]:GetText()==star.spec.person.zone)
assert(p.identity.count:GetText()==tostring(G.onlineCount) and p.identity.light:IsShown(),"count must match caption")
do
 local line,addLine=nil,GameTooltip.AddLine
 function GameTooltip:AddLine(text)line=text end
 p.identity:GetScript("OnEnter")(p.identity)
 assert(GameTooltip:IsShown() and line==G:GuildCountText())
 G.totalCount=G.totalCount+1;G.room:LayoutHub()
 assert(GameTooltip:IsShown() and line==G:GuildCountText(),"dashboard presence missed total change")
 G.totalCount=G.totalCount-1;G.room:LayoutHub()
 GameTooltip.AddLine=addLine
end
local color=Core.Components.WindowManager:PersonColor(star.spec.person.name,star.spec.person)
assert(star.star:IsShown() and (not color or star.labels[1].textColor[1]==color.r),"missing favorite cues")
star:GetScript("OnClick")()
assert(G.infoMode=="member" and not p.identity:IsShown())
assert(not GameTooltip:IsShown(),"hidden dashboard presence retained tooltip")
G:ReturnToMembers()
assert(G.infoMode=="guild" and G.infoTab=="overview")
local visit=bySection("visits")
assert(not visit.star:IsShown(),"favorite star leaked onto visit row")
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
local online=G.onlineCount
G.onlineCount=deny
G:LayoutGuildIdentity(p,348,8,8,24,p.chatBack)
assert(not p.identity:IsShown(),"restricted count stayed visible")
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
assert(p.title:GetText():find("Your rank",1,true) and p.title:GetText():find(rank,1,true),"missing player rank beside guild")
rank="Recruit";G:RefreshGuildDashboard()
assert(p.title:GetText():find(rank,1,true) and not p.title:GetText():find("Officer"),"rank-only update stale")
G.room.hub:SetSize(348,430);G.room:LayoutHub()
local function fallback()
 for _,spec in ipairs(G.infoDashboardSpecs)do if spec.section=="rank" then return spec.label end end
end
assert(p.title:GetText()==currentGuildName and fallback() and fallback():find(rank,1,true),"narrow rank crowds Back or disappears")
rank="Veteran";G:RefreshGuildDashboard()
assert(fallback():find(rank,1,true),"narrow rank-only update stale")
for _,value in ipairs({"  ","Blocked text","|Khidden|k"})do
 rank=value;G:RefreshGuildDashboard()
 assert(not fallback() and p.title:GetText()==currentGuildName,"unreadable rank retained")
end
rank=nil;G:RefreshGuildDashboard()
assert(not fallback() and p.title:GetText()==currentGuildName)
""")
