from work.guild_fixture import lua, root

lua.execute("""
assert(openCalls==1 and G.frame and G.frame.editBox.inputType=="GUILD" and G.frame.editBox.stickyType=="GUILD")
assert(G.frame.groups.GUILD and not G.frame.groups.SAY and not G.frame.channels.General)
assert(not G.frame.isDocked and G.frame:GetWidth()==760 and savedGeometry)
assert(G.onlineCount==4 and G.totalCount==5 and #G.filtered==4)
assert(G.filtered[1].name=="Zara Ember" and G.filtered[2].name=="Anne Vale" and G.filtered[3].name=="Bob Stone")
assert(G.rows[1].rank:GetText()=="Guild Master · Keeps the hearth warm" and G.rows[1].note:GetText()=="Keeps the hearth warm")
for _,member in ipairs(G.members)do assert(not member.officerNote and member.note~="OFFICER SECRET")end
local window=ui:GetChatWindow(G.frame)
assert(window.slidingMessageFrame.layoutWidth==760-G.panel:GetWidth() and G.panel:GetWidth()<=210 and window.editBox:GetParent()==G.column)
assert(window.slidingMessageFrame.sharedFullSurface and window.slidingMessageFrame.keepRoomMessages)
local smf=window.slidingMessageFrame
smf.gapBackground=CreateFrame("Frame",nil,UIParent)
local oldGapDriver=function()end;smf.gapBackground:SetScript("OnUpdate",oldGapDriver)
function smf:UpdateGapBackground()end
ui:RefreshChatFrameLayout(G.frame);assert(not smf.gapBackground:GetScript("OnUpdate"),"guild backdrop kept an idle frame driver")
G.frame.isDocked=true;ui:RefreshChatFrameLayout(G.frame)
assert(not G.frame.isDocked and not smf.gapBackground:GetScript("OnUpdate"),"managed room fell back to the rejected native shell")
G.frame.isDocked=false;ui:RefreshChatFrameLayout(G.frame)
-- The room uses the Whispers title drag and cancelable core collapse.
local h=G.room
do
 local p=Core.db.profile
 local message,tab,match=p.messageFontSize,p.tabFontSize,cfg.hubMatchChat
 local row=G.rows[1]
 local function expect(title,member)
   G:LayoutRoomChrome()
   ui:RefreshChatFrameLayout(G.frame)
   assert(select(2,h.hubTitle:GetFont())==title and select(2,h.unreadBadge:GetFontString():GetFont())==title,
     "Guild header ignored the shared title size")
   assert(G.rows[1]==row and select(2,row.name:GetFont())==member and select(2,row.details:GetFont())<member,
     "Guild member names did not reflow in place")
   assert(row:GetHeight()==member+select(2,row.details:GetFont())+9)
 end
 p.messageFontSize,p.tabFontSize,cfg.hubMatchChat=16,11,false
 expect(16,16)
 local manager=Core.Components.WindowManager
 local supporting=manager:PersonDetailSize(W)
 p.memberListFontSize=25;expect(16,25)
 assert(manager:PersonDetailSize(W)==supporting,"member font enlarged fixed-size Guild and search controls")
 p.windowTitleFontSize=10;p.messageFontSize=17;expect(10,25)
 p.memberListFontSize=0;expect(10,17)
 p.windowTitleFontSize=0;expect(17,17)
 p.messageFontSize,p.tabFontSize,cfg.hubMatchChat=message,tab,match
 G:LayoutRoomChrome();ui:RefreshChatFrameLayout(G.frame)
end
assert(h.hubChrome and not h.hubGrip and h.minimizeButton and h.hubActionButtons.Maximize)
assert(h.roomStructure and h.roomStructure.divider:IsVisible() and #h.roomStructure.edges==4)
assert(h.roomResize:GetFrameLevel()>h.hubChrome:GetFrameLevel(),"resize corner was covered by native content")
assert(G.searchPlaceholder:GetText()~="" and G.conversationLabel:GetText()~="")
assert(Core.Components.CreateRoomChrome and Core.Components.SetRoomMinimized)
local previousPreview,previousBody=W.previewActive,W.previewBody
W.previewActive=true;W.previewBody=CreateFrame("Frame",nil,UIParent)
local fullHeight=h.hub:GetHeight()
h:SetMinimized(true,true);assert(h.hub:GetHeight()==h:HeaderHeight() and not h.hubContent:IsShown())
assert(not h.roomStructure.body:IsVisible() and not h.roomStructure.divider:IsVisible(),"collapsed room left body structure visible")
h:SetMinimized(false,true);assert(h.hub:GetHeight()==fullHeight and h.hubContent:IsShown())
assert(h.roomStructure.body:IsVisible() and h.roomStructure.divider:IsVisible())
assert(not h.previewActive and W.previewBody:IsShown(),"guild shell inherited or changed Whispers preview state")
W.previewActive=previousPreview;W.previewBody=previousBody
h:SetMinimized(true);local animate=h.hub:GetScript("OnUpdate");animate(h.hub,.08)
h:SetMinimized(false);animate=h.hub:GetScript("OnUpdate");animate(h.hub,.3)
assert(not h.minimized and not h.hub:GetScript("OnUpdate") and h.hub:GetHeight()==fullHeight)
G:ToggleMaximized();assert(h.maximized and h.hub:GetWidth()==math.min(1100,UIParent:GetWidth()-32))
G:ToggleMaximized();assert(not h.maximized and h.hub:GetHeight()==fullHeight and h.hub:GetWidth()==760)
Core.sunderMoverUnlocked=false
h.hubChrome:GetScript("OnDragStart")(h.hubChrome,"LeftButton");assert(h.hubMoving and h.hub.moving)
h.hubChrome:GetScript("OnDragStop")(h.hubChrome,"LeftButton");assert(not h.hubMoving and not h.windowMoveDriver:GetScript("OnUpdate"))
local toggleLock=h.movementLockButton:GetScript("OnClick")
toggleLock(h.movementLockButton);assert(h:HubSettings().movementLocked)
h.hubChrome:GetScript("OnDragStart")(h.hubChrome);assert(not h.hubMoving,"locked title moved")
toggleLock(h.movementLockButton);assert(not h:HubSettings().movementLocked)
h.hubChrome:GetScript("OnDragStart")(h.hubChrome);assert(h.hubMoving)
h.hubChrome:GetScript("OnDragStop")(h.hubChrome);assert(not h.hubMoving)
G:AcknowledgeMessages();assert(G.unread==0)
local manager=Core.Components.WindowManager
local pulse=manager.PulseUnreadIndicator
local pulses=0
manager.PulseUnreadIndicator=function(_,button)assert(button==h.unreadBadge);pulses=pulses+1 end
h:SetMinimized(true,true);G:OnGuildMessage("Test Guild Member");G:OnGuildMessage("Test Guild Member")
assert(G.unread==2 and h.unreadBadge:GetText()=="2" and pulses==2,"minimized guild messages were not counted")
h.unreadBadge:GetScript("OnClick")(h.unreadBadge)
if h.finishCollapse then h.finishCollapse()end
assert(G.unread==0 and not h.minimized and pulses==2,"unread click did not restore and acknowledge")
G:OnGuildMessage("Test Guild Member");assert(G.unread==0,"visible guild generated unread")
assert(pulses==2,"visible Guild delivery or acknowledgement pulsed the unread count")
manager.PulseUnreadIndicator=pulse
h.hub:Hide();G:OnGuildMessage("Test Guild Member");assert(G.unread==1)
h.hub:Show();G:AcknowledgeMessages()
local startingHeight=h.hub:GetHeight()
local oldBounds,guardedUpdates=h.UpdateTransitionBounds,0
function h:UpdateTransitionBounds()
 assert(self.collapseAnimation,"adapter entered layout outside transition guard")
 guardedUpdates=guardedUpdates+1
 oldBounds(self)
end
G:CollapseToward("BOTTOM");assert(h.minimized and h:HubSettings().minimizeEdge=="BOTTOM")
assert(h.hub:GetHeight()==startingHeight and h.hub:GetPoint()=="TOPLEFT","collapse moved to bottom anchor before animation")
local step=h.hub:GetScript("OnUpdate");step(h.hub,.12)
assert(guardedUpdates>0,"collapse tick did not refresh transition bounds")
h.UpdateTransitionBounds=oldBounds
assert(h.hub:GetHeight()<startingHeight and h.hub:GetHeight()>h:HeaderHeight(),"downward collapse did not interpolate")
assert(not h.unreadBadge.icon and h.unreadBadge:GetWidth()<50,"Guild count reserved space for a duplicate icon")
if h.finishCollapse then h.finishCollapse()end
h:SetMinimized(false,true);h:HubSettings().minimizeEdge="TOP"
assert(G.rowHeight<40,"member rows are still oversized")
local oldWhisper=W.OpenSavedFavorite;guildWhisper=nil
function W:OpenSavedFavorite(contact)guildWhisper=contact end
local row=G.rows[2];local memberKey=row.member.key
row:GetScript("OnClick")(row,"LeftButton")
assert(G.selectedMember==memberKey and row.selected and row.selectedFill:IsShown() and not guildWhisper,"selection opened a whisper or lacked persistent styling")
row:GetScript("OnDoubleClick")(row,"LeftButton");assert(guildWhisper and guildWhisper.key==memberKey)
guildWhisper=nil
row:GetScript("OnMouseDown")(row,"LeftButton");row:GetScript("OnClick")(row,"LeftButton")
row:GetScript("OnDoubleClick")(row,"LeftButton");assert(guildWhisper and guildWhisper.key==memberKey,"normal row double-click lost")
guildWhisper=nil
row:GetScript("OnMouseDown")(row,"LeftButton");row:GetScript("OnClick")(row,"LeftButton")
G.query="Bob";G:FilterRoster()
G.query="";G:FilterRoster()
assert(row:IsShown() and row.member.key==memberKey)
row:GetScript("OnMouseDown")(row,"LeftButton");row:GetScript("OnDoubleClick")(row,"LeftButton")
assert(not guildWhisper,"Guild double-click survived hiding and reusing the row")
W.OpenSavedFavorite=oldWhisper
G.query="alchemy";G:FilterRoster();assert(#G.filtered==1 and G.filtered[1].name=="Anne Vale")
G.query="";gp.offline=true;G:FilterRoster();assert(#G.filtered==5 and not G.filtered[5].online)
local whisper=W.OpenSavedFavorite;function W:OpenSavedFavorite(contact)guildWhisper=contact end
G:OpenWhisper(G.filtered[2]);assert(guildWhisper.target=="Anne Vale")
W.OpenSavedFavorite=whisper
local panel=G.panel
local filtered=G.filtered
assert(Core.Components.WindowManager:PeopleSidebarWidth(600)==130,"shared width drifted")
G.room.hub:SetWidth(500);ui:RefreshChatFrameLayout(G.frame)
assert(not G.compact and G.panel:GetWidth()<=190 and window.slidingMessageFrame.layoutWidth==500-G.panel:GetWidth())
do
 local divider=assert(h.peopleDivider,"expanded Guild roster needs a divider")
 local settings,original,height=h:HubSettings(),panel:GetWidth(),h.hub:GetHeight()
 assert(divider:IsShown() and not divider:GetScript("OnUpdate") and settings.peoplePaneWidth==nil)
 local cursor,pressed,x=GetCursorPosition,IsMouseButtonDown,original
 GetCursorPosition=function()return x,200 end
 IsMouseButtonDown=function()return true end
 divider:GetScript("OnMouseDown")(divider,"LeftButton")
 x=x+20
 divider:GetScript("OnUpdate")(divider,.02)
 assert(panel:GetWidth()==x and G.column.points.TOPLEFT.x==x and smf.layoutWidth==500-x,"Guild split failed to reflow while held")
 assert(h.hub:GetWidth()==500 and h.hub:GetHeight()==height)
 divider:GetScript("OnMouseUp")(divider,"LeftButton")
 assert(not divider:GetScript("OnUpdate") and settings.peoplePaneWidth==x)
 ui:RefreshChatFrameLayout(G.frame)
 assert(panel:GetWidth()==x)
 divider:GetScript("OnDoubleClick")(divider,"LeftButton")
 assert(settings.peoplePaneWidth==nil and panel:GetWidth()==original and smf.layoutWidth==500-original)
 divider:GetScript("OnMouseDown")(divider,"LeftButton")
 assert(divider:GetScript("OnUpdate"))
 GetCursorPosition,IsMouseButtonDown=cursor,pressed
end
G:ToggleRoster();assert(G.compact and not gp.rosterShown)
assert(not h.peopleDivider:IsShown() and not h.peopleDivider:GetScript("OnUpdate"),"compact Guild kept a live divider")
G:ToggleRoster();assert(not G.compact and gp.rosterShown)
assert(h.peopleDivider:IsShown())
G.room.hub:SetWidth(340);ui:RefreshChatFrameLayout(G.frame)
assert(not G.compact and G.panel:GetWidth()==130 and G.room.hub:GetWidth()>=Core.Components.WindowManager:MinimumWindowSize(G.room))
G:ToggleRoster();G:ToggleRoster();assert(not G.compact and gp.rosterShown)
G.room.hub:SetWidth(760);ui:RefreshChatFrameLayout(G.frame);assert(not G.compact and G.panel==panel)
local inherit=cfg.hubMatchChat;cfg.hubMatchChat=true;Core.db.profile.tabFontSize=32
G.room.hub:SetHeight(120);ui:RefreshChatFrameLayout(G.frame);assert(not G.compact and G.room.hub:GetHeight()>=Core.Components.WindowManager:RosterExpandedHeight(G.room),"minimum allowed a short large-font roster")
G:ToggleRoster();G:ToggleRoster();assert(not G.compact and G.room.hub:GetHeight()>120,"show roster did not recover a short room")
G.room.hub:SetHeight(380);ui:RefreshChatFrameLayout(G.frame);assert(not G.compact)
cfg.hubMatchChat=inherit;Core.db.profile.tabFontSize=13;ui:RefreshChatFrameLayout(G.frame)
G.frame.editBox:SetText("keep this draft");G.frame.editBox.inputType="OFFICER";G:Open()
assert(openCalls==1 and G.frame.editBox:GetText()=="keep this draft" and G.frame.editBox.inputType=="GUILD","reopen must restore Guild without changing the draft")
-- Roster work yields after 100 members; only viewport rows create controls.
roster={};for i=1,1000 do roster[i]={"Member "..i,"Rank",i%10,60,"Mage","City","Public note","SECRET",true,0,"MAGE"}end
rosterReads=0;G:RefreshRoster();assert(rosterReads==100,"roster scan did not yield")
drain();assert(#G.members==1000 and #G.rows<=256)
local originalHeight=UIParent.GetHeight
function UIParent:GetHeight()return 2160 end
G:ToggleMaximized()
assert(G.room.hub:GetHeight()<=720,"expanded reading view exceeded height cap")
G.room.hub:SetHeight(2000);ui:RefreshChatFrameLayout(G.frame)
assert(#G.rows>40 and #G.rows<=256,"maximized roster left a blank viewport after forty rows")
G:ToggleMaximized();UIParent.GetHeight=originalHeight
local shown=0;for _,row in ipairs(G.rows)do if row:IsShown()then shown=shown+1 end end
assert(shown<=math.ceil(G.scroll:GetHeight()/G.rowHeight)+1,"offscreen roster controls remained visible")
G.scroll:SetVerticalScroll(9000);G:RenderRoster();assert(#G.rows<=256 and G.rows[1].member)
assert(G.scroll.scrollRail:IsShown() and G.scroll.scrollRail:GetFrameLevel()>G.scroll:GetFrameLevel(),"overflow rail hidden under roster rows")
G.scroll.scrollRail.writeOffset(G.scroll,100);assert(G.scroll:GetVerticalScroll()==100)
do
 local rail=G.scroll.scrollRail
 for _,offset in ipairs({100.5,rail.maximum})do
  rail.writeOffset(G.scroll,offset)
  G.scroll:GetScript("OnVerticalScroll")(G.scroll,offset)
  assert(G.scroll:GetVerticalScroll()==offset)
 end
 local last=G.rows[#G.filtered-math.floor(rail.maximum/G.rowHeight)]
 assert(last:IsShown() and last.member==G.filtered[#G.filtered],"rail missed final member")
 assert(-last.points.TOPLEFT.y+last:GetHeight()-rail.maximum==G.scroll:GetHeight())
end
G.scroll:SetVerticalScroll(9000)
G:FilterRoster(false);assert(G.scroll:GetVerticalScroll()==9000,"roster refresh jumped to the top")
rosterReads=0;G:RefreshRoster();currentGuildName="Different Guild";G.members={};G.filtered={};drain()
assert(#G.members==0,"stale guild scan applied after guild change")
currentGuildName="Test Guild";G.currentGuild="Test Guild@Forever"
-- Recent local history excludes officer messages, caps storage, keeps receive times.
local frame=G.frame;frame.history={}
GUILD_MOTD_TEMPLATE="Guild Message of the Day: %s"
frame.history={{text="Guild Message of the Day: old notice",typeID=40}}
G:SaveHistory();assert(#Core.db.char.guildRoomHistory.lines==0,"startup notice persisted")
do
 local read,mod=frame.GetMessageInfo,Core.GetModule
 local tp={IsOwnChatLine=function(_,value,kind,line)return line==72 end}
 function Core:GetModule(name,...)if name=="TextProcessing"then return tp end;return mod(self,name,...)end
 frame.history={{text="Other"},{text="Own"}}
 function frame:GetMessageInfo(index)
  if index==1 then return "Other",1,1,1,40,0,72,"CHAT_MSG_GUILD",{[11]=91} end
  return "Own",1,1,1,40,0,91,"CHAT_MSG_GUILD",{[11]=72}
 end
 G:SaveHistory()
 frame.GetMessageInfo,Core.GetModule=read,mod
 local lines=Core.db.char.guildRoomHistory.lines
 assert(not lines[1].own and lines[2].own,"Guild recall mistook a history ID for a sender line")
end
Core.db.char.guildRoomHistory={key=G.currentGuild,lines={{"Guild Message of the Day: old notice",1,1,1,typeID=40},{"repeated",1,1,1,typeID=40},{"repeated",1,1,1,typeID=40}}}
frame.history={{text="Guild Message of the Day: current notice",typeID=40}}
G.restoredFrame=nil;G:RestoreHistory();drain()
assert(#frame.history==3 and frame.history[1].text=="repeated" and frame.history[2].text=="repeated","MOTD replay or genuine repeat loss")
-- The native buffer has only uptime for one older line and no date for another.
local oldClock=GetServerTime
function GetServerTime()return 1800000000 end
local origin=now;now=20000
frame.history={{text="earlier",typeID=40,timestamp=5600},{text="unknown",typeID=40}}
G:SaveHistory()
local known=1800000000-14400
local lines=Core.db.char.guildRoomHistory.lines
assert(lines[1].receivedAt==known and not lines[2].receivedAt)
frame.history={};G.restoredFrame=nil
local backfill=frame.BackFillMessage
frame.BackFillMessage=function(self,...)
 backfill(self,...);self.history[1].timestamp=now;self.history[1].serverTime=GetServerTime()
end
G:RestoreHistory();drain();G:SaveHistory()
lines=Core.db.char.guildRoomHistory.lines
assert(lines[1].receivedAt==known and not lines[2].receivedAt,"replay time leaked into Guild recall")
frame.BackFillMessage=backfill;now=origin;GetServerTime=oldClock
frame.history={}
for i=1,230 do frame.history[i]={text="guild line "..i,typeID=i%2==0 and 40 or 41,serverTime=1000+i}end
G:SaveHistory();local saved=Core.db.char.guildRoomHistory
assert(saved.key=="Test Guild@Forever" and #saved.lines==100)
local priorProfile=Core.db.profile
Core.db.profile={}
G:SaveHistory();assert(Core.db.char.guildRoomHistory==saved,"shutdown replaced retained history")
Core.db.profile=priorProfile
for _,line in ipairs(saved.lines)do assert(line.typeID==40)end
frame.history={};G.restoredFrame=nil;G:RestoreHistory();assert(#frame.history==12)
drain();assert(#frame.history==100 and frame.history[1].serverTime==1032)
G:RestoreHistory();drain();assert(#frame.history==100,"guild history replay duplicated")
G.currentGuild="Another@Forever";frame.history={};G.restoredFrame=nil;G:RestoreHistory();assert(#frame.history==0,"history leaked between guilds")
G.currentGuild="Test Guild@Forever"
local roomFrame=G.frame
G.restoredFrame=nil;G:RestoreHistory();assert(#roomFrame.history==12)
roomFrame.history[#roomFrame.history+1]={text="fresh during restore",typeID=40,serverTime=5000}
G:OnWindowClosed(roomFrame)
local closed=Core.db.char.guildRoomHistory.lines
assert(closed[#closed][1]=="fresh during restore" and #closed==101,"close during replay lost fresh messages")
assert(not G.frame and not Core.db.char.guildChat.frameID and not window.slidingMessageFrame.sharedFullSurface and smf.gapBackground:GetScript("OnUpdate")==oldGapDriver)
local clock=GetServerTime
GetServerTime=function()return 5001 end
G:RecordClosedMessage("closed room 100%", "Test Guild Member")
G:RecordClosedMessage("|Krestricted|k", "Test Guild Member")
gp.remember=false;G:RecordClosedMessage("recording disabled", "Test Guild Member");gp.remember=true
GetServerTime=clock
assert(#closed==102 and closed[102][1]:find("closed room 100%",1,true) and closed[102].receivedAt==5001)
-- Reuse the exact native slot and shell without creating more roster controls.
local opener=FCF_OpenNewWindow
FCF_OpenNewWindow=function()nativeNames[3]="Guild Chat";roomFrame:Clear();roomFrame.isDocked=true;return roomFrame,3 end
G:Open();drain();assert(G.panel==panel and G.room.hubBackground:IsShown(),"reopening leaked a shell or lost the body surface")
local occurrences=0
for _,line in ipairs(roomFrame.history)do if line.text:find("closed room 100%",1,true) then occurrences=occurrences+1 end end
assert(occurrences==1,"closed-room message was missing or replayed twice")
G:RecordClosedMessage("native path owns the open room","Test Guild Member")
assert(#closed==102)
G:OnWindowClosed(roomFrame)
FCF_OpenNewWindow=function()return nil end
G.openInMain=true
G:Open();assert(not G.frame and printMessage:find("slots",1,true))
assert(not G.openInMain,"failed Guild shortcut leaked into a future Open")
Core.db.char.guildChat.frameID=3;nativeNames[3]="User's private window"
assert(not G:SavedFrame(),"adopted an unrelated native window")
Core.db.char.guildChat.frameID=nil;FCF_OpenNewWindow=opener
G:OnEnable()
do
 local wm=Core.Components.WindowManager
 local function receive(body)
   G.events:GetScript("OnEvent")(G.events,"CHAT_MSG_GUILD",body,"Test Guild Member")
 end
 gp.remember=false;receive("history off");gp.remember=true
 receive("|Krestricted|k")
 assert(not wm:CycleUnreadRooms() and not G.frame,"old history made discarded Guild events selectable")
 receive("new closed message")
 assert(G.unread==1,"discarded events inflated later Guild unread")
 local retained=table.remove(Core.db.char.guildRoomHistory.lines)
 assert(not wm:CycleUnreadRooms() and not G.frame,"evicted Guild line remained selectable")
 table.insert(Core.db.char.guildRoomHistory.lines,retained)
 gp.remember=false
 assert(not wm:CycleUnreadRooms() and not G.frame,"disabled Guild history opened an empty slot")
 gp.remember=true
 assert(wm:CycleUnreadRooms() and G.frame and G.unread==0,"stored Guild message was unreachable")
 drain()
 assert(G.frame.history[#G.frame.history].text:find("new closed message",1,true),"cycle opened without the saved line")
 G:OnWindowClosed(G.frame)
end
combat=true;G:Open();assert(G.pendingOpen and not G.frame)
combat=false;G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_ENABLED");drain();assert(G.frame)
do
 local wm,h=Core.Components.WindowManager,G.room
 local selectTab=wm.SelectRoomTab
 local calls=0
 G:CloseRoom()
 local geometry=h:HubSettings()
 local width,height=geometry.hubWidth,geometry.hubHeight
 wm.SelectRoomTab=function(manager,host,skipInput)
   calls=calls+1
   assert(host==h and not h.hub:IsShown() and not skipInput,"shortcut exposed a floating Guild shell first")
   h.inMain,h.tabMinimized,h.minimized=true,true,false
   h.hub:Show()
   assert(h.hub:IsShown(),"selected Guild body hid itself")
   h.hub:SetSize(280,155);h:LayoutHub()
   assert(h.hub:GetWidth()==280 and h.hub:GetHeight()==155,"floating minimum resized docked Guild")
   assert(geometry.hubWidth==width and geometry.hubHeight==height,"docked Guild rewrote floating size")
   local previous=wm.activeRoomTab
   wm.activeRoomTab=h
   local root=ui.container
   local clipped=root.mainBodyClipped
   root.mainBodyClipped=true
   G:OnGuildMessage("Test Guild Member")
   assert(G.unread==1,"collapsed General acknowledged an unseen Guild message")
   root.mainBodyClipped=clipped
   G:OnGuildMessage("Test Guild Member")
   assert(G.unread==0,"visible docked Guild counted an unread message")
   wm.activeRoomTab=previous
   return true
 end
 combat=true;G.openInMain=true;G:Open()
 assert(not G.openInMain and G.pendingOpen and calls==0,"deferred Guild click lost its destination")
 combat=false;G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_ENABLED");drain()
 assert(calls==1 and not G.pendingOpen,"Guild shortcut did not resume once")
 wm.SelectRoomTab=selectTab
 h.hub:Hide();h.inMain,h.tabMinimized=nil,nil
 h.hub:SetSize(width,height);G:Open();drain()
end
""")
print('Guild room passed: isolated native slot/filters, GUILD input, stable draft/channel, rank/note/color model, online/offline counts, searchable virtual roster, bounded/cancelable scans, responsive layout, shell reuse, history isolation/timestamps, slot exhaustion and combat deferral.')

