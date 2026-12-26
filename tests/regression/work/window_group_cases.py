"""Rolling a real room into another must leave every receiver with a single owner."""


def verify_window_groups(lua):
    lua.execute("""
local wm,ui=Core.Components.WindowManager,Core:GetModule("UIManager")
local G,W=Core:GetModule("GuildChat"),Core:GetModule("Whispers")
local guild,party=G.room,Party.room
local g,p,w=guild.hub,party.hub,W.hub
Party:Open(false,true)
local original={}
for _,host in ipairs({guild,party,W}) do
 local frame=host.hub
 assert(frame:IsVisible() and not host.tabMinimized)
 original[host]={frame:GetWidth(),frame:GetHeight(),frame:GetPoint()}
end
assert(wm.JoinWindows,"cannot put Guild and Party together")
assert(not wm:JoinWindows(guild,guild),"self drop")
local cfg=party:HubSettings()
local lock=cfg.movementLocked
cfg.movementLocked=true
assert(not wm:JoinWindows(guild,party) and not wm:JoinWindows(party,guild),"locked group destination")
cfg.movementLocked=lock
assert(wm:JoinWindows(party,guild),"join")
local a=party.tabGroup
assert(a and a==guild.tabGroup and a.active==party)
assert(a.members[1]==guild and a.members[2]==party and not a.members[3])
assert(p:IsVisible() and g:IsShown() and not g:IsVisible() and not G:IsRoomConversationVisible(),"inactive Guild must receive in the background")
assert(p:GetWidth()==original[guild][1] and p:GetHeight()==original[guild][2],"target size lost")
assert(wm:SelectGroupTab(guild) and g:IsVisible() and not p:IsVisible() and not Party:IsRoomConversationVisible())
do
 local settings=Core.db.profile
 local size,pad,minW,roster=settings.messageFontSize,settings.bodyPadding,settings.windowMinWidth,settings.guildChat.rosterShown
 local before,mainWidth=a.rect,settings.frameWidth
 settings.messageFontSize,settings.bodyPadding,settings.windowMinWidth=18,32,280
 G:SetRosterShown(false)
 local small=wm:MinimumWindowSize(guild)
 wm:RestoreGroupGeometry(a,{left=before.left,top=before.top,width=small,height=500})
 local oldW=g:GetWidth()
 assert(wm:MatchWindowSize("main","guild","width",true))
 G:SetRosterShown(true)
 local wider=wm:WindowSize("guild")
 assert(wider>oldW and g:GetWidth()==wider and settings.frameWidth==wider,
   "an expanded grouped roster left the linked width at its old size")
 G:SetRosterShown(false)
 local prior=Party:HasExpandedPeopleList()
 Party:SetRosterShown(false)
 assert(wm:SelectGroupTab(party))
 wm:RestoreGroupGeometry(a,{left=before.left,top=before.top,width=small,height=500})
 wm:WindowGeometryChanged()
 G:SetRosterShown(true)
 local parked=wm:WindowSize("guild")
 assert(wm:SelectGroupTab(guild))
 assert(parked<g:GetWidth() and settings.frameWidth==g:GetWidth() and wm:WindowSize("guild")==g:GetWidth(),
   "selecting the parked roster left the linked width at its old size")

 -- A tear-off promotes the parked roster. Dropping it back onto Party
 -- grows the destination even though the dragged room was already wide.
 assert(wm:SelectGroupTab(party))
 assert(wm:SetWindowDimension("party","width",small) and settings.frameWidth==small)
 assert(wm:SeparateTab(party,130,320))
 assert(g:GetWidth()==wider and settings.frameWidth==wider,
   "the last tab grew on separation but its linked window did not")
 wm:UnlinkWindowSize("main","width")
 assert(wm:MatchWindowSize("main","party","width",true) and settings.frameWidth==small)
 assert(wm:JoinWindows(guild,party,party))
 a=guild.tabGroup
 assert(wm:WindowSize("party")==wider and g:GetWidth()==wider and settings.frameWidth==wider,
   "joining a roster with a larger minimum left General behind")
 wm:UnlinkWindowSize("main","width")

 -- Matching also follows a source that joins a wider destination.
 assert(wm:SeparateTab(party,130,320))
 assert(wm:SetWindowDimension("party","width",small))
 assert(wm:MatchWindowSize("main","party","width",true) and settings.frameWidth==small)
 assert(wm:JoinWindows(party,guild))
 assert(settings.frameWidth==wider,"joining an already-wide target left the source's follower behind")
 assert(wm:SelectGroupTab(guild))
 a=guild.tabGroup
 wm:UnlinkWindowSize("main","width")
 -- The selected tab follows Whispers. General follows the same rectangle
 -- through Party, which is parked by the join.
 assert(wm:SeparateTab(party,130,320))
 assert(wm:SetWindowDimension("party","width",520))
 assert(wm:SetWindowDimension("messages","width",720))
 assert(wm:MatchWindowSize("guild","messages","width",true))
 assert(wm:MatchWindowSize("main","party","width",true))
 assert(wm:JoinWindows(guild,party,party))
 a=guild.tabGroup
 assert(g:GetWidth()==720 and settings.frameWidth==720,
   "parked source chain left Guild and General at "..g:GetWidth().." and "..settings.frameWidth)
 assert(not wm:MatchWindowSize("messages","main","width",true),"parked source hid a cycle")
 assert(wm:SetWindowLocked("party",true))
 assert(wm:SetWindowDimension("messages","width",760))
 assert(g:GetWidth()==720 and settings.frameWidth==720,"parked lock bypassed")
 assert(wm:SetWindowLocked("party",false))
 assert(g:GetWidth()==760 and settings.frameWidth==760,"unlock missed a follower")
 local e=Core:GetModule("Ellesmere")
 local owner=e.WindowMatchOwner
 e.WindowMatchOwner=function(_,frame,axis)
  if frame==g and axis=="width" then return "Bar","bar" end
 end
 assert(wm:SetWindowDimension("messages","width",780))
 assert(g:GetWidth()==760 and settings.frameWidth==760,"external owner bypassed")
 e.WindowMatchOwner=owner
 local scale=p.GetEffectiveScale
 function p:GetEffectiveScale()return UIParent:GetEffectiveScale()*1.25 end
 assert(wm:SetWindowDimension("messages","width",800))
 assert(g:GetWidth()==800 and settings.frameWidth==640 and settings.frameWidth==wm:WindowSize("party"),
   "General lost the parked tab's scale")
 p.GetEffectiveScale=scale
 wm:UnlinkWindowSize("main","width")
 wm:UnlinkWindowSize("guild","width")
 -- A background match must not expand a folded group.
 assert(wm:MatchWindowSize("guild","messages","both",true))
 for _,edge in ipairs({"TOP","BOTTOM"}) do
  guild.collapsedEdge=edge
  guild:SetMinimized(true,true)
  local width,height=w:GetWidth()+38,w:GetHeight()+15
  local bar=g:GetHeight()
  assert(wm:SetWindowDimension("messages","width",width))
  assert(wm:SetWindowDimension("messages","height",height))
  assert(guild.minimized and g:GetHeight()==bar and g:GetWidth()==width,
    "a background match opened the folded group or lost its width")
  guild:SetMinimized(false,true)
  assert(g:GetWidth()==width and g:GetHeight()==height,"a folded group lost its matched size")
 end
 wm:UnlinkWindowSize("guild","width")
 wm:UnlinkWindowSize("guild","height")
 -- A folded native receiver keeps full geometry under the visible bar.
 local can,restore=wm.CanGroup,wm.RestoreGroupGeometry
 local frame={GetParent=function()return UIParent end}
 local host={minimized=true,nativeHeader=frame,tabGroup={rect={left=30,top=600,width=460,height=300}}}
 host.tabGroup.active=host
 local placed
 function wm:CanGroup(value)return value==host end
 function wm:RestoreGroupGeometry(group,r)placed=r end
 for _,edge in ipairs({"TOP","BOTTOM"}) do
  host.collapsedEdge=edge
  wm:WriteWindowSize({host=host,settings={}},475,350,true)
  assert(placed and placed.top==(edge=="TOP" and 600 or 650),"matched native group moved the folded edge")
 end
 wm.CanGroup,wm.RestoreGroupGeometry=can,restore
 Party:SetRosterShown(prior)
 settings.messageFontSize,settings.bodyPadding,settings.windowMinWidth=size,pad,minW
 G:SetRosterShown(roster)
 wm:RestoreGroupGeometry(a,before)
 wm:SetWindowDimension("main","width",mainWidth)
 wm:SetWindowDimension("messages","width",original[W][1])
 wm:SetWindowDimension("messages","height",original[W][2])
end
-- On login only one half of a saved pair may be ready. Explicit moves
-- supersede that seat even before the group can bind, without editing other
-- profiles or forgetting the returned rooms' order on the main dock.
do
 local char=Core.db.char
 local key=Core.db.GetCurrentProfile and Core.db:GetCurrentProfile() or "Default"
 for _,gesture in ipairs({"return","separate","button"}) do
  local elsewhere={members={"guild","party"},active="party"}
  char.chatWindowGroups.Another={elsewhere}
  wm:ChangeGroupProfile("OnProfileChanged")
  p:Hide()
  wm:RestoreWindowGroups()
  assert(not guild.tabGroup)
  if gesture=="return" then
   assert(wm:MinimizeGroup(guild) and guild.tabMinimized)
  elseif gesture=="button" then
   wm:SetTabMinimized(guild,true)
   assert(guild.tabMinimized)
  end
  if gesture=="button" then
   assert(not char.chatWindowGroups[key] or #char.chatWindowGroups[key]==0,"solo minus retained an old membership")
   wm:SetTabMinimized(guild,false)
  else assert(wm:SeparateTab(guild,100,350)) end
  p:Show()
  wm:RestoreWindowGroups()
  assert(not guild.tabGroup and not party.tabGroup,gesture.." resurrected a late pair")
  assert(not char.chatWindowGroups[key] or #char.chatWindowGroups[key]==0)
  assert(char.chatWindowGroups.Another[1]==elsewhere and #elsewhere.members==2 and elsewhere.active=="party")
  char.chatWindowGroups.Another=nil
  assert(wm:JoinWindows(party,guild) and wm:SelectGroupTab(guild))
  a=guild.tabGroup
 end
end
-- Joining an entire strip or adding to its first available member must
-- include saved seats whose owners have not yet finished loading.
do
 local char=Core.db.char
 local key=Core.db.GetCurrentProfile and Core.db:GetCurrentProfile() or "Default"
 local function savedOrder()
  local list=char.chatWindowGroups[key]
  assert(list and #list==1,"expected a single saved window")
  return table.concat(list[1].members,",")
 end
 wm:ChangeGroupProfile("OnProfileChanged")
 p:Hide()
 wm:RestoreWindowGroups()
 assert(not guild.tabGroup)
 assert(wm:JoinWindows(W,guild))
 local initial=savedOrder()
 p:Show()
 wm:RestoreWindowGroups()
 local kept=party.tabGroup==guild.tabGroup and guild.tabGroup.active==W
 wm:ChangeGroupProfile("OnProfileChanged")
 local rect=char.chatWindowGroups[key][1].rect
 char.chatWindowGroups[key]={{members={"guild","trade","party"},active="guild",rect=rect}}
 wm:RestoreWindowGroups()
 assert(guild.tabGroup and guild.tabGroup==party.tabGroup and not W.tabGroup)
 assert(wm:JoinWindows(guild,W,nil,true))
 local merged=savedOrder()
 assert(initial=="guild,party,whispers" and kept and merged=="whispers,guild,trade,party",
  "lost pending seats: "..initial.." / "..merged)
 -- Reordering and merging preserve the other group's waiting seats at
 -- their own indices. A bare-header minus still forgets the full set.
 assert(wm:JoinWindows(party,guild,W))
 assert(savedOrder()=="party,whispers,guild,trade")
 wm:ChangeGroupProfile("OnProfileChanged")
 char.chatWindowGroups[key]={
  {members={"guild","trade","party"},active="guild",rect=rect},
  {members={"whispers","custom:late"},active="whispers",rect=rect},
 }
 wm:RestoreWindowGroups()
 assert(wm:JoinWindows(guild,W,W,true))
 assert(savedOrder()=="guild,trade,party,whispers,custom:late","whole merge changed pending order")
 assert(wm:MinimizeGroup(guild))
 assert(not char.chatWindowGroups[key],"minus saved delayed associations")
 for _,host in ipairs({guild,party,W}) do
  assert(host.tabMinimized)
  wm:SetTabMinimized(host,false)
 end
 -- A single tab drag out of a saved but not-yet-bound trio leaves the
 -- other two ready to restore. Their selected ID must be one of them.
 wm:ChangeGroupProfile("OnProfileChanged")
 char.chatWindowGroups[key]={{members={"whispers","trade","custom:late"},active="whispers",rect=rect}}
 wm:RestoreWindowGroups()
 assert(wm:JoinWindows(W,guild))
 local saved=char.chatWindowGroups[key]
 assert(#saved==2 and table.concat(saved[2].members,",")=="trade,custom:late" and saved[2].active=="trade")
 -- Removing a tab before a late owner also shifts its saved index.
 wm:ChangeGroupProfile("OnProfileChanged")
 char.chatWindowGroups[key]={{members={"guild","trade","party","whispers"},active="guild",rect=rect}}
 wm:RestoreWindowGroups()
 assert(wm:SeparateTab(guild,100,350))
 assert(savedOrder()=="trade,party,whispers","a late member moved past a sibling on tear-off: "..savedOrder())
 wm:ChangeGroupProfile("OnProfileChanged")
 char.chatWindowGroups[key]={{members={"guild","party"},active="guild",rect=rect}}
 wm:RestoreWindowGroups()
 a=guild.tabGroup
end
assert(wm:JoinWindows(W,guild,party) and W.tabGroup==a and a.active==W,"insert into existing window")
assert(a.members[1]==guild and a.members[2]==W and a.members[3]==party)
-- Every tab owns a mark, and only the selected one owns the rule. The
-- hidden-list menu keeps its order and rejects a callback after reflow.
local function verifyStrip(owner,group)
 local width=owner.hub:GetWidth()
 local previous=owner.headerActionWidth
 local counts={G.unread,Party.unread}
 G.unread,Party.unread=3,5
 for _,available in ipairs({128,142,160,210,260,310,387,450}) do
   owner.headerActionWidth=width-available
   wm:GroupRefresh(owner)
   local more,last,n=owner.groupOverflow,0,0
   for _,btn in ipairs(owner.groupButtons) do
     assert(btn:IsVisible() and btn.tabX>=last and btn:GetWidth()>0,"overlapping group tab")
     last=btn.tabX+btn:GetWidth()
     local selected=btn.host==owner
     if selected then n=n+1 end
     assert((btn.selectionLine and btn.selectionLine:IsShown() or false)==selected,"wrong selection accent")
   end
   assert(n==1 and not owner.hubTitle:IsShown() and not owner.hubMark:IsShown(),"duplicate title")
   if more and more:IsShown() then
     local missing=#group.members-#owner.groupButtons
     assert(more.hiddenCount==missing and #more.omitted==missing,"overflow miscount")
     local total=0
     for _,entry in ipairs(more.omitted) do
       assert(not entry:IsVisible(),"hidden tab has a hit target")
       total=total+entry.unreadCount
     end
     assert(more.unreadCount==total,"overflow lost unreads")
     last=last+1+more:GetWidth()
   end
   assert(last<=available-20,"no drag space")
 end
 G.unread,Party.unread=counts[1],counts[2]
 owner.headerActionWidth=previous
 wm:GroupRefresh(owner)
end
verifyStrip(W,a)
assert(wm:SelectGroupTab(party));verifyStrip(party,a)
local roomChoices=wm.WindowChoices
local layouts=0
wm.WindowChoices=function(...)layouts=layouts+1;return roomChoices(...)end
wm:GroupRefresh(party)
wm.WindowChoices=roomChoices
assert(layouts<=1,"rescanned all the workspace names for every tab")
assert(wm:SelectGroupTab(guild));verifyStrip(guild,a)
G.unread=6
guild.groupTabButton:GetScript("OnClick")(guild.groupTabButton,"LeftButton")
assert(G.unread==0,"reselecting promoted chat should clear its badge")
wm.changingGroups=true
assert(not G:IsRoomConversationVisible(),"reparenting a grouped tab cannot mark hidden messages read")
wm.changingGroups=nil
local profile=Core.db.GetCurrentProfile and Core.db:GetCurrentProfile() or "Default"
local char=Core.db.char
local saved=char.chatWindowGroups[profile]
assert(#saved==1 and saved[1].active=="guild" and table.concat(saved[1].members,",")=="guild,whispers,party")
-- Switching profiles leaves the other layout intact. Returning restores
-- only live owners; a late member can rejoin after the roster is available.
local profileGetter=Core.db.GetCurrentProfile
Core.db.GetCurrentProfile=function()return "Other Layout" end
wm:ChangeGroupProfile("OnProfileChanged")
assert(not next(wm.windowGroups) and not W.tabGroup and g:IsVisible() and w:IsVisible() and p:IsVisible())
wm:RestoreWindowGroups()
assert(not W.tabGroup and char.chatWindowGroups[profile]==saved)
Core.db.GetCurrentProfile=profileGetter
w:Hide()
wm:RestoreWindowGroups()
assert(guild.tabGroup and #guild.tabGroup.members==2 and not W.tabGroup and not w:IsShown())
-- A restored trio can be a live pair with one late peer. Moving only
-- Guild must preserve Party's assignment with Whispers.
assert(wm:SeparateTab(guild,100,350))
w:Show()
wm:RestoreWindowGroups()
assert(not guild.tabGroup and W.tabGroup and W.tabGroup==party.tabGroup,"separation lost the surviving pending pair")
assert(wm:JoinWindows(guild,W,W) and #guild.tabGroup.members==3)
wm:ChangeGroupProfile("OnProfileChanged")
w:Hide()
wm:RestoreWindowGroups()
assert(guild.tabGroup and #guild.tabGroup.members==2)
assert(wm:SelectGroupTab(party))
wm:GroupGeometryChanged(party)
local partial=char.chatWindowGroups[profile][1]
assert(partial.active=="party" and table.concat(partial.members,",")=="guild,whispers,party","early save forgot a late member")
w:Show()
wm:RestoreWindowGroups()
assert(party.tabGroup and party.tabGroup.active==party and W.tabGroup==party.tabGroup,"late arrival stole selection")
assert(wm:SelectGroupTab(guild))
a=guild.tabGroup
assert(a and W.tabGroup==a and a.active==guild and a.members[2]==W and #a.members==3 and not w:IsVisible(),"late tab failed to restore in order")
wm:RestoreWindowGroups()
assert(#wm.windowGroups==1 and a==guild.tabGroup)
-- A room waiting on login gets its selection back unless the player
-- explicitly picks a tab, even when that is the provisional selection.
for _,choose in ipairs({false,true}) do
 assert(wm:SelectGroupTab(W))
 wm:ChangeGroupProfile("OnProfileChanged")
 w:Hide()
 wm:RestoreWindowGroups()
 assert(guild.tabGroup.active==guild)
 wm:GroupGeometryChanged(guild)
 assert(char.chatWindowGroups[profile][1].active=="whispers","provisional selection replaced saved active")
 if choose then assert(wm:SelectGroupTab(guild)) end
 w:Show()
 wm:RestoreWindowGroups()
 a=guild.tabGroup
 assert(a.active==(choose and guild or W) and #a.members==3,"late restoration ignored explicit selection")
end
-- Both edges restore the group's full frame even if solo settings differ.
for _,direction in ipairs({"TOP","BOTTOM"}) do
 local before=a.rect.height
 guild.collapsedEdge=direction
 guild:SetMinimized(true,true)
 assert(guild.minimized and not w:IsVisible() and not p:IsVisible() and not guild.hubContent:IsVisible())
 guild:SetMinimized(false,true)
 assert(math.abs(g:GetHeight()-before)<.01 and g:IsVisible() and not p:IsVisible())
end
-- A moved collapsed header must determine the next tab's position, not
-- the dimensions of the one-row strip or the pre-move location.
for _,edge in ipairs({"TOP","BOTTOM"}) do
 guild.collapsedEdge=edge
 guild:SetMinimized(true,true)
 local ratio=1.25
 local originalScale,gLeft,gTop=g.GetEffectiveScale,g.GetLeft,g.GetTop
 local before=a.rect.height
 local x,y=165,602
 local top=edge=="BOTTOM" and (y-before)/ratio+g:GetHeight() or y/ratio
 function g:GetEffectiveScale()return UIParent:GetEffectiveScale()*ratio end
 guild:BeginHubMove(true)
 assert(guild.hubMoving,"collapsed title wouldn't move")
 function g:GetLeft()return x/ratio end
 function g:GetTop()return top end
 guild:StopHubMove(true)
 local rect=char.chatWindowGroups[profile][1].rect
 assert(math.abs(rect.left-x)<.001 and math.abs(rect.top-y)<.001 and math.abs(rect.height-before)<.001,
  edge.." collapsed move lost the saved expanded location")
 assert(wm:SelectGroupTab(party))
 local _,_,anchor,px,py=p:GetPoint()
 assert(anchor=="BOTTOMLEFT" and math.abs(px-x)<.001 and math.abs(py-y)<.001 and math.abs(p:GetHeight()-before)<.001,
  edge.." switch after collapsed drag did not use the moved frame")
 g.GetEffectiveScale,g.GetLeft,g.GetTop=originalScale,gLeft,gTop
 assert(wm:SelectGroupTab(guild))
end
local realLock=cfg.movementLocked
cfg.movementLocked=true
local oldWidth,oldHeight=g:GetWidth(),g:GetHeight()
wm:ToggleMaximized(guild)
assert(not guild.maximized and g:GetWidth()==oldWidth and g:GetHeight()==oldHeight,"locked member did not block maximize")
guild.roomResize:GetScript("OnMouseDown")(guild.roomResize,"LeftButton")
assert(not guild.roomResize.resizeState,"locked group resize")
assert(not wm:SetWindowPosition("guild","CENTER",0,0),"locked group moved from options")
assert(not wm:SetWindowDimension("guild","width",oldWidth+32),"locked group reported a false success")
assert(not wm:MinimizeGroup(guild) and a==guild.tabGroup and not party.tabMinimized,"locked member stranded")
cfg.movementLocked=realLock
assert(not wm:SetWindowDimension("party","width",oldWidth+32),"parked tab owns no visible geometry")
assert(wm:SetWindowDimension("guild","width",oldWidth+32) and g:GetWidth()==oldWidth+32)
assert(wm:SelectGroupTab(party) and p:GetWidth()==oldWidth+32)
assert(wm:SetWindowDimension("party","width",oldWidth) and p:GetWidth()==oldWidth)
assert(wm:SelectGroupTab(guild))
local oldTop,oldLeft=g:GetTop(),g:GetLeft()
local soloWidth,soloPoint=cfg.hubWidth,cfg.hubPoint
wm:ToggleMaximized(guild)
assert(g:GetWidth()>oldWidth and a.rect.width==g:GetWidth(),"group maximize failed")
assert(wm:SelectGroupTab(party))
wm:ToggleMaximized(party)
assert(p:GetWidth()==oldWidth and p:GetHeight()==oldHeight and math.abs(p:GetLeft()-oldLeft)<.1
 and math.abs(p:GetTop()-oldTop)<.1 and not party.maximized,"shared restore did not follow tabs")
assert(cfg.hubWidth==soloWidth and cfg.hubPoint==soloPoint and not cfg.roomRestore,"group replaced solo restore position")
assert(wm:SelectGroupTab(guild))
local wasCombat=combat;combat=true
assert(not wm:MinimizeGroup(guild) and not wm:SelectGroupTab(party) and not wm:SeparateTab(W,150,330))
assert(#wm.windowGroups==1 and a.active==guild)
combat=wasCombat
assert(wm:JoinWindows(party,W,guild) and a.members[1]==party and a.members[2]==guild and a.members[3]==W,"reorder within group")
assert(wm:SeparateTab(W,130,320) and not W.tabGroup and w:IsVisible() and #a.members==2)
assert(wm:SelectGroupTab(guild))
local old,oldHeight=g:GetWidth(),g:GetHeight()
assert(wm:SeparateTab(guild,200,350) and not guild.tabGroup and not party.tabGroup and p:IsVisible() and g:IsVisible())
assert(p:GetWidth()==old and p:GetHeight()==oldHeight and not wm:IsParked(party),"last member moved")
assert(not next(wm.windowGroups),"orphan group")
-- Restore the three test shells, independently of the application reset path.
for host,values in pairs(original) do
 local f=host.hub
 f:SetSize(values[1],values[2]); f:ClearAllPoints(); f:SetPoint(unpack(values,3))
 host:SaveHubGeometry();host:LayoutHub()
end
Party:CloseRoom()
""")
