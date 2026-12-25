exec(open('work/test_editmode099.py',encoding='utf-8').read())
lua.execute('''
eui.editDisabled=nil
local registry={}
EllesmereUI={_ELEMENT_SETTINGS_MAP={},RegisterUnlockElements=function(_,list)for _,e in ipairs(list)do registry[e.key]=e end end,
 UnregisterUnlockElement=function(_,key)registry[key]=nil end,
 RegisterUnlockModeListener=function()end}
local function slot(id)
 local f=CreateFrame("Frame","ChatFrame"..id,UIParent);f.isDocked=false
 return {active=true,chatFrame=f,temporary=false,detachedLayout={container=CreateFrame("Frame",nil,UIParent)}}
end
local unused,real=slot(9),slot(3)
ui.state.windows={ChatFrame9=unused,ChatFrame3=real}
local open=true
FCF_GetChatWindowInfo=function(id)return id==3 and "Guild" or "Chat "..id,12,1,1,1,false,id==3 and open end
assert(not eui:IsDetachedEditWindow(unused),"initialized unused slot treated as open")
assert(eui:IsDetachedEditWindow(real),"configured Guild window lost")
eui:SetupEditModeIntegration()
assert(registry.Sunder_ChatFrame3 and not registry.Sunder_ChatFrame9)
assert(not registry.Sunder_ChatFrame3.elementOptions,"unavailable options link was exposed")
registerEditShortcut(EllesmereUI)
eui:RefreshEditElements()
local link=assert(registry.Sunder_ChatFrame3.elementOptions,"late plugin registration lost options link")
checkEditShortcut(link,"windows","ChatFrame3")
-- Edit UI lists all active movers together. Qualify names only for display.
do
 local wm=Core.Components.WindowManager
 local rooms,oldName,oldTab=wm.chatRooms,W:HubSettings().name,ChatFrame3Tab
 local trade={editKey="Sunder_Trade",roomSettings="trade",CanEditRoom=function()return true end}
 trade.room={roomController=trade,hub=CreateFrame("Frame",nil,UIParent),WorkspaceName=function()return "Trade"end,
   HubSettings=function()return {}end}
 ChatFrame3Tab={Text={GetText=function()return "Trade"end}}
 local native,primary=registry.Sunder_ChatFrame3,registry.Sunder_Whispers_messages
 W:RenameWorkspace("Trade")
 local first,second=W:CreateWorkspace("Trade"),W:CreateWorkspace("trade")
 wm.chatRooms={trade=trade}
 local oldInfo,oldExtra=FCF_GetChatWindowInfo,ChatFrame8Tab
 ui.state.windows.ChatFrame8=slot(8)
 ChatFrame8Tab=ChatFrame3Tab
 FCF_GetChatWindowInfo=function(id)
   if id==8 then return "Trade",12,1,1,1,false,true end
   return oldInfo(id)
 end
 eui:RefreshEditElements()
 assert(registry.Sunder_Trade.label=="Trade" and native.label=="Detached: Trade" and primary.label=="Whispers: Trade",
   "Edit UI conflated Trade, renamed Whispers and detached chat")
 local extra=registry.Sunder_ChatFrame8
 assert(extra.label=="Detached: Trade (2)" and extra.getFrame()==ui.state.windows.ChatFrame8.chatFrame)
 local a,b=registry["Sunder_Whispers_"..first.hostId],registry["Sunder_Whispers_"..second.hostId]
 assert(a.label=="Whisper group: Trade" and b.label=="Whisper group: trade (2)" and a.getFrame()==first.hub and b.getFrame()==second.hub)
 assert(first:WorkspaceName()=="Trade" and second:WorkspaceName()=="trade" and W:WorkspaceName()=="Trade")
 wm.chatRooms,W:HubSettings().name,ChatFrame3Tab=rooms,oldName,oldTab
 ui.state.windows.ChatFrame8,FCF_GetChatWindowInfo,ChatFrame8Tab=nil,oldInfo,oldExtra
 local refresh=ui.RefreshChatFrameLayout
 ui.RefreshChatFrameLayout=function()end
 first:OpenMessages();second:OpenMessages()
 local left,bottom=UIParent.GetLeft,UIParent.GetBottom
 function UIParent:GetLeft()return 0 end
 function UIParent:GetBottom()return 0 end
 for _,host in ipairs({first,second})do
   local f=host.hub
   f:ClearAllPoints();f:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",100,800)
   function f:GetLeft()return (select(4,self:GetPoint()))end
   function f:GetTop()return select(5,self:GetPoint())+(self:GetPoint()=="BOTTOMLEFT" and self:GetHeight() or 0)end
 end
 second.hub:SetSize(570,320);second:SaveHubGeometry()
 local solo=first:HubSettings()
 solo.hubPoint,solo.hubX,solo.hubY="CENTER",35,45
 assert(wm:JoinWindows(first,second))
 local group=first.tabGroup
 local p=a.loadPosition()
 assert(p and p.point=="TOPLEFT" and p.relPoint=="BOTTOMLEFT" and p.x==group.rect.left and p.y==group.rect.top,
   "deferred resize replayed the active tab's solo anchor")
 a.applyPosition()
 assert(first.hub:GetPoint()=="TOPLEFT" and not a.isHidden() and b.isHidden() and not b.loadPosition())
 local function stale(element,host)
   local w,h,point=host.hub:GetWidth(),host.hub:GetHeight(),{host.hub:GetPoint()}
   element.setWidth(element.key,745);element.setHeight(element.key,499)
   element.savePosition(element.key,"CENTER","CENTER",29,45);element.clearPosition();element.applyPosition();element.onLiveMove()
   assert(host.hub:GetWidth()==w and host.hub:GetHeight()==h and host.hub:GetPoint()==point[1] and select(4,host.hub:GetPoint())==point[4])
 end
 eui:OnEllesmereEditSession(true)
 assert(not eui.editSession.views[second] and not second.hub:IsVisible() and not eui:WindowMatchKey(second.hub))
 stale(b,second)
 second:HubSettings().movementLocked=true
 stale(a,first)
 second:HubSettings().movementLocked=nil
 a.setHeight(a.key,428);a.setWidth(a.key,650)
 a.savePosition(a.key,"BOTTOMLEFT","BOTTOMLEFT",225,130)
 assert(group.rect.height==428 and group.rect.width==650 and group.rect.left==225 and group.rect.top==558)
 assert(wm:SelectGroupTab(second,true))
 assert(a.isHidden() and not a.loadPosition() and not b.isHidden() and second.hub:GetHeight()==428)
 stale(a,first)
 eui:RefreshEditElements()
 first:HubSettings().movementLocked=true
 eui:OnEllesmereEditSession(false,"discard")
 assert(first:HubSettings().movementLocked)
 first:HubSettings().movementLocked=nil
 assert(second.hub:GetHeight()==320 and second.hub:GetWidth()==570 and group.rect.height==320 and group.rect.width==570
   and group.rect.left==100 and group.rect.top==800,
   "discard lost the shared rectangle after a tab switch")
 eui:OnEllesmereEditSession(true)
 b.setHeight(b.key,396)
 b.savePosition(b.key,"BOTTOMLEFT","BOTTOMLEFT",152,156)
 eui:OnEllesmereEditSession(false,"save")
 assert(wm:SelectGroupTab(first,true) and first.hub:GetHeight()==396 and group.rect.height==396)
 assert(first.hub:GetLeft()==152 and first.hub:GetTop()==552)
 assert(solo.hubPoint=="CENTER" and solo.hubX==35 and solo.hubY==45)
 wm:RemoveGroupMember(first)
 UIParent.GetLeft,UIParent.GetBottom=left,bottom
 -- A native tab keeps its real frame and its header allowance. Parked
 -- callbacks cannot move the real slot, or persist a group's solo position.
 local frame,layout=real.chatFrame,real.detachedLayout
 local root=layout.container
 local dock=CreateFrame("Frame",nil,root)
 local host={nativeHeader=dock,nativeSource=function()return frame end,HubSettings=function()return wm:Settings("ChatFrame3")end}
 layout.dock,dock.collapseHost=dock,host
 local tab=CreateFrame("Button","ChatFrame3Tab",dock)
 local renderer=CreateFrame("Frame",nil,root)
 real.tab,real.slidingMessageFrame,dock.tab=tab,renderer,tab
 tab.chatFrame,tab.slidingMessageFrame,renderer.chatFrame,renderer.detachedContainer=frame,renderer,frame,root
 function root:GetHeight()return frame:GetHeight()+28 end
 function root:GetWidth()return frame:GetWidth()end
 local saved=FCF_SavePositionAndDimensions
 FCF_SavePositionAndDimensions=function()error("group overwrote native slot")end
 assert(wm:NativeGroupValid(host))
 local pair={members={host,first},active=first}
 first.tabGroup,host.tabGroup=pair,pair
 assert(native.isHidden() and not native.loadPosition() and not eui:WindowMatchKey(frame))
 stale(native,{hub=frame})
 pair.active=host
 assert(not native.isHidden() and a.isHidden())
 native.setHeight(native.key,344)
 assert(frame:GetHeight()==344 and pair.rect.height==372 and native.getFrame()==frame)
 first.tabGroup,host.tabGroup=nil,nil
 ChatFrame3Tab,FCF_SavePositionAndDimensions=oldTab,saved
 real.tab,real.slidingMessageFrame,layout.dock=nil,nil,nil
 ui.RefreshChatFrameLayout=refresh
 local preview=W.PreviewSettingsChanged
 W.PreviewSettingsChanged=preview or function()end
 W:RemoveWorkspace(first.hostId);W:RemoveWorkspace(second.hostId)
 W.PreviewSettingsChanged=preview
 eui:RefreshEditElements()
 assert(registry.Sunder_ChatFrame3==native and registry.Sunder_Whispers_messages==primary and primary.label==W:WorkspaceName())
end
-- A saved group can have no shell after login, or a hidden mover while
-- docked. Neither state gives its name to a different edit target.
do
 local wm,groups=Core.Components.WindowManager,Core.db.char.messageWorkspaces
 local oldInfo,oldTab=FCF_GetChatWindowInfo,ChatFrame3Tab
 local title="Mining"
 ChatFrame3Tab={Text={GetText=function()return title end}}
 FCF_GetChatWindowInfo=function(id)
   if id==3 then return title,12,1,1,1,false,true end
   return oldInfo(id)
 end
 for i,name in ipairs({"Ore","ore","Ore (2)"}) do
   local id="group"..(i+5)
   assert(not groups[id])
   groups[id]={name=name,hubWidth=540,hubHeight=340,hubPoint="CENTER",hubX=40*i,hubY=30}
 end
 local second=W:GetWorkspace("group7")
 second:OpenMessages()
 local native=registry.Sunder_ChatFrame3
 local mover,conflicts=nil,{}
 local function checkOwners()
   eui:RefreshEditElements()
   mover=mover or assert(registry.Sunder_Whispers_group7)
   assert(registry.Sunder_Whispers_group7==mover and registry.Sunder_ChatFrame3==native)
   local windows=wm:SizeWindows()
   local visible={}
   for key,element in pairs(registry) do
     if not element.isHidden() then
       local caption=element.label:lower()
       assert(not visible[caption],"Duplicate Edit UI label: "..element.label)
       visible[caption]=key
     end
   end
   for id,element in pairs({group7=mover,ChatFrame3=native}) do
     local win=assert(wm:SizeWindow(id,windows))
     assert(element.getFrame()==win.frame and win.frame and not element.isHidden())
     for _,other in ipairs(windows) do
       if other.id~=id and other.name:lower()==element.label:lower() then
         conflicts[#conflicts+1]="Edit UI "..id.." uses Windows label for "..other.id..": "..element.label.." (tab "..title..")"
       end
     end
   end
 end
 checkOwners()
 assert(not registry.Sunder_Whispers_group6,"enumeration opened a saved sibling")
 local first=W:GetWorkspace("group6")
 first:OpenMessages()
 checkOwners()
 first.inMain=true
 for _,alias in ipairs({"Mining","Ore","Ore (2)","Whisper group: Ore","Detached: Ore","General","Chat","Whispers"}) do
   title=alias
   checkOwners()
   assert(registry.Sunder_Whispers_group6.isHidden())
 end
 first.inMain=nil
 checkOwners()
 local preview=W.PreviewSettingsChanged
 W.PreviewSettingsChanged=preview or function()end
 for _,id in ipairs({"group6","group7","group8"}) do W:RemoveWorkspace(id) end
 W.PreviewSettingsChanged=preview
 FCF_GetChatWindowInfo,ChatFrame3Tab=oldInfo,oldTab
 eui:RefreshEditElements()
 assert(#conflicts==0,table.concat(conflicts,", "))
end
assert(not next(EllesmereUI._ELEMENT_SETTINGS_MAP),"private settings map was changed")
open=false;eui:RefreshEditElements()
assert(not registry.Sunder_ChatFrame3 and not EllesmereUI._ELEMENT_SETTINGS_MAP.Sunder_ChatFrame3,"closed slot left a mover")
-- General and rooms must preserve the restore rectangle while maximized.
local profile,main,room=Core.db.profile,registry.Sunder_Chat,registry.Sunder_Whispers_messages
local cfg=W:HubSettings()
local function blocked(element)
 element.setWidth(element.key,880);element.setHeight(element.key,520)
 element.savePosition(element.key,"BOTTOMLEFT","BOTTOMLEFT",5,6);element.clearPosition()
end
local width,height,anchor=profile.frameWidth,profile.frameHeight,profile.positionAnchor
local rw,rh,rx=cfg.hubWidth,cfg.hubHeight,cfg.hubX
profile.mainChatRestore={width=620,height=385,anchor=anchor}
W.maximized=true;cfg.roomRestore={hubWidth=615,hubHeight=315}
eui:OnEllesmereEditSession(true)
assert(main.sizeNote and room.sizeNote,"maximized movers did not explain disabled sizing")
blocked(main);blocked(room)
assert(profile.frameWidth==width and profile.frameHeight==height and profile.positionAnchor==anchor)
assert(cfg.hubWidth==rw and cfg.hubHeight==rh and cfg.hubX==rx)
eui:OnEllesmereEditSession(false,"discard")
assert(profile.mainChatRestore.width==620 and cfg.roomRestore.hubHeight==315)
profile.mainChatRestore=nil;W.maximized=false;cfg.roomRestore=nil
eui:RefreshEditElements()
assert(not main.sizeNote and not room.sizeNote)
assert(W.minimized)
local compact=W.hub:GetHeight()
room.setWidth(room.key,870);room.setHeight(room.key,530)
local normalW,normalH=room.getSize()
assert(normalW==870 and normalH==530 and cfg.hubHeight==530 and cfg.hubWidth==870,"missing expanded room size")
assert(W.minimized and W.hub:GetHeight()==compact,"external edit stretched collapsed presentation")
room.setHeight(room.key,nil)
assert(cfg.hubHeight==530,"empty match callback persisted compact height")
W:SetMinimized(false,true)
W.hub:Hide()
W.hub:SetHeight(310)
room.setWidth(room.key,875)
assert(not W.hub:IsShown() and cfg.hubWidth==875 and cfg.hubHeight==530,"hidden frame overrode saved height")
room.setWidth(room.key,870)
W.hub:Show()
W:SetMinimized(true,true)
rx=cfg.hubX
W.previewActive=true;eui:RefreshEditElements()
assert(room.isHidden() and not eui:WindowMatchKey(W.hub))
blocked(room)
assert(cfg.hubWidth==870 and cfg.hubHeight==530 and cfg.hubX==rx,"preview edited real geometry")
W.previewActive=nil;eui:RefreshEditElements()
assert(registry.Sunder_Whispers_messages==room and not room.isHidden())
-- A stale room mover can receive callbacks while General owns its frame.
-- Keep the registration (and its links) but expose only the floating size.
do
 local wm=Core.Components.WindowManager
 local w,h=W.hub:GetWidth(),W.hub:GetHeight()
 local saved,originalPoint=cfg.hubPoint,{W.hub:GetPoint(1)}
 local root=CreateFrame("Frame",nil,UIParent)
 cfg.hubPoint="CENTER"
 local function resizeNotification()
  -- Ellesmere can replay a saved CENTER after the hidden element has docked.
  local p=room.loadPosition(room.key)
  if p and p.point=="CENTER" and p.relPoint=="CENTER" then
   W.hub:ClearAllPoints()
   W.hub:SetPoint("CENTER",UIParent,"CENTER",p.x,p.y)
  end
  local point,relative=W.hub:GetPoint(1)
  assert(point=="TOPLEFT" and relative==root,"Ellesmere moved a mounted room back to its floating position")
 end
 W.minimized=nil
 for _,mode in ipairs({"dockTransition","inMain"})do
  W[mode]=true
  W.hub:ClearAllPoints()
  W.hub:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
  resizeNotification()
  eui:RefreshEditElements()
  assert(registry.Sunder_Whispers_messages==room and room.isHidden() and not main.isHidden())
  assert(not eui:WindowMatchKey(W.hub) and not wm:CanPositionWindow("messages"))
  assert(wm:SetWindowLocked("messages",true) and wm:SetWindowLocked("messages",false))
  blocked(room);room.applyPosition()
  resizeNotification()
  local fw,fh=room.getSize()
  assert(fw==870 and fh==530 and cfg.hubX==rx,"mover sampled or edited General's rectangle")
  assert(W.hub:GetWidth()==w and W.hub:GetHeight()==h,"stale mover changed the docked frame")
  W[mode]=nil
 end
 local released=room.loadPosition(room.key)
 assert(released and released.point=="CENTER" and released.x==rx,"lost floating position on Pop out")
 cfg.hubPoint=saved
 W.hub:ClearAllPoints()
 W.hub:SetPoint(unpack(originalPoint))
 W.minimized=true
 eui:RefreshEditElements()
 assert(registry.Sunder_Whispers_messages==room and not room.isHidden())
end
room.setWidth(room.key,rw);room.setHeight(room.key,rh)
local wm=Core.Components.WindowManager
-- Expanding for Edit UI temporarily takes a minimized room off General.
local oldStrip,oldRoot=wm.RefreshMinimizedTabs,ui.container
wm.RefreshMinimizedTabs=function()end
ui.container=ui.container or CreateFrame("Frame",nil,UIParent)
wm:SetTabMinimized(W,true)
for _,action in ipairs({"discard","save"})do
 eui:OnEllesmereEditSession(true)
 assert(not W.minimized and W.hub:IsShown() and not W.inMain and not W.tabMinimized)
 room.setHeight(room.key,471)
 eui:OnEllesmereEditSession(false,action)
 assert(W.tabMinimized and wm.minimizedHosts[W] and W.minimized and not W.hub:IsShown(),"Edit UI lost the General tab on "..action)
 assert(cfg.hubHeight==(action=="save" and 471 or rh),"Edit UI lost expanded geometry on "..action)
end
wm:RemoveMinimizedTab(W)
ui.container=oldRoot;wm.RefreshMinimizedTabs=oldStrip
W:SetMinimized(false,true);W.hub:Show()
local oversize=UIParent:GetWidth()+500
W.hub:SetWidth(oversize);W:SaveHubGeometry()
eui:OnEllesmereEditSession(true)
room.setWidth(room.key,850)
main.setWidth(main.key,830)
wm:Settings("main").movementLocked=true
eui:OnEllesmereEditSession(false,"discard")
assert(cfg.hubWidth==oversize,"discard applied screen bounds to an existing window")
assert(profile.frameWidth==width and wm:Settings("main").movementLocked,"discard lost geometry after locking")
wm:Settings("main").movementLocked=nil
room.setWidth(room.key,rw);room.setHeight(room.key,rh)
W:SetMinimized(true,true)
-- Roster rooms persist restore geometry beside the settings table.
local previous=wm.chatRooms
local roster={frame={},editKey="Sunder_GuildChat",roomSettings="guild"}
local host={roomController=roster,hub=CreateFrame("Frame",nil,UIParent)}
local settings,state={hubWidth=1000,hubHeight=660},{roomRestore={hubWidth=650,hubHeight=390}}
host.hub:SetSize(1000,660);host.hub.sunderWindowHost=host
function host:WorkspaceName()return "Guild"end
function host:HubSettings()return settings end
function roster:RoomGeometry()return settings,state end
function roster:IsRoom(f)return f==self.frame end
roster.room=host;wm.chatRooms={guild=roster}
eui:RefreshEditElements()
local guild=assert(registry.Sunder_GuildChat)
assert(guild.sizeNote)
blocked(guild)
assert(host.hub:GetWidth()==1000 and state.roomRestore.hubWidth==650)
wm.chatRooms=previous;eui:RefreshEditElements()
local frame=unused.chatFrame;unused.temporary=true;frame.inUse=false
assert(not eui:IsDetachedEditWindow(unused),"retired temporary slot exposed")
frame.inUse=true;assert(eui:IsDetachedEditWindow(unused),"live temporary conversation lost")
W.records[frame]={placement="hub"};assert(not eui:IsDetachedEditWindow(unused),"grouped conversation duplicated as detached mover")
W.records[frame].placement="detached";assert(eui:IsDetachedEditWindow(unused))
local first=W.records[frame]
first.saved={x=11}
frame.isTemporary=true;frame:SetSize(550,310)
function frame:GetLeft()return UIParent:GetLeft()+select(4,self:GetPoint())end
function frame:GetBottom()return UIParent:GetBottom()+select(5,self:GetPoint())end
local refresh,layouts=ui.RefreshChatFrameLayout,0
function ui:RefreshChatFrameLayout(target)assert(target==frame);layouts=layouts+1 end
eui:RefreshEditElements()
local mover=assert(registry.Sunder_ChatFrame9)
local wm=Core.Components.WindowManager
assert(not eui:WindowMatchOwner(frame,"width"),"absent optional API claimed width")
assert(eui:WindowMatchKey(frame)==mover.key and eui:WindowMatchKey(ui.moverFrame)=="Sunder_Chat")
assert(eui:WindowMatchKey(W.hub)=="Sunder_Whispers_messages")
EllesmereUI.GetWidthMatchTarget=function(key)return key=="Sunder_Chat" and "Map" or key==mover.key and "Meter" end
EllesmereUI.GetHeightMatchTarget=function(key)return key=="Sunder_Whispers_messages" and "Bars" end
EllesmereUI.GetBarLabel=function(key)if key=="Meter" then return "Damage meter" end end
local label,target=eui:WindowMatchOwner(frame,"width")
assert(label=="Damage meter" and target=="Meter" and not eui:WindowMatchOwner(frame,"height"))
assert(eui:WindowMatchOwner(ui.moverFrame,"width")=="Map" and eui:WindowMatchOwner(W.hub,"height")=="Bars")
local original=W.workspaces.messages
W.workspaces.messages={}
assert(not eui:WindowMatchOwner(W.hub,"height"),"retired workspace kept external ownership")
W.workspaces.messages=original
EllesmereUI.GetHeightMatchTarget=function()error("missing capability")end
assert(not eui:WindowMatchOwner(frame,"height"))
local pw,ph=mover.getMatchPad(mover.key)
local fw,fh=mover.getSize(mover.key)
assert(pw==0 and ph==28 and fw==550 and fh==310,"match padding changed native owner dimensions")
local oldCanEdit,oldChanged=wm.CanEditSizeAxis,wm.WindowGeometryChanged
local changes,blocked=0,"height"
function wm:CanEditSizeAxis(owner,axis,external)
 if owner==frame then assert(external==true);return axis~=blocked end
 return true
end
function wm:WindowGeometryChanged(owner)
 if owner==frame then
  changes=changes+1
  if changes==1 then mover.setWidth(mover.key,950)end
 end
end
mover.setHeight(mover.key,380)
assert(frame:GetHeight()==310 and changes==0,"Ellesmere overrode a Sunder match")
blocked=nil
local replacement={placement="detached",key="replacement",saved={x=25}}
W.records[frame]=replacement
eui:RefreshEditElements()
assert(registry.Sunder_ChatFrame9==mover,"reused slot duplicated its mover")
mover.savePosition(mover.key,"BOTTOMLEFT","BOTTOMLEFT",35,45)
assert(first.saved.x==11 and replacement.saved.x==35 and replacement.saved.y==45,"mover saved the retired conversation")
mover.setWidth(mover.key,640);mover.setHeight(mover.key,390)
assert(changes==3,"external position or size did not notify the current owner")
assert(not first.saved.width and not first.saved.height and replacement.saved.width==640 and replacement.saved.height==390)
assert(Core.db.char.whisperLayouts.replacement.x==35 and Core.db.char.whisperLayouts.replacement.width==640)
-- Discard belongs to the current occupant, even when a slot changes hands
-- between two Edit UI refreshes or immediately before leaving Edit UI.
eui:OnEllesmereEditSession(true)
local nextRecord={placement="detached",key="next",saved={x=120}}
W.records[frame]=nextRecord
frame:SetSize(690,410);frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",120,130)
eui:RefreshEditElements()
mover.savePosition(mover.key,"BOTTOMLEFT","BOTTOMLEFT",155,170)
mover.setWidth(mover.key,780);mover.setHeight(mover.key,490)
eui:RefreshEditElements()
changes=0
eui:OnEllesmereEditSession(false,"discard")
assert(changes==1,"intermediate discard geometry escaped to linked windows")
wm.CanEditSizeAxis,wm.WindowGeometryChanged=oldCanEdit,oldChanged
assert(nextRecord.saved.x==120 and nextRecord.saved.y==130 and nextRecord.saved.width==690 and nextRecord.saved.height==410,
  "discard restored the wrong occupant or lost the original snapshot during refresh")
eui:OnEllesmereEditSession(true)
W.records[frame]=replacement
frame:SetSize(640,390);frame:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",35,45)
eui:OnEllesmereEditSession(false,"discard")
assert(replacement.saved.x==35 and frame:GetWidth()==640 and frame:GetHeight()==390 and select(4,frame:GetPoint())==35,
  "discard applied a stale snapshot before the next refresh")
-- A dock and re-detach can reuse both the record and the frame.
eui:OnEllesmereEditSession(true)
wm:ForgetWindowSize(frame:GetName())
frame:SetWidth(705)
eui:OnEllesmereEditSession(false,"discard")
assert(frame:GetWidth()==705,"discard applied a snapshot from before a dock")
frame:SetWidth(640)
local initialLayouts=layouts
local function checkStale(reason)
 assert(not eui:WindowMatchKey(frame) and not eui:WindowMatchOwner(frame,"width"))
 local before=Core.db.char.whisperLayouts
 mover.setWidth(mover.key,780);mover.setHeight(mover.key,460)
 mover.savePosition(mover.key,"BOTTOMLEFT","BOTTOMLEFT",65,90);mover.clearPosition();mover.applyPosition()
 assert(frame:GetWidth()==640 and frame:GetHeight()==390 and select(4,frame:GetPoint())==35 and layouts==initialLayouts,
   "stale mover changed frame geometry after "..reason)
 assert(Core.db.char.whisperLayouts==before and replacement.saved.x==35 and first.saved.x==11,
   "stale mover saved geometry after "..reason)
end
replacement.placement="hub";checkStale("grouping");replacement.placement="detached"
ui.state.windows.ChatFrame9=nil;checkStale("slot removal");ui.state.windows.ChatFrame9=unused
frame.inUse=false;assert(not eui:IsDetachedEditWindow(unused))
checkStale("retirement")
frame.isDocked=true;frame.inUse=true;assert(not eui:IsDetachedEditWindow(unused))
checkStale("docking")
EllesmereUI.GetWidthMatchTarget=nil;EllesmereUI.GetHeightMatchTarget=nil
ui.RefreshChatFrameLayout=refresh
''')
print('Edit registration filtering passed: unused built-in slots, native open/closed metadata, dynamic mover removal, retired temporary frames, live detached conversations and grouped/docked exclusions.')