lua.execute("""
local frame=G.frame
local event="CHAT_MSG_GUILD"
local originalGeneral,originalSelection=ChatFrame1,SELECTED_CHAT_FRAME
local originalHistory,originalRecall=frame.history,Core.db.char.guildRoomHistory
local originalGroups,originalAddGroup=GetChatWindowMessages,AddChatWindowMessages
local general=CreateFrame("ScrollingMessageFrame",nil,UIParent)
general.id=1;general.groups={};general.history={};general:AddMessageGroup("GUILD")
ChatFrame1=general
local other=CreateFrame("ScrollingMessageFrame",nil,UIParent)
other.id=5;other.groups={};other.history={};other:AddMessageGroup("GUILD")
local cachedGuildGroups
GetChatWindowMessages=function(id)
 if id==frame:GetID()then return unpack(cachedGuildGroups or frame.messageTypeList)end
 if id==general:GetID()then return unpack(general.messageTypeList)end
end
frame.history={{text="Retained Guild line",typeID=40}}
local filter=assert(filters[event],"Guild routing did not register the Forever message filter")
local function deliver(receiver,value)
 if receiver:IsEventRegistered(event) and not filter(receiver,event,value,"Guild Tester")then
   table.insert(receiver.history,{text=value,typeID=40})
   return true
 end
 return false
end

-- The actual saved slot is named and assigned but has no persisted message groups.
local slot=frame:GetID()
Core.db.char.guildChat.frameID=slot;Core.db.char.guildChat.open=true
frame:RemoveAllMessageGroups()
assert(not filter(general,event),"General suppressed Guild while its receiver had no registration")
G:RestoreWindow();drain()
assert(G.frame==frame and Core.db.char.guildChat.frameID==slot and G.room.hub:IsShown())
assert(frame:IsEventRegistered(event) and frame.groups.GUILD and #frame.messageTypeList==1,"restored Guild slot did not regain one GUILD subscription")
assert(frame.history[1].text=="Retained Guild line","subscription repair cleared the native transcript")
assert(deliver(frame,"Guild room delivery") and not deliver(general,"Duplicate Guild delivery") and deliver(other,"Other tab delivery"))
assert(frame.history[#frame.history].text=="Guild room delivery","Guild-only event did not reach its transcript history")
local renderer=ui:GetChatWindow(frame).slidingMessageFrame
renderer:Hide()
assert(deliver(general,"Guild hidden-renderer fallback"),"hidden transcript suppressed General")
renderer:Show()

-- A cache reset can leave the live list intact. Repair the cache in place.
cachedGuildGroups={}
AddChatWindowMessages=function(id,group)
 assert(id==slot and group=="GUILD","Guild repair changed an unrelated native subscription")
 table.insert(cachedGuildGroups,group)
end
local nativeList=frame.messageTypeList
G:Open();G:Open();drain()
assert(#cachedGuildGroups==1 and cachedGuildGroups[1]=="GUILD")
assert(frame.messageTypeList==nativeList and #nativeList==1,"restoring the cache duplicated the native GUILD group")
cachedGuildGroups=nil;AddChatWindowMessages=originalAddGroup

local hub=G.room
hub:SetMinimized(true,true)
assert(filter(general,event),"collapsed Guild room leaked a duplicate to General")
hub:SetMinimized(false,true)
-- Set the presentation state without allocating the shared strip. Its actual
-- minimize/restore lifecycle is exercised separately by the Party/room suite.
hub.tabMinimized=true;hub.hub:Hide()
assert(not hub.hub:IsShown() and filter(general,event),"tab-minimized Guild room stopped owning delivery")
hub.tabMinimized=false;hub.hub:Show()

-- Native UPDATE_CHAT_WINDOWS can leave event registrations out of sync.
frame:UnregisterEvent(event)
assert(not filter(general,event),"General lost Guild messages when the receiver event was absent")
assert(G.events:IsEventRegistered("UPDATE_CHAT_WINDOWS"))
local isProtected=frame.IsProtected
function frame:IsProtected()return true end
combat=true
G.events:GetScript("OnEvent")(G.events,"UPDATE_CHAT_WINDOWS");drain()
assert(not frame:IsEventRegistered(event) and deliver(general,"Guild combat fallback"))
combat=false
G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_ENABLED");drain()
assert(frame:IsEventRegistered(event) and #frame.messageTypeList==1,"deferred refresh failed to repair the event without duplicating the group")
frame.IsProtected=isProtected
assert(filter(general,event) and not filter(other,event) and not filter(frame,event))

-- Preserve unrelated windows and relinquish routing when closed or disabled.
G:CloseRoom()
assert(deliver(general,"Guild closed fallback") and general:IsEventRegistered(event) and #general.messageTypeList==1)
G:Open();drain();gp.enabled=false
assert(deliver(general,"Guild disabled fallback") and deliver(other,"Unrelated tab still receiving"))
gp.enabled=true
assert(frame:IsEventRegistered(event) and #frame.messageTypeList==1,"reopening duplicated or retired Guild registration")
frame:AddMessageGroup("SAY")
assert(not G:SavedFrame(),"mapped Guild ID silently adopted a mixed native chat window")
frame:RemoveAllMessageGroups();frame:AddMessageGroup("GUILD")
frame.history=originalHistory;Core.db.char.guildRoomHistory=originalRecall
GetChatWindowMessages=originalGroups;ChatFrame1=originalGeneral;SELECTED_CHAT_FRAME=originalSelection
""")
print("Guild delivery passed: empty saved-slot repair, native event restoration, General fallback, collapsed and tab-minimized routing, closed/disabled handling, and mixed-slot protection.")

# Execute the real native input-selection path for blank areas and message rows.
lua.execute("""
Core.sunderMoverUnlocked=false;Core.sunderEllesmereEditing=false
local general,generalWindow=conversation("BodyClickGeneral","General","SAY")
local peer,peerWindow=conversation("BodyClickWhisper","Body Peer")
W:OnWindowOpened(peer);drain();W:MoveToWorkspace(peer,"messages")
bodyGeneral=general;bodyPeer=peer;bodyGeneralInput=generalWindow.editBox;bodyPeerInput=peerWindow.editBox
local focus
GetCurrentKeyBoardFocus=function()return focus end
assert(ui:SelectMessageInput(general) and lastInput==generalWindow.editBox)
assert(ui:SelectMessageInput(peer) and lastInput==peerWindow.editBox and W.selected==peer)
local battleNet,battleNetWindow=conversation("BodyClickBattleNet",42,"BN_WHISPER")
W:OnWindowOpened(battleNet);drain()
W:MoveToWorkspace(battleNet,"messages")
local activate=ChatFrameUtil.ActivateChat
local opened
ChatFrameUtil.ActivateChat=function(input)opened=input;input:SetChatType("SAY");input:SetTellTarget("Previous-Realm")end
ui.chatInputBindingsInstalled=true
for _,entry in ipairs({{peer,peerWindow,"WHISPER","Body Peer"},{battleNet,battleNetWindow,"BN_WHISPER",42}})do
  local frame,window,kind,target=unpack(entry)
  local input=window.editBox
  input:SetChatType("GUILD");input:SetTellTarget("Wrong-Realm");input:SetText("Keep my reply draft")
  assert(W:SelectConversation(frame,false) and input.inputType==kind and input.inputTarget==target)
  assert(not input:HasFocus())
  ui:HandleChatInputBinding(false)
  assert(opened==input and input.inputType==kind and input.stickyType==kind and input.inputTarget==target)
  assert(input:GetText()=="Keep my reply draft")
end
W:SelectConversation(peer,false,true)
assert(ui.inputFrame==battleNet,"automatic selection claimed Enter")
FCF_Close(battleNet)
assert(ui.inputFrame==nil,"closed Whisper retained Enter")
ChatFrameUtil.ActivateChat=activate
ui.chatInputBindingsInstalled=nil
assert(ui:SelectMessageInput(G.frame) and lastInput==G.frame.editBox)
local guildInput=G.frame.editBox
guildInput.chatFrame=G.frame
guildInput:SetText("Guild draft")
for _,kind in ipairs({"SAY","YELL"})do
  guildInput:SetChatType(kind);guildInput:SetStickyType(kind)
  ui:ApplyMessageInputDestination(G.frame,guildInput)
  assert(guildInput.inputType=="GUILD" and guildInput.stickyType=="GUILD" and guildInput:GetText()=="Guild draft")
end
generalWindow.editBox.chatFrame=general
generalWindow.editBox:SetChatType("YELL")
ui:ApplyMessageInputDestination(general,generalWindow.editBox)
assert(generalWindow.editBox.inputType=="YELL")
focus=generalWindow.editBox;generalWindow.editBox:SetText("preserve general draft")
assert(ui:SelectMessageInput(peer) and lastInput==peerWindow.editBox and generalWindow.editBox:GetText()=="preserve general draft")
focus={};local previous=lastInput
assert(not ui:SelectMessageInput(general) and lastInput==previous)
focus=nil;Core.sunderMoverUnlocked=true;assert(not ui:SelectMessageInput(general));Core.sunderMoverUnlocked=false
""")
source=root.joinpath('Components/MessageLine.lua').read_text(encoding='utf-8')
lua.globals().clickLineMixin=lua.execute(source+'\nreturn MessageLineMixin','Sunder',lua.globals().vars)
lua.execute("""
local row=CreateFrame("Frame",nil,UIParent);row.text=row:CreateFontString()
for k,v in pairs(clickLineMixin)do row[k]=v end
row.UpdateFadeSettings=function()end;row.SetGradientBackground=function()end;row.SetBackgroundCoverage=function()end
row.sunderRenderer={GetLayoutWidth=function()return 500 end};row:Init();row.sourceFrame=bodyGeneral
lastInput=bodyPeerInput;row:GetScript("OnMouseDown")(row,"RightButton");assert(lastInput==bodyPeerInput)
local shift=IsShiftKeyDown;IsShiftKeyDown=function()return true end
row:GetScript("OnMouseDown")(row,"LeftButton");assert(lastInput==bodyPeerInput,"modified link click retargeted input")
IsShiftKeyDown=shift
row:GetScript("OnMouseDown")(row,"LeftButton");assert(lastInput==bodyGeneralInput)
assert(row:GetScript("OnHyperlinkClick") and row.linksEnabled,"message click removed link handling")
""")
native=root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8')
viewport=native[native.index('  if self.viewport == nil then'):native.index('  if self.slider == nil then')]
lua.execute('local self={chatFrame=bodyPeer};setmetatable(self,{__index=UIParent});'+viewport+'\nbodyViewport=self.viewport')
lua.execute("""
lastInput=bodyGeneralInput;bodyViewport:GetScript("OnMouseDown")(bodyViewport,"RightButton");assert(lastInput==bodyGeneralInput)
bodyViewport:GetScript("OnMouseDown")(bodyViewport,"LeftButton");assert(lastInput==bodyPeerInput)
assert(not bodyPeerInput:HasFocus(),"message-area click stole focus")
GetCurrentKeyBoardFocus=nil
""")
print('Message-area input passed: actual blank viewport/message-row handlers choose General, Whispers and Guild inputs; drafts, links, unrelated focus, right clicks and edit-mode movement remain intact.')

# The actual room root, not its parked native slot, owns Ellesmere geometry.
exec(open('work/edit_settings_fixture.py',encoding='utf-8').read())
lua.execute("""
local registry={}
C_Timer.NewTicker=function(_,callback)return {fn=callback,Cancel=function(self)self.cancelled=true end}end
EllesmereUI={_ELEMENT_SETTINGS_MAP={},RegisterUnlockElements=function(_,list)for _,element in ipairs(list)do registry[element.key]=element end end,
 UnregisterUnlockElement=function(_,key)registry[key]=nil end,
 RegisterUnlockModeListener=function()end}
registerEditShortcut(EllesmereUI)
local oldWindows,oldHosts=ui.state.windows,W.workspaces
ui.state.windows={[G.frame:GetName()]=ui:GetChatWindow(G.frame)};W.workspaces={}
eui.editElements={};eui:RefreshEditElements()
assert(registry.Sunder_GuildChat and registry.Sunder_GuildChat.getFrame()==G.room.hub)
assert(not registry["Sunder_"..G.frame:GetName()],"guild room exposed duplicate native mover")
local link=assert(registry.Sunder_GuildChat.elementOptions,"Guild mover has no public options link")
checkEditShortcut(link,"guild")
assert(not next(EllesmereUI._ELEMENT_SETTINGS_MAP),"Guild mover changed private Ellesmere state")
local lockedSettings=G.room:HubSettings();local lockedWidth=G.room.hub:GetWidth()
lockedSettings.movementLocked=true
registry.Sunder_GuildChat.setWidth("Sunder_GuildChat",lockedWidth+100)
assert(G.room.hub:GetWidth()==lockedWidth,"Edit UI bypassed geometry lock")
lockedSettings.movementLocked=false

G.room:SetMinimized(true,true)
local width=G.room.hub:GetWidth()
eui:OnEllesmereEditSession(true);assert(not G.room.minimized)
registry.Sunder_GuildChat.setWidth("Sunder_GuildChat",width+100)
eui:OnEllesmereEditSession(false,"discard")
assert(G.room.minimized and G.room.hub:GetWidth()==width,"discard lost room bounds or minimized state")
G.room:SetMinimized(false,true)
ui.state.windows=oldWindows;W.workspaces=oldHosts
EllesmereUI=nil -- later scenarios use a minimal native mover with no Edit UI registration
""")
print('Guild shell Edit UI passed: one actual-root mover, Guild settings link, width discard and minimized-state restoration.')

lua.execute("""
local m=getmetatable(UIParent).__index
function m:GetStringWidth()return #(self:GetText() or "")*7 end
function m:GetStringHeight()return math.max(1,math.ceil(#(self:GetText() or "")/math.max(1,self:GetWidth()/7)))*14 end
function m:GetFrameStrata()return self.strata or "MEDIUM"end
function m:SetFrameStrata(value)self.strata=value end
local manager=Core.Components.WindowManager
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(640,360)
local header=CreateFrame("Frame",nil,root);header:SetHeight(28)
header.scrollFrame=CreateFrame("Frame",nil,header);header.scrollFrame:SetFrameLevel(50)
local moving=false
local controls=manager:CreateNativeHeader(header,{settings=function()return manager:Settings("surface-fixture")end,start=function()moving=true end,stop=function()moving=false end})
manager:RegisterNativeSurface(root,header)
local surface=root.windowSurface
assert(surface and #surface.edges==4 and surface.bodyFrame.fill==surface.fade)
assert(not controls.move and controls.lock:GetFrameLevel()>header.scrollFrame:GetFrameLevel(),"native action covered by scroll strip")
header:GetScript("OnDragStart")(header);assert(moving)
header:GetScript("OnDragStop")(header);assert(not moving)
assert(header:GetFrameStrata()==root:GetFrameStrata())
local expected=Core.db.profile.chatBackgroundColor.a
assert(surface.fade.paint.a==expected and surface.fade.paint.fade,"native body did not use shared blended fade")
local same=manager:ApplyNativeSurface(root,header);assert(same==surface,"repaint duplicated the surface")
root:SetSize(480,240);assert(surface.bodyFrame:GetHeight()==240-header:GetHeight(),"native resize did not update shared body")
Core.db.profile.chatBackgroundColor.a=0
manager:ApplyNativeSurface(root,header);assert(surface.fade.paint.a==0 and surface.body.rgba[4]==0)
Core.db.profile.chatBackgroundColor.a=expected
manager:ApplyNativeSurface(root,header)
assert(G.room.hub.windowSurface==G.room.roomStructure,"Guild has a separate surface implementation")
W:ApplyHubAppearance();assert(W.hub.windowSurface==W.roomStructure and W.whisperSurface==W.roomStructure.bodyFrame,"Whispers bypasses shared surface")
""")
print('Shared surfaces passed: native/Guild/Whispers ownership, border/fade contract, zero opacity, resize/reuse, and native header drag.')

lua.execute("""
local methods=getmetatable(UIParent).__index
local createLine=methods.CreateLine
local createMask,addMask,removeMask=methods.CreateMaskTexture,methods.AddMaskTexture,methods.RemoveMaskTexture
function methods:CreateMaskTexture()
 local mask=self:CreateTexture()
 function mask:SetTextureSliceMargins(...)self.slice={...}end
 function mask:SetAllPoints(frame)self.maskAnchor=frame end
 return mask
end
function methods:AddMaskTexture(mask)
 assert(not self.mask,"duplicate backing mask")
 self.mask=mask
end
function methods:RemoveMaskTexture(mask)
 assert(self.mask==mask)
 self.mask=nil
end
function methods:CreateLine()
 local line=self:CreateTexture()
 function line:SetThickness(value) self.thickness=value end
 function line:SetStartPoint(point,parent,x,y) self.start={point,parent,x,y} end
 function line:SetEndPoint(point,parent,x,y) self.finish={point,parent,x,y} end
 return line
end
local manager=Core.Components.WindowManager
local frameStyle=manager.FrameStyle
local profile,defaults=Core.db.profile,Core.defaults.profile
local oldHeader,oldDefault=profile.headerBackgroundColor,defaults.headerBackgroundColor
defaults.headerBackgroundColor={r=0,g=0,b=0,a=.5}
profile.headerBackgroundColor={r=0,g=0,b=0,a=.5}
local style="bronze"
function manager:FrameStyle()return style end
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(380,240)
local options={bottomExtent=21,opacity=.37,headerOpacity=.23}
local surface=manager:ApplySurface(root,options)
local border=surface.bronzeBorder
local mask=surface.bronzeMask
assert(mask.slice[1]==6 and mask.slice[4]==6 and mask.maskAnchor==surface.frame)
for _,texture in ipairs({surface.headerBacking,surface.header,surface.body,surface.fade,surface.sidebar,surface.headerRule,surface.headerShadow,surface.divider})do
 assert(texture.mask==mask,"a backing layer still paints square corners")
end
local originalPaint=Core.Components.PaintGradientTexture
Core.Components.PaintGradientTexture=function(texture,...)
 originalPaint(texture,...)
 texture.sunderGradientParts=texture.sunderGradientParts or {
  left=texture:GetParent():CreateTexture(),center=texture:GetParent():CreateTexture(),right=texture:GetParent():CreateTexture()}
end
assert(#border==16 and border[1].thickness==2 and border[9].thickness==1,"bronze bevel lost an edge or stroke")
assert(border[2].start[3]==-5 and border[2].start[4]==-1 and border[2].finish[3]==-1 and border[2].finish[4]==-5,"corner did not chamfer")
for _,line in ipairs(border)do
 assert(line.start[2]==surface.frame and line.finish[2]==surface.frame and line:IsShown())
end
for _,line in ipairs(surface.edges)do assert(not line:IsShown(),"neutral outline still painted under bronze")end
assert(surface.bodyTop==28 and surface.header:GetHeight()==28 and surface.bodyFrame:GetHeight()==233)
assert(surface.frame.points.BOTTOMRIGHT.y==-21)
assert(surface.header.rgba[1]>surface.header.rgba[3] and surface.header.rgba[4]==.23 and surface.fade.paint.a==.37)
assert(surface.headerRule.rgba[1]>surface.headerRule.rgba[3] and surface.headerShadow:IsShown())
assert(surface.headerRule.points.BOTTOMLEFT.y==0 and surface.headerRule.points.BOTTOMRIGHT.y==0,
 "visible header seam did not meet the body boundary")
assert(surface.headerShadow.points.BOTTOMLEFT.relative==surface.headerRule
 and surface.headerShadow.points.BOTTOMLEFT.rpoint=="TOPLEFT","seam shadow crossed into the transcript")
local oldAtlas,oldBand=C_Texture,manager.headerBand
C_Texture={GetAtlasInfo=function(name)
 assert(name=="ui-questtracker-primary-objective-header")
 return {file="NativeQuestHeader",leftTexCoord=.1,rightTexCoord=.9,topTexCoord=.2,bottomTexCoord=.8}
end}
manager.headerBand=nil
function surface.header:SetTexture(value)self.file=value end
function surface.header:SetTexCoord(...)self.uv={...}end
function surface.header:SetVertexColor(...)self.tint={...}end
manager:ApplySurface(root,options)
assert(surface.header.file=="NativeQuestHeader" and surface.header.uv[1]>.1 and surface.header.uv[2]<.9)
assert(math.abs(surface.header.uv[4]-(.2+.6*31/40))<.00001,"bronze band retained the baked lower stripe")
assert(surface.header.tint[4]==.23 and surface.headerRule:IsShown() and surface.headerShadow:IsShown())
assert(surface.headerRule:GetHeight()==1 and surface.headerRule.rgba[4]==.23*.52)
local oldHeight,oldScreen=GetScreenHeight,GetPhysicalScreenSize
GetScreenHeight=function() return 1250 end
GetPhysicalScreenSize=function() return 1600,1000 end
manager:ApplySurface(root,options)
assert(surface.headerRule:GetHeight()==1.25,"cached header kept a subpixel rule")
GetScreenHeight,GetPhysicalScreenSize=oldHeight,oldScreen
manager:ApplySurface(root,options)
assert(surface.headerRule:GetHeight()==1 and surface.headerRule.points.BOTTOMLEFT.relative==surface.headerBacking)
assert(surface.header.points.TOPLEFT.y==-3 and surface.header:GetHeight()==25,"native band did not align within the rim")
assert(surface.headerBacking:GetHeight()==surface.bodyTop and surface.headerBacking.rgba[4]==surface.body.rgba[4],
 "title rail exposed an unpainted strip above the body")
options.headerOpacity=0
manager:ApplySurface(root,options)
assert(surface.header.tint[4]==0,"native header ignored transparent opacity")
assert(not surface.headerRule:IsShown() and not surface.headerShadow:IsShown(),"transparent header left a rim")
options.headerOpacity=.23
C_Texture,manager.headerBand=oldAtlas,oldBand
profile.headerBackgroundColor={r=.1,g=.2,b=.3,a=.5}
manager:ApplySurface(root,options)
assert(surface.header.rgba[1]==.1 and surface.header.rgba[3]==.3,"bronze recolored explicit shared color")
for _,part in pairs(surface.fade.sunderGradientParts)do assert(part.mask==mask,"new fade part missed the corner mask")end
options.headerColor={r=0,g=0,b=0,a=.5}
manager:ApplySurface(root,options)
assert(surface.header.rgba[1]==0 and surface.header.rgba[3]==0,"bronze recolored room override")
root:SetSize(300,28);options.bottomExtent=0;options.bodyVisible=false
manager:ApplySurface(root,options)
assert(surface.bronzeBorder==border and surface.frame.points.BOTTOMRIGHT.y==0 and not surface.bodyFrame:IsShown())
options.borderOpacity=0
manager:ApplySurface(root,options)
for _,line in ipairs(border)do assert(not line:IsShown() and line.rgba[4]==0,"zero border opacity left a bronze stroke")end
options.borderOpacity=nil;options.opacity=0
manager:ApplySurface(root,options)
assert(not border[1]:IsShown() and surface.header.rgba[4]==.23 and surface.headerBacking.rgba[4]==0,
 "transparent body changed independent header opacity or left an opaque backing")
style="current";manager:ApplySurface(root,options)
assert(surface.edges[1]:IsShown() and not border[1]:IsShown())
assert(not surface.header.mask and not surface.fade.sunderGradientParts.left.mask,"neutral frame retained the corner mask")
style="bronze";options.opacity=.37;manager:ApplySurface(root,options)
assert(surface.bronzeMask==mask and surface.header.mask==mask and surface.bronzeBorder==border and border[1]:IsShown()
 and not surface.edges[1]:IsShown(),"style switch recreated or overlapped borders")
local action=manager:CreateAction(root,"roster","Roster",function()end)
local highlight=action:GetHighlightTexture()
function action:GetHighlightTexture()return highlight end
function highlight:SetVertexColor(...) self.tint={...} end
function action.icon:SetVertexColor(...) self.tint={...} end
action:SetSize(64,24);action.iconOffsetX=-20
local function unboxed()
  assert(not action.headerPlate and action.plate.rgba[4]==0 and highlight.tint[4]==0,
    "a header action retained a box")
end
manager:StyleHeaderAction(action)
unboxed()
local shade=assert(action.headerShadow,"header actions lost contrast against bright scenery")
assert(shade.points.TOPLEFT.relative==action.icon and shade.points.BOTTOMRIGHT.relative==action.icon
 and shade.points.TOPLEFT.x==-1 and shade.points.TOPLEFT.y==1
 and shade.points.BOTTOMRIGHT.x==1 and shade.points.BOTTOMRIGHT.y==-1 and shade:GetAlpha()>=.75,
 "glyph shadow is detached, boxed or too faint")
function shade:SetTexture(file)self.file=file end
function action.icon:SetTexture(file)self.file=file end
action.actionKey="lock"
manager:SetActionSelected(action,true,"lock")
assert(shade.file==action.icon.file and shade.file:find("lock-filled.tga",1,true),"selected lock has a stale shadow")
action.actionKey="roster"
manager:SetActionSelected(action,false)
assert(shade.file==action.icon.file and shade.file:find("roster.tga",1,true),"reused shadow retained old shape")
assert(action.icon:GetAlpha()>=.8 and action.icon.tint[1]>action.icon.tint[3],"faint or cool bronze glyph")
local idle=action.icon.tint[2]
action:GetScript("OnEnter")()
unboxed()
assert(action.icon:GetAlpha()==1 and action.icon.tint[2]~=idle,"hover gave no feedback")
action:GetScript("OnMouseDown")(action,"LeftButton")
assert(action.icon.points.CENTER.y==-1 and action.icon.points.CENTER.x==-20,"press moved the glyph off its column")
action:GetScript("OnDisable")()
action:GetScript("OnMouseDown")(action,"LeftButton")
action:GetScript("OnEnter")()
assert(action.icon.points.CENTER.y==0 and action.icon:GetAlpha()<.5,"disabled icon responded to input")
assert(action.headerShadow==shade and shade:GetAlpha()<.4,"disabled hover retained an active glyph shadow")
action:GetScript("OnEnable")();action:GetScript("OnLeave")()
local pin=manager:CreateAction(root,"pin","Pin",function()end)
assert(not pin.sunderHeaderAction and not pin.headerPlate and not pin.headerShadow,"a body control acquired header styling")
style="current";manager:StyleHeaderAction(action);unboxed()
assert(action.icon:GetAlpha()>=.8 and action.headerShadow==shade and shade:GetAlpha()>=.75,
 "neutral action lost contrast or allocated another shadow")
style="bronze";manager:StyleHeaderAction(action);unboxed()
C_Texture=oldAtlas
profile.headerBackgroundColor,defaults.headerBackgroundColor=oldHeader,oldDefault
manager.FrameStyle=frameStyle;methods.CreateLine=createLine
methods.CreateMaskTexture,methods.AddMaskTexture,methods.RemoveMaskTexture=createMask,addMask,removeMask
Core.Components.PaintGradientTexture=originalPaint
""")
print("Bronze chrome passed: continuous backing, chamfers, unboxed controls, hover, press and disabled states, and in-place theme switching.")

lua.execute("""
local wm=Core.Components.WindowManager
local parent=CreateFrame("Frame",nil,UIParent)
local methods=getmetatable(parent).__index
local original=methods.SetTexture
function methods:SetTexture(path)self.file=path end
local probe=setmetatable({CreateWindowControls=function()end},{__index=W})
Core.Components.CreateRoomChrome(probe,parent)
methods.SetTexture=original
assert(probe.hubMark.file:match("whispers%.tga$"),"Whispers did not get its own title glyph")
local counter=wm:CreateUnreadIndicator(parent)
local label=counter:GetFontString()
local mark=parent:CreateTexture();mark:SetSize(14,14)
local inset,countInset=wm:LayoutTitleLead(parent,counter,mark)
assert(not counter.icon and mark.points.LEFT.x==12 and countInset==12 and counter.points.LEFT.x==countInset)
assert(inset==32 and counter:GetWidth()==14 and not label:IsShown(),"zero took up header space")
assert(counter:GetText()=="0" and label.textColor[4]<1)
local group={plays=0,playing=false,animations={}}
function label:CreateAnimationGroup() error("the digits must stay fully lit") end
function group:SetScript(event,callback) self[event]=callback end
function group:CreateAnimation(kind)
 assert(kind=="Alpha")
 local animation={}
 for _,key in ipairs({"FromAlpha","ToAlpha","Duration","Order","Smoothing"})do
  animation["Set"..key]=function(self,value)self[key]=value end
 end
 self.animations[#self.animations+1]=animation
 return animation
end
function group:IsPlaying()return self.playing end
function group:Play()self.plays=self.plays+1;self.playing=true end
function group:Stop()self.playing=false end
wm:PulseUnreadIndicator(counter)
assert(group.plays==0,"an empty counter pulsed")
local width=counter:GetWidth()
assert(wm:StyleUnreadIndicator(counter,150),"count width did not grow for its displayed text")
assert(counter:GetText()=="99+" and label.textColor[1]==1 and label.textColor[2]==.82 and counter:GetWidth()>width)
assert(label:IsShown() and label.points.LEFT.x==17 and counter:GetWidth()>=29,"count overlaps bubbles")
local glow=label.unreadGlow
assert(glow and glow:IsShown() and glow.atlas=="BonusChest-CircleGlow" and not glow.autoSize,"missing count glow")
assert(glow.points.LEFT.relative==label and glow.points.RIGHT.relative==label and glow:GetHeight()<=wm:HeaderHeight(),"glow must follow only the digits")
function glow:CreateAnimationGroup()return group end
assert(label:GetAlpha()==1 and group.plays==0,"style refresh dimmed the digits or started a pulse")
wm:PulseUnreadIndicator(counter);wm:PulseUnreadIndicator(counter)
assert(group.plays==1 and #group.animations==4,"an in-flight pulse restarted or allocated again")
local base=glow:GetAlpha()
assert(base==.15)
local duration=0
for i,a in ipairs(group.animations)do
 assert(a.Order==i and a.Smoothing=="IN_OUT" and a.Duration>=.3 and a.Duration<=.8,"unexpected pulse timing")
 duration=duration+a.Duration
 assert(a.FromAlpha==(i==1 and base or group.animations[i-1].ToAlpha),"jump in glow intensity")
 if i%2==0 then assert(a.ToAlpha==base)else assert(a.ToAlpha>=base+.4 and a.ToAlpha<=.8)end
end
assert(duration<2.5 and group.animations[1].Duration<=.45 and group.animations[1].ToAlpha>=base+.55,"weak or late first pulse")
assert(group.animations[3].ToAlpha<group.animations[1].ToAlpha,"second pulse must settle")
wm:StyleUnreadIndicator(counter,2)
assert(label.unreadGlow==glow and group.plays==1 and group.playing and label:GetAlpha()==1)
group.playing=false;group:OnFinished()
assert(not Core.chatTransitions or not Core.chatTransitions[group])
wm:PulseUnreadIndicator(counter);assert(group.plays==2)
counter:Hide();wm:PulseUnreadIndicator(counter)
assert(not group.playing and group.plays==2,"hidden counter animated")
counter:Show();wm:PulseUnreadIndicator(counter)
assert(group.plays==3,"a later visible arrival did not pulse")
wm:StyleUnreadIndicator(counter,0)
assert(not group.playing and counter:GetText()=="0" and label.textColor[4]<1 and counter:GetWidth()==width and not glow:IsShown(),"reading did not settle the badge")
assert(not label:IsShown() and wm:StyleUnreadIndicator(counter,1) and label:IsShown(),"single unread did not expand")
assert(wm:StyleUnreadIndicator(counter,0) and not label:IsShown() and counter:GetWidth()==width)
local atlas=C_Texture;C_Texture=nil
local plain=wm:CreateUnreadIndicator(parent)
wm:StyleUnreadIndicator(plain,5);wm:PulseUnreadIndicator(plain)
assert(plain:GetText()=="5" and plain:GetFontString().textColor[2]==.82 and not plain:GetFontString().unreadGlow)
C_Texture=atlas
""")
print("Title counts passed: compact lead, hidden zero, gold cap, and one bounded arrival pulse with hide/read cancellation.")