# Installed Ellesmere NotifyElementResized re-applies saved CENTER positions
# outside Edit UI, including ownsPosition registrations. Exercise that callback
# contract through the real registration and real shared grip while held.
lua.execute("""
local oldGetLeft,oldGetTop=UIParent.GetLeft,UIParent.GetTop
function UIParent:GetLeft()return 0 end
function UIParent:GetTop()return 1080 end
local oldRegistry=EllesmereUI.RegisterUnlockElements
local entry
EllesmereUI.RegisterUnlockElements=function(_,list)entry=list[1]end
for _,savedPoint in ipairs({"CENTER","TOPLEFT","BOTTOMRIGHT"})do
 for _,scale in ipairs({.5,1,1.5})do
  local frame=CreateFrame("Frame",nil,UIParent)
  frame:SetSize(600,300)
  function frame:GetEffectiveScale()return scale end
  function frame:GetLeft()
   local p,_,_,x=self:GetPoint()
   return p=="TOPLEFT" and x or 960/scale+(x or 0)-self:GetWidth()/2
  end
  function frame:GetTop()
   local p,_,_,_,y=self:GetPoint()
   return p=="TOPLEFT" and 1080/scale+y or 540/scale+(y or 0)+self:GetHeight()/2
  end
  frame:SetPoint("CENTER",UIParent,"CENTER",0,0)
  local stored={point=savedPoint,relPoint=savedPoint,x=0,y=0}
  local applyCount=0
  eui:AddEditElement("resize_probe_"..savedPoint..scale,"Probe",frame,"Whispers",
   function(w)frame:SetWidth(w)end,function(h)frame:SetHeight(h)end,function()end,
   function()return stored end,function()applyCount=applyCount+1;frame:ClearAllPoints();frame:SetPoint(stored.point,UIParent,stored.relPoint,stored.x,stored.y)end)
  local element=entry
  local function notify()
   local p=element.loadPosition()
   if p.point=="CENTER" and p.relPoint=="CENTER" then
    frame:ClearAllPoints();frame:SetPoint("CENTER",UIParent,"CENTER",p.x,p.y)
   end
  end
  frame:HookScript("OnSizeChanged",notify)
  local left,top=frame:GetLeft(),frame:GetTop()
  local finished=0
  local handle=Core.Components.CreateResizeHandle(frame,{
   allowed=function()return true end,begin=function()return frame,frame:GetWidth(),frame:GetHeight()end,
   apply=function(w,h)frame:SetSize(w,h);element.applyPosition()end,
   finish=function()local p,_,rp,x,y=frame:GetPoint();stored={point=p,relPoint=rp,x=x,y=y};finished=finished+1 end})
  mouseDown=true;cursorX,cursorY=100,100
  handle.scripts.OnMouseDown(handle,"LeftButton")
  assert(frame.sunderResizeState==handle.resizeState)
  for _,delta in ipairs({20,60,10})do
   cursorX,cursorY=100+delta*scale,100-delta*scale
   handle:UpdateResize();notify() -- include deferred/throttled notifications
   assert(frame:GetPoint()=="TOPLEFT","resize notification restored saved anchor")
   assert(math.abs(frame:GetLeft()-left)<.001 and math.abs(frame:GetTop()-top)<.001,"center-screen grip moved fixed corner")
   assert(frame:GetWidth()==600+delta and frame:GetHeight()==300+delta)
   assert(applyCount==0,"position replay ran during resize")
  end
  handle.scripts.OnMouseUp(handle,"LeftButton")
  notify()
  assert(not frame.sunderResizeState and not handle.resizeState and finished==1)
  assert(element.loadPosition().point=="TOPLEFT" and frame:GetPoint()=="TOPLEFT")
  element.applyPosition();assert(applyCount==1,"normal position restore remained suppressed")
  handle.scripts.OnMouseDown(handle,"LeftButton");handle.scripts.OnHide(handle)
  assert(not frame.sunderResizeState and finished==2,"hidden handle leaked resize ownership")
 end
end
EllesmereUI.RegisterUnlockElements=oldRegistry
UIParent.GetLeft,UIParent.GetTop=oldGetLeft,oldGetTop
""")
print('Ellesmere normal-grip regression passed: saved center/edge anchors, held/reverse resize, deferred replay, scales, release and hide cleanup.')

# An unnamed or unreadable tab must not expose a frame identifier in any host.
from work.settings_fixture import settings_runtime

settings_runtime().execute("""
local frame = {GetName=function() return "ChatFrame9" end, SetClampedToScreen=function() end}
modules.UIManager.state = {windows={{active=true, chatFrame=frame, detachedLayout={}}}}
local title, configured
ChatFrame9Tab = {Text={GetText=function() return title end}}
function FCF_GetChatWindowInfo() return configured,12,1,1,1,false,true end
function canaccessvalue(value) return value ~= "restricted" end
local movers = {}
EllesmereUI = {RegisterUnlockElements=function(_, list)
  for _, element in ipairs(list) do movers[element.key]=element end
end}
local function check(expected, opacityName)
  modules.Ellesmere:RefreshEditElements()
  local mover = assert(movers.Sunder_ChatFrame9, "Edit UI lost the native slot key")
  local labels = options.args.chat.args.visibility.args.windows.values()
  assert(modules.ChatCopy.GetFrameLabel(frame)==expected, "Unexpected copy/search label for "..expected)
  assert(mover.label==expected, "Unexpected Edit UI label for "..expected)
  assert(labels["native:ChatFrame9"]=="Detached: "..(opacityName or expected),
    "Opacity picker lost the window's display name or native slot key")
end
check("Chat window 9")
title, configured, frame.name = "", "", "ChatFrame9"
check("Chat window 9")
title, configured, frame.name = "restricted", "restricted", "restricted"
check("Chat window 9")
title, configured, frame.name = "Trade & cities", "Trade", "Old tab name"
check("Trade & cities", "Trade")
title, configured = nil, nil
check("Old tab name")
local sibling={GetName=function() return "ChatFrame7" end, SetClampedToScreen=function() end}
modules.UIManager.state.windows[2]={active=true,chatFrame=sibling,detachedLayout={}}
title,configured="Ore","Ore"
ChatFrame7Tab={Text={GetText=function() return title end}}
for _,name in ipairs({"Ore","Detached: Ore","Ore (2)","Mining"}) do
  if name=="Mining" then ChatFrame7Tab,ChatFrame9Tab=nil,nil end
  title,configured=name,name
  modules.Ellesmere:RefreshEditElements()
  local labels=options.args.chat.args.visibility.args.windows.values()
  local manager=core.Components.WindowManager
  for _,target in ipairs({frame,sibling}) do
    local slot=target:GetName()
    local mover=movers["Sunder_"..slot]
    local win=manager:SizeWindow(slot)
    assert(mover.getFrame()==target and win.frame==target)
    assert(mover.label==labels[win.opacityID] and mover.label==win.name,mover.label.." vs "..labels[win.opacityID])
  end
  assert(movers.Sunder_ChatFrame7.label~=movers.Sunder_ChatFrame9.label)
end
""")
print('Native window labels passed for copy, search, opacity and Edit UI with stable slot keys.')