lua.execute("""
local manager=Core.Components.WindowManager
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(600,300)
local header=CreateFrame("Frame",nil,root);header:SetHeight(28)
header.messageSeparator=CreateFrame("Frame",nil,header)
header.messageSeparator.leftBg=header.messageSeparator:CreateTexture()
header.messageSeparator.leftBg:Show()
local paint=Core.Components.PaintGradientTexture;local paints=0;local surface
Core.Components.PaintGradientTexture=function(texture,...)if surface and texture==surface.fade then paints=paints+1 end;return paint(texture,...)end
surface=manager:ApplyNativeSurface(root,header)
assert(not header.messageSeparator.leftBg:IsShown() and header.messageSeparator:GetAlpha()==0,"legacy separator still paints over shared rule")
paints=0
for i=1,20 do manager:ApplyNativeSurface(root,header)end
assert(paints==0,"unchanged surfaces repainted")
local color=Core.db.profile.chatBackgroundColor
local old=color.r;color.r=old+.01
manager:ApplyNativeSurface(root,header);assert(paints==1 and surface.fade.paint.r==color.r,"color mutation skipped cache invalidation")
color.r=old;paints=0
manager:ApplyNativeSurface(root,header);assert(paints==1)
paints=0;root:SetWidth(620);manager:ApplyNativeSurface(root,header);assert(paints==1,"resize skipped repaint")
Core.Components.PaintGradientTexture=paint
local previous=Core.Subscribe;local callback
function Core:Subscribe(_,fn)callback=fn end
local native=CreateFrame("Frame",nil,UIParent);native:SetSize(400,240)
local dock=CreateFrame("Frame",nil,native);dock:SetHeight(28)
manager:RegisterNativeSurface(native,dock)
local nativeSurface=native.windowSurface;local stamp=nativeSurface.paintStamp
color.r=old+.02;callback("emojiDisplay");assert(nativeSurface.paintStamp==stamp,"unrelated setting repainted a window")
callback("chatBackgroundColor");assert(nativeSurface.paintStamp~=stamp,"relevant setting did not repaint")
color.r=old;Core.Subscribe=previous
""")
print('Window audit passed: legacy separator retirement, paint cache invalidation, and filtered native settings updates.')

lua.execute("""
local manager=Core.Components.WindowManager
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(600,200)
local header=CreateFrame("Frame",nil,root);header:SetHeight(28)
local docking=0
local controls=manager:CreateNativeHeader(header,{settings=function()return manager:Settings("combat-fixture")end,
 source=function()return root end,
 start=function()end,stop=function()end,dockAction=function()
  if combat then ui:DockWindow(root) else docking=docking+1 end
 end})
do
 local saved,button=GameTooltip,controls.dock
 GameTooltip={}
 function GameTooltip:SetOwner(owner)self.owner=owner end
 function GameTooltip:IsOwned(owner)return self.owner==owner end
 function GameTooltip:IsShown()return self.shown end
 function GameTooltip:Show()self.shown=true end
 function GameTooltip:Hide()self.shown=false end
 function GameTooltip:AddLine(line)self.line=line end
 function root:IsProtected()return true end
 local events=manager.chatOpacityEvents
 button:GetScript("OnEnter")(button)
 assert(GameTooltip.line=="Return to General")
 combat=true;events:GetScript("OnEvent")(events,"PLAYER_REGEN_DISABLED")
 assert(GameTooltip.line=="Return this window to General after combat.","blocked dock action still advertises return")
 local function click(control)
  for _,event in ipairs({"OnMouseDown","OnMouseUp","OnClick"}) do control:GetScript(event)(control,"LeftButton") end
 end
 local config=Core:GetModule("Config")
 local previous,notice=config.Print
 function config:Print(line)notice=line end
 GameTooltip:SetOwner(UIParent);GameTooltip:AddLine("Other")
 click(button)
 config.Print=previous
 assert(not root.isDocked and notice=="Return this window to General after combat.","protected return was not refused")
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and GameTooltip.line=="Other","blocked Dock click stole another tooltip")
 button:GetScript("OnEnter")(button)
 combat=false;events:GetScript("OnEvent")(events,"PLAYER_REGEN_ENABLED")
 assert(GameTooltip.line=="Return to General")
 GameTooltip:SetOwner(UIParent)
 button:GetScript("OnLeave")(button)
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown(),"leaving Dock dismissed another tooltip")
 local cfg={movementLocked=false}
 local lock=manager:CreateLock(header,function()return cfg end,function()end)
 assert(lock:IsVisible())
 lock:GetScript("OnEnter")(lock)
 GameTooltip:SetOwner(UIParent);GameTooltip:AddLine("Other")
 click(lock)
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and GameTooltip.line=="Other","lock click stole another tooltip")
 lock:GetScript("OnEnter")(lock)
 assert(GameTooltip.line=="Unlock position and size")
 click(lock)
 assert(GameTooltip:IsOwned(lock) and GameTooltip.line=="Lock position and size","owned lock tooltip failed to update")
 lock:GetScript("OnLeave")(lock)
 GameTooltip=saved
end
assert(not controls.settings,"unmapped settings cog was displayed")
controls.dock:GetScript("OnClick")();assert(docking==1)
manager:RegisterNativeSurface(root,header)
manager:UpdateContentExtent(root,220,28)
assert(root.windowContentExtent==48 and root.windowSurface.bodyFrame:GetHeight()==220)
assert(root.windowSurface.frame.points.BOTTOMRIGHT.y==-48,"outline did not include renderer overflow")
local resize=manager:CreateWindowResizer(root,{minWidth=100,minHeight=100,allowed=function()return true end,begin=function()return root,600,200 end,apply=function(w,h)root:SetSize(w,h)end,finish=function()end})
assert(resize.points.BOTTOMRIGHT.relative==root.windowSurface.frame,"resize grip did not follow visible body")
manager:UpdateContentExtent(root,150,28);assert(root.windowContentExtent==0 and root.windowSurface.bodyFrame:GetHeight()==172)
local nativeDock,nativeSelect,scheduled=FCF_DockFrame,FCF_SelectDockFrame,ui.ScheduleChatFrameLayout
local target=CreateFrame("Frame",nil,UIParent);target.isDocked=false
FCF_DockFrame=function(f)assert(f==target);f.isDocked=true end
FCF_SelectDockFrame=function(f)assert(f==target)end
local called=false;ui.ScheduleChatFrameLayout=function(_,f)assert(f==target);called=true end
ui:DockWindow(target);assert(target.isDocked and called)
FCF_DockFrame,FCF_SelectDockFrame,ui.ScheduleChatFrameLayout=nativeDock,nativeSelect,scheduled
-- Exercise the actual saved-row star instead of only the underlying model setter.
W:ClearPreviewData();cfg.conversationLayout="list";W.peopleFilter="all"
local previousGetModule=Core.GetModule
local history={}
function Core:GetModule(name,...)if name=="WhisperTabs"then return history end;return previousGetModule(self,name,...)end
Core.db.char.whisperArchive=Core.db.char.whisperArchive or {}
function history:ImportArchive()return Core.db.char.whisperArchive end
Core.db.char.whisperArchive["character:star-fixture"]={kind="WHISPER",target="Star Fixture",displayName="Star Fixture",lines={{"Saved message"}},favorite=false,closed=true}
W:LayoutPeopleRows(false)
local row
for _,b in ipairs(W.savedFavoriteRows)do if b.contact and b.contact.archiveKey=="character:star-fixture" then row=b;break end end
assert(row and row.favoriteButton,"archived person has no star action")
row.favoriteButton:GetScript("OnClick")()
assert(Core.db.char.whisperArchive["character:star-fixture"].favorite and Core.db.char.whisperFavorites["star fixture"],"saved-row star did not persist")
W.peopleFilter="favorites";W:LayoutPeopleRows(false)
for _,b in ipairs(W.savedFavoriteRows)do if b.contact and b.contact.archiveKey=="character:star-fixture"then row=b;break end end
row.favoriteButton:GetScript("OnClick")()
assert(not Core.db.char.whisperArchive["character:star-fixture"].favorite and not Core.db.char.whisperFavorites["star fixture"],"unfavorite resurrected archived state")
Core.GetModule=previousGetModule
""")
print('Window controls passed: capability-based settings, dock action, full renderer bounds/grip, native dock dispatch and saved-row favorites.')

lua.execute("""
local wm=Core.Components.WindowManager
local button=wm:CreateAction(UIParent,"favorite","Star",function()end)
wm:SetActionSelected(button,true,"favorite")
assert(button.actionSelected and button.selectedIconKey=="favorite-filled" and button.icon:GetAlpha()==1)
button:GetScript("OnEnter")();assert(button.plate.rgba[4]==0,"selected favorite hover painted a plate");button:GetScript("OnLeave")()
assert(button.actionSelected and button.icon:GetAlpha()==1 and button.plate.rgba[4]==0,"selected favorite retained a background")
wm:SetActionSelected(button,false,"favorite");assert(not button.actionSelected and button.plate.rgba[4]==0)
for _,key in ipairs({"favorite","pin"}) do
 local b=W:IconButton(UIParent,key,key,function()end)
 local highlight=b:GetHighlightTexture()
 function b:GetHighlightTexture()return highlight end
 function highlight:SetVertexColor(...)self.tint={...}end
 function b.icon:SetVertexColor(...)self.tint={...}end
 wm:SetActionSelected(b,false,key)
 b:GetScript("OnEnter")(b)
 assert(b.icon:GetAlpha()==1 and b.plate.rgba[4]==0 and highlight.tint[4]==0,"hover boxed "..key)
 b:GetScript("OnLeave")(b)
 wm:SetActionSelected(b,true,key)
 local blue=b.icon.tint[3]
 b:GetScript("OnEnter")(b);W:StyleWindowIcon(b)
 assert(b.icon.tint[3]>blue and b.plate.rgba[4]==0 and highlight.tint[4]==0,"selected hover lost "..key)
 b:Disable();b:GetScript("OnEnter")(b)
 assert(b.icon:GetAlpha()==.25 and b.plate.rgba[4]==0 and highlight.tint[4]==0,"disabled emphasis")
 b:Hide();b:Enable();b:Show()
 assert(not b.hovered and b.actionSelected and b.icon.tint[3]==blue,"pooled icon retained hover")
end
local cfg={movementLocked=false}
local lock=wm:CreateLock(UIParent,function()return cfg end,function()end)
lock:GetScript("OnClick")();assert(cfg.movementLocked and lock.actionSelected and lock.selectedIconKey=="lock-filled")
lock:GetScript("OnEnter")();lock:GetScript("OnLeave")();assert(lock.actionSelected and lock.icon:GetAlpha()==1)
lock:GetScript("OnClick")();assert(not cfg.movementLocked and not lock.actionSelected and lock.actionKey=="unlock")
assert(W:ConversationRowHeight()>=24 and W:ConversationRowStep()==W:ConversationRowHeight())
""")
print('Shared selection states passed: filled favorites/locks, persistent active hover state, and compact row metrics.')

lua.execute("""
local wm=Core.Components.WindowManager
for _,host in ipairs({W,G.room})do
 host.hub:Show();host:SetMinimized(false,true)
 host:HubSettings().minimizeEdge="TOP"
 local saved=Core.db.profile.chatTitleIconSize
 Core.db.profile.chatTitleIconSize=17
 host:LayoutHeaderStrip()
 assert(host.hubMark:GetWidth()==17 and host.hubMark:GetHeight()==17,"legacy mark size ignored")
 Core.db.profile.chatTitleIconSize=nil
 host:LayoutHeaderStrip()
 assert(host.hubMark:GetWidth()==12 and host.hubMark:GetHeight()==12 and host.hubMark.points.LEFT.y==0,"default title mark geometry")
 Core.db.profile.chatTitleIconSize=saved
 local actions=host.hubActionButtons
 assert(actions.Maximize.actionKey=="maximize" and actions.CollapseTop.actionKey=="collapse-up" and actions.CollapseBottom.actionKey=="collapse-down")
 local lock=host.movementLockButton
 assert(not actions.Settings:IsShown() and not actions.Maximize:IsShown() and not lock:IsShown())
 assert(actions.CollapseTop:IsShown() and not actions.CollapseBottom:IsShown() and actions.Minimize:IsShown())
 assert(actions.Close:IsShown() and actions.Windows:IsShown() and actions.Search:IsShown())
 local primary=0
 for _,button in pairs(actions)do
   if button:IsShown()then
     primary=primary+1
     assert(button:GetWidth()>=24 and button:GetHeight()==24 and button.icon:GetWidth()==12
       and button.icon:GetHeight()==12 and button.icon.points.CENTER.y==0 and button.points.RIGHT.y==0,
       "title artwork or target off center "..tostring(button.windowAction))
     assert(button.icon.points.CENTER.x==-(button:GetWidth()-24)/2)
     if button.countLabel then
       assert(button.countLabel.points.LEFT.y==0)
     end
   end
 end
 assert(primary==(host==W and 5 or 6),"excess primary room actions "..primary)
 local closeX=actions.Close.points.RIGHT.x
 assert(closeX>actions.CollapseTop.points.RIGHT.x and actions.CollapseTop.points.RIGHT.x>actions.Windows.points.RIGHT.x)
 assert(wm:SetWindowLocked(host,true))
 assert(not actions.Close:IsShown() and lock:IsShown() and lock.actionSelected and lock.points.RIGHT.x==closeX)
 host:LayoutHeaderStrip()
 assert(not actions.Close:IsShown() and lock:IsShown())
 lock:GetScript("OnClick")(lock)
 assert(actions.Close:IsShown() and actions.Close.points.RIGHT.x==closeX and not lock:IsShown())
 assert(actions.Maximize.windowTooltip=="Maximize window")
 local width,height=host.hub:GetWidth(),host.hub:GetHeight()
 wm:ToggleMaximized(host)
 assert(host.maximized and actions.Maximize.actionKey=="restore-size" and actions.Maximize.windowTooltip=="Restore window size")
 wm:ToggleMaximized(host)
 assert(not host.maximized and host.hub:GetWidth()==width and host.hub:GetHeight()==height,"restore lost original room dimensions")
 wm:CollapseToward(host,"BOTTOM")
 assert(host.hubContent:IsShown(),"collapse blinked body off before its fade")
 if host.finishCollapse then host.finishCollapse()end
 assert(not actions.CollapseTop:IsShown() and actions.CollapseBottom:IsShown() and actions.CollapseBottom.windowTooltip=="Restore window" and actions.CollapseBottom.actionKey=="collapse-up")
 host:SetMinimized(false,true)
end
do
 local h=G.room
 local oldHover,oldDown=ui.dock.hovered,mouseDown
 local function drag(host,title)
   ui.dock.hovered,mouseDown=true,true
   title:GetScript("OnDragStart")(title)
   host.hubMoveDriver:GetScript("OnUpdate")()
   assert(wm.roomDropHint and wm.roomDropHint:IsVisible() and wm.roomDropHint.target==ui.dock,"held title did not highlight General")
 end
 local title=h.hubTitleButton
 drag(h,title);h.hub:Hide();h.hub:Show()
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized and not h.hubMoving,"hide committed a drop")
 drag(h,title);wm:SetWindowLocked(h,true)
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized and not h.hubMoving,"lock committed a drop")
 wm:SetWindowLocked(h,false)
 drag(h,title);combat=true;title:GetScript("OnDragStop")(title);combat=false
 assert(not h.tabMinimized and not (wm.pendingTabStates and wm.pendingTabStates[h]),"combat queued a drop")
 Core.sunderMoverUnlocked=true;h:BeginHubMove();h:UpdateHubMove();h:StopHubMove(true)
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized,"edit overlay minimized a room")
 Core.sunderMoverUnlocked=false
 for _,key in ipairs({"previewActive","isolatedRoom"})do
   local old=h[key];h[key]=true
   assert(not wm:UpdateRoomDrop(h) and not wm.roomDropHint:IsShown(),"ineligible room offered a drop")
   h[key]=old
 end
 drag(h,title);ui.container:Hide();title:GetScript("OnDragStop")(title);ui.container:Show()
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized,"hidden General received a drop")
 drag(h,title);ui.dock:Hide();title:GetScript("OnDragStop")(title);ui.dock:Show()
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized,"hidden header received a drop")
 drag(h,title);ui.dock.hovered=false;title:GetScript("OnDragStop")(title)
 assert(not wm.roomDropHint:IsShown() and not h.tabMinimized,"release over the transcript committed a stale drop")
 -- Resolve TOPLEFT offsets so a dropped anchor cannot pass as the fixture's fixed position.
 h:HubSettings().minimizeEdge="TOP"
 h.hub.GetLeft=function(frame)return UIParent:GetLeft()+select(4,frame:GetPoint(1)) end
 h.hub.GetTop=function(frame)return UIParent:GetTop()+select(5,frame:GetPoint(1)) end
 h.hub:ClearAllPoints();h.hub:SetPoint("TOPLEFT",UIParent,"TOPLEFT",30,-90)
 drag(h,title)
 h.hub:ClearAllPoints();h.hub:SetPoint("TOPLEFT",UIParent,"TOPLEFT",70,-50)
 mouseDown=false;h.hubMoveDriver:GetScript("OnUpdate")()
 assert(h.tabMinimized and not h.hubMoving and not h.windowMoveDriver:GetScript("OnUpdate"))
 assert(not wm.roomDropHint:IsShown())
 local start=W.hub.StartMoving;W.hub.StartMoving=false
 -- Even a stale, visible external strip cannot accept a release outside the header.
 local previous=wm.minimizedStrip
 wm.minimizedStrip=CreateFrame("Frame",nil,UIParent);wm.minimizedStrip.hovered=true
 drag(W,W.hubChrome);ui.dock.hovered=false
 W.hubChrome:GetScript("OnDragStop")(W.hubChrome)
 assert(not W.tabMinimized and not wm.roomDropHint:IsShown(),"external strip accepted a room")
 wm.minimizedStrip:Hide();wm.minimizedStrip=previous
 drag(W,W.hubChrome)
 W.hubChrome:GetScript("OnDragStop")(W.hubChrome)
 assert(W.tabMinimized and not W.hubMoving,"fallback release over the General header failed")
 W.hub.StartMoving=start
 wm:EnableRoomTabs()
 wm:LayoutRoomTabs(ui.dock,160,600)
 for _,host in ipairs({W,h})do
   local tab=host.minimizedTab
   assert(tab:IsVisible() and tab:GetParent()==ui.dock.scrollFrame.child,"minimized room outside General header")
   tab:GetScript("OnClick")(tab,"LeftButton")
   assert(wm.activeRoomTab==host and host.inMain and host.tabMinimized and host.hub:GetParent()==ui.container,
     "title drop followed by a tab click did not select the original room in General")
   assert(host.hub:IsVisible() and not host.hubChrome:IsVisible(),"selected room left duplicate chrome")
   wm:PopOutRoomTab(host)
   assert(not host.inMain and not host.tabMinimized and host.hub:GetParent()==UIParent,"pop out did not return the floating shell")
 end
 assert(h.hub:IsShown() and W.hub:IsShown() and not wm.minimizedStrip)
 assert(h.hub:GetLeft()==UIParent:GetLeft()+30 and h.hub:GetTop()==UIParent:GetTop()-90,"restore lost floating position")
 h.hub.GetLeft=nil;h.hub.GetTop=nil
 ui.dock.hovered,mouseDown=oldHover,oldDown
end
assert(W.hubActionButtons.Windows.actionKey=="window-menu")
assert(G.room.hubActionButtons.Roster.actionKey=="roster")
local b=wm:CreateAction(UIParent,"pin","Pin",function()end)
wm:SetActionSelected(b,true,"pin");b:Disable();b:GetScript("OnDisable")();b:GetScript("OnEnter")()
assert(b.icon:GetAlpha()==.25 and b.plate.rgba[4]==0,"disabled control regained hover/selected emphasis")
b:Enable();b:GetScript("OnEnable")();b:GetScript("OnLeave")()
assert(b.actionSelected and b.icon:GetAlpha()==1)
b:GetScript("OnMouseDown")();b:Hide();b:Show()
assert(not b.hovered and b.icon.points.CENTER.y==0,"hidden control retained hover or pressed offset")
""")
print('Semantic window capabilities passed: unique icons/commands, shared maximize restore and directional collapse, no initial body blink, disabled and recycled action feedback.')

lua.execute("""
local wm=Core.Components.WindowManager
for _,host in ipairs({W,G.room})do
 host.hub:Show();host:SetMinimized(false,true);host:HubSettings().minimizeEdge="BOTTOM"
 local surface=host.hub.windowSurface
 local full=surface.bodyFrame:GetHeight()
 host:SetMinimized(true)
 local step=host.hub:GetScript("OnUpdate");step(host.hub,.04)
 assert(surface.bodyFrame:GetHeight()<full and surface.bodyFrame:GetHeight()>1,"surface kept full height while room moved")
 assert(surface.bodyFrame:GetAlpha()==1,"surface faded instead of clipping")
 host.finishCollapse();assert(not surface.bodyFrame:IsShown())
 host:SetMinimized(false,true)
 assert(surface.bodyFrame:IsShown() and surface.bodyFrame:GetAlpha()==1)
end
local action=G.room.hubActionButtons.Roster
local original=Core.db.profile.guildChat.rosterShown
Core.db.profile.guildChat.rosterShown=true;wm:RefreshRoomActions(G.room)
action:GetScript("OnClick")(action)
assert(not action.actionSelected and action.windowTooltip=="Show member roster","roster selected state did not refresh after hiding")
action:GetScript("OnClick")(action)
assert(action.actionSelected and action.windowTooltip=="Hide member roster")
Core.db.profile.guildChat.rosterShown=original;wm:RefreshRoomActions(G.room)
G.room:SetMinimized(true,true)
assert(not action.actionSelected and not action.disabled and action.windowTooltip=="Restore window and show members","collapsed roster retained active feedback")
G.room:SetMinimized(false,true);assert(not action.disabled)

local counter=G.room.unreadBadge
assert(counter:GetWidth()<50 and not counter.icon)
local room=G.room
G:AcknowledgeMessages();room:SetMinimized(true,true)
assert(room.hubMark.points.LEFT.x==12 and counter.points.LEFT.x==12 and room.hubTitle.points.LEFT.x==30)
assert(counter:IsShown() and not counter:GetFontString():IsShown() and counter:GetWidth()==room.hubMark:GetWidth())
counter:GetScript("OnClick")(counter)
if room.finishCollapse then room.finishCollapse() end
assert(not room.minimized,"clicking the empty Guild bubble did not restore")
local saved=Core.db.profile
local showMark,size,gap,left,showLine=saved.chatTitleIcons,saved.chatTitleIconSize,saved.chatTitleIconGap,saved.textLeftPadding,saved.chatSelectionIndicator
saved.chatTitleIconSize,saved.chatTitleIconGap,saved.textLeftPadding=17,9,2
G:LayoutRoomChrome()
assert(room.hubMark.points.LEFT.x==10 and room.hubTitle.points.LEFT.x==36 and counter:GetWidth()==17)
local line=room.hubChrome.selectionLine
assert(line and line:IsShown() and line:GetHeight()==1)
local start=line.points.BOTTOMLEFT
assert(start.relative==room.hubChrome and start.rpoint=="LEFT" and start.x==10 and start.y==-14)
saved.chatTitleIcons=false;saved.chatSelectionIndicator=false;G:LayoutRoomChrome()
assert(not counter:IsShown() and room.hubTitle.points.LEFT.x==10,"hidden icon or zero still reserved space")
assert(not line:IsShown(),"disabled selection line remained")
G.unread=1;G:UpdateUnread()
assert(counter:IsShown() and counter.points.LEFT.x==10 and counter:GetFontString().points.LEFT.x==0,"icon-off unread lost")
assert(room.hubTitle.points.LEFT.x==10+counter:GetWidth()+3)
G:AcknowledgeMessages()
saved.chatTitleIcons,saved.chatTitleIconSize,saved.chatTitleIconGap,saved.textLeftPadding,saved.chatSelectionIndicator=showMark,size,gap,left,showLine
G:LayoutRoomChrome();assert(line:IsShown() and line==room.hubChrome.selectionLine)
local a=CreateFrame("Frame"):CreateTexture();local b=CreateFrame("Frame"):CreateTexture()
wm:StyleTitleIcon(a,false);wm:StyleTitleIcon(b,false)
assert(a:GetAlpha()==b:GetAlpha())
""")
print('Guild parity regressions passed: actual surface intermediate height/alpha for both adapters, roster state after real click, number-only title counters and shared title icon opacity.')

lua.execute("""
local wm=Core.Components.WindowManager
for _,host in ipairs({W,G.room})do
 host.hub:Show();host:SetMinimized(false,true)
 for _,edge in ipairs({"TOP","BOTTOM"})do
  host:HubSettings().minimizeEdge=edge
  for _,minimized in ipairs({true,false})do
   if not minimized then
    host:ApplyHubAppearance() -- style refresh while fully collapsed
    assert(not host.hub.windowSurface.bodyFrame:IsVisible())
   end
   host:SetMinimized(minimized)
   local step=host.hub:GetScript("OnUpdate")
   for tick=1,11 do
    step(host.hub,.02)
    local surface=host.hub.windowSurface
    assert(surface.bodyFrame:IsShown() and surface.bodyFrame:GetAlpha()==1,"body vanished before transition completed")
    assert(surface.body:IsVisible(),"body fill stayed hidden during expansion")
    assert(surface.sidebar:GetWidth()>1 and surface.sidebar:IsVisible() and surface.divider:IsVisible(),"names pane stayed blank during expansion")
    assert(surface.bodyFrame:GetHeight()==math.max(1,host.hub:GetHeight()-surface.bodyTop+(surface.bottomExtent or 0)),"backing escaped the moving bounds")
    assert(host.hubContent:IsShown() and host.hubContent:GetAlpha()==1 and host.hubContent.clipsChildren,"native content was hidden instead of clipped")
    if host==W and host:IsConversationList()then
     local list=host.previewActive and host.previewTabScroll or host.tabScroll
     local expected=math.max(1,host.hub:GetHeight()-host:HeaderHeight()-32-math.max(5,wm:BodyPadding()))
     assert(list:IsShown() and list:GetHeight()==expected,"people list collapsed ahead of the window: "..edge.."/"..tostring(minimized).."/"..tick.." shown="..tostring(list:IsShown()).." height="..list:GetHeight().." expected="..expected)
    end
   end
   step(host.hub,.03)
   assert(not host.collapseAnimation and not host.hub:GetScript("OnUpdate"))
   assert(host.hub.windowSurface.bodyFrame:IsShown()==not minimized)
  end
 end
end
""")
print('Clipped transition regression passed: both directions and hosts retain opaque body/content/list until completion, follow bounds at every tick, and clean up drivers.')

lua.execute("""
local list=G.filtered
G.filtered={};G:RenderRoster()
assert(not G.scroll.scrollRail.thumb:IsShown() and G.scroll.scrollRail:IsShown(),"fitting roster lost its scroll-area affordance")
G.filtered=list;G:RenderRoster()
local selected=W.selected;W.selected=nil;W:RefreshConversationEmptyState()
assert(W.hubEmpty:GetText()=="No conversation selected.\\n\\nSelect a conversation to view its messages.")
W.selected=selected;W:RefreshConversationEmptyState()
""")

lua.execute("""
local wm=Core.Components.WindowManager
local saved=Core.db.profile.bodyPadding
for _,pad in ipairs({0,8,16})do
 Core.db.profile.bodyPadding=pad
 G.room:LayoutHub()
 assert(G.scroll.points.BOTTOMRIGHT.x==0 and G.scroll.points.BOTTOMRIGHT.y==math.max(5,pad),"roster bottom inset")
end
Core.db.profile.bodyPadding=saved
G.room:LayoutHub()
local rail=G.scroll.scrollRail
assert(G.scroll.points.BOTTOMRIGHT.x==0 and rail.points.TOPRIGHT.x==-1)
assert(rail:GetWidth()==wm.SCROLL_RAIL_WIDTH and rail:GetHeight()==G.scroll:GetHeight()-8)
""")

lua.execute("""
G.onlineCount=5;G.totalCount=13;G:LayoutRoomChrome()
local roster=G.room.hubActionButtons.Roster
assert(roster.countLabel:GetText()=="5/13" and roster:GetWidth()>24)
local x=roster.iconOffsetX
roster:GetScript("OnMouseDown")();roster:GetScript("OnMouseUp")()
assert(roster.icon.points.CENTER.x==x,"count icon shifted after clicking")
""")

# A character rename changes AceDB's char key, while native chat windows survive.
lua.execute("""
local frame=G.frame;local before=openCalls
frame:Show();G.room.hub:Hide();G.frame=nil
Core.db.char.guildChat={}
function GetChatWindowMessages(id)if id==frame:GetID()then return "GUILD"end;return "SAY"end
G:RestoreWindow();drain()
assert(G.frame==frame and openCalls==before,"orphaned native Guild slot was not recovered after char-state loss")
assert(G.room.hub:IsShown() and G.panel:IsVisible() and G.room.hubActionButtons.Roster.countLabel,"recovered room lost member pane or header")
""")

lua.execute("""
local frame=G.frame;local native=ui:GetChatWindow(frame);local before=openCalls
local parent=native.slidingMessageFrame:GetParent()
-- The real addon parks the native frame; its visible replacement still proves open.
G.room.hub:Hide();frame:Hide();native.slidingMessageFrame:SetParent(UIParent);native.slidingMessageFrame:Show()
G.frame=nil;Core.db.char.guildChat={}
assert(G:SavedFrame()==frame,"visible replacement renderer was ignored")
local groups=GetChatWindowMessages
GetChatWindowMessages=function(id)if id==frame:GetID()then return "GUILD","SAY"end end
assert(not G:SavedFrame(),"recovery took over a mixed-purpose native tab")
GetChatWindowMessages=groups
G:RestoreWindow();drain()
assert(G.frame==frame and G.room.hub:IsShown() and openCalls==before)
""")
print('Guild recovery passed: missing per-character slot, visible native/replacement windows, dedicated-filter guard, no duplicate window and complete roster/header restoration.')

lua.execute("""
local saved=Core.db.char.guildChat.frameID;Core.db.char.guildChat.frameID=nil
local frame=G.frame;local groups=GetChatWindowMessages
local previous=_G.ChatFrame4;local previousName=nativeNames[4]
local other=CreateFrame("Frame",nil,UIParent);_G.ChatFrame4=other;nativeNames[4]="Guild Chat";other:Show()
GetChatWindowMessages=function(id)if id==frame:GetID() or id==4 then return "GUILD"end end
assert(not G:SavedFrame(),"ambiguous Guild slots were silently adopted")
_G.ChatFrame4=previous;nativeNames[4]=previousName;GetChatWindowMessages=groups
G.closedSlots=G.closedSlots or {};G.closedSlots[frame]=true
assert(not G:SavedFrame(),"closed Guild slot was resurrected")
G.closedSlots[frame]=nil;Core.db.char.guildChat.frameID=saved
""")

lua.execute("""
LOCALIZED_CLASS_NAMES_MALE={MAGE="Mage",WARRIOR="Warrior"}
local wm=Core.Components.WindowManager
local row=CreateFrame("Button",nil,UIParent);row:SetNormalFontObject("SunderChatDockFont")
local label=row:GetFontString();label:SetWidth(64);label:SetPoint("LEFT",25,0)
-- Extra type space comes from the sidebar while preserving a usable transcript.
local oldListSize=Core.db.profile.memberListFontSize
Core.db.profile.memberListFontSize=20
assert(wm:PeopleSidebarWidth(412)>=160 and 412-wm:PeopleSidebarWidth(412)>=220)
assert(wm:PeopleSidebarWidth(340)<=120)
Core.db.profile.memberListFontSize=oldListSize
local short=UIParent:CreateFontString()
function short:GetUnboundedStringWidth()return #self:GetText()*7 end
wm:StylePersonDetail(W,short,{level=55,class="Death Knight"},52)
assert(short:GetText()=="55","short metadata exposed half a class")
wm:StylePersonDetail(W,short,{level=55,class="Death Knight"},160)
assert(short:GetText()=="55 · Death Knight","wider metadata lost class")
W:LayoutPersonDetails(row,"Test Mage",{level=34,classFile="MAGE",online=true})
assert(row.personDetails:GetText()=="34 · Mage" and row.personDetails:GetWidth()<=row:GetWidth()-8)
assert(row.personDetails.font[2]<W:InterfaceTextSize() and row.personDetails.textColor[4]<1)
assert(label.points.TOPLEFT.y==0 and label:GetHeight()==wm:MemberListSize()+2)
W:LayoutPersonDetails(row,"Test Mage",{level=34,classFile="MAGE",online=false})
assert(label.textColor[4]==.45 and row.personDetails.textColor[4]==.4,"offline whisper identity not dimmed")
W:LayoutPersonDetails(row,"Unknown",{})
assert(label.textColor[4]==.45,"unconfirmed whisper presence was shown as online")
assert(not row.personDetails:IsShown() and label.points.LEFT.y==2,"recycled row retained another character's details")
local api=C_FriendList
C_FriendList={GetNumFriends=function()return 1 end,GetFriendInfoByIndex=function()return {name="Test Friend",level=27,className="Mage",connected=true}end}
W:RefreshPersonMetadata();drain()
assert(W:PersonDetails("Test Friend").level==27 and W:PersonDetails("Test Friend").classFile=="MAGE")
C_FriendList=api
local filtered=G.filtered
G.filtered={{name="Test Mage",level=34,class="Mage",classFile="MAGE",rank="Officer",note="Public note",zone="",online=true,key="test mage",guildKey=G.currentGuild}}
local index=G.memberByName;G.memberByName={["test mage"]=G.filtered[1]}
local previous=useGuildRosterFixture(G.filtered)
G:RenderRoster()
assert(G.rows[1].details:GetText()=="34 · Mage" and G.rows[1].rank:GetText()=="Officer · Public note")
assert(not G.rows[1].rank:IsShown() and G.rows[1].details.points.TOPLEFT.y-G.rows[1].details:GetHeight()>=-G.rowHeight,"compact row detail overflowed")
local hints,add={},GameTooltip.AddLine
function GameTooltip:AddLine(line) hints[#hints+1]=line end
local member=G.rows[1]
member:GetScript("OnEnter")(member)
assert(hints[1]:find("Test Mage",1,true) and hints[2]=="Officer" and hints[3]=="Public note")
assert(hints[4]==wm:FormatPersonDetail(member.member) and hints[5]=="Online" and #hints==6)
member:GetScript("OnLeave")(member)
GameTooltip.AddLine=add
G.memberByName=index;G.filtered=filtered;G:RenderRoster()
roster=previous
""")
print('Person metadata passed: dim class color/smaller font, level/class formatting, bounded detail width, recycled unknown clearing, passive friend lookup and preserved Guild rank/public notes.')

lua.execute("""
local profile=Core.db.profile
local oldTitle,oldMessage=profile.windowTitleFontSize,profile.messageFontSize
profile.windowTitleFontSize,profile.messageFontSize=16,13
local motd=GetGuildRosterMOTD
GetGuildRosterMOTD=function()return "Welcome home. Tonight: guild dungeon runs."end
G.room.hub:Show();G.room:SetMinimized(false,true);G.room:LayoutHub()
assert(G.motdLabel:IsShown() and G.motdLabel:GetText()==GetGuildRosterMOTD())
local wm=Core.Components.WindowManager
assert(G.conversationLabel.font[2]==wm:WindowTitleSize())
assert(G.motdLabel.font[2]==Core.db.profile.messageFontSize)
for _,label in ipairs({G.guildLabel,G.countLabel,G.search,G.searchPlaceholder,G.empty})do
 assert(label.role=="memberListFont" and select(2,label:GetFont())==wm:MemberListSize(),"Guild roster control ignored member typography")
end
assert(G.guildBook:IsShown() and not G.guildMore:IsShown())
assert(G.captionRule:IsShown() and G.captionRule:GetHeight()==1 and G.captionRule.points.BOTTOMLEFT and G.captionRule.points.BOTTOMRIGHT)
assert(G.motdLabel.points.TOPLEFT and G.motdLabel:GetWidth()>0 and G.captionHelp:GetHeight()>=G.motdLabel:GetHeight()+G.conversationLabel:GetHeight())
local savedPadding=Core.db.profile.bodyPadding
for _,message in ipairs({"Welcome home.",""})do
 GetGuildRosterMOTD=function()return message end
 for _,pad in ipairs({0,8,16})do
  Core.db.profile.bodyPadding=pad
  G.room:LayoutHub()
  local title,detail=G.conversationLabel,G.motdLabel
  assert(-title.points.TOPLEFT.y==G.room:HeaderHeight()+pad)
  local bottom=pad+title:GetHeight()
  if message~="" then bottom=bottom-detail.points.TOPLEFT.y+detail:GetHeight()+5 end
  assert(G.captionHelp:GetHeight()==bottom,"Guild caption must clear the bronze rule without a second body inset")
  assert(-G.column.points.TOPLEFT.y+Constants.DOCK_HEIGHT==G.room:HeaderHeight()+bottom,"Guild transcript should supply the only inner padding")
 end
end
assert(not G.motdLabel:IsShown() and not G.guildMore:IsShown())
Core.db.profile.bodyPadding=savedPadding
GetGuildRosterMOTD=function()return string.rep("Long guild announcement. ",30)end
G.room:LayoutHub()
assert(G.guildMore:IsShown() and G.motdLabel:GetHeight()<=2*(Core.db.profile.messageFontSize+4))
for _,button in ipairs({G.guildMore,G.guildBook})do
 button:GetScript("OnClick")(button)
 assert(G.infoMode=="guild" and G.infoTab=="overview" and not G.column:IsShown())
 local back=G.infoDrawer.chatBack
 assert(back:IsShown() and back:GetText()=="Back to chat")
 local line,addLine=nil,GameTooltip.AddLine
 function GameTooltip:AddLine(text)line=text end
 back:GetScript("OnEnter")(back)
 assert(GameTooltip:IsShown() and line==back:GetText())
 G:OnGuildMessage("Test Guild Member")
 assert(GameTooltip:IsShown() and line==back:GetText(),"hovered Back tooltip missed waiting count")
 back:GetScript("OnLeave")(back)
 GameTooltip.AddLine=addLine
 assert(G.unread==1 and back:GetText()=="Back to chat · 1","hidden message missing from Back")
 back:GetScript("OnClick")(back)
 assert(G.column:IsShown() and G.unread==0)
end
GetGuildRosterMOTD=motd
profile.windowTitleFontSize,profile.messageFontSize=oldTitle,oldMessage
G.room:LayoutHub()
local cfg=G.room:HubSettings()
if not cfg then cfg={};Core.db.char.guildChat.roomGeometry=cfg end
cfg.movementLocked=true
G.room.roomResize:GetScript("OnMouseDown")(G.room.roomResize,"LeftButton")
G.room.hubResize:GetScript("OnMouseDown")(G.room.hubResize,"LeftButton")
assert(not G.room.roomResize.resizeState and not G.room.hubResize.resizeState,"locked room resize began")
cfg.movementLocked=false
""")

renderer=root.joinpath('Components/SlidingMessageFrame.lua').read_text(encoding='utf-8')
ingress=renderer[renderer.index('local function shouldSkipMessage'):renderer.index('function SlidingMessageFrameMixin:ReloadMessagesFromChatFrame')]
lua.execute('local SlidingMessageFrameMixin={};local TP={IsMessageBlacklisted=function()return false end};local scheduled=0;local UIManager={QueueFrameForUpdate=function()scheduled=scheduled+1 end};'+ingress+"""
local f={state={incomingMessages={},incomingScrollbackMessages={}}};for k,v in pairs(SlidingMessageFrameMixin)do f[k]=v end
local motd=string.format(GUILD_MOTD_TEMPLATE,"Welcome")
f:AddMessageAt(1,G.frame,motd,1,1,1,40);f:BackFillMessageAt(1,G.frame,motd,1,1,1,40)
assert(#f.state.incomingMessages==0 and #f.state.incomingScrollbackMessages==0,"MOTD returned to Guild transcript")
local general=CreateFrame("Frame")
for _,text in ipairs({"", "   ", "|cff112233  |r"}) do
 assert(not f:AddMessageAt(123,general,text,1,1,1,1),"blank native message counted as a real arrival")
 f:BackFillMessageAt(123,general,text,1,1,1,1)
end
assert(scheduled==0 and #f.state.incomingMessages==0 and #f.state.incomingScrollbackMessages==0,"blank rows entered a render queue")
local oldSecret=secret
secret="    "
local controls={"System message", "|Hitem:123|h[Item]|h", "|T123:12:12|t", "|Aspell-icon:12:12|a", "||r", secret}
for i,text in ipairs(controls) do
 assert(f:AddMessageAt(123,general,text,0,0,0,1,2,i))
 f:BackFillMessageAt(123,general,text,0,0,0,1,2,i)
 for _,queue in ipairs({f.state.incomingMessages,f.state.incomingScrollbackMessages}) do
  assert(queue[i][2]==text and queue[i][3]==0 and queue[i][8]==i and queue[i].receivedAt==123)
 end
end
secret=oldSecret
assert(scheduled==#controls*2)
assert(f:AddMessageAt(1,G.frame,"normal guild line",1,1,1,40))
""")

lua.execute("""
local function watchGuildTooltip()
 local saved=GameTooltip
 GameTooltip={}
 function GameTooltip:SetOwner(owner)self.owner=owner;self.lines={}end
 function GameTooltip:IsOwned(owner)return self.owner==owner end
 function GameTooltip:IsShown()return self.shown end
 function GameTooltip:Show()self.shown=true end
 function GameTooltip:Hide()self.shown=false;self.owner=nil end
 function GameTooltip:AddLine(line)self.lines[line]=true end
 return saved
end
do
 local saved=watchGuildTooltip()
 local badge=G.room.unreadBadge
 G.room:SetMinimized(true,true)
 G:OnGuildMessage("Party Tank","TankGUID");drain()
 badge:GetScript("OnEnter")(badge)
 assert(badge:IsVisible() and GameTooltip.lines["1 unread message"])
 assert(GameTooltip.lines["Click to expand this window"],"collapsed Guild hint doesn't name its action")
 for i=2,102 do
  G:OnGuildMessage("Party Tank","TankGUID");drain()
  assert(badge:GetText()==(i>99 and "99+" or tostring(i)))
  assert(GameTooltip:IsOwned(badge) and GameTooltip:IsShown() and GameTooltip.lines[i.." unread messages"],
    "stationary Guild badge missed unread "..i)
 end
 GameTooltip.shown=false
 G:OnGuildMessage("Party Tank","TankGUID");drain()
 assert(not GameTooltip:IsShown(),"unread refresh revived a hidden tooltip")
 badge:GetScript("OnEnter")(badge)
 G.room.hubChrome:Hide()
 G:OnGuildMessage("Party Tank","TankGUID");drain()
 assert(not badge:IsVisible() and not GameTooltip:IsShown(),"hidden Guild badge retained its tooltip")
 G.room.hubChrome:Show()
 G.room:SetMinimized(false,true);drain()
 GameTooltip=saved
end
local members,filtered=G.members,G.filtered
local zone=GetRealZoneText;GetRealZoneText=function()return "City"end
local function member(name,online,where,class)
 return {key=name:lower(),name=name,online=online,zone=where,class=class,classFile="MAGE",level=34,rank="Officer",rankIndex=1,note="Public note",guildKey=G.currentGuild}
end
local a,b,c=member("Alpha",true,"City","Mage"),member("Beta",true,"Forest","Mage"),member("Gamma",false,"City","Mage")
G.members={a,b,c};G.onlineCount=2;G.totalCount=3;G.query="";gp.offline=false
local previous=useGuildRosterFixture(G.members)
G:SetRosterFilter("all");assert(#G.filtered==2)
assert(G.countLight:IsShown() and G.countLabel:GetText()=="2" and G.countHelp:IsShown())
local addLine,setText=GameTooltip.AddLine,GameTooltip.SetText
local hint=""
GameTooltip.AddLine=function(_,line)hint=hint..line end
GameTooltip.SetText=GameTooltip.AddLine
G.countHelp:GetScript("OnEnter")(G.countHelp)
GameTooltip.AddLine,GameTooltip.SetText=addLine,setText
assert(hint:find("2 Online",1,true) and hint:find("1 Offline",1,true),"presence tooltip needs both counts")
do
 local saved,row=watchGuildTooltip(),G.rows[1]
 G.countHelp:GetScript("OnEnter")(G.countHelp)
 G.totalCount=4;G:RenderRoster()
 assert(GameTooltip.lines["2 Online · 2 Offline"],"Guild total changed with unchanged online count")
 G.totalCount=3;G:RenderRoster()
 local person=row.member
 row:GetScript("OnEnter")(row)
 assert(GameTooltip:IsOwned(row) and GameTooltip.lines.Online)
 local whisper="Click for details. Use the right-side star/pin to organize. Double-click to whisper."
 local events=Core.Components.WindowManager.chatOpacityEvents
 assert(GameTooltip.lines[whisper])
 combat=true;events:GetScript("OnEvent")(events,"PLAYER_REGEN_DISABLED")
 assert(GameTooltip:IsOwned(row) and GameTooltip.lines.Online and not GameTooltip.lines[whisper],"Guild offers whisper during combat")
 assert(GameTooltip.lines["Click for details."] and not GameTooltip.lines["Click for details and alerts."],"online Guild hint offers an offline alert")
 combat=false;events:GetScript("OnEvent")(events,"PLAYER_REGEN_ENABLED")
 assert(GameTooltip.lines[whisper],"Guild whisper missing after combat")
 local zone=person.zone
 person.zone="Harbor";person.status="AFK";G:RenderRoster()
 assert(GameTooltip.lines.Harbor and GameTooltip.lines.Away and not GameTooltip.lines[zone],"Guild member hints retained stale details")
 local unchanged=GameTooltip.lines
 G.scroll:GetScript("OnVerticalScroll")(G.scroll)
 assert(GameTooltip.lines==unchanged,"scroll repainted unchanged member tooltip")
 person.zone=zone;person.status=nil
 G.filtered={G.filtered[2],G.filtered[1]};G:RenderRoster()
 assert(not GameTooltip:IsShown(),"recycled Guild row kept previous tooltip")
 G:SetRosterFilter("all")
 G:SetRosterShown(false)
 assert(G.toggle:IsVisible())
 G.toggle:GetScript("OnEnter")(G.toggle)
 G.totalCount=4;G:RenderRoster()
 assert(GameTooltip.lines["2 Online · 2 Offline"] and GameTooltip.lines["Show / hide members"],"compact toggle lost current presence or action")
 G.toggle:GetScript("OnLeave")(G.toggle)
 G.totalCount=3;G:SetRosterShown(true)
 GameTooltip=saved
end
local filters=G.rosterFilters
local function checkFilters(width,expected)
 local bottom=G:LayoutRosterFilters(30,width)
 local used=0
 for index,button in ipairs(filters.buttons)do
  assert(button.points.TOPLEFT.x==used and button:GetHeight()==filters:GetHeight())
  used=used+button:GetWidth()
  if index<3 then
   local label=button:GetFontString()
   assert(label:GetText()==(index==1 and expected or "Zone"))
   assert(button.normalFont and button.normalFont==button.highlightFont and button.normalFont==button.disabledFont,
    "roster filter can change font on hover")
   assert(label.points.CENTER and label:GetHeight()>=label.font[2] and label:GetWidth()<=button:GetWidth(),"filter text lacks a bounded line box")
   assert(label:GetWidth()>=label:GetStringWidth(),"filter label clipped")
   assert(label.font[2]>=math.min(12,W:InterfaceTextSize()),"filter labels too small")
  else assert(button.icon:IsShown())end
 end
 assert(used==width-2*W:BodyPadding() and bottom>=30+filters:GetHeight())
end
checkFilters(130,"Online")
G:LayoutRosterFilters(30,80)
assert(filters.buttons[1].icon:IsShown() and not filters.buttons[1]:GetFontString():IsShown())
local zoneLabel=filters.buttons[2]:GetFontString()
assert(zoneLabel:GetWidth()>=zoneLabel:GetStringWidth(),"compact filters cut off Zone")
checkFilters(130,"Online")
assert(not filters.buttons[1].icon:IsShown() and filters.buttons[1]:GetFontString():IsShown())
local savedSize=Core.db.profile.tabFontSize
Core.db.profile.tabFontSize=24;gp.offline=true
checkFilters(160,"All")
Core.db.profile.tabFontSize=savedSize;gp.offline=false
G.query="no match";G:SetRosterFilter("zone")
assert(G.empty:IsShown() and G.empty:GetText():gsub("%s+"," ")=="No matching members." and G.empty:GetWidth()<=G.panel:GetWidth()-W:BodyPadding()*2)
for line in G.empty:GetText():gmatch("[^\\n]+")do
 assert(#line*7<=G.empty:GetWidth(),"roster status crosses the rail")
end
G.query="";G:SetRosterFilter("all")
assert(G.rowHeight==Core.Components.WindowManager:PersonRowHeight() and G.rows[1].separator:IsShown())
do
 local row=G.rows[1]
 local name=row.member.name
 row.member.name=string.rep("雪",24)
 G:RenderRoster()
 local short=row.name:GetText()
 assert(short:sub(-3)=="…" and row.name:GetStringWidth()<=row.name:GetWidth(),"roster name ended mid-letter")
 assert(short:sub(1,-4)==string.rep("雪",math.floor((#short-3)/3)),"roster name split UTF-8")
 row.member.name=name
 G:RenderRoster()
 assert(row.name:GetText()==name,"recycled roster name stayed abbreviated")
end
G.rosterFilters.buttons[2]:GetScript("OnClick")();assert(#G.filtered==1 and G.filtered[1]==a)
G:ToggleMemberFavorite(c);G:SetRosterFilter("favorites");assert(#G.filtered==1 and G.filtered[1]==c,"offline favorites disappeared")
assert(G.countLabel:GetText()=="2","presence count followed the roster filter")
G:SetRosterFilter("all");G.room.hub:SetSize(1000,450)
local savedWidth=G.room:HubSettings().peoplePaneWidth
local roomWidth,roomHeight=G.room.hub:GetWidth(),G.room.hub:GetHeight()
local oldDraft=G.frame.editBox:GetText()
G.frame.editBox:SetText("Unsent guild draft")
G:ShowGuildInfo();assert(G.infoDrawer:IsShown() and G.infoTab=="overview")
assert(not G.panel:IsVisible() and G.infoDrawer:GetWidth()==roomWidth,"Guild overview should fill the body")
assert(#G.infoDrawer.tabs==2 and G.infoDrawer.tabs[1]:GetText()=="Overview" and G.infoDrawer.tabs[2]:GetText()=="Members")
assert(G.room.hub:GetWidth()==roomWidth and G.room.hub:GetHeight()==roomHeight)
assert(not G.room.peopleDivider:IsShown(),"Guild info retained the live transcript divider")
assert(not G.column:IsShown() and not G.captionHelp:IsShown())
assert(G.room.hubActionButtons.Info.actionSelected)
local function exerciseFilter(button)
 local label=button:GetFontString()
 local base=button.indicator.rgba[4]
 local tooltip=GameTooltip
 local owns,hidden=true,0
 GameTooltip=setmetatable({IsOwned=function(_,owner)return owner==button and owns end,Hide=function()hidden=hidden+1 end},{__index=tooltip})
 button:GetScript("OnEnter")(button)
 assert(button.hovered and button:GetScript("OnMouseDown"),"missing filter feedback")
 button:GetScript("OnMouseDown")(button,"RightButton")
 assert(not button.pressed and label:GetAlpha()==1)
 button:GetScript("OnMouseDown")(button,"LeftButton")
 assert(button.pressed and label:GetAlpha()<1 and button.indicator.rgba[4]==base)
 if button.icon then assert(button.icon:GetAlpha()==label:GetAlpha())end
 button:GetScript("OnMouseUp")(button,"LeftButton")
 assert(not button.pressed and label:GetAlpha()==1 and button.hovered)
 button:GetScript("OnMouseDown")(button,"LeftButton")
 button:GetScript("OnLeave")(button)
 assert(not button.pressed and not button.hovered and label:GetAlpha()==1 and hidden==1)
 button:GetScript("OnEnter")(button)
 button:GetScript("OnMouseDown")(button,"LeftButton")
 owns=false
 button:GetScript("OnHide")(button)
 assert(not button.pressed and not button.hovered and label:GetAlpha()==1 and hidden==1,"stale press or foreign tooltip closed")
 GameTooltip=tooltip
end
exerciseFilter(filters.buttons[3]);exerciseFilter(G.infoDrawer.tabs[1])
for _,button in ipairs(G.infoDrawer.tabs) do
 assert(button.normalFont and button.normalFont==button.highlightFont and button.normalFont==button.disabledFont,
   "guild tab can change font on hover")
end
local whisper=W.OpenSavedFavorite;local sent=0;W.OpenSavedFavorite=function()sent=sent+1 end
-- Open a standalone roster card. Cards launched from the book retain its full-width drawer.
G:CloseGuildInfo()
G:ShowMemberCard(a);assert(sent==0 and G.infoDrawer.title:GetText()==Core.Components.WindowManager:FormatPersonName("Alpha",a))
combat=true;G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_DISABLED");assert(G.infoDrawer.whisper.disabled and G.infoDrawer.invite.disabled)
combat=false;G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_ENABLED");assert(not G.infoDrawer.whisper.disabled)
assert(G.infoDrawer.body:GetText():find("Public note",1,true) and G.infoDrawer.body:GetText():find("Officer",1,true))
G.infoDrawer.whisper:GetScript("OnClick")();assert(sent==1)
W.OpenSavedFavorite=whisper
local invite=InviteUnit;local group=IsInGroup;local invited
InviteUnit=function(name)invited=name end;IsInGroup=function()return false end
combat=true;G:InviteMember(a);assert(not invited)
combat=false;G:InviteMember(c);assert(not invited)
G:InviteMember(a);assert(invited=="Alpha")
InviteUnit=invite;IsInGroup=group
assert(G.infoDrawer:GetWidth()==280 and G.panel:IsVisible() and G.column:IsShown(),"wide standalone member card covered chat")
G.room.hub:SetWidth(500);G.room:LayoutHub()
assert(not G.column:IsShown() and not G.captionHelp:IsShown() and G.infoDrawer:GetWidth()<=500)
assert(not G.infoDrawer.back:IsShown() and G.infoDrawer.close:IsShown())
G.infoDrawer.close:GetScript("OnClick")(G.infoDrawer.close)
assert(G.column:IsShown() and G.frame.editBox:GetText()=="Unsent guild draft")
G.frame.editBox:SetText(oldDraft)
assert(G.room:HubSettings().peoplePaneWidth==savedWidth and G.room.hub:GetWidth()==500)
G:ShowGuildInfo()
G:CloseGuildInfo();assert(G.column:IsShown() and not G.infoDrawer:IsShown() and not G.room.hubActionButtons.Info.actionSelected)
G.members=members;G.filtered=filtered;GetRealZoneText=zone;G.rosterFilter="all";G:FilterRoster()
roster=previous
""")
print('Guild information passed: compact separators, zone/online/offline-favorite filters, responsive overview/member cards, explicit-only whisper/invite actions, permission guards and clean return to chat.')

lua.execute("""
local wm=Core.Components.WindowManager
local options={person={level=34,classFile="MAGE"},onFavorite=function()end,onPin=function()end,unread=true,unreadCount=3}
local row=CreateFrame("Button");row:SetNormalFontObject("SunderChatDockFont");row:SetText("Person");row:SetWidth(160);row.unread=row:CreateFontString()
for i=1,12 do
 options.selected=i%2==0;wm:LayoutPersonRow(W,row,options)
 assert(row:GetFontString().points.TOPLEFT.y==0 and row:GetFontString():GetHeight()==wm:MemberListSize()+2)
 assert(W:ConversationRowStep()==wm:PersonRowHeight(W),"Whispers adds a gap below the shared separator")
 local detailBottom=row:GetFontString():GetHeight()+1+row.personDetails:GetHeight()
 assert(row:GetHeight()-detailBottom==4,"optical separator clearance changed")
 assert(row.favoriteButton.points.RIGHT and row.pinControl.points.RIGHT and row.pinControl:IsShown() and not row.pinControl.disabled)
 assert(row.unread:IsShown() and row:GetFontString():GetWidth()<row:GetWidth()-50)
 assert(row.unread.points.TOPRIGHT and row.personDetails:GetWidth()>row:GetFontString():GetWidth(),
   "unread badge consumed the class line")
end
row:SetWidth(110)
wm:LayoutPersonRow(W,row,options)
local available=row:GetFontString():GetWidth()
assert(available>=40 and row.personDetails:GetWidth()>=60,"single digit obscured a compact identity")
options.unreadCount=1000
wm:LayoutPersonRow(W,row,options)
assert(row.unread:GetText()=="99+" and row:GetFontString():GetWidth()<available)
local oldSize=Core.db.profile.memberListFontSize
Core.db.profile.memberListFontSize=20
row:SetWidth(108);options.unreadCount=4
wm:LayoutPersonRow(W,row,options)
assert(row:GetFontString():GetWidth()>=70 and row.unread.points.TOPRIGHT,"large names collide with counts")
assert(row.pinControl.points.BOTTOMRIGHT and row.favoriteButton.points.BOTTOMRIGHT,"narrow actions consume the name line")
assert(row.pinControl:GetHeight()<=row:GetHeight()-22 and row.personDetails:GetWidth()>=60)
row:SetWidth(180);wm:LayoutPersonRow(W,row,options)
assert(row.pinControl.points.RIGHT and not row.pinControl.points.BOTTOMRIGHT,"wide row kept narrow placement")
Core.db.profile.memberListFontSize=oldSize
local first=wm:PersonPriority(true,true);assert(first<wm:PersonPriority(true,false) and wm:PersonPriority(true,false)<wm:PersonPriority(false,true) and wm:PersonPriority(false,true)<wm:PersonPriority(false,false))
local original=G.members
local function person(name,index)return {name=name,key=name:lower(),guildKey=G.currentGuild,online=true,class="Mage",classFile="MAGE",level=34,rank="Member",rankIndex=index,note="",zone="City"}end
local normal,fav,pin,both=person("A normal",0),person("B favorite",1),person("C pinned",2),person("D both",3)
G.members={normal,fav,pin,both};G.rosterFilter="all";G.query="";gp.offline=false
local previous=useGuildRosterFixture(G.members)
G:FilterRoster()
if not G:IsMemberFavorite(fav)then G:ToggleMemberFavorite(fav)end
if not G:IsMemberPinned(pin)then G:ToggleMemberPin(pin)end
if not G:IsMemberFavorite(both)then G:ToggleMemberFavorite(both)end
if not G:IsMemberPinned(both)then G:ToggleMemberPin(both)end
G:FilterRoster();assert(G.filtered[1]==both and G.filtered[2]==fav and G.filtered[3]==pin and G.filtered[4]==normal)
assert(G.rows[1].favoriteButton.actionSelected and G.rows[1].pinControl.actionSelected)
G:ShowGuildInfo();gp.rosterShown=false
G.room:SetMinimized(true,true)
local action=G.room.hubActionButtons.Roster;assert(not action.disabled)
action:GetScript("OnClick")(action)
if G.room.finishCollapse then G.room.finishCollapse()end
assert(not G.room.minimized and gp.rosterShown and not G.compact and not G.infoMode,"minimized member counter did not restore the roster")
G.members=original;G:FilterRoster()
roster=previous
W:ClearPreviewData();W:StartPreview();W:SetPeopleFilter("all")
local samples=W.previewConversations
for _,p in ipairs(samples)do p.favorite=false;p.pinned=false end
samples[1].pinned=true;samples[2].favorite=true;samples[3].favorite=true;samples[3].pinned=true
W:LayoutPeopleRows(true)
assert(W.peopleOffsets[3]<W.peopleOffsets[2] and W.peopleOffsets[2]<W.peopleOffsets[1])
local sample=W.previewTabs[1];W.previewSelected=2;W:UpdatePreviewBadges()
assert(sample.pinControl:IsShown() and not sample.pinControl.disabled)
local target=samples[1];local previous=target.pinned;sample.pinControl:GetScript("OnClick")();assert(target.pinned~=previous,"unselected row pin did nothing")
W:ClearPreviewData()
""")
print('Shared people rows passed: right-side independent actions, stable selection geometry, unread clearance, identical priority, filled states, inactive-row pin and minimized Guild roster restore.')

lua.execute("""
local wm=Core.Components.WindowManager;local count=0
local row=CreateFrame("Button");row:SetNormalFontObject("SunderChatDockFont");row:SetText("Person");row:SetWidth(160)
wm:LayoutPersonRow(W,row,{identity="first",onFavorite=function()count=count+1 end,onPin=function()end})
row.favoriteButton:GetScript("OnMouseDown")()
wm:LayoutPersonRow(W,row,{identity="replacement",onFavorite=function()count=count+1 end,onPin=function()end})
row.favoriteButton:GetScript("OnClick")();assert(count==0,"recycled action targeted a replacement person")
local before=Core.db.char.whisperFavorites
Core.db.char.whisperFavorites={closed="Closed Friend"}
local contact={key="closed",target="Closed Friend"}
W:ToggleSavedPin(contact);assert(W:SavedPersonPinned(contact))
W:ToggleSavedPin(contact);assert(not W:SavedPersonPinned(contact))
W:ToggleSavedFavorite(contact);assert(not Core.db.char.whisperFavorites.closed,"favorite without history could not be removed")
Core.db.char.whisperFavorites=before
""")

lua.execute("""
local wm=Core.Components.WindowManager
local root=CreateFrame("Frame");root:SetSize(500,300)
local surface=wm:ApplySurface(root,{sidebarWidth=160,opacity=.5})
assert(surface.fade.points.TOPLEFT.x==160 and surface.sidebar.rgba[4]==.675,"list backing still depends on transcript fade")
root:SetWidth(900);wm:ApplySurface(root,{sidebarWidth=200,opacity=.5})
assert(surface.fade.points.TOPLEFT.x==200 and surface.sidebar.rgba[4]==.675,"resize changed idle list tint")
wm:ApplySurface(root,{sidebarWidth=200,opacity=0})
assert(surface.sidebar.rgba[4]==0,"list backing ignored transparent appearance")
""")

lua.execute("""
local oldCache=Core.db.char.whisperPersonDetails
Core.db.char.whisperPersonDetails={}
W:RememberPersonDetails("Old Contact",{level=35,classFile="MAGE",class="Mage",online=true,note="not saved"})
W.personMetadata={};W.whisperClasses={}
local known=W:PersonDetails("Old Contact")
assert(known.level==35 and known.classFile=="MAGE" and known.online==nil and known.note==nil,"identity was session-only or saved presence")
W:RememberPersonDetails("Old Contact",{level=0,classFile="MAGE"})
assert(W:PersonDetails("Old Contact").level==35,"offline zero erased last known level")
for i=1,220 do W:RememberPersonDetails("Bounded "..i,{classFile="ROGUE"})end
local count=0;for _ in pairs(Core.db.char.whisperPersonDetails)do count=count+1 end
assert(count<=200,"identity cache is unbounded")
Core.db.char.whisperPersonDetails=oldCache
""")

lua.execute("""
local root=CreateFrame("Frame");root:SetSize(680,300)
local surface=Core.Components.WindowManager:ApplySurface(root,{listTop=60,sidebarWidth=190})
assert(surface.fade.points.TOPLEFT.x==190 and surface.fade.points.TOPLEFT.y==-32,"transcript fade paints only part of full-width filter row")
""")

lua.execute("""
-- Finish the prior scan before publishing this fixture's live member index.
drain()
local members,filtered=G.members,G.filtered
local guild=G.currentGuild
local member={name="Shared Favorite",key="shared favorite",guildKey=guild,online=true,level=35,class="Mage",classFile="MAGE",rank="Member",rankIndex=1,note="",zone="City"}
G.members={member};G.filtered={member};G.rosterFilter="all";G.query=""
local previous=useGuildRosterFixture(G.members)
G:FilterRoster()
W:ClearPreviewData();W:OpenMessages();W:SetPeopleFilter("favorites")
local before=0;for _ in pairs(W.records)do before=before+1 end
G:ToggleMemberFavorite(member)
assert(W:IsPersonFavorite(member.key) and G:IsMemberFavorite(member),"Guild star did not create shared favorite")
local after=0;for _ in pairs(W.records)do after=after+1 end
assert(before==after,"favoriting opened a native conversation")
local saved
for _,row in pairs(W.savedFavoriteRows or {})do if row:IsShown() and row.contact and row.contact.key==member.key then saved=row end end
assert(saved and saved.favoriteButton.actionSelected,"Guild favorite absent from Whispers Favorites")
local previousGet=Core.GetModule
local history={ImportArchive=function()Core.db.char.whisperArchive=Core.db.char.whisperArchive or {};return Core.db.char.whisperArchive end}
function Core:GetModule(name,...)if name=="WhisperTabs"then return history end;return previousGet(self,name,...)end
local key="WHISPER:"..member.key
history:ImportArchive()[key]={kind="WHISPER",target=member.name,favorite=true,lines={},closed=true}
Core.db.char.whisperTabs={{kind="WHISPER",target=member.name,favorite=true,lines={}}}
W:ToggleSavedFavorite({key=member.key,target=member.name,archiveKey=key})
assert(not G:IsMemberFavorite(member) and not W:IsPersonFavorite(member.key),"Whispers unstar did not update Guild")
assert(not history:ImportArchive()[key].favorite and not Core.db.char.whisperTabs[1].favorite,"unstar left a stale restored favorite")
local frame=conversation("SharedFavoriteFixture",member.name);W:OnWindowOpened(frame);drain()
W:ToggleFavorite(frame);assert(G:IsMemberFavorite(member) and W:IsFavorite(frame),"open Whispers star did not update Guild")
G:ToggleMemberFavorite(member);assert(not W:IsFavorite(frame) and not W.records[frame].favorite,"Guild unstar left live record stale")
-- Union existing Guild preferences once, without requiring the room to be open.
Core.db.char.guildChat.memberFavorites={['legacy guild favorite']=true}
W:EnsureWorkspaces()
assert(W:IsPersonFavorite("legacy guild favorite") and not Core.db.char.guildChat.memberFavorites,"legacy Guild preferences were lost")
W:SetPersonFavorite("legacy guild favorite","Legacy Guild Favorite",false)
W:EnsureWorkspaces();assert(not W:IsPersonFavorite("legacy guild favorite"),"legacy import resurrected removed favorite")
W:SetPersonFavorite(member.key,member.name,true)
G.currentGuild="Another guild";G:IsMemberPinned(nil)
assert(W:IsPersonFavorite(member.key),"guild change erased personal favorite")
G.currentGuild=guild;G.members=members;G.filtered=filtered;Core.GetModule=previousGet
roster=previous
""")
print('Shared favorites passed: Guild-to-Whispers saved contact without opening chat, reverse star/unstar, live/archive/checkpoint synchronization, one-time migration and guild-change retention.')

lua.execute("""
Core.db.char.sharedPersonFavoritesMigrated=nil
Core.db.char.whisperArchive=Core.db.char.whisperArchive or {}
Core.db.char.whisperArchive['WHISPER:legacy archive favorite']={kind="WHISPER",target="Legacy Archive Favorite",favorite=true,lines={}}
W:EnsureWorkspaces();assert(W:IsPersonFavorite("legacy archive favorite"),"legacy history star not shared")
W:SetPersonFavorite("legacy archive favorite","Legacy Archive Favorite",false)
W:EnsureWorkspaces();assert(not W:IsPersonFavorite("legacy archive favorite"),"archive import resurrected removed favorite")
""")

lua.execute("""
W:ClearPreviewData();W:OpenMessages();W:SetMinimized(false,true)
W:SetPersonFavorite("new guild contact","New Guild Contact",true)
W:SetPeopleFilter("all")
for _,row in pairs(W.savedFavoriteRows or {})do assert(not row:IsShown() or row.contact.key~="new guild contact","Guild star created empty All conversation")end
W:SetPeopleFilter("favorites")
local found=false;for _,row in pairs(W.savedFavoriteRows or {})do if row:IsShown() and row.contact.key=="new guild contact"then found=true end end
assert(found,"new contact absent from Favorites")
local frame=conversation("ContactOnlyFixture","New Guild Contact");frame.history={};W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,"messages")
W:SelectConversation(frame,false);assert(W.peopleFilter=="favorites" and W.hubEmpty:IsShown() and W.hubEmpty:GetText():find("No messages yet.",1,true),"selected contact has blank pane")
W:SetPeopleFilter("all");assert(not W.hubTabs[frame]:IsShown(),"empty starred native frame leaked into All")
frame.history={{text="First real message",typeID=ChatTypeInfo.WHISPER.id}}
W:OnNativeMessage(frame,ChatTypeInfo.WHISPER.id);drain();W:SetPeopleFilter("all")
assert(W.hubTabs[frame]:IsShown() and not W.hubEmpty:IsShown(),"first real message did not promote contact to conversation")
""")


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
assert(G.panel.points.TOPLEFT.y==-28,"Guild roster did not meet the shared header")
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
assert(model.total==1000 and model.online==750 and #model.classes==2 and #model.zones==2)
assert(p.insetFill.rgba[4]==0 and not p.insetRule:IsShown(),"dashboard painted over the root fade")
assert(not G.column:IsShown() and p.tabs[1].selected)
assert(select(2,p.title:GetFont())==16)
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
for _,tab in ipairs(p.tabs)do stableFont(tab,16)end
-- Resolve the bottom-up anchor geometry rather than merely echoing an offset.
local padding=Core.db.profile.bodyPadding
for _,pad in ipairs({0,8,19})do
 Core.db.profile.bodyPadding=pad
 for _,tab in ipairs({"overview","members"})do
  G:SetGuildDashboardTab(tab)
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
local summary=reveal("stats")
local _,valueSize=summary.stats[1].value:GetFont()
assert(valueSize==wm:WindowTitleSize(),"summary ignored title font")
for _,b in ipairs(summary.stats)do assert(b.value:GetHeight()>=wm:WindowTitleSize() and b.caption:GetText()~="" and b.value.points.TOPLEFT and b.caption.points.BOTTOMLEFT,"summary needs separate prominent value and caption")end
local heading=reveal("heading","classes")
local classRow
for _,row in ipairs(p.dashboardRows)do if row.spec and row.spec.kind=="class" then classRow=row;break end end
assert(heading and not heading.rule:IsShown() and heading.sub:IsShown() and heading.spec.height>classRow.spec.height,"section needs a title/caption hierarchy without another rule")
assert(heading.sub.points.TOPLEFT.y<heading.labels[1].points.TOPLEFT.y,"heading caption overlaps its title")
assert(classRow.track:IsShown() and not classRow.rule:IsShown(),"class presence retained spreadsheet rules")
local _,headingSize=heading.labels[1]:GetFont();assert(headingSize==wm:WindowTitleSize(),"heading ignored title font")
assert(classRow and classRow.bar:IsShown());classRow:GetScript("OnClick")()
assert(G.infoTab=="members" and G.infoClass)
for _,row in ipairs(G.infoDashboardSpecs)do assert(row.kind=="member" and row.person.classFile==G.infoClass and row.person.online)end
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
assert(G.unread==1 and p.chatBack:IsShown() and p.chatBack:GetText():find("1",1,true),"Back to Members prematurely acknowledged Guild chat")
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
local stats=reveal("stats");stats.stats[3]:GetScript("OnClick")()
assert(G.infoScope==nil and #G.infoDashboardSpecs==1000,"total card incorrectly applied online-only filtering")
G:SetGuildDashboardTab("overview")
local headings={}
for _,spec in ipairs(G.infoDashboardSpecs)do if spec.kind=="heading" then headings[spec.section]=spec end end
assert(headings.classes and headings.locations and headings.locations.x>0 and headings.locations.top==headings.classes.top,"wide overview did not form two sections")
assert(headings.classes.width<headings.locations.x,"overview columns overlap")
local wideWidth=p.child:GetWidth();p.child:SetWidth(360);G:RefreshGuildDashboard()
local classBottom=0
for _,spec in ipairs(G.infoDashboardSpecs)do
 if spec.section=="classes" then classBottom=math.max(classBottom,spec.top+spec.height)end
 if spec.section=="locations" then assert(spec.x==0 and spec.top>=classBottom,"narrow sections overlap")end
end
p.child:SetWidth(wideWidth);G:RefreshGuildDashboard()
local zoneSpec;for _,spec in ipairs(G.infoDashboardSpecs)do if spec.kind=="zone" then zoneSpec=spec;break end end
p.scroll:SetVerticalScroll(zoneSpec.top)
local zoneRow;for _,r in ipairs(p.dashboardRows)do if r.spec==zoneSpec then zoneRow=r;break end end
assert(zoneRow and zoneRow.sub:IsShown() and zoneRow.sub:GetText():find("|cff",1,true) and not zoneRow.bar:IsShown(),"location card lacks class-colored people preview");zoneRow:GetScript("OnClick")();assert(G.infoZone==zoneSpec.entry.key)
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
assert(G.infoDashboardSpecs[1].section=="motd" and G.infoDashboardSpecs[2].label=="Guild announcement")
assert(overviewText():find("Public guild information",1,true))
local announcement=string.rep("Announcement text. ",60).."End."
GetGuildRosterMOTD=function()return announcement end
G:RefreshGuildDashboard()
assert(G.infoDashboardSpecs[2].label==announcement and not overviewText():find("Guild announcement",1,true))
assert(select(2,p.dashboardRows[2].labels[1]:GetFont())==13)
assert(p.dashboardRows[2].labels[1].wrap and G.infoDashboardSpecs[2].height>2*Core.db.profile.messageFontSize)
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
click(p.tabs[2]);compactBounds()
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
for _,control in ipairs({p.search,p.clearFilter,p.scopes[1],p.scopes[2],p.scopes[3],p.myZone,p.favorites})do
 local pos=control.points.TOPLEFT
 assert(control:IsVisible() and pos and pos.x>=0 and pos.x+control:GetWidth()<=p:GetWidth()+.01)
 assert(-pos.y+control:GetHeight()<=-p.viewport.points.TOPLEFT.y+.01,"filter overlaps results")
end
click(p.dashboardRows[1]);compactBounds()
assert(G.infoMode=="member")
click(p.back);compactBounds()
click(p.chatBack)
assert(geometry.peoplePaneWidth==167 and G.room.hub:GetHeight()==220 and G.room.hub:GetWidth()==380)
geometry.peoplePaneWidth=originalSidebar
p.scroll.SetVerticalScroll=setScroll
G.room.hub:SetSize(originalWidth,originalHeight)
G.members,G.filtered,G.memberByName,G.query=members,filtered,index,query;G:FilterRoster()
roster=previousRoster
""")
print("Shared design passed: flush native and room headers, transparent Guild dashboard, interactive class/location/stat filters, sorting/search, safe member cards, announcement and guild details, 1000-member virtualization and no idle drivers.")


bar_source=root.joinpath('Components/CombatLogBar.lua').read_text(encoding='utf-8')
bar_layout=bar_source[bar_source.index('function CombatLogBarMixin:UpdateLayout()'):bar_source.index('function CombatLogBarMixin:SetSunderParent')]
lua.execute('CombatLogBarMixin={};getPosition=function()return Core.db.profile.combatLogBarPosition end')
lua.execute(bar_layout)
lua.execute("""
local p=Core.db.profile;local position,x,y=p.combatLogBarPosition,p.combatLogBarXOffset,p.combatLogBarYOffset
local frame=CreateFrame("Frame",nil,UIParent);frame.sunderParent=UIParent;frame.useParentWidth=true
frame.UpdateBackground=function()end;frame.UpdateVisibility=function()end
p.combatLogBarXOffset,p.combatLogBarYOffset=4,6
p.combatLogBarPosition="BELOW";CombatLogBarMixin.UpdateLayout(frame)
assert(frame.points.TOPLEFT.y==-28+6)
p.combatLogBarPosition="ABOVE";CombatLogBarMixin.UpdateLayout(frame)
assert(frame.points.BOTTOMLEFT.y==6,"shared header changed the native above-filter offset")
p.combatLogBarPosition,p.combatLogBarXOffset,p.combatLogBarYOffset=position,x,y
""")

lua.execute("""
local wm=Core.Components.WindowManager
local profile=Core.db.profile
profile.guildChat.enabled=true
local function nop()end
local resize={FinishResize=nop}
ui.mainControls={minimized=true,HubSettings=function()return wm:Settings("main")end}
ui.container:Hide()
ui.dock.QuickShow=nop
ui.mainResize=resize
ui.moverFrame={StopDragging=nop,resizeHandle=resize,UpdateLayoutBounds=nop}
ui.SetMainMinimized=function(_,value)ui.mainControls.minimized=value end
W:OpenMessages()
local group=W:CreateWorkspace("Bulk command fixture")
wm:SetTabMinimized(group,true)
local unavailable={hubWidth=410,hubHeight=280,hubPoint="CENTER",hubX=0,hubY=0,movementLocked=true}
Core.db.char.messageWorkspaces.group8=unavailable
local group8=W:GetWorkspace("group8")
local function slot(id,shown,docked)
  local frame=CreateFrame("Frame","ChatFrame"..id,UIParent)
  frame:SetSize(410,250);frame.isDocked=docked
  frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",22,-30)
  frame:SetShown(shown)
  return {chatFrame=frame,active=true,detachedLayout={dock={StopWindowDrag=nop,resizeHandle=resize,roomResize=resize}}}
end
local detached,unused,docked,locked=slot(8,false),slot(9,false),slot(10,true,true),slot(7,true)
ui.state.windows.bulkOpen,ui.state.windows.bulkUnused,ui.state.windows.bulkDocked,ui.state.windows.bulkLocked=detached,unused,docked,locked
wm:Settings("ChatFrame7").movementLocked=true
FCF_GetChatWindowInfo=function(id)return "Window",12,1,1,1,false,id==7 or id==8 or id==10 end
local refreshed,saved
local expectedWidth,expectedHeight=680,390
ui.RefreshChatFrameLayout=function(_,frame)if frame==detached.chatFrame then refreshed=true end end
ui.RefreshDetachedLayoutSize=function(_,window,width,height)
  assert(window==detached and width==expectedWidth and height==expectedHeight)
end
FCF_SavePositionAndDimensions=function(frame)saved=frame end
local selected=ui.selectedMessageInput
local enters=0
ui.SelectMessageInput=function()enters=enters+1 end
combat=true
wm:RunChatWindowCommand("ShowAllChatWindows")
wm:RunChatWindowCommand("ShowAllChatWindows")
assert(group.tabMinimized and not ui.container:IsShown() and not detached.chatFrame:IsShown())
combat=false
local event=wm.chatWindowCommandEvents
event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
assert(ui.container:IsShown() and not ui.mainControls.minimized)
assert(group.hub:IsShown() and not group.tabMinimized and not group.minimized)
assert(group8.hub:IsShown() and detached.chatFrame:IsShown() and refreshed and not unused.chatFrame:IsShown())
assert(ui.selectedMessageInput==selected and enters==0,"bulk show claimed Enter")
profile.frameWidth,profile.frameHeight=680,390
ui.container:SetSize(680,390)
group:SetMinimized(true,true)
group.minimumWorkspaceWidth=720
local compactHeight=group.hub:GetHeight()
local unopened={hubWidth=480,hubHeight=310,hubPoint="CENTER",hubX=0,hubY=0}
Core.db.char.messageWorkspaces.bulkCold=unopened
G.room.maximized=true
local _,guildState=G:RoomGeometry()
guildState.roomRestore={hubWidth=500,hubHeight=250,hubPoint="TOPLEFT",hubX=50,hubY=-75}
combat=true
wm:RunChatWindowCommand("ApplyChatSizeToAll")
assert(detached.chatFrame:GetWidth()==410 and profile.frameWidth==680)
combat=false
event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
assert(profile.frameWidth==680 and profile.frameHeight==390)
assert(W.hub:GetWidth()==680 and W.hub:GetHeight()==390)
assert(G.room.hub:GetWidth()==680 and G.room.hub:GetHeight()==390)
assert(group.hub:GetWidth()==720 and group.hub:GetHeight()==compactHeight and group:HubSettings().hubHeight==390,
  "custom target minimum or collapsed dimensions lost: "..group.hub:GetWidth().." × "..group.hub:GetHeight())
assert(detached.chatFrame:GetWidth()==680 and detached.chatFrame:GetHeight()+Constants.DOCK_HEIGHT==390,
  "detached size "..detached.chatFrame:GetWidth().." × "..(detached.chatFrame:GetHeight()+Constants.DOCK_HEIGHT))
local _,_,_,x,y=detached.chatFrame:GetPoint()
assert(x==22 and y==-30 and saved==detached.chatFrame)
assert(unused.chatFrame:GetWidth()==410 and docked.chatFrame:GetWidth()==410)
assert(locked.chatFrame:GetWidth()==410 and unavailable.hubWidth==410 and group8.hub:GetWidth()==410)
assert(unopened.hubWidth==680 and unopened.hubHeight==390 and not W.workspaces.bulkCold)
assert(not G.room.maximized and not guildState.roomRestore,
  "Guild maximize did not clear: "..tostring(G.room.maximized)..", "..tostring(guildState.roomRestore)..", "..tostring(wm.chatRooms.guild==G))
group:SetMinimized(false,true)
assert(group.hub:GetHeight()==390)
local guildPoint,_,_,guildX,guildY=G.room.hub:GetPoint()
assert(guildPoint=="TOPLEFT" and guildX==50 and guildY==-75,"bulk resize lost pre-maximize anchor")
-- A minimized group supplies its saved expanded height. Copy just the width
-- from the actual menu and verify combat deferral retains the clicked value.
group.minimumWorkspaceWidth=nil
group.hub:SetSize(380,360)
group:SaveHubGeometry()
group:SetMinimized(true,true)
assert(wm:ChatSizeSource(group).height==360)
local actions={}
local function createMenu()
  return {CreateButton=function(_,label,callback)
    actions[label]=callback
    return createMenu()
  end}
end
wm:AddApplyWindowSizeAction(createMenu(),group)
local inspector,inspectorMode
local config=Core:GetModule("Config")
local inspect=config.InspectWindow
function config:InspectWindow(id,mode) inspector,inspectorMode=id,mode end
actions["Match size…"]()
assert(inspector==group.hostId and inspectorMode=="match")
actions["Copy size to…"]()
assert(inspector==group.hostId and inspectorMode=="copy" and wm:WindowSize(inspector)==380)
combat=true
assert(wm:CopyWindowSize(inspector,nil,"width"))
group.hub:SetWidth(460)
expectedWidth=380
combat=false
event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
assert(profile.frameWidth==380 and profile.frameHeight==390)
assert(group.hub:GetWidth()==460 and group.minimized,"bulk copy changed its source")
assert(detached.chatFrame:GetWidth()==380 and detached.chatFrame:GetHeight()+Constants.DOCK_HEIGHT==390)
ui.state.windows.bulkOpen=nil
ui.state.windows[detached.chatFrame:GetName()]=detached
local nativeSource=wm:ChatSizeSource(detached.chatFrame)
assert(nativeSource.width==380 and nativeSource.height==390,"detached copy source omitted the native header")
nativeSource.width=nil
wm:ApplyChatSizeToAll(nativeSource)
assert(group.hub:GetWidth()==460 and group:HubSettings().hubHeight==390,"height-only copy changed collapsed width")
-- A reused native slot can retain the same frame and UIManager wrapper.
local slotToken=wm:SizeWindow("ChatFrame8").token
assert(wm:MatchWindowSize("bulkCold","ChatFrame8","width",true))
assert(not wm:CanEditSizeAxis("bulkCold","width"))
wm:ForgetWindowSize("ChatFrame8")
assert(wm:CanEditSizeAxis("bulkCold","width") and slotToken~=wm:SizeWindow("ChatFrame8").token,
  "a retired native window still owns the reused slot")

-- Disposable groups exercise the same shells and command queue as player windows.
do
  local source=W:CreateWorkspace("Width source")
  local second=W:CreateWorkspace("Height source")
  local target=W:CreateWorkspace("Destination")
  local a,b,c=source.hostId,second.hostId,target.hostId
  local function size(id,width,height)
    local w,h=wm:WindowSize(id)
    assert(w==width and h==height,id.." expected "..width.." × "..height..", got "..tostring(w).." × "..tostring(h))
  end
  local function rejected(dest,from,axis)
    local w,h,reason=wm:PreviewWindowSize(dest,from,axis,true)
    assert(not w and not h and type(reason)=="string" and reason~="","invalid match needs an explanation")
    local ok,message=wm:MatchWindowSize(dest,from,axis,true)
    assert(not ok and type(message)=="string" and message~="")
  end
  local choices={}
  for _,entry in ipairs(wm:SizeWindows())do
    assert(not choices[entry.id],"duplicate size choice "..entry.id)
    choices[entry.id]=entry
  end
  assert(choices.main and choices.messages and choices.guild and choices[a].host==source)
  assert(choices.ChatFrame8 and not choices.ChatFrame9 and not choices.ChatFrame10)
  assert(not choices.favorites and not choices[G.frame:GetName()],"retired or native room duplicate")
  rejected("group8",a,"width")
  assert(unavailable.hubWidth==410 and not wm:CanEditSizeAxis("group8","width"))
  assert(wm:SetWindowDimension(a,"width",610))
  assert(wm:SetWindowDimension(a,"height",315))
  combat=true
  target.minimumWorkspaceWidth=700
  assert(wm:MatchWindowSize(c,a,"width",false))
  target.minimumWorkspaceWidth=nil
  combat=false
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(c,610,340)
  assert(wm:SetWindowDimension(c,"width",540))
  assert(wm:SetWindowDimension(b,"width",660))
  assert(wm:SetWindowDimension(b,"height",375))
  local x,y=target:HubSettings().hubX,target:HubSettings().hubY
  target.minimumWorkspaceWidth=645
  local w,h,limited=wm:PreviewWindowSize(c,a,"both",false)
  assert(w==645 and h==315 and limited,"preview ignored the destination minimum")
  assert(target.hub:GetWidth()==540 and target.hub:GetHeight()==340,"preview resized destination")
  assert(wm:MatchWindowSize(c,a,"width",false))
  size(c,645,340)
  assert(wm:MatchWindowSize(c,b,"height",false))
  size(c,645,375)
  target.minimumWorkspaceWidth=nil
  assert(wm:SetWindowDimension(a,"width",695))
  assert(wm:SetWindowDimension(b,"height",390))
  size(c,645,375)
  assert(wm:CanEditSizeAxis(c,"width") and wm:CanEditSizeAxis(c,"height"))
  assert(target:HubSettings().hubX==x and target:HubSettings().hubY==y and target.hub:IsShown())
  size(a,695,315)
  size(b,660,390)

  local e=Core:GetModule("Ellesmere")
  local owner=e.WindowMatchOwner
  e.WindowMatchOwner=function(_,frame,axis)
    if frame==target.hub and axis=="width" then return "External bar","bar" end
  end
  local label,_,external=wm:SizeOwner(c,"width")
  assert(external and label=="External bar" and not wm:CanEditSizeAxis(c,"width") and wm:CanEditSizeAxis(c,"height"))
  rejected(c,a,"both")
  size(c,645,375)
  e.WindowMatchOwner=owner

  assert(wm:MatchWindowSize(c,a,"width",true))
  assert(not wm:CanEditSizeAxis(c,"width") and wm:CanEditSizeAxis(c,"height"))
  e.WindowMatchOwner=function(_,frame,axis)
    if frame==target.hub and axis=="width" then return "External bar","bar" end
  end
  assert(wm:CanEditSizeAxis(target.hub,"width",true),"external owner could not update a previously linked axis")
  assert(not wm:CanEditSizeAxis(target.hub,"width"),"grip bypassed external ownership")
  rejected(a,c,"width") -- removing the external owner must not reveal a dormant cycle
  local matchKey=e.WindowMatchKey
  e.WindowMatchKey=function(_,frame)if frame==second.hub then return "bar" end end
  rejected(b,c,"width") -- the active external edge must be checked as well
  e.WindowMatchKey=matchKey
  e.WindowMatchOwner=owner
  assert(not wm:SetWindowDimension(c,"width",700))
  assert(wm:MatchWindowSize(c,b,"height",true))
  assert(select(2,wm:SizeOwner(c,"width"))==a and select(2,wm:SizeOwner(c,"height"))==b)
  size(c,695,390)
  -- b follows c on width while c follows b on height. Only a same-axis loop is invalid.
  assert(wm:MatchWindowSize(b,c,"width",true))
  rejected(a,b,"width")
  rejected(a,a,"height")
  assert(wm:SetWindowDimension(a,"width",725))
  size(b,725,390)
  size(c,725,390)
  wm:SetWindowLocked(c,true)
  assert(not wm:CanEditSizeAxis(c,"height"))
  assert(wm:SetWindowDimension(a,"width",765))
  assert(wm:SetWindowDimension(b,"height",410))
  size(c,725,390)
  size(b,725,410)
  wm:SetWindowLocked(c,false)
  size(c,765,410)
  size(b,765,410)
  wm:UnlinkWindowSize(c,"width")
  assert(wm:CanEditSizeAxis(c,"width") and not wm:CanEditSizeAxis(c,"height"))
  assert(wm:SetWindowDimension(a,"width",805))
  assert(wm:SetWindowDimension(b,"height",435))
  size(c,765,435)
  wm:UnlinkWindowSize(c,"height")
  wm:UnlinkWindowSize(b,"width")
  wm:CopyWindowSize(a,{[b]=true},"both")
  size(a,805,315)
  size(b,805,315)
  size(c,765,435)
  assert(detached.chatFrame:IsShown() and detached.chatFrame:GetWidth()==380)
  assert(not W.workspaces.bulkCold and unopened.hubWidth==380 and enters==0)

  combat=true
  wm:MatchWindowSize(c,a,"height",false)
  size(c,765,435)
  combat=false
  assert(wm:SetWindowDimension(a,"height",365))
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(c,765,315)
  combat=true
  wm:MatchWindowSize(c,a,"both",false)
  size(c,765,315)
  combat=false
  assert(W:RemoveWorkspace(c))
  local replacement=W:CreateWorkspace("Replacement")
  assert(replacement.hostId==c)
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(c,540,340)
  combat=true
  wm:MatchWindowSize(a,c,"width",true)
  combat=false
  assert(W:RemoveWorkspace(c))
  assert(W:CreateWorkspace("Replacement source").hostId==c)
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(a,805,365)
  assert(wm:CanEditSizeAxis(a,"width"),"replacement inherited a stale relationship")
  combat=true
  assert(wm:MatchWindowSize(c,a,"both",false))
  assert(wm:MatchWindowSize(c,b,"height",false))
  combat=false
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(c,805,315)
  combat=true
  assert(wm:MatchWindowSize(c,b,"height",false))
  assert(wm:MatchWindowSize(c,a,"both",false))
  combat=false
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  size(c,805,365)
  combat=true
  assert(wm:MatchWindowSize(c,a,"both",true))
  assert(wm:MatchWindowSize(c,b,"height",true))
  combat=false
  event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
  assert(select(2,wm:SizeOwner(c,"width"))==a and select(2,wm:SizeOwner(c,"height"))==b,
    "a newer axis choice lost to an older deferred link")
  size(c,805,315)
  assert(W:RemoveWorkspace(c) and W:RemoveWorkspace(b) and W:RemoveWorkspace(a))
end

-- General's visible root can differ from its profile while resizing.
profile.frameWidth,profile.frameHeight=600,250
ui.container:SetSize(732,304)
local function checkGeneral(source,width,height,context)
  local size=wm:ChatSizeSource(source)
  assert(size.source==ui.mainControls and size.width==width and size.height==height,
    context.." returned "..size.width.." × "..size.height)
end
checkGeneral(nil,732,304,"visible General")
checkGeneral(ui.mainControls,732,304,"General controls")
checkGeneral(docked.chatFrame,732,304,"docked tab")
ui.mainControls.minimized=true
checkGeneral(nil,600,250,"minimized General")
ui.mainControls.minimized=false
ui.container.mainBodyClipped=true
checkGeneral(nil,600,250,"transitioning General")
ui.container.mainBodyClipped=false
ui.container:Hide()
checkGeneral(nil,600,250,"hidden General")
ui.container:Show()
profile.mainChatRestore={width=640,height=285}
ui.mainControls.maximized=true
checkGeneral(nil,640,285,"maximized General")
ui.mainControls.maximized=false
profile.mainChatRestore=nil

-- Sample at click time, then keep that snapshot until combat ends.
wm:AddApplyWindowSizeAction(createMenu())
actions["Window settings"]()
assert(inspector=="main" and inspectorMode==nil)
actions["Copy size to…"]()
assert(inspector=="main" and inspectorMode=="copy")
checkGeneral(nil,732,304,"General menu")
local function apply()return wm:CopyWindowSize(inspector,nil,"both")end
config.InspectWindow=inspect
detached.chatFrame:Hide()
ui.container:SetSize(756,326)
combat=true
apply()
assert(detached.chatFrame:GetWidth()==380 and unopened.hubWidth==380)
ui.container:SetSize(784,350)
expectedWidth,expectedHeight=756,326
combat=false
event:GetScript("OnEvent")(event,"PLAYER_REGEN_ENABLED")
assert(ui.container:GetWidth()==784 and ui.container:GetHeight()==350)
assert(profile.frameWidth==600 and profile.frameHeight==250,"copy rewrote General's saved size")
assert(detached.chatFrame:GetWidth()==756 and detached.chatFrame:GetHeight()+Constants.DOCK_HEIGHT==326)
assert(not detached.chatFrame:IsShown() and locked.chatFrame:GetWidth()==410)
assert(unopened.hubWidth==756 and unopened.hubHeight==326 and not W.workspaces.bulkCold)
assert(group.minimized and group.hub:GetWidth()==756 and group:HubSettings().hubHeight==326)

G.room.maximized=true
guildState.roomRestore={hubWidth=630,hubHeight=270}
local guildSource=wm:ChatSizeSource(G.room)
assert(guildSource.source==G.room and guildSource.width==630 and guildSource.height==270,
  "maximized Guild supplied its screen size instead of its restore size")
assert(G.room.maximized and guildState.roomRestore and G.room.hub:GetWidth()==756)
wm:ClearMaximized(G.room)
assert(not guildState.roomRestore and wm:WindowSize("guild")==756,"manual resizing retained a stale Guild restore")

-- A real hub hosting a temporary preview cannot become a new size source.
-- Its own links and ones consuming it must resume with the same identity.
expectedWidth=wm:WindowSize("main")
assert(wm:MatchWindowSize("messages","main","width",true))
assert(wm:MatchWindowSize("ChatFrame8","messages","width",true))
local realWidth=W:HubSettings().hubWidth
W:StartPreview()
assert(W.previewActive and not wm:SizeWindow("messages"))
assert(not wm:CanEditSizeAxis(W.hub,"width"),"preview allowed resizing a matched real axis")
assert(select(2,wm:SizeOwner("ChatFrame8","width"))=="messages","absent source lost its link")
assert(not wm:PreviewWindowSize("main","ChatFrame8","width",true),
  "preview allowed a cycle through a suspended link")
ui.container:SetWidth(815)
wm:WindowGeometryChanged("main")
assert(W:HubSettings().hubWidth==realWidth and detached.chatFrame:GetWidth()==realWidth)
expectedWidth=815
W:StopPreview()
assert(wm:WindowSize("messages")==815 and wm:WindowSize("ChatFrame8")==815,
  "links did not catch up after clearing preview")
wm:UnlinkWindowSize("messages","width")
wm:UnlinkWindowSize("ChatFrame8","width")
""")
print("Bulk window commands passed: combat deferral, tab and shell restore, no Enter selection, common minima, collapsed geometry, locks, persistence and native header conversion.")

from work import window_position_cases
window_position_cases.run(lua)

from work import window_constraint_cases
window_constraint_cases.run(lua)

from work import guild_drawer_cases
guild_drawer_cases.run(lua)

from work import guild_web_cases
guild_web_cases.run(lua,root)

from work.guild_roster_cost_cases import check_roster_costs
check_roster_costs(lua)

from work.guild_transition_cases import check_guild_transition, check_roster_actions
check_guild_transition(lua)
check_roster_actions(lua)
