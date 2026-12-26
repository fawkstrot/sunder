from work.party_fixture import lua, root
lua.execute("""
Party={};local previous=Core.GetModule
function Core:GetModule(name,...)if name=="PartyChat"then return Party end;return previous(self,name,...)end
partyActive=false;partyRaid=false;instanceParty=false
units={player={name="Local Hero",guid="LocalGUID",role="DAMAGER",leader=true},party1={name="Party Tank",guid="TankGUID",role="TANK"},party2={name="Frost Mage",guid="OfflineGUID",online=false}}
LE_PARTY_CATEGORY_INSTANCE=2
IsInGroup=function(category)if category==2 then return partyActive and instanceParty end;return partyActive end
IsInRaid=function()return partyRaid end
GetNumGroupMembers=function()if not partyActive then return 0 end;return partyRaid and 40 or 3 end
GetUnitName=function(unit)return units[unit] and units[unit].name end
UnitGUID=function(unit)return units[unit] and units[unit].guid end
UnitClass=function()return "Mage","MAGE"end
UnitLevel=function()return 35 end
UnitGroupRolesAssigned=function(unit)return units[unit] and units[unit].role or "NONE"end
UnitIsGroupLeader=function(unit)return units[unit] and units[unit].leader or false end
UnitIsConnected=function(unit)return units[unit] and units[unit].online~=false end
GetInstanceInfo=function()return "The Deadmines","party",1,"Normal"end
GetReadyCheckStatus=function()return "ready"end
ChatTypeInfo.PARTY={id=50};ChatTypeInfo.PARTY_LEADER={id=51};ChatTypeInfo.RAID={id=52};ChatTypeInfo.RAID_WARNING={id=53};ChatTypeInfo.INSTANCE_CHAT={id=54}
partyOpens=0;partyFilters={}
ChatFrame_AddMessageEventFilter=function(event,callback)partyFilters[event]=callback end
FCF_OpenNewWindow=function(name,noDefaults)
 assert(name=="Party Chat" and noDefaults);partyOpens=partyOpens+1
 local frame,window=conversation("ChatFrame4",name,"PARTY")
 frame.isTemporary=false;frame.id=4;frame.history={};frame.groups={SAY=true};frame.channels={General=true}
 frame.historyBuffer={GetEntryAtIndex=function(_,i)return frame.history[#frame.history-i+1]end}
 nativeNames[4]=name;return frame,4
end
""")
lua.execute(root.joinpath('Modules/PartyChat.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
Core.db.profile.partyChat=clone(Core.defaults.profile.partyChat);local cfg=Core.db.profile.partyChat
assert(cfg.autoOpen,"automatic opening is not the default")
cfg.autoOpen=false;cfg.autoOpenConfigured=true;Core.db.char.partyChat={};combat=false
Party:OnEnable();Party.events:GetScript("OnEvent")(Party.events,"PLAYER_ENTERING_WORLD",true,false);drain();assert(not Party.grouped and partyOpens==0 and not cfg.autoOpen)
local settings=Core.features.partyChat.buildOptions().args
assert(settings.collapse.get()=="TOP" and not Party.room and partyOpens==0,"viewing settings built a manual room")
settings.collapse.set(nil,"BOTTOM")
assert(not Party.room and settings.collapse.get()=="BOTTOM")
settings.collapse.set(nil,"TOP")
assert(settings.clearHistory.confirm==true and settings.clearHistory.confirmText:find("character"))
cfg.enabled=false
assert(settings.open.disabled() and settings.history.disabled(), "disabled room still offers open actions")
settings.history.func()
assert(not Party.room and not Party.pendingOpen, "disabled history attempted to create a room")
cfg.enabled=true
assert(not settings.open.disabled() and not settings.history.disabled())
local previousNext=FCF_GetNextOpenChatWindowIndex
for slot=1,2 do
 FCF_GetNextOpenChatWindowIndex=function()return slot end
 settings.history.func()
 Party:Open()
 assert(not Party.frame and partyOpens==0,"opening a room would overwrite General or Combat Log")
end
FCF_GetNextOpenChatWindowIndex=previousNext
Party:Open();drain()
local frame=Party.frame;local h=Party.room;local window=ui:GetChatWindow(frame)
assert(h.hubMark.roomGlyph=="party","Party needs the two-person mark")
assert(frame and h.hub:IsShown() and not Party:CanSend() and not window.editBox:IsShown())
do
  local previousMenu=MenuUtil
  local fonts=Core:GetModule("Fonts")
  local previousCreate=fonts.CreateContextMenu
  local actions={}
  local menu={CreateTitle=function() end}
  function menu:CreateButton(label,callback)actions[label]=callback;return self end
  MenuUtil={CreateContextMenu=function(owner,build) build(owner,menu) end}
  function fonts:CreateContextMenu(...) MenuUtil.CreateContextMenu(...) end
  h:WorkspaceMenu(h.hub)
  local buttons=h.hubActionButtons
  assert(not buttons.Close:IsShown() and actions["Close window"],"Party Close belongs in the menu")
  assert(buttons.Minimize:IsShown() and buttons.CollapseTop:IsShown() and buttons.CollapseBottom:IsShown()
    and buttons.Minimize.points.RIGHT.x>buttons.CollapseBottom.points.RIGHT.x and buttons.CollapseBottom.points.RIGHT.x>buttons.CollapseTop.points.RIGHT.x)
  local history=assert(actions["Show previous groups"])
  h.minimized=true
  history()
  assert(not Party.historyMode,"stale history command ran while collapsed")
  h.minimized=false
  local maximize=assert(actions["Maximize window"])
  h:HubSettings().movementLocked=true
  actions={};h:WorkspaceMenu(h.hub)
  assert(not actions["Maximize window"] and not actions["Close window"],"locked menu offered geometry changes")
  maximize();assert(not h.maximized,"stale menu bypassed the lock")
  assert(actions["Collapse upward"] and actions["Collapse downward"] and actions["Party Chat settings"])
  h:HubSettings().movementLocked=false
  fonts.CreateContextMenu=previousCreate;MenuUtil=previousMenu
end
assert(not ui:SelectMessageInput(frame),"solo room accepted message input")
local input=window.editBox;input.chatFrame=frame
local function assertRoomInput(expected)
  local previousType,previousSticky=input.inputType,input.stickyType
  input:SetChatType("SAY");input:SetStickyType("YELL")
  ui:ApplyMessageInputDestination(frame,input)
  assert(input.inputType==expected and input.stickyType==(expected=="SAY" and "YELL" or expected))
  input:SetChatType(previousType);input:SetStickyType(previousSticky)
end
assertRoomInput("SAY")
assert(h.hubActionButtons.CollapseTop and h.hubActionButtons.CollapseBottom and h.roomResize and h.hubActionButtons.Archive)
assert(Core.Components.WindowManager:GetChatRoom(frame)==Party and Core.Components.WindowManager:GetChatRoom(G.frame)==G)
Party:CloseRoom();cfg.autoOpen=true
local selected=SELECTED_CHAT_FRAME
partyActive=true;Party.events:GetScript("OnEvent")(Party.events,"GROUP_JOINED");Party:RefreshRoster();drain()
assert(Party.grouped and Party.totalCount==3 and Party.onlineCount==2 and Party:CanSend())
do
 assert(Party.countLight and Party.countLight:IsVisible() and Party.countLabel:GetText()=="2","Party needs Guild's online indicator")
 local old,hint=GameTooltip.AddLine
 function GameTooltip:AddLine(line)hint=line end
 Party.countHelp:GetScript("OnEnter")(Party.countHelp)
 Party.countHelp:GetScript("OnLeave")(Party.countHelp)
 GameTooltip.AddLine=old
 assert(hint=="2 Online · 1 Offline","Party tooltip lost presence totals")
end
local function watchRoomTooltip()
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
local function watchPresence(unit,online,checkMember)
 local saved=watchRoomTooltip()
 local before=unit.online
 Party.countHelp:GetScript("OnEnter")(Party.countHelp)
 unit.online=online;Party:RefreshRoster();drain()
 assert(GameTooltip:IsOwned(Party.countHelp) and GameTooltip.lines[Party:PresenceCountText()],"stationary presence hint stale")
 GameTooltip:SetOwner(UIParent);GameTooltip:AddLine("Other")
 unit.online=before;Party:RefreshRoster();drain()
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip.lines.Other and GameTooltip:IsShown(),"presence refresh stole another hint")
 if checkMember then
  unit.online=true;Party:RefreshRoster();drain()
  local row=Party.rows[3]
  row:GetScript("OnEnter")(row)
  assert(GameTooltip.lines.Online and GameTooltip.lines["Right-click for actions. Double-click to whisper."],"Party has no member card")
  unit.online=false;Party:RefreshRoster();drain()
  assert(GameTooltip:IsOwned(row) and GameTooltip.lines.Offline and not GameTooltip.lines.Online
    and GameTooltip.lines.Member and GameTooltip.lines["Right-click to copy the name."],"stationary member lost their role or action")
  for line in pairs(GameTooltip.lines)do
    assert(not line:lower():find("whisper") and line~="Member · Offline" and line~="This member is currently offline.","stale or repeated status")
  end
  Party.query="offline";Party:FilterRoster()
  assert(#Party.filtered==1 and not Party.filtered[1].online,"offline search dropped with the redundant status label")
  Party.query="";Party:FilterRoster()
 end
 GameTooltip=saved
end
do
 local whispers=Core:GetModule("Whispers")
 local oldOpen,oldMenu=whispers.OpenSavedFavorite,MenuUtil
 local actions,opened={},{}
 local menu={CreateTitle=function()end,CreateButton=function(_,name,fn)actions[name]=fn;return {SetEnabled=function()end}end}
 MenuUtil={CreateContextMenu=function(owner,build)build(owner,menu)end}
 function whispers:OpenSavedFavorite(record)opened[#opened+1]=record.target end
 for _,row in ipairs(Party.rows)do
  if row.member and row.member.name=="Party Tank"then row:GetScript("OnClick")(row,"RightButton")end
 end
 local open=assert(actions["Open whisper"])
 actions["Open whisper"]=nil
 combat=true
 for _,row in ipairs(Party.rows)do
  if row.member and row.member.name=="Party Tank"then row:GetScript("OnClick")(row,"RightButton")end
 end
 assert(not actions["Open whisper"] and actions["Copy player name"],"Party combat menu offers a blocked whisper")
 combat=false
 local tank=units.party1
 local oldInspect,oldCan,oldRange=InspectUnit,CanInspect,CheckInteractDistance
 local inspected
 InspectUnit=function(unit)inspected=unit end
 CanInspect=function(unit)return unit=="party1"end
 CheckInteractDistance=function()return true end
 actions.Inspect();assert(inspected=="party1");inspected=nil
 combat=true;actions.Inspect();combat=false
 CheckInteractDistance=function()return false end;actions.Inspect()
 CheckInteractDistance=function()return true end
 tank.name="Party Tank-Other";actions.Inspect();tank.name="Party Tank"
 assert(not inspected,"Inspect bypassed combat, distance or realm checks")
 tank.online=false;Party:RefreshRoster();drain();open()
 assert(#opened==0,"Party menu whispered a disconnected member")
 tank.online=true;tank.guid="ReplacementGUID";Party:RefreshRoster();open()
 assert(#opened==0,"Party menu whispered a replacement with the same name")
 actions.Inspect();assert(not inspected,"Party menu inspected a replacement with the same name")
 InspectUnit,CanInspect,CheckInteractDistance=oldInspect,oldCan,oldRange
 tank.guid="TankGUID";tank.name="Party Tank-Other";Party:RefreshRoster();open()
 assert(#opened==0,"Party menu followed a renamed unit into another realm")
 tank.name="Party Tank";Party:RefreshRoster()
 tank.online=false;open();tank.online=true
 tank.guid="ReplacementGUID";open();tank.guid="TankGUID"
 combat=true;open();combat=false
 local session=Party.sessionKey;Party.sessionKey="different";open();Party.sessionKey=session
 assert(#opened==0,"Party menu bypassed live presence, identity, combat or session checks")
 open();assert(#opened==1 and opened[1]=="Party Tank","refresh lost the original online target")
 for _,row in ipairs(Party.rows)do
  if row.member and row.member.name=="Party Tank"then
   local function fire(event)row:GetScript(event)(row,"LeftButton")end
   fire("OnMouseDown");fire("OnClick")
   units.party1={name="New Healer",guid="NewGUID",role="HEALER"}
   Party:RefreshRoster();drain()
   assert(row:IsShown() and row.member.name=="New Healer")
   fire("OnMouseDown");fire("OnDoubleClick")
   assert(#opened==1,"Party double-click followed a recycled row")
   fire("OnMouseDown");fire("OnClick")
   Party:RefreshRoster();drain()
   fire("OnMouseDown");fire("OnDoubleClick")
   assert(#opened==2 and opened[2]=="New Healer","refresh lost a valid double-click")
   fire("OnMouseDown");fire("OnClick")
   fire("OnMouseDown")
   units.party1=tank;Party:RefreshRoster();drain()
   assert(row:IsShown() and row.member.name=="Party Tank")
   fire("OnDoubleClick")
   assert(#opened==2,"double-click changed targets after the second press")
   break
  end
 end
 assert(#opened==2)
 whispers.OpenSavedFavorite,MenuUtil=oldOpen,oldMenu
end
watchPresence(units.party2,true,true)
assert(Party.room.hub:IsShown() and partyOpens==1 and SELECTED_CHAT_FRAME==selected,"automatic opening stole editor ownership or created another native slot")
assert(window.editBox.inputType=="PARTY" and Party.conversationLabel:GetText():find("The Deadmines",1,true))
do
 local title,detail=Party.conversationLabel,Party.motdLabel
 -- A previous tab font size must not shrink the room when a group returns.
 local profile=Core.db.profile
 local dock,body,heading,people=profile.tabFontSize,profile.messageFontSize,profile.windowTitleFontSize,profile.memberListFontSize
 profile.tabFontSize,profile.messageFontSize,profile.windowTitleFontSize,profile.memberListFontSize=9,15,17,14
 Party:LayoutWindow(window)
 assert(select(2,title:GetFont())==17 and title.role=="windowTitleFont","Party caption still uses old tab size")
 for _,label in ipairs({detail,Party.conversationEmpty})do
   assert(select(2,label:GetFont())==15 and label.role=="messageFont","Party text did not inherit messages")
 end
 assert(Party.empty.role=="memberListFont" and select(2,Party.empty:GetFont())==14,"roster uses old tab face")
 partyRaid=true;Party:RefreshRoster();Party:LayoutWindow(window)
 assert(Party.search.role=="memberListFont" and Party.searchPlaceholder.role=="memberListFont" and
   select(2,Party.search:GetFont())==14 and select(2,Party.searchPlaceholder:GetFont())==14,"raid search missed member size")
 do
  local w,hgt=h.hub:GetWidth(),h.hub:GetHeight()
  local minW,minH=profile.windowMinWidth,profile.windowMinHeight
  profile.windowMinWidth,profile.windowMinHeight=280,160
  profile.messageFontSize,profile.memberListFontSize,profile.windowTitleFontSize=18,18,18
  h.hub:SetSize(280,160)
  Party:LayoutWindow(window)
  local empty=Party.conversationEmpty
  assert(empty:IsShown() and empty.points.CENTER.y<=-Constants.DOCK_HEIGHT/2,"empty prompt centered over Raid caption")
  assert(Party.panel:GetWidth()>=120,"Raid Find cropped at minimum width")
  local oldRead,oldHeight=canaccessvalue,empty.GetStringHeight
  local restricted={}
  canaccessvalue=function(v)return v~=restricted and (not oldRead or oldRead(v)) end
  function empty:GetStringHeight()return restricted end
  Party:LayoutWindow(window)
  assert(empty:IsShown() and not empty:GetText():find("\\n"),"unreadable empty-state geometry needs the compact copy")
  canaccessvalue,empty.GetStringHeight=oldRead,oldHeight
  profile.windowMinWidth,profile.windowMinHeight=minW,minH
  h.hub:SetSize(w,hgt)
 end
 partyRaid=false;Party:RefreshRoster()
 profile.tabFontSize,profile.messageFontSize,profile.windowTitleFontSize,profile.memberListFontSize=dock,body,heading,people
 Party:LayoutWindow(window)
 local bottom=-title.points.TOPLEFT.y+title:GetHeight()-detail.points.TOPLEFT.y+detail:GetHeight()
 assert(-Party.captionHelp.points.TOPLEFT.y+Party.captionHelp:GetHeight()==bottom,"Party caption hover target must end at the subtitle")
 assert(-Party.column.points.TOPLEFT.y+Constants.DOCK_HEIGHT==bottom,"Party transcript should supply the only inner padding")
 local instance=GetInstanceInfo
 local full=string.rep("雪",80)
 GetInstanceInfo=function()return full,"party",1,"Normal" end
 local leader=Party.leader
 Party.leader="Local Hero II"
 local calls=0
 local function measured(label)calls=calls+1;return #label:GetText()*30 end
 local oldTitle,oldDetail=rawget(title,"GetUnboundedStringWidth"),rawget(detail,"GetUnboundedStringWidth")
 title.GetUnboundedStringWidth=measured;detail.GetUnboundedStringWidth=measured
 Party:LayoutWindow(window)
 local available=Party.captionHelp:GetWidth()-2*Core:GetModule("Whispers"):BodyPadding()
 for _,label in ipairs({title,detail})do
   assert(measured(label)<=available and label:GetText():sub(-3)=="…","room caption needs measured shortening")
 end
 assert(title:GetText():sub(1,-4)==string.rep("雪",math.floor((#title:GetText()-3)/3)),"caption split a UTF-8 character")
 calls=0
 Party:LayoutWindow(window)
 assert(calls==0,"unchanged room repeated caption fitting")
 local width,short=h.hub:GetWidth(),title:GetText()
 h.hub:SetWidth(width+180)
 Party:LayoutWindow(window)
 assert(#title:GetText()>#short,"room grew without refitting its title")
 h.hub:SetWidth(width)
 Party:LayoutWindow(window)
 assert(title:GetText()==short,"room shrank without restoring a bounded title")
 local add=rawget(GameTooltip,"AddLine")
 local lines={}
 GameTooltip.AddLine=function(_,line)lines[#lines+1]=line end
 Party.captionHelp:GetScript("OnEnter")(Party.captionHelp)
 assert(lines[1]==full.." · Normal" and lines[2]:find("Local Hero",1,true),"caption lost hover context")
 Party.captionHelp:GetScript("OnLeave")(Party.captionHelp)
 GameTooltip.AddLine=add
 title.GetUnboundedStringWidth=oldTitle;detail.GetUnboundedStringWidth=oldDetail
 GetInstanceInfo=instance
 Party.leader=leader
 Party:LayoutWindow(window)
 assert(title:GetText():find("The Deadmines",1,true),"caption retained a stale abbreviation")
end
assertRoomInput("PARTY")
assert(Party.filtered[1].name=="Local Hero" and Party.filtered[2].rank=="Tank")
do
 local level,class,add=UnitLevel,UnitClass,rawget(GameTooltip,"AddLine")
 local function hover(lvl,job,expected)
  UnitLevel=function()return lvl end
  UnitClass=function()return job end
  Party:RefreshRoster()
  local lines={}
  function GameTooltip:AddLine(line)lines[#lines+1]=line end
  local row=Party.rows[1]
  row:GetScript("OnEnter")(row)
  assert(lines[3]==(expected or "Online") and not table.concat(lines):find("Unknown"),"invalid Party member detail")
  row:GetScript("OnLeave")(row)
 end
 hover(-1,"Mage","Mage");hover(35,nil,"35");hover(-1,nil,nil)
 UnitLevel,UnitClass,GameTooltip.AddLine=level,class,add
 Party:RefreshRoster()
end
assert(frame.groups.PARTY_LEADER and frame.groups.RAID_LEADER and frame.groups.INSTANCE_CHAT_LEADER)
frame.groups.PARTY_LEADER=nil;Party:ConfigureFrame(frame,false);assert(frame.groups.PARTY_LEADER,"saved slot not repaired")
assert(frame.groups.PARTY and frame.groups.RAID and not frame.groups.GUILD and not frame.groups.SAY and not frame.channels.General)
local manager=Core.Components.WindowManager
local pulse=manager.PulseUnreadIndicator
local pulses=0
manager.PulseUnreadIndicator=function(_,button)assert(button==h.unreadBadge);pulses=pulses+1 end
Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID");assert(Party.unread==0)
h:SetMinimized(true,true);Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID");assert(Party.unread==1 and pulses==1)
Party:OnGroupMessage("CHAT_MSG_PARTY","LocalGUID");Party:OnGroupMessage("CHAT_MSG_RAID","Other");assert(Party.unread==1 and pulses==1)
h.hubActionButtons.Roster:GetScript("OnClick")();drain();for i=1,30 do local tick=h.hub:GetScript("OnUpdate");if tick then tick(h.hub,.02)end end;assert(not h.minimized and cfg.rosterShown and Party.unread==0)
assert(pulses==1,"Party replay or acknowledgement pulsed unread")
do
 local divider=assert(h.peopleDivider,"expanded Party roster needs a divider")
 local cursor,pressed,x=GetCursorPosition,IsMouseButtonDown,Party.panel:GetWidth()
 local settings=h:HubSettings()
 local locked=settings.movementLocked
 assert(divider:IsShown() and not divider:GetScript("OnUpdate") and settings.peoplePaneWidth==nil)
 GetCursorPosition=function()return x,200 end
 IsMouseButtonDown=function()return true end
 for _,guard in ipairs({"lock","combat"}) do
  divider:GetScript("OnMouseDown")(divider,"LeftButton")
  settings.movementLocked,combat=guard=="lock",guard=="combat"
  x=x+20
  divider:GetScript("OnUpdate")(divider,.02)
  assert(not divider:GetScript("OnUpdate") and settings.peoplePaneWidth==nil,"Party divider ignored "..guard)
  settings.movementLocked,combat=locked,false
 end
 divider:GetScript("OnMouseDown")(divider,"LeftButton")
 local width=Party.panel:GetWidth()
 x=x+16
 divider:GetScript("OnUpdate")(divider,.02)
 divider:GetScript("OnMouseUp")(divider,"LeftButton")
 assert(Party.panel:GetWidth()==width+16 and settings.peoplePaneWidth==width+16)
 assert(window.slidingMessageFrame.layoutWidth==h.hub:GetWidth()-width-16 and not divider:GetScript("OnUpdate"))
 divider:GetScript("OnDoubleClick")(divider,"LeftButton")
 assert(settings.peoplePaneWidth==nil and Party.panel:GetWidth()==width)
 GetCursorPosition,IsMouseButtonDown=cursor,pressed
end
manager.PulseUnreadIndicator=pulse
do
 local saved,badge=watchRoomTooltip(),h.unreadBadge
 h:SetMinimized(true,true)
 Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID");drain()
 badge:GetScript("OnEnter")(badge)
 assert(badge:IsVisible() and GameTooltip.lines["1 unread message"])
 assert(GameTooltip.lines["Click to expand this window"],"collapsed Party doesn't explain its click action")
 for i=2,102 do
  Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID");drain()
  assert(badge:GetText()==(i>99 and "99+" or tostring(i)))
  assert(GameTooltip:IsOwned(badge) and GameTooltip:IsShown() and GameTooltip.lines[i.." unread messages"],
    "stationary Party badge missed unread "..i)
 end
 GameTooltip:SetOwner(UIParent);GameTooltip:AddLine("Other")
 Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID");drain()
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and GameTooltip.lines.Other)
 h:SetMinimized(false,true);drain()
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and GameTooltip.lines.Other)
 badge:GetScript("OnEnter")(badge)
 assert(GameTooltip.lines["0 unread messages"] and not GameTooltip.lines["Click to expand this window"])
 assert(not GameTooltip.lines["Click to restore or mark read. No message toasters."])
 h:SetMinimized(true,true)
 assert(GameTooltip.lines["Click to expand this window"],"zero-count collapse missed its action")
 h:SetMinimized(false,true)
 assert(not GameTooltip.lines["Click to expand this window"],"restored Party still offers expand")
 badge:GetScript("OnLeave")(badge)
 GameTooltip=saved
end
Party:ToggleMemberFavorite(Party.members[2]);assert(W:IsPersonFavorite("party tank"))
W:SetPersonFavorite("party tank","Party Tank",false);assert(not Party:IsMemberFavorite(Party.members[2]))
Party.frame.history={{text="Prior group message",typeID=50}};Party:SaveHistory()
assert(#Core.db.char.partyRoomHistory.lines==1)
local retained=Party.frame.history;Party.frame.history={};Party:SaveHistory(true)
assert(#Core.db.char.partyRoomHistory.lines==1,"empty native slot erased retained transcript")
Party.frame.history=retained
do
 local saved,title=watchRoomTooltip(),h.hubTitleButton
 local visible=ui.container:IsShown()
 ui.container:Show()
 local function fight(active)
  combat=active
  local events=manager.chatOpacityEvents
  events:GetScript("OnEvent")(events,active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
  drain()
 end
 local drop="Drag this title onto General to minimize."
 title:GetScript("OnEnter")(title)
 assert(manager:CanDropRoom(h) and GameTooltip.lines[drop])
 fight(true)
 assert(not manager:CanDropRoom(h) and GameTooltip:IsOwned(title) and GameTooltip:IsShown() and not GameTooltip.lines[drop],"Party title offers a blocked drop")
 fight(false)
 assert(GameTooltip.lines[drop],"Party drop hint missing after combat")
 h:SetMinimized(true,true)
 local settings=h:HubSettings()
 local locked=settings.movementLocked
 settings.movementLocked=true
 fight(true);fight(false)
 assert(GameTooltip.lines["Click to expand this window"] and not GameTooltip.lines[drop],"locked collapsed title lost its action")
 settings.movementLocked=locked
 title:GetScript("OnLeave")(title)
 h:SetMinimized(false,true);drain()
 local row
 for _,r in ipairs(Party.rows)do if r.member and r.member.name=="Party Tank" then row=r end end
 local whisper="Right-click for actions. Double-click to whisper."
 row:GetScript("OnEnter")(row)
 assert(GameTooltip.lines[whisper])
 fight(true)
 assert(GameTooltip:IsOwned(row) and GameTooltip.lines.Online and not GameTooltip.lines[whisper],"Party offers whisper during combat")
 row:GetScript("OnEnter")(row)
 assert(not GameTooltip.lines[whisper],"fresh Party hint offers whisper during combat")
 fight(false)
 assert(GameTooltip.lines[whisper],"Party whisper missing after combat")
 GameTooltip.shown=false
 fight(true);fight(false)
 assert(not GameTooltip:IsShown(),"combat change revived a dismissed tooltip")
 row:GetScript("OnEnter")(row)
 GameTooltip:SetOwner(UIParent);GameTooltip:AddLine("Other")
 fight(true);fight(false)
 row:GetScript("OnLeave")(row)
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and GameTooltip.lines.Other)
 ui.container:SetShown(visible)
 GameTooltip=saved
end
local session=Party.sessionKey
do
 local saved,title=watchRoomTooltip(),h.hubTitleButton
 local p,label=Core.db.profile,h.hubTitle
 local width,size,minimum=h.hub:GetWidth(),p.windowTitleFontSize,p.windowMinWidth
 local measure=rawget(label,"GetUnboundedStringWidth")
 function label:GetUnboundedStringWidth()return #self:GetText()*13 end
 p.windowTitleFontSize,p.windowMinWidth=18,280
 h.hub:SetWidth(280)
 assert(label:GetText()=="Party" and h:WorkspaceName()=="Party Chat","compact Party title clipped at "..label:GetWidth())
 title:GetScript("OnEnter")(title)
 assert(title:IsVisible() and GameTooltip.lines["Party Chat"])
 partyRaid=true
 for i=1,40 do units["raid"..i]={name="Raid Member "..i,guid="RaidGUID"..i,role="DAMAGER",leader=i==1}end
 Party:RefreshRoster();drain()
 assert(title:IsVisible() and GameTooltip:IsOwned(title) and GameTooltip:IsShown()
  and GameTooltip.lines["Raid Chat"] and not GameTooltip.lines["Party Chat"],"stationary title still describes Party")
 assert(label:GetText()=="Raid" and h:WorkspaceName()=="Raid Chat","compact title did not follow raid conversion")
 p.windowMinWidth=minimum
 h.hub:SetWidth(width)
 assert(label:GetText()=="Raid Chat","wide title retained the short form")
 p.windowTitleFontSize,label.GetUnboundedStringWidth=size,measure
 Party:LayoutRoomChrome()
 local settings=h:HubSettings()
 local locked=settings.movementLocked
 settings.movementLocked=true
 title:GetScript("OnEnter")(title)
 assert(GameTooltip.lines["Raid Chat"])
 for line in pairs(GameTooltip.lines) do
  assert(not line:lower():find("drag") and not line:lower():find("maximize"),"locked title offers movement")
 end
 settings.movementLocked=locked
 title:GetScript("OnLeave")(title)
 GameTooltip=saved
end
do
 local sidebar,size,measure=manager.PeopleSidebarWidth,W.InterfaceTextSize,manager.TextWidth
 function manager:TextWidth(label,text,fontSize)
  if label==Party.guildLabel then return 98 end
  if label==Party.searchPlaceholder then return #text*10 end
  return measure(self,label,text,fontSize)
 end
 manager.PeopleSidebarWidth=function()return 130 end
 W.InterfaceTextSize=function()return 20 end
 Party:LayoutWindow(window)
 assert(not Party.guildLabel:IsShown(),"large Members label overlaps online count")
 assert(Party.searchPlaceholder:GetText()~="Find a member…" and Party.searchPlaceholder:GetText()~="","narrow search prompt clipped")
 assert(Party.countLabel:GetText()==tostring(Party.onlineCount) and Party.countLight:IsVisible(),"crowded raid count lost presence")
 assert(Party.countHelp:GetWidth()<=114 and Party:PresenceCountText()=="40 Online · 0 Offline","crowded online count lost totals")
 manager.PeopleSidebarWidth,W.InterfaceTextSize,manager.TextWidth=sidebar,size,measure
 Party:LayoutWindow(window)
end
assert(Party.sessionKey==session and Party.room:WorkspaceName()=="Raid Chat" and Party.configuredType=="RAID")
assert(Party.room==h and h.hubMark.roomGlyph=="raid","the existing Party header did not convert to crossed swords")
assertRoomInput("RAID")
assert(Party.totalCount==40 and #Party.rows<40,"raid roster is not virtualized")
watchPresence(units.raid1,false)
do
 local scroll,step=Party.scroll,Party.rowHeight
 local offset=(8-scroll:GetHeight())%step
 scroll:SetVerticalScroll(offset);Party:RenderRoster()
 local partial=math.floor((offset+scroll:GetHeight())/step)+1
 assert(Party.rows[partial-1]:IsShown() and not Party.rows[partial]:IsShown(),"sliver of another name at the lower edge")
 scroll:SetVerticalScroll(offset+step);Party:RenderRoster()
 assert(Party.rows[partial-1].member==Party.filtered[partial] and Party.rows[partial-1]:IsShown(),"clipped player did not reappear")
 scroll:SetVerticalScroll(step-7.5);Party:RenderRoster()
 assert(not Party.rows[1]:IsShown() and Party.rows[2]:IsShown(),"top sliver left a clipped class line")
 scroll:SetVerticalScroll(0);Party:RenderRoster()
 assert(Party.rows[1]:IsShown() and Party.rows[1].member==Party.filtered[1])
end
do
 local other=CreateFrame("Frame")
 for _,event in ipairs({"CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER","CHAT_MSG_RAID_WARNING"})do
  local filter=partyFilters[event]
  assert(not filter(frame,event),"Raid Chat dropped "..event)
  assert(filter(ChatFrame1,event),"duplicate in General for "..event)
  assert(not filter(other,event),"unrelated tab lost "..event)
 end
 assert(not partyFilters.CHAT_MSG_INSTANCE_CHAT(ChatFrame1,"CHAT_MSG_INSTANCE_CHAT"),"General hid traffic the room rejected")
 h:SetMinimized(true,true)
 Party:OnGroupMessage("CHAT_MSG_PARTY","LocalGUID")
 assert(Party.unread==0,"own party message became unread")
 Party:OnGroupMessage("CHAT_MSG_PARTY","OtherGUID")
 Party:OnGroupMessage("CHAT_MSG_PARTY_LEADER","LeaderGUID")
 assert(Party.unread==2 and partyFilters.CHAT_MSG_PARTY(ChatFrame1,"CHAT_MSG_PARTY"))
 h:SetMinimized(false,true)
 assert(Party.unread==0 and window.editBox.inputType=="RAID")
end
instanceParty=true;Party:RefreshRoster();assert(window.editBox.inputType=="INSTANCE_CHAT")
assertRoomInput("INSTANCE_CHAT")
assert(not partyFilters.CHAT_MSG_PARTY(frame,"CHAT_MSG_PARTY") and not partyFilters.CHAT_MSG_INSTANCE_CHAT(frame,"CHAT_MSG_INSTANCE_CHAT"))
instanceParty=false;partyRaid=false;partyActive=false
Party:RefreshRoster();drain();assert(not Party:CanSend() and not window.editBox:IsShown() and Party.totalCount==0)
assert(Party.conversationLabel:GetText()=="Previous group" and #Core.db.char.partyRoomHistory.lines==1, "left caption="..tostring(Party.conversationLabel:GetText()).." history="..#Core.db.char.partyRoomHistory.lines)
window.editBox:SetText("Old draft");partyActive=true;units.party1.name="Different Party Member"
Party:RefreshRoster();drain()
assert(Party.sessionKey~=session and frame:GetNumMessages()==0 and window.editBox:GetText()=="","new group inherited previous messages/draft")
Party:CloseRoom();Party:RefreshRoster();assert(not h.hub:IsShown(),"roster refresh reopened a manually closed room")
Party:Open();combat=true;Party:CloseRoom();Party:Open()
assert(Party.pendingOpen and not h.hub:IsShown())
combat=false;Party.events:GetScript("OnEvent")(Party.events,"PLAYER_REGEN_ENABLED");drain();assert(h.hub:IsShown())
local history={{text="Same session after reload",typeID=50}};frame.history=history;Party:SaveHistory()
local current=Party.sessionKey
Party.groupInitialized=nil;Party.sessionKey=nil;Party.currentGuild=nil
Party:RefreshRoster();assert(Party.sessionKey==current and frame:GetNumMessages()==1,"same-group reload discarded history")
Party.readyCheck=nil;Party.events:GetScript("OnEvent")(Party.events,"READY_CHECK");drain();assert(Party.readyCheck)
Party.events:GetScript("OnEvent")(Party.events,"READY_CHECK_FINISHED");drain();assert(not Party.readyCheck)
local E=Core:GetModule("Ellesmere");assert(not E:IsDetachedEditWindow(window),"party native slot registered as a duplicate mover")
""")
print('Party room passed: shared shell and routing, no-party read-only state, auto/manual open without focus theft, roles/offline roster, virtualization, shared favorites, unread/own filtering, instance/raid conversion, isolated bounded recall, new-group reset, combat deferral and ready-check state.')

lua.execute("""
-- Closed native slots still bind to their room controller on restore, never a bare detached shell.
Party:CloseRoom();local oldFrame=Party.frame;Party.frame=nil
Party:RestoreWindow();assert(Party.frame==oldFrame and not Party.room.hub:IsShown(),"closed party room became a native fallback window")
Party:Open();Party.room:SetMinimized(true,true)
Party.frame=nil;Party:RestoreWindow();assert(Party.room.minimized and Party.room.hub:IsShown(),"minimized restore lost room state")
Party.room:SetMinimized(false,true)
-- Late roster information must not discard a saved transcript prematurely.
Party:SaveHistory();local retained=Core.db.char.partyRoomHistory
Party.groupInitialized=nil;local getName=GetUnitName;GetUnitName=function(unit)if unit=="player"then return getName(unit)end end
Party:RefreshRoster();assert(Party.waitingForRoster and Core.db.char.partyRoomHistory==retained,"partial startup roster erased history")
GetUnitName=getName;Party:RefreshRoster();assert(not Party.waitingForRoster)
""")

lua.execute("""
-- Shared history budgets and identity survive a real room replay path.
frame=Party.frame;frame.history={}
for i=1,230 do frame.history[i]={text=tostring(i)..string.rep("x",3000),typeID=50}end
Party:SaveHistory();local saved=Core.db.char.partyRoomHistory
local bytes=0;for _,line in ipairs(saved.lines)do bytes=bytes+#line[1]end
assert(#saved.lines<=200 and bytes<=512*1024,"party history exceeds shared budgets")
frame:Clear();Party.restoredFrame=nil;Party:RestoreHistory();drain()
assert(frame:GetNumMessages()==#saved.lines and not Party.restoringHistory,"bounded party replay incomplete")
do
 local cfg=Core.db.profile.partyChat
 frame:Clear();Party.restoredFrame=nil;Party:RestoreHistory()
 cfg.enabled=false;drain()
 assert(frame:GetNumMessages()==12 and Party.restoringHistory,"disabled Party did not pause its history")
 cfg.enabled=true
 Party:RestoreHistory();Party:RestoreHistory();drain()
 assert(frame:GetNumMessages()==#saved.lines and not Party.restoringHistory,"Party replay did not resume once")
 for i,line in ipairs(frame.history) do assert(line.text==saved.lines[i][1],"Party replay skipped or duplicated a line") end
end
-- A dedicated orphan native slot is recovered without allocating a new one.
local info=GetChatWindowMessages
GetChatWindowMessages=function(id)if id==4 then return "PARTY","RAID","RAID_WARNING","INSTANCE_CHAT"end;return info and info(id)end
Core.db.char.partyChat.frameID=nil
local recovered,orphan=Party:SavedFrame();assert(recovered==frame and orphan,"orphan party native slot was not recovered")
GetChatWindowMessages=info
-- One actual room mover opens Party settings; the borrowed native frame is excluded.
registerEditShortcut(EllesmereUI)
local E=Core:GetModule("Ellesmere");E:SetupEditModeIntegration()
assert(E.editElements.Sunder_PartyChat and E.editElements.Sunder_PartyChat.frame==Party.room.hub,"party mover did not use the actual shared root")
checkEditShortcut(assert(E.editElements.Sunder_PartyChat.element.elementOptions),"party")
assert(not E:IsDetachedEditWindow(ui:GetChatWindow(frame)))
""")

lua.execute("""
local cfg=Core.db.profile.partyChat;local h=Party.room
h:SetMinimized(true,true);local geometry=clone(h:HubSettings());local selected=SELECTED_CHAT_FRAME
cfg.autoOpen=false;cfg.autoOpenConfigured=nil;cfg.autoOpenPolicyVersion=nil
Party:InitializeOpenPolicy();assert(cfg.autoOpen and cfg.autoOpenPolicyVersion==1,"old manual default was not migrated")
Party:RefreshRoster();drain()
assert(h.hub:IsShown() and h.minimized and not h.hubContent:IsShown(),"automatic policy upgrade discarded minimized state")
assert(h:HubSettings().hubWidth==geometry.hubWidth and h:HubSettings().hubHeight==geometry.hubHeight,"automatic opening rewrote full-size geometry")
assert(SELECTED_CHAT_FRAME==selected,"automatic policy upgrade stole input")
local option=Core.features.partyChat.buildOptions().args.automatic
assert(not option.get(),"manual-only option is on by default")
option.set(nil,true);assert(not cfg.autoOpen and cfg.autoOpenConfigured)
cfg.autoOpenPolicyVersion=nil;Party:InitializeOpenPolicy();assert(not cfg.autoOpen,"explicit manual preference overwritten")
Party:CloseRoom();partyActive=false;Party:RefreshRoster();partyActive=true;Party.events:GetScript("OnEvent")(Party.events,"GROUP_JOINED");Party:RefreshRoster();drain()
assert(not h.hub:IsShown(),"manual-only option opened on joining")
option.set(nil,false);drain();assert(h.hub:IsShown() and h.minimized,"enabling automatic opening lost saved minimized state")
""")
print('Automatic state policy passed: default/old-default migration, current-party opening, manual-only override, geometry/minimized preservation and no editor ownership changes.')

lua.execute("""
partyActive=true;partyRaid=false;Party:RefreshRoster();Party:Open();assert(not Party.search:IsShown(),"party search retained")
do
local wm,p=Core.Components.WindowManager,Core.db.profile
local h=Party.room
local oldPad,oldMin,oldSize,oldText,oldTab=p.bodyPadding,p.windowMinHeight,p.memberListFontSize,p.messageFontSize,p.tabFontSize
p.bodyPadding,p.windowMinHeight,p.memberListFontSize,p.messageFontSize,p.tabFontSize=0,160,26,13,13
p.partyChat.rosterShown=true
local _,small=wm:MinimumWindowSize(h)
h.hub:SetHeight(small);h:LayoutHub();h:SaveHubGeometry()
wm:SetWindowLocked("main",false);wm:SetWindowLocked("party",false)
local linked=wm:MatchWindowSize("main","party","height",true)
local initial=p.frameHeight
partyRaid=true;Party:RefreshRoster()
local _,large=wm:MinimumWindowSize(h)
local actual=p.frameHeight
assert(large==small and linked and initial==actual and initial==large and h.hub:GetHeight()==actual,
  "Party conversion drifted from a matched height")
local descriptor=wm:SizeWindow("party")
local _,floating=wm:ReadWindowSize(descriptor)
local cfg=h:HubSettings()
local oldW,oldH=cfg.hubWidth,cfg.hubHeight
cfg.hubWidth,cfg.hubHeight=1,1
h.inMain=true
local dw,docked=wm:ReadWindowSize(descriptor)
assert(docked==floating and dw==select(1,wm:MinimumWindowSize(Party)),
  "docked size lost the floating list minimum")
assert(not wm:FloatingRoster(h),"docked list used pop-out space in General")
h.inMain=nil
cfg.hubWidth,cfg.hubHeight=oldW,oldH
wm:UnlinkWindowSize("main","height")
p.bodyPadding,p.windowMinHeight,p.memberListFontSize,p.messageFontSize,p.tabFontSize=oldPad,oldMin,oldSize,oldText,oldTab
partyRaid=false;Party:RefreshRoster()
end
local partyTop=Party.scroll.points.TOPLEFT.y
local refresh,changes=Core.RefreshFeatureOptions,{}
function Core:RefreshFeatureOptions(section,valuesOnly)
 if section=="home" then assert(valuesOnly);changes[#changes+1]=Party.raid end
end
partyRaid=true;Party:RefreshRoster();assert(Party.search:IsShown() and Party.scroll.points.TOPLEFT.y<partyTop,"raid search did not reserve its own space")
Party:RefreshRoster()
Party.search:SetText("no match");Party.search:GetScript("OnTextChanged")(Party.search);partyRaid=false;Party:RefreshRoster()
Core.RefreshFeatureOptions=refresh
assert(#changes==2 and changes[1]==true and changes[2]==false,"refresh the Home shortcut only on conversion")
assert(not Party.search:IsShown() and Party.query=="" and #Party.filtered==3,"hidden party search still filters members: shown="..tostring(Party.search:IsShown()).." query="..tostring(Party.query).." count="..#Party.filtered.." members="..#Party.members.." minimized="..tostring(Party.room.minimized))
""")

lua.execute("""
local filter=partyFilters.CHAT_MSG_PARTY;local frame=Party.frame;local h=Party.room
Party:Open();partyActive=true;partyRaid=false;Party:RefreshRoster()
assert(filter(ChatFrame1,"CHAT_MSG_PARTY") and not filter(frame,"CHAT_MSG_PARTY"))
assert(not filter(CreateFrame("Frame"),"CHAT_MSG_PARTY"),"unrelated tab suppressed")
h:SetMinimized(true,true);assert(filter(ChatFrame1,"CHAT_MSG_PARTY"),"minimized room leaked chat")
Party:CloseRoom();assert(not filter(ChatFrame1,"CHAT_MSG_PARTY"),"closed room suppressed General")
Party:Open();Core.db.profile.partyChat.enabled=false;assert(not filter(ChatFrame1,"CHAT_MSG_PARTY"))
Core.db.profile.partyChat.enabled=true
local oldGeneral=ChatFrame1;ChatFrame1=bodyGeneral
local window=ui:GetChatWindow(frame);window.editBox:SetText("Retain draft")
ui:SelectMessageInput(frame);assert(SELECTED_CHAT_FRAME==frame)
Party:CloseRoom();assert(SELECTED_CHAT_FRAME==ChatFrame1 and window.editBox:GetText()=="Retain draft","closed input lost draft or destination")
ChatFrame1=oldGeneral
local wm=Core.Components.WindowManager
local oldInspect,oldCan,oldDistance=InspectUnit,CanInspect,CheckInteractDistance
local inspected;InspectUnit=function(unit)inspected=unit end;CanInspect=function(unit)return unit=="party1"end
CheckInteractDistance=function()return true end
local entries={};local menu={CreateButton=function(_,name,fn)local b={name=name,fn=fn,SetEnabled=function(self,v)self.enabled=v end};entries[#entries+1]=b;return b end}
wm:AddInspectAction(menu,units.party1.name);assert(entries[1].enabled);entries[1].fn();assert(inspected=="party1")
units.party1.name="Replacement";inspected=nil;entries[1].fn();assert(not inspected,"stale menu inspected replacement")
wm:AddInspectAction(menu,"Unknown Player");assert(not entries[2].enabled)
InspectUnit,CanInspect,CheckInteractDistance=oldInspect,oldCan,oldDistance
""")

lua.execute("""
local wm=Core.Components.WindowManager
assert(wm:PeopleSidebarWidth(600,100)==130 and wm:PeopleSidebarWidth(600,300)==130)
assert(wm:PeopleSidebarWidth(340,190)==120,"narrow sidebar consumed conversation reserve")
assert(wm:PeopleSidebarWidth(600,100,170)==130,"legacy maximum defeated shared minimum")
partyActive=true;partyRaid=false;Party:RefreshRoster();Party:Open()
local oldWidth=W.hub:GetWidth();W.hub:SetWidth(600)
for _,room in ipairs({Party,G})do
 room.room.hub:SetWidth(600);room.room.hub:SetHeight(400)
 local options=Core.db.profile[room==Party and "partyChat" or "guildChat"]
 options.rosterShown=true;room:LayoutWindow(ui:GetChatWindow(room.frame))
 assert(room.panel:GetWidth()==130,"room bypassed shared list minimum")
end
assert(W:ConversationListWidth()==130,"Whispers bypassed Guild-sized minimum")
W.hub:SetWidth(oldWidth)
""")

lua.execute("""
for _,room in ipairs({Party,G})do
 local smf=ui:GetChatWindow(room.frame).slidingMessageFrame
 local original=smf.RefreshLayout;local reprocessed=0
 local oldScroll=smf.SetScrollPosition;local oldIndex,oldOffset=smf.state.scrollIndex,smf.state.messageOffset;local restoredIndex,restoredOffset
 smf.SetScrollPosition=function(_,index,offset)restoredIndex,restoredOffset=index,offset end
 smf.RefreshLayout=function(self,reprocess)if reprocess then reprocessed=reprocessed+1 end end
 room.room:SetMinimized(false,true);smf.roomLabelOwner=nil
 smf.state.scrollIndex=3;smf.state.messageOffset=7
 room:LayoutWindow(ui:GetChatWindow(room.frame))
 assert(reprocessed==1 and smf.roomLabelOwner==room,"late room binding retained General-formatted rows")
 assert(smf.state.scrollIndex==3 and smf.state.messageOffset==7 and restoredIndex==nil,"late binding lost readback position")
 room:LayoutWindow(ui:GetChatWindow(room.frame));assert(reprocessed==1,"ordinary room layout reformatted all rows")
 if room==Party then
  partyRaid=true;Party:RefreshRoster();Party:LayoutWindow(ui:GetChatWindow(room.frame))
  assert(reprocessed==2,"joining Raid Chat did not reformat retained subgroup lines once")
  partyRaid=false;Party:RefreshRoster();Party:LayoutWindow(ui:GetChatWindow(room.frame))
  assert(reprocessed==3 and smf.state.scrollIndex==3 and smf.state.messageOffset==7,"return to party lost room labels or readback")
 end
 smf.RefreshLayout=original;smf.SetScrollPosition=oldScroll;smf.state.scrollIndex,smf.state.messageOffset=oldIndex,oldOffset
end
""")

lua.execute("""
partyActive=false;Party:RefreshRoster();Party:Open();Party.hasRecentHistory=false;Party.frame:Clear()
local window=ui:GetChatWindow(Party.frame);Party:LayoutWindow(window)
assert(Party.panel:IsShown() and Party.conversationLabel:IsShown() and Party.motdLabel:IsShown(),"solo layout lost its roster or caption")
assert(not Party.conversationEmpty:IsShown() and not Party.conversationEmptyIcon:IsShown(),"solo caption repeated an empty-state instruction")
assert(window.slidingMessageFrame.layoutWidth<Party.room.hub:GetWidth(),"solo layout lost its member column")
assert(Party.conversationEmpty:GetText():find("Your next group starts here.",1,true) and Party.conversationEmpty:GetText():find("Join a party or raid to chat.",1,true))
Core.Components.WindowManager:RefreshRoomActions(Party.room)
assert(not Party.room.hubActionButtons.Roster.actionDisabled)
partyActive=true;Party:RefreshRoster();Party:LayoutWindow(window)
assert(Party.panel:IsShown() and Party.conversationLabel:IsShown(),"joining did not restore normal chrome")
Core.Components.WindowManager:RefreshRoomActions(Party.room);assert(not Party.room.hubActionButtons.Roster.actionDisabled)
""")

# Archive service tests use the actual adapter; no game messages or saved account data.
lua.execute(root.joinpath('Modules/PartyHistory.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
Core.db.char.partyRoomArchive=nil
Party.frame.history={{text="Leader line",typeID=51},{text="Member line",typeID=50}}
Party:SaveHistory()
local records=Party:HistoryRecords();assert(#records==1 and #records[1].lines==2)
local oldKey=records[1].key
partyActive=false;Party:RefreshRoster();partyActive=true;Party.events:GetScript("OnEvent")(Party.events,"GROUP_JOINED");Party:RefreshRoster()
assert(#records==2 and records[2].key==oldKey and #records[2].lines==2,"new party erased archive")
assert(records[2].endedAt and records[1].changes[1].kind=="baseline","roster-only group was not recorded")
Party.frame.history={{text="New group",typeID=50}};Party:SaveHistory()
assert(#records==2 and records[1].key~=oldKey and #records[2].lines==2)
Party.groupInitialized=nil;Party:RefreshRoster();assert(#records==2,"reload duplicated archived session")
for i=1,40 do Party.currentGuild="bounded:"..i;Party.sessionKey=Party.currentGuild;Party.frame.history={{text="Bounded",typeID=51}};Party:SaveHistory()end
assert(#records>=40,"older group records were evicted")
Party.historyMode=true;assert(not Party:CanSend(),"archive allowed live input")
Party.room.hub:Show();Party.room.minimized=false;Party.unread=0
Party:OnGroupMessage("CHAT_MSG_PARTY","OtherGUID");assert(Party.unread==1,"archive browsing acknowledged live messages")
Party.historyMode=nil
""")

lua.execute("""
-- Browse through the real shared room/controller while isolating only the transcript widget.
local m=getmetatable(UIParent).__index
function m:GetFrameLevel()return self.frameLevel or 1 end
Core.Components.CreateReadOnlyTranscript=function(parent)
 local f=CreateFrame("Frame",nil,parent)
 function f:SetLines(lines)self.lines=lines end
 f.ShowAppendedLines=f.SetLines
 function f:Render()end
 return f
end
-- Opening Previous groups never selects the live editor or reads live messages.
local options=Core.features.partyChat.buildOptions().args
local selectInput=ui.SelectMessageInput
ui.SelectMessageInput=function()error("archive selected the live editor")end
local h,editor=Party.room,ui:GetChatWindow(Party.frame).editBox
local cfg=Core.db.profile.partyChat
local roster,automatic,originalDraft=cfg.rosterShown,cfg.autoOpen,editor:GetText()
editor:SetText("Unsent party draft")
Party:CloseRoom()
combat=true
options.automatic.set(nil,false)
assert(Party.pendingOpen and not h.hub:IsShown())
options.automatic.set(nil,true)
combat=false;Party:ResumeOpen()
assert(not Party.pendingOpen and not h.hub:IsShown(),"manual-only mode resumed a stale automatic join")
combat=true;Party:Open(false,true)
options.automatic.set(nil,false);options.automatic.set(nil,true)
combat=false;Party:ResumeOpen()
assert(h.hub:IsShown() and not Party.historyMode and editor:GetText()=="Unsent party draft","explicit manual open was lost")
h:SetMinimized(true,true)
combat=true;Party.unread=5;Party:UpdateUnread();options.history.func()
options.automatic.set(nil,false);options.automatic.set(nil,true)
assert(Party.pendingOpen and h.minimized and not Party.historyMode and Party.unread==5, "history mutated the room during combat")
combat=false;Party:ResumeOpen()
assert(Party.historyMode and not h.minimized and Party.unread==5,"combat deferral lost the archive request or read the live channel")
cfg.autoOpen=automatic
assert(Party.historyPanel.transcript.points.BOTTOMRIGHT.x==0 and Party.historyPanel.transcript.points.BOTTOMRIGHT.y==0)
assert(Party.historyPanel:IsShown() and not Party.column:IsShown() and not Party:CanSend())
assert(not Party.panel:IsShown() and not Party.conversationLabel:IsShown() and not Party.motdLabel:IsShown(),"live labels bleed through archive")
assert(not Party.room.peopleDivider:IsShown(),"Party archive exposed a live roster divider")
do
 local row=Party.historyPanel.rows[1]
 local manager=Core.Components.WindowManager
 assert(select(2,row.detail:GetFont())==manager:MemberListSize(),"group names use a small detail font")
 assert(row:GetHeight()>=manager:MemberListSize()+2*manager:BodyPadding()+select(2,row.name:GetFont())+4)
 local original,selectHistory=Party.HistoryRecords,Party.SelectHistory
 local records,chosen=Party:HistoryRecords()
 local first=records[1]
 function Party:HistoryRecords()return records end
 function Party:SelectHistory(key)chosen=key end
 local down=row:GetScript("OnMouseDown")
 if down then down(row,"LeftButton") end
 row:GetScript("OnEnter")(row)
 records={{key="replacement",startedAt=first.startedAt,lines={},members={}}}
 Party:RenderHistoryList()
 row:GetScript("OnClick")(row)
 assert(not chosen,"release selected a replacement group")
 assert(not GameTooltip:IsOwned(row) or not GameTooltip:IsShown(),"group kept the previous roster hint")
 row:GetScript("OnEnter")(row)
 local priorAdd,updated=GameTooltip.AddLine
 function GameTooltip:AddLine(value)if value:find("Additional member",1,true)then updated=true end end
 records[1].members={{name="Additional member"}}
 Party:RenderHistoryList()
 assert(updated,"same group retained an outdated member hint")
 local list=Party.historyPanel.list
 local width,size,measure=list:GetWidth(),Core.db.profile.memberListFontSize,rawget(row.detail,"GetUnboundedStringWidth")
 list:SetWidth(130)
 function row.detail:GetUnboundedStringWidth()
   local text=self:GetText():gsub("|cff%x%x%x%x%x%x",""):gsub("|r",""):gsub("…",".")
   return #text*select(2,self:GetFont())*.56
 end
 records[1].members={{name="Tala Whiteriver",classFile="MAGE"},{name="Elowen Summersong"},{name="Roan Moorland"}}
 local full
 function GameTooltip:AddLine(value)if value:find("Roan Moorland",1,true)then full=true end end
 for _,fontSize in ipairs({14,32})do
   Core.db.profile.memberListFontSize=fontSize
   Party:RenderHistoryList()
   assert(row.detail:GetUnboundedStringWidth()<=row.detail:GetWidth() and row.detail:GetText():find("…",1,true),"archive names overrun the next date")
   assert(not row.detail.wrap and row.detail:GetHeight()<=row:GetHeight()+row.detail.points.TOPLEFT.y)
   assert(row.detail:GetWidth()+row.detail.points.TOPLEFT.x<=130-manager:ScrollRightInset(manager:BodyPadding()))
 end
 assert(full,"short preview lost the full roster hint")
 GameTooltip.AddLine=priorAdd
 row.detail.GetUnboundedStringWidth=measure
 Core.db.profile.memberListFontSize=size
 list:SetWidth(width)
 GameTooltip:SetOwner(UIParent,"ANCHOR_RIGHT");GameTooltip:Show()
 row:GetScript("OnLeave")(row)
 assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown(),"group dismissed another control's hint")
 GameTooltip:Hide()
 row:GetScript("OnMouseDown")(row,"LeftButton")
 records={}
 Party:RenderHistoryList()
 assert(not row.key and not row.record and not row:IsShown())
 records={first}
 Party:RenderHistoryList()
 row:GetScript("OnClick")(row)
 assert(not chosen,"refilled group inherited an old press")
 row:GetScript("OnMouseDown")(row,"LeftButton")
 Party:RenderHistoryList()
 row:GetScript("OnClick")(row)
 assert(chosen==first.key,"layout lost the current group press")
 Party.HistoryRecords,Party.SelectHistory=original,selectHistory
 Party:RenderHistoryList()
end
assert(Party.historyPanel.transcript.lines and #Party.historyPanel.transcript.lines==1)
local show=Party.panel:GetScript("OnShow")
Party.panel:SetScript("OnShow",function()error("archive refresh flashed live roster and rescheduled work")end)
Party:LayoutWindow(ui:GetChatWindow(Party.frame));Party.panel:SetScript("OnShow",show)
local oldPad=Core.db.profile.bodyPadding
for _,pad in ipairs({0,19})do
 Core.db.profile.bodyPadding=pad
 Party:LayoutWindow(ui:GetChatWindow(Party.frame))
 assert(Party.historyPanel.list.points.TOPLEFT.x==0 and Party.historyPanel.rows[1].name.points.TOPLEFT.x==pad)
end
Core.db.profile.bodyPadding=oldPad
local function archiveStillUnread(count)
 assert(Party.historyMode and Party.historyPanel:IsShown() and not h.minimized and h.hub:IsShown() and not Party:CanSend())
 assert(Party.unread==count and h.unreadBadge:GetText()==tostring(count),"archive expansion marked live chat read")
 assert(editor:GetText()=="Unsent party draft" and cfg.rosterShown==roster and cfg.autoOpen==automatic)
end
local function click(button)button:GetScript("OnClick")(button,"LeftButton")end
do
 local a,profile=Party.historyPanel,Core.db.profile
 local original,selected,layout=Party.HistoryRecords,Party.historySelected,Party.RoomLayoutSize
 local font,padding,tabs=profile.messageFontSize,profile.bodyPadding,profile.tabFontSize
 local raid={key="long",raid=true,startedAt=1000,members={},lines={}}
 for i=1,14 do raid.members[i]={name="Member "..i} end
 for i=1,225 do raid.lines[i]={"Message "..i} end
 local short={key="short",startedAt=2000,members={},lines={{"Only message"}}}
 local dates=Core.Components.TranscriptDates
 Core.Components.TranscriptDates={PinHeight=function()return 26 end}
 function Party:HistoryRecords()return {} end
 Party:SelectHistory(nil)
 Party:LayoutHistory()
 assert(a.zero:IsShown() and not a.list:IsShown() and not a.heading:IsShown() and not a.details:IsShown()
   and not a.transcript:IsShown() and Party:RoomSurfaceLayout()==0,
   "empty archive asked for a nonexistent selection or squeezed the hint into a blank column")
 function Party:HistoryRecords()return {raid,short} end
 Party:RenderHistoryList()
 assert(not a.zero:IsShown() and a.list:IsShown() and a.transcript:IsShown() and Party:RoomSurfaceLayout()>0,
   "first saved group failed to restore the browser")
 for _,case in ipairs({{348,253,18,8},{490,253,13,8},{280,160,13,8},{280,170,18,8,18},{302,160,17,32},{760,462,13,0,32}})do
   local width,height,size,pad,tab=unpack(case)
   function Party:RoomLayoutSize()return width,height end
   profile.messageFontSize,profile.bodyPadding,profile.tabFontSize=size,pad,tab or 13
   -- Spanish at 18 units needs more than 230 units for the two page
   -- labels alone. The return text must share space with both actions.
   local long=width==280 and tab==18
   local label=a.back:GetFontString()
   function label:GetUnboundedStringWidth()
     if self:GetText()=="Back to live chat" then return (long and 236 or 138)*select(2,self:GetFont())/18 end
     return self:GetStringWidth()
   end
   Party:LayoutHistory()
   Party:SelectHistory(raid.key)
   assert(a.older:IsShown() and not a.newer:IsShown() and a.transcript.lines[1]==raid.lines[126])
   click(a.older)
   local page=a.transcript.lines
   Party:LayoutHistory()
   assert(a.transcript.lines==page and page[1]==raid.lines[26] and page[100]==raid.lines[125],"layout reset archive readback")
   assert(a.older:IsShown() and a.newer:IsShown() and a.details:GetText():find("Member 14",1,true))
   assert(a.newer.points.RIGHT and a.newer.points.RIGHT.relative==a.back and a.older.points.RIGHT.relative==a.newer,"archive pager outside toolbar")
   assert(a.older.actionKey=="left" and a.newer.actionKey=="right" and
     a.older:GetWidth()==24 and a.newer:GetWidth()==24,"translated labels displaced the page controls")
   assert(label:GetUnboundedStringWidth()<=a.back:GetWidth()-6,"archive return clipped")
   if long then
     assert(a.back:GetText():find("…",1,true) and a.back.actionDetail=="Back to live chat","return tooltip lost the long label")
   else assert(a.back:GetText()=="Back to live chat" and not a.back.actionDetail,"stale compact return label") end
   label.GetUnboundedStringWidth=nil
   local pagerBottom=-a.back.points.TOPRIGHT.y+a.newer:GetHeight()
   assert(select(2,a.title:GetFont())<=a.title:GetHeight(),"toolbar title exceeds its row")
   if height>=253 then assert(a.heading:IsShown() and a.details:IsShown(),"archive hid the group summary") end
   if width==348 then assert(a.details:GetHeight()>=43,"last name row was cropped below the summary") end
   assert(pagerBottom<=-a.heading.points.TOPLEFT.y,"archive pager crosses the selected group heading or roster")
   local right=width+a.back.points.TOPRIGHT.x-a.back:GetWidth()+a.newer.points.RIGHT.x
   local left=right-a.newer:GetWidth()+a.older.points.RIGHT.x-a.older:GetWidth()
   assert(a.title.points.TOPRIGHT.relative==a.older and left>a.title.points.TOPLEFT.x and right<=width+a.back.points.TOPRIGHT.x-a.back:GetWidth(),"archive actions overlap")
   local top=-a.transcript.points.TOPLEFT.y
   if width<=302 then
     assert(a.title:GetText():find("2 / 3",1,true),"compact archive cropped its unpaged heading")
   end
   assert(top>=pagerBottom and a.rows[1].name:GetWidth()>=4*select(2,a.rows[1].name:GetFont()),
     "short archive lost a usable time column or exposed a line behind the paging controls")
   if pad<=8 then
     assert(height-h:HeaderHeight()-top>=26+pad*2+math.ceil(size*1.24)+size*.5,"date divider crowded out the first line")
   end
   assert(not a.details:IsShown() or -a.details.points.TOPLEFT.y+a.details:GetHeight()<=top,"roster crosses transcript")
   assert(height-h:HeaderHeight()-top>=pad*2+math.ceil(size*1.24),"archive lost the last readable line")
   click(a.older)
   assert(not a.older:IsShown() and a.newer:IsShown() and a.transcript.lines[25]==raid.lines[25])
   if width<=302 then assert(a.title:GetText():find("1 / 3",1,true)) end
   click(a.newer);click(a.newer)
   assert(a.transcript.lines[100]==raid.lines[225])
   if width<=302 then assert(a.title:GetText():find("3 / 3",1,true)) end
   Party:SelectHistory(short.key)
   assert(not a.older:IsShown() and not a.newer:IsShown() and a.title.points.TOPRIGHT.relative==a.back
     and not a.title:GetText():find("3 / 3",1,true),"unused pager space")
 end
 profile.messageFontSize,profile.bodyPadding,profile.tabFontSize=font,padding,tabs
 Core.Components.TranscriptDates=dates
 Party.HistoryRecords,Party.RoomLayoutSize=original,layout
 Party:SelectHistory(selected);Party:LayoutHistory()
end
archiveStillUnread(5)
local expanded=h.hub:GetHeight()
h:SetMinimized(true,true)
local collapsed=h.hub:GetHeight()
Party:LayoutWindow(ui:GetChatWindow(Party.frame))
assert(h.minimized and h.hub:GetHeight()==collapsed and Party.unread==5,"archive refresh resized a collapsed Party window")
h:SetMinimized(false,true)
assert(h.hub:GetHeight()==expanded,"archive restore changed expanded geometry")
archiveStillUnread(5)
h:SetMinimized(true,true);Party:CloseRoom()
assert(not h.hub:IsShown() and Party.unread==5)
Party:Open(false,true);archiveStillUnread(5)
click(Party.historyPanel.back)
assert(Party.unread==0,"Back to live chat did not acknowledge displayed messages")
for _,open in ipairs({function()options.history.func()end,function()click(h.hubActionButtons.Archive)end}) do
 h:SetMinimized(true,true);Party:OnGroupMessage("CHAT_MSG_PARTY","OtherGUID")
 open();archiveStillUnread(1)
 Party:OnGroupMessage("CHAT_MSG_PARTY","OtherGUID");archiveStillUnread(2)
 h:SetMinimized(true,true);click(h.hubActionButtons.Archive);archiveStillUnread(2)
 click(h.hubActionButtons.Archive)
 assert(not Party.historyMode and Party.unread==0,"visible return to live chat left the unread badge stale")
end
-- An already expanded room and a hidden archive must both preserve unread.
Party.unread=3;Party:UpdateUnread();combat=true;options.history.func()
assert(Party.pendingOpen and not Party.historyMode and Party.unread==3)
combat=false;Party:ResumeOpen();archiveStillUnread(3)
options.history.func();archiveStillUnread(3)
Party:CloseRoom();Party:ToggleHistory(false)
assert(not h.hub:IsShown() and Party.unread==3,"hidden history exit acknowledged unseen messages")
Party:Open(false,true)
assert(Party.unread==0 and editor:GetText()=="Unsent party draft")
editor:SetText(originalDraft or "")
ui.SelectMessageInput=selectInput
assert(not Party.historyPanel:IsShown() and Party.column:IsShown() and Party:CanSend())
local savedArchive=Core.db.char.partyRoomArchive
Core.features.partyChat.buildOptions().args.remember.set(nil,false)
assert(Core.db.char.partyRoomArchive==savedArchive,"turning off recording deleted archive")
""")

# Drive the same practice script that the client schedules. Keep real rooms active.
lua.execute(root.joinpath("Modules/ChatPractice.lua").read_text(encoding="utf-8-sig"),"Sunder",lua.globals().vars)
lua.execute("""
local practice=Core.Components.ChatPractice
local function equal(a,b)
 if type(a)~="table" then return a==b end
 if type(b)~="table" then return false end
 for k,v in pairs(a) do if not equal(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local char,profile=clone(Core.db.char),clone(Core.db.profile)
local realSelected,realFrame,realArchive,realUnread=W.selected,Party.frame,Party:HistoryRecords(),Party.unread
local routes=partyOpens
local liveEditor=ui:GetChatWindow(Party.frame).editBox
liveEditor:SetText("An unrelated live draft")
local liveFocus=SELECTED_CHAT_FRAME
local liveSend=SendChatMessage
SendChatMessage=function()error("practice attempted to send chat")end
C_Timer.NewTimer=function(delay,callback)
 return {delay=delay,fn=callback,Cancel=function(self)self.cancelled=true end}
end
-- Default Forever layout at 1600x1000. The live Whispers root already
-- occupies x=530..1070. Selecting a chapter must never move or hide it.
local screenWidth,screenHeight=UIParent:GetWidth(),UIParent:GetHeight()
UIParent:SetSize(1600,1000)
local previousSpecial=UISpecialFrames
UISpecialFrames={}
local liveLeft=rawget(W.hub,"GetLeft")
local liveWidth=W.hub:GetWidth()
local shown=W.hub:IsShown()
W.hub:Show()
W.hub:SetWidth(540)
function W.hub:GetLeft()return 530 end
local subscribe,typography=Core.Subscribe,{}
function Core:Subscribe(event,callback)
 if event==Constants.EVENTS.UPDATE_CONFIG then typography[#typography+1]=callback end
 return subscribe(self,event,callback)
end
practice:Toggle()
Core.Subscribe=subscribe
local r=practice.owner
assert(practice.active and practice.timer and r.kind=="Whispers")
local function leftOf(frame)
 local point,_,relative,x=frame:GetPoint()
 local left=relative:find("LEFT") and 0 or relative:find("RIGHT") and UIParent:GetWidth() or UIParent:GetWidth()/2
 return left+x-(point:find("LEFT") and 0 or point:find("RIGHT") and frame:GetWidth() or frame:GetWidth()/2)
end
local left=leftOf(r.room.hub)
assert(left>=0 and left+r.room.hub:GetWidth()<=1600 and (left>=1070 or left+r.room.hub:GetWidth()<=530),
 "practice covers live Whispers despite free space beside it")
assert(W.hub:IsShown() and W.hub:GetWidth()==540,"practice changed the live room")
local function readable(frame)
 local surface=frame.windowSurface
 assert(surface.fade.paint.a==1 and not surface.fade.paint.fade and surface.header.rgba[4]==1,
   "a live window can bleed through the practice window")
 assert(surface.body.rgba[4]==1 and surface.headerBacking.rgba[4]==1,"underlying labels cross the practice toolbar")
end
readable(r.room.hub)
assert(W.hub.windowSurface.fade.paint.a<1,"private backing changed live Whispers")
local controls=practice.controls
local stalePracticeLock,stalePracticeClose
do
 local fonts=Core:GetModule("Fonts")
 local previousMenu,previousCreate=MenuUtil,fonts.CreateContextMenu
 local actions={}
 local menu={CreateTitle=function()end,CreateDivider=function()end}
 function menu:CreateButton(label,fn)actions[label]=fn or true;return self end
 MenuUtil={CreateContextMenu=function(owner,build)build(owner,menu)end}
 function fonts:CreateContextMenu(...)MenuUtil.CreateContextMenu(...)end
 assert(r.room.hubActionButtons.Windows and r.room.hubActionButtons.Windows:IsShown(),"practice lost window actions")
 r.room:WorkspaceMenu(r.room.hub)
 assert(actions["Collapse upward"] and actions["Collapse downward"] and actions["Maximize window"])
 assert(not actions["Window settings"] and not actions["Match size…"] and not actions["Show previous groups"])
 stalePracticeLock=assert(actions["Lock position and size"])
 stalePracticeClose=assert(actions["Close window"])
 MenuUtil,fonts.CreateContextMenu=previousMenu,previousCreate
end
local function chapterIs(name)
 for _,button in ipairs(controls.chapters) do
   assert((button.indicator.rgba[4]>0)==(button:GetText()==name),"active practice chapter is unclear")
 end
end
assert(controls.upcoming and controls.upcoming:GetText():find("Elowen",1,true),
 "upcoming event exposes an internal operation instead of the person we will select")
chapterIs("All")
assert(leftOf(controls)>=0 and leftOf(controls)+controls:GetWidth()<=530,"panel is separated from the practice room")
assert(controls.draftHint:IsVisible() and not controls.draft:IsShown(),"there is no indication that a person needs selecting")
practice:Stop()
function W.hub:GetLeft()return 16 end
practice:Open()
stalePracticeLock();stalePracticeClose()
assert(practice.active and not r.room:HubSettings().movementLocked,"old practice menu affected the replacement chapter")
assert(leftOf(controls)>=556 and leftOf(r.room.hub)>=556,
 "a fresh practice session covered Whispers after it moved to the left")
W.hub.GetLeft=liveLeft
W.hub:SetWidth(liveWidth)
W.hub:SetShown(shown)
UIParent:SetSize(screenWidth,screenHeight)
local stale=practice.timer
now=GetTime()+0.5
practice:Pause(true);assert(stale.cancelled and not practice.timer)
assert(practice.controls.pause:GetText()=="Resume" and practice.controls.status:GetText():find("Paused"))
local tip=rawget(GameTooltip,"AddLine")
local activeTip
function GameTooltip:AddLine(line)activeTip=line end
controls.pause:GetScript("OnEnter")()
assert(activeTip=="Resume","hovering Resume still says Pause")
controls.pause:GetScript("OnLeave")()
GameTooltip.AddLine=tip
assert(math.abs(practice.remaining-0.5)<.001,"pause lost the remaining quiet interval")
now=GetTime()+10;practice:Pause(false)
assert(math.abs(practice.timer.delay-0.5)<.001)
practice:Pause(true)
stale.fn();assert(practice.index==1)
practice:Step();assert(r.selectedMember=="Elowen" and not practice.timer)
local editor=practice.controls.draft
assert(editor:IsVisible() and not controls.draftHint:IsShown())
editor:SetText("Unsent practice draft");editor:GetScript("OnTextChanged")(editor)
do
 local p=Core.db.profile
 local title,member=p.windowTitleFontSize,p.memberListFontSize
 local typing=select(2,editor:GetFont())
 p.windowTitleFontSize,p.memberListFontSize=16,19
 for _,update in ipairs(typography)do update("font")end
 assert(select(2,r.room.hubTitle:GetFont())==16 and select(2,r.rows[1].name:GetFont())==19,"practice kept stale room text")
 assert(select(2,editor:GetFont())==typing and editor:GetText()=="Unsent practice draft")
 p.windowTitleFontSize,p.memberListFontSize=title,member
 for _,update in ipairs(typography)do update("font")end
end
assert(practice:Open() and practice.paused and practice.index==2 and editor:GetText()=="Unsent practice draft",
 "reopening practice from Overview restarted playback or cleared a draft")
practice:Pause(false);local timer=practice.timer;timer.fn();assert(practice.index==3)
local function tooltip(button)
 local lines={}
 function GameTooltip:AddLine(line)lines[#lines+1]=line end
 button:GetScript("OnEnter")(button)
 button:GetScript("OnLeave")(button)
 GameTooltip.AddLine=tip
 return table.concat(lines," ")
end
local badge=r.room.unreadBadge
local roomFrame=r.room.hub
local oldTop,oldControlTop=rawget(roomFrame,"GetTop"),rawget(controls,"GetTop")
-- The basic fixture ignores SetPoint offsets when resolving screen coordinates.
function controls:GetTop()return UIParent:GetTop()-16 end
function roomFrame:GetTop()return controls:GetBottom()-16 end
while practice.index<#practice.events do
 practice:Step()
 assert(not r.room.peopleDivider or not r.room.peopleDivider:IsShown(),"practice exposed a live roster divider")
 if practice.lastEvent=="message" and r.kind=="Whispers" and practice.index==5 then
   assert(r.selectedMember=="Elowen" and r.records.Mira.unread==1 and r.room.minimizedWhispers[1].person==r.records.Mira)
   local mira=r.rows[2]
   assert(mira.member==r.records.Mira and mira.unread and mira.unread:IsShown() and mira.unread:GetText()=="1",
     "Mira's sample row has no unread badge on arrival")
   assert(mira.selection:IsShown() and not mira.underline:IsShown() and not r.rows[1].unread:IsShown(),
     "unread arrival must distinguish Mira without moving selection")
   r:ToggleMemberPin(r.records.Mira)
   assert(r.rows[1].unread:IsShown() and not mira.unread:IsShown(),"sample badge stayed with the recycled row")
   r:ToggleMemberPin(r.records.Mira)
   local previousWidth,previousFont=rawget(r.scroll,"GetWidth"),Core.db.profile.memberListFontSize
   function r.scroll:GetWidth()return 88 end
   Core.db.profile.memberListFontSize=23
   r:RenderRoster()
   assert(r.rowHeight==mira:GetHeight() and -mira.points.TOPLEFT.y==r.rows[1]:GetHeight() and mira.unread:IsShown(),
     "narrow sample rows overlap at large text sizes")
   r.scroll.GetWidth,Core.db.profile.memberListFontSize=previousWidth,previousFont
   r:RenderRoster()
   local tray=r.room.minimizedWhisperTray
   assert(tray:IsShown() and tray.below==roomFrame and tray.pageSize==1,
     "Mira's sample notification overlaps the practice reply field")
   assert(editor:IsVisible() and editor:GetText()=="Unsent practice draft")
   local p=Core.db.profile
   local previous=p.messageFontSize
   p.messageFontSize=24
   for _,update in ipairs(typography)do update("messageFontSize")end
   assert(tray.below==roomFrame and tray.rows[1]:GetHeight()>=26,"large practice notification covered the draft")
   p.messageFontSize=previous
   for _,update in ipairs(typography)do update("messageFontSize")end
   local hint=tooltip(badge)
   assert(badge:GetText()=="1" and hint:find("1 unread") and hint:find("Mira") and not hint:find("No message toasters"),
     "practice badge tooltip contradicts the unread sample")
   badge:GetScript("OnClick")(badge)
   assert(r.selectedMember=="Mira" and r.records.Mira.unread==0 and #r.room.minimizedWhispers==0 and badge:GetText()=="0",
     "practice badge left the unread message and notification behind")
   assert(not mira.unread:IsShown(),"practice acknowledgement left the row badge behind")
   r:ShowMemberCard(r.records.Elowen)
   practice:Apply({0,"message","Mira","Try the notification too."})
   r.room:OpenMinimizedWhisper(r.room.minimizedWhispers[1]);assert(r.selectedMember=="Mira" and r.records.Mira.unread==0)
   editor:SetText("Local reply");editor:GetScript("OnTextChanged")(editor);editor:GetScript("OnEnterPressed")(editor)
   assert(r.records.Mira.lines[#r.records.Mira.lines].own)
   r:ShowMemberCard(r.records.Elowen);assert(editor:GetText()=="Unsent practice draft")
 elseif practice.lastEvent=="message" and practice.index==7 then
   assert(r.room.minimized and r.records.Elowen.unread==1)
   practice:Apply({0,"message","Mira","Pick this sample."})
   assert(r.room.minimizedWhisperTray.below==roomFrame,"collapsed sample stack covered the controls")
   roomFrame.GetTop,controls.GetTop=oldTop,oldControlTop
   r.room:OpenMinimizedWhisper(r.room.minimizedWhispers[1])
   assert(not r.room.minimized and r.selectedMember=="Mira" and r.records.Elowen.unread==1,
     "restoring a different sample acknowledged the previous selection")
   assert(#r.room.minimizedWhispers==1 and r.room.minimizedWhispers[1].person==r.records.Elowen)
   r.room:SetMinimized(true,true)
   badge:GetScript("OnClick")(badge)
   assert(not r.room.minimized and r.selectedMember=="Elowen" and badge:GetText()=="0" and #r.room.minimizedWhispers==0,
     "collapsed badge did not reveal the intended sample")
 elseif practice.lastEvent=="detach" then
   readable(practice.detached)
   assert(practice.detached.title:GetHeight()==22 and practice.detached.title.points.LEFT.y==0)
   local pane,header=practice.detached,practice.detached.header
   local original={pane:GetPoint()}
   header:GetScript("OnDragStart")(header,"LeftButton");assert(pane.windowMoveTarget==pane)
   pane:ClearAllPoints();pane:SetPoint("TOPLEFT",UIParent,"TOPLEFT",72,-95)
   header:GetScript("OnDragStop")(header,"LeftButton");assert(not pane.windowMoveTarget)
   practice:SetDetached(nil);practice:SetDetached(r.records.Mira)
   assert(leftOf(pane)==72 and select(5,pane:GetPoint())==-95,"replaying detach lost the player's placement")
   pane:ClearAllPoints();pane:SetPoint(unpack(original))
   assert(practice.detachedTranscript.points.TOPLEFT.y==-28)
 elseif practice.lastEvent=="archive" then assert(r.historyMode and r.historyPanel:IsShown())
 elseif practice.lastEvent=="message" and r.historyMode then
   assert(#r.log==2 and #r.archives[1].lines==2 and r.historyPanel.transcript.lines==r:HistoryTimeline(r.archives[1]) and #r.historyPanel.transcript.lines==5)
 elseif practice.lastEvent=="offline" then assert(#r.members==40 and r.onlineCount==39 and #r.log==3)
 elseif practice.lastEvent=="burst" then assert(#r.log==33)
 end
end
assert(not practice.timer and practice.controls.step.disabled)
assert(not r.room.hubActionButtons.Roster:IsShown(),"a roster-free lesson shows a disabled 0/0 action")
-- A real incoming group event still belongs to the real controller during practice.
Party.room.minimized=true;Party:OnGroupMessage("CHAT_MSG_PARTY","OtherGUID")
assert(Party.unread==realUnread+1)
controls.chapters[3]:GetScript("OnClick")()
for _,button in ipairs(controls.chapters) do
 assert(button.normalFont and button.normalFont==button.highlightFont and button.normalFont==button.disabledFont,
  "practice chapter can change font on hover")
end
assert(practice.chapter=="Groups" and practice.index==1)
chapterIs("Groups")
assert(r.room.hubActionButtons.Roster:IsShown() and not r.rows[1].unread:IsShown(),"group samples lost their roster or reused a badge")
local groupRow=r.rows[1]
assert(groupRow:IsVisible() and groupRow.member.name=="Elowen")
local groupHint=tooltip(groupRow)
assert(groupHint:find("practice") and not groupHint:find("Double%-click to whisper"),
 "practice roster advertises sending a real whisper")
local originalMenu=MenuUtil
local actions={}
local menu={CreateTitle=function()end,CreateButton=function(_,name,fn)actions[name]=fn end}
MenuUtil={CreateContextMenu=function(owner,build)build(owner,menu)end}
groupRow:GetScript("OnClick")(groupRow,"RightButton")
MenuUtil=originalMenu
assert(not actions["Open whisper"] and actions["Select sample"],"sample roster exposes a misleading action")
local selectSample=actions["Select sample"]
selectSample()
assert(r.selectedMember=="Elowen" and not r.room.minimized)
local interrupted=practice.timer;practice:Toggle();interrupted.fn()
assert(not practice.active and not practice.timer and not r.room.hub:IsShown() and #r.archives==0)
-- At these widths a centered Whispers leaves too little space on either
-- side. Keep the room grip and the original bottom action-bar area clear.
do
 local pane=practice.detached
 W.hub:Show();W.hub:SetWidth(540)
 -- Reuse Mira's pane as live Whispers changes sides and the viewport shrinks.
 local oldLiveTop,oldHeight=rawget(W.hub,"GetTop"),W.hub:GetHeight()
 W.hub:SetHeight(340)
 local oldDock=ui.dock
 ui.dock=CreateFrame("Frame",nil,UIParent)
 ui.dock:SetSize(600,28)
 function ui.dock:GetLeft()return 0 end
 function ui.dock:GetTop()return 250 end
 ui.dock:Show()
 for _,layout in ipairs({{1600,900,16},{1600,900,1044},{1200,820,16},{1200,820,644},{1024,768,16,360},{1024,768,648,360}}) do
   local screen,height,live,span=unpack(layout)
   W.hub:SetWidth(span or 540)
   function W.hub:GetTop()return (height+340)/2 end
   UIParent:SetSize(screen,height)
   function W.hub:GetLeft()return live end
   roomFrame:SetWidth(760)
   practice:Start("Whispers")
   local start,width=leftOf(roomFrame),roomFrame:GetWidth()
   while practice.index<5 do practice:Step() end
   practice:SetDetached(r.records.Mira)
   local x,w=leftOf(pane),pane:GetWidth()
   assert(pane:IsVisible() and start==leftOf(roomFrame) and width==roomFrame:GetWidth(),"Mira moved the lesson")
   assert(x>=16 and x+w<=screen-16 and (x+w+16<=start or start+width+16<=x),"Mira covers side practice")
   assert(width>=Core.Components.WindowManager:MinimumWindowSize(r.room) and
     (start>=live+W.hub:GetWidth()+16 or start+width+16<=live),"side practice overlaps Whispers")
   if screen==1600 then
     assert(x>=live+W.hub:GetWidth()+16 or x+w+16<=live,"Mira covers live Whispers despite free space")
   else
     local point,_,relative,_,y=pane:GetPoint()
     local top=(relative:find("TOP") and 0 or height/2)-y-(point:find("TOP") and 0 or pane:GetHeight()/2)
     local liveTop=height-W.hub:GetTop()
     assert(top>=16 and top+pane:GetHeight()<=height-250,"Mira covers General's title actions")
     assert(top+pane:GetHeight()<=liveTop or top>=liveTop+28,"Mira covers Whispers title actions")
     if live>16 then
       assert(top>=liveTop+60 and top+pane:GetHeight()<=liveTop+340-16,"Mira covers the minimap, filters or grip")
     elseif screen==1024 then
       assert(x>=211,"Mira covers the player portrait")
     else
       assert(x>=32,"Mira covers the top-left shortcut")
     end
     for _,button in ipairs({controls.step,controls.pause,controls.replay,controls.exit,unpack(controls.chapters)}) do
       assert(button:GetFontString():GetStringWidth()<=button:GetWidth()-6,"side practice clipped a control")
     end
     assert(start>=600 or -select(5,roomFrame:GetPoint())+roomFrame:GetHeight()<=height-266,"practice covers General's dock")
   end
   if live==1044 then
     pane.header:GetScript("OnDragStart")(pane.header,"LeftButton")
     pane:ClearAllPoints();pane:SetPoint("TOPLEFT",UIParent,"TOPLEFT",64,-70)
     pane.header:GetScript("OnDragStop")(pane.header,"LeftButton")
     practice:Stop();practice:Start("Whispers")
     practice:SetDetached(r.records.Mira)
     assert(leftOf(pane)==64 and select(5,pane:GetPoint())==-70,"new session discarded manual placement")
   end
   practice:Stop()
 end
 local originalPaneWidth=pane:GetWidth()
 pane:SetWidth(700)
 function W.hub:GetLeft()return 16 end
 practice:Start("Whispers")
 local minimum=Core.Components.WindowManager:MinimumWindowSize(r.room)
 assert(controls:GetWidth()>=minimum and roomFrame:GetWidth()>=minimum,"wide detached lesson broke the shared minimum")
 practice:Stop()
 pane:SetWidth(originalPaneWidth)
 -- A short screen leaves 320 units between playback and General's tab row.
 local dock=ui.dock
 function W.hub:GetLeft()return 648 end
 roomFrame:SetSize(760,400)
 practice:Start("Whispers")
 local top=-select(5,roomFrame:GetPoint())
 assert(top+roomFrame:GetHeight()==502,"practice covers General's tabs")
 roomFrame:SetHeight(300)
 practice:Start("Groups")
 assert(roomFrame:GetHeight()==300,"switching chapters changed a manual size")
 practice:Stop()
 roomFrame:SetHeight(400)
 practice:Start("Whispers")
 practice:Stop()
 dock:Hide()
 practice:Start("Whispers")
 assert(roomFrame:GetHeight()==400,"a previous fit permanently shortened practice")
 practice:Stop()
 dock:Show()
 for _,case in ipairs({{640,250,1},{0,400,1},{0,250,2},{0,secret,1}}) do
   function dock:GetLeft()return case[1] end
   function dock:GetTop()return case[2] end
   function dock:GetEffectiveScale()return case[3] end
   practice:Start("Whispers")
   assert(roomFrame:GetHeight()==400,"unusable dock geometry changed the room")
   practice:Stop()
 end
 ui.dock=oldDock
 W.hub:SetHeight(oldHeight)
 W.hub.GetTop=oldLiveTop
 W.hub:SetWidth(540)
 for _,screen in ipairs({{1200,820},{1024,768}}) do
   UIParent:SetSize(unpack(screen))
   function W.hub:GetLeft()return (screen[1]-540)/2 end
   roomFrame:SetWidth(760)
   practice:Start("Whispers")
   local start,width=leftOf(roomFrame),roomFrame:GetWidth()
   while practice.index<5 do practice:Step() end
   practice:SetDetached(r.records.Mira)
   assert(pane:IsVisible() and start==leftOf(roomFrame) and width==roomFrame:GetWidth(),"detach moved the lesson")
   assert(start>=16 and start+width<=leftOf(pane)-16,"detached Mira covers the room grip")
   local point,_,relative,_,offset=pane:GetPoint()
   assert(point=="RIGHT" and relative=="RIGHT" and offset==-130,"Mira moved over the bottom buttons")
   practice:Stop()
 end
 W.hub.GetLeft=liveLeft
end

-- Reopen after a resolution change with no free side. Restricted geometry
-- must not block practice, and Escape must dismiss the whole session.
UIParent:SetSize(416,720)
W.hub:Show()
function W.hub:GetLeft()return secret end
assert(practice:Open() and practice.timer,"Overview failed to launch a new session")
selectSample()
assert(not r.selectedMember and not controls.draft:IsShown(),"an obsolete menu selected a different session's Elowen")
assert(leftOf(controls)>=0 and leftOf(controls)+controls:GetWidth()<=416,"compact playback controls are off-screen")
assert(leftOf(r.room.hub)>=0 and leftOf(r.room.hub)+r.room.hub:GetWidth()<=416,"practice room exceeds the viewport")
readable(r.room.hub)
for _,button in ipairs({controls.step,controls.pause,controls.replay,controls.exit,unpack(controls.chapters)}) do
 assert(button:GetFontString():GetStringWidth()<=button:GetWidth()-6,"compact practice label is clipped")
end
controls.live:GetScript("OnClick")()
assert(controls.inspection:IsVisible() and not controls.upcoming:IsShown() and controls.inspection:GetText():find("Whispers"))
controls.live:GetScript("OnClick")()
assert(not controls.inspection:IsShown() and controls.upcoming:IsVisible())
practice:Step()
editor.focus=true
editor:GetScript("OnEscapePressed")(editor)
assert(not editor:HasFocus() and practice.active,"Escape inside the draft must only clear focus")
practice:Pause(false)
local pending=practice.timer
assert(#UISpecialFrames==1 and _G[UISpecialFrames[1]]==controls,"Escape cannot close the practice panel")
controls:GetScript("OnDragStart")(controls,"LeftButton")
assert(controls.moving)
controls:Hide()
pending.fn()
assert(pending.cancelled and not practice.active and not r.room.hub:IsShown(),"hidden practice kept playing")
assert(not controls.moving and not controls.windowMoveTarget,"hidden practice kept dragging")
-- Leave space for a two-line sample before entering a short practice room.
do
 local p=Core.db.profile
 local saved=p.messageFontSize
 UIParent:SetSize(440,600)
 p.messageFontSize=24
 practice:Start("Whispers")
 local hub=r.room.hub
 local old=rawget(hub,"GetTop")
 function hub:GetTop()return UIParent:GetTop()+select(5,self:GetPoint())end
 function controls:GetTop()return UIParent:GetTop()+select(5,self:GetPoint())end
 while practice.index<5 do practice:Step() end
 local stack=r.room.minimizedWhisperTray
 local update=stack:GetScript("OnUpdate")
 if update then update(stack,.2) end
 assert(stack.below==hub and stack:GetHeight()+stack.anchorInset<=hub:GetBottom()-UIParent:GetBottom(),
   "wrapped practice notification fell off the short screen")
 hub.GetTop,controls.GetTop=old,oldControlTop
 practice:Stop()
 p.messageFontSize=saved
end
-- A narrow custom lower bound and the maximum padding must leave room
-- for chapter labels. Large dock fonts must not spill outside the row.
local cfg=Core.db.profile
local savedPadding,savedWidth,savedFont=cfg.bodyPadding,cfg.windowMinWidth,cfg.tabFontSize
cfg.bodyPadding,cfg.windowMinWidth=32,280
for _,dimensions in ipairs({{336,13},{620,32}}) do
 UIParent:SetSize(dimensions[1],840);cfg.tabFontSize=dimensions[2]
 practice:Start("Groups")
 controls.live:GetScript("OnClick")()
 assert(controls.inspection:GetStringHeight()<=controls.inspection:GetHeight(),"live UI snapshot clips in a compact panel")
 controls.live:GetScript("OnClick")()
 for _,button in ipairs(controls.chapters) do
   local label=button:GetFontString()
   assert(label:GetStringWidth()<=button:GetWidth()-6 and select(2,label:GetFont())<=button:GetHeight(),
     "padding or font size clipped a practice chapter")
 end
 while practice.index<#practice.events do practice:Step() end
 local statusRoom=controls:GetWidth()-controls.title:GetWidth()-controls.live:GetWidth()-24
 assert(controls.status:GetStringWidth()<=statusRoom,"the completion status clips in a compact panel")
 practice:Stop()
end
cfg.bodyPadding,cfg.windowMinWidth,cfg.tabFontSize=savedPadding,savedWidth,savedFont
W.hub.GetLeft=liveLeft
W.hub:SetShown(shown)
UIParent:SetSize(screenWidth,screenHeight)
UISpecialFrames=previousSpecial
assert(equal(Core.db.char,char),"sample state leaked into character data")
assert(equal(Core.db.profile,profile),"practice changed real settings")
assert(W.selected==realSelected and Party.frame==realFrame and Party:HistoryRecords()==realArchive and Party.unread==realUnread+1)
assert(partyOpens==routes and not Core.Components.WindowManager.chatRooms.chatPractice)
assert(SELECTED_CHAT_FRAME==liveFocus and liveEditor:GetText()=="An unrelated live draft")
SendChatMessage=liveSend
""")
print("Chat practice passed: complete timed script, single-step, stale timers, isolated toast selection, background group log, raid roster, burst, exit and SavedVariables equality.")


lua.execute("""
Core.db.profile.partyChat.remember=true
partyActive=true;partyRaid=false;Party.rosterRecordingReset=true;Party.leftSinceRefresh=true
Party:RefreshRoster()
local record=Party:HistoryRecords()[1]
local baseline=#record.changes
assert(record.changes[baseline].kind=="baseline")
local wm=Core.Components.WindowManager
assert(Party.room.hubActionButtons.Archive.actionKey=="archive" and not Party.room.hubActionButtons.Info)
assert(wm:FormatPersonName(record.members[1].name,record.members[1]):find("|cff",1,true),"archived roster lost class")
Party:RefreshRoster();Party:RefreshRoster();assert(#record.changes==baseline,"unchanged refresh duplicated roster events")
units.party2.online=true;Party:RefreshRoster();assert(#record.changes==baseline,"presence became a membership change")
local priorName=units.party1.name
units.party1.name="Renamed Tank";Party:RefreshRoster()
local rename=record.changes[#record.changes]
assert(#record.changes==baseline+1 and #rename.renamed==1 and #rename.joined==0 and #rename.left==0)
assert(rename.renamed[1].before.name==priorName and rename.renamed[1].after.name=="Renamed Tank")
local fingerprint=Core.db.char.partyChat.fingerprint
local retained=units.party2;units.party2=nil;Party:RefreshRoster()
assert(Core.db.char.partyChat.fingerprint==fingerprint,"partial roster corrupted reload identity")
assert(#record.changes==baseline+1,"partial roster produced a false departure")
units.party2={name="New Mage",guid="NewGUID"};Party:RefreshRoster()
local changed=record.changes[#record.changes]
assert(#changed.joined==1 and #changed.left==1 and changed.joined[1].classFile=="MAGE")
assert(changed.left[1].name==retained.name and #changed.renamed==0)
local count=#record.changes
Party.groupInitialized=nil;Party:RefreshRoster();assert(#record.changes==count,"reload duplicated roster observation")
Core.features.partyChat.buildOptions().args.remember.set(nil,false)
units.party2.name="Unrecorded name";Party:RefreshRoster();assert(#record.changes==count)
Core.features.partyChat.buildOptions().args.remember.set(nil,true)
Party:RefreshRoster();assert(record.changes[#record.changes].kind=="baseline","recording gap invented a timed join")
Party:ToggleHistory(true);Party:SelectHistory(record.key)
assert(Party.historyPanel.details:GetText():find("|cff",1,true) and Party.historyPanel.rows[1].detail:GetText():find("|cff",1,true))
local timeline=Party:HistoryTimeline(record);assert(#timeline==#record.lines+#record.changes)
assert(Party:HistoryTimeline(record)==timeline,"unchanged archive rebuilt timeline")
assert(timeline[#timeline].groupChange,"roster events were absent from the transcript")
Party:ToggleHistory(false)
""")
print("Party archive changes passed: shared archive action, class-colored archived names, GUID rename, batched join/leave, no presence/partial-roster false events, stable refresh/reload, recording gaps and cached timeline.")

lua.execute("""
local wm=Core.Components.WindowManager
local lookup=GetPlayerInfoByGUID
GetPlayerInfoByGUID=function(guid)assert(guid=="ClassGUID");return "Mage","MAGE" end
wm:RememberSender("Stored Class Person","ClassGUID")
assert(Core.db.char.whisperPersonDetails["stored class person"].classFile=="MAGE")
GetPlayerInfoByGUID=lookup
""")


lua.execute("""
local saved=Core.db.char.partyRoomArchive
local realm=GetRealmName;GetRealmName=function()return "Local Realm"end
local record={key="self-filter",startedAt=1000,lines={{"Local Hero: retained message"}},members={
 {name="Former Self",guid="LocalGUID",classFile="MAGE"},
 {name="Local Hero",classFile="MAGE"},
 {name="Local Hero-LocalRealm",classFile="MAGE"},
 {name="Local Hero-OtherRealm",classFile="MAGE"},
 {name="Companion",guid="CompanionGUID",classFile="MAGE"},
}}
Core.db.char.partyRoomArchive={record}
Party:EnsureHistory()
-- Exercise both complete names in the preview. The narrow fixture above checks truncation.
local previousWidth=Party.historyPanel.list:GetWidth()
Party.historyPanel.list:SetWidth(800)
Party:SelectHistory(record.key)
local function verify()
 local detail=Party.historyPanel.details:GetText()
 local preview=Party.historyPanel.rows[1].detail:GetText()
 for _,text in ipairs({detail,preview})do
  assert(not text:find("Former Self",1,true) and not text:find("Local Hero-LocalRealm",1,true))
  assert(not text:find("Local Hero|r",1,true),"legacy self leaked into member summary")
  assert(text:find("Local Hero-OtherRealm",1,true) and text:find("Companion",1,true))
 end
 assert(detail:find("2 other names seen",1,true))
end
verify();Party:RenderHistoryList();Party:SelectHistory(record.key);verify()
local tooltip=GameTooltip;local shown={}
GameTooltip={SetOwner=function()end,AddLine=function(_,text)shown[#shown+1]=text end,Show=function()end}
Party.historyPanel.rows[1]:GetScript("OnEnter")()
assert(#shown==3 and table.concat(shown):find("Companion",1,true) and not table.concat(shown):find("Former Self",1,true))
GameTooltip=tooltip
assert(#record.members==5 and record.members[1].name=="Former Self" and record.lines[1][1]=="Local Hero: retained message","display filtering mutated history")
record.members={{name="Former Self",guid="LocalGUID"}}
Party:SelectHistory(record.key)
assert(Party.historyPanel.details:GetText():find("No other members recorded.",1,true))
assert(Party.historyPanel.rows[1].detail:GetText()=="1 messages")
Party.historyPanel.list:SetWidth(previousWidth)
Core.db.char.partyRoomArchive=saved;GetRealmName=realm
""")
print("Archive self filtering passed: both member summaries, refresh/reselect, tooltip, GUID rename, legacy realm-aware names, self-only state and unchanged saved roster/messages.")


lua.execute("""
Party:ToggleHistory(true)
local h=Party.room
assert(not Party.historyPanel.insetFill,"archive installed a second solid body")
Party:LayoutHistory();h:ApplyHubAppearance();Party:LayoutHistory()
local surface=h.roomStructure
assert(surface.bodyTop==28 and surface.sidebar:GetWidth()==129)
assert(surface.fade.paint.fade and surface.fade.points.TOPLEFT.x==130,"archive refresh lost shared surface geometry")
assert(surface.fade.points.TOPLEFT.y==-36,"archive toolbar entered transcript fade")
Party:ToggleHistory(false)
""")


lua.execute("""
local wm=Core.Components.WindowManager
local methods=getmetatable(UIParent).__index
function methods:UnregisterEvent(event) self.unregisteredEvent=event end
local ui=Core:GetModule("UIManager")
local nativeWidth=140
local function layout(width)
 ui.container:SetSize(width+90,340)
 ui.dock:SetSize(width,Constants.DOCK_HEIGHT)
 wm:LayoutRoomTabs(ui.dock,nativeWidth,width)
end
function ui.container:GetTop() return UIParent:GetTop()-120 end
local W=Core:GetModule("Whispers");local G=Core:GetModule("GuildChat")
local guild,party=G.room,Party.room
local realClock,clock=GetTime,11.8
function GetTime()return clock end
local function checkPhase(pulse)
 for _,group in ipairs({pulse,pulse.titlePulse,pulse.lightPulse})do
  local first,last=group.animations[1],group.animations[2]
  assert(first.Duration==1.2 and last.Duration==1.2,"unread should rise and fall once per 2.4 seconds")
  assert(group.reverse==false and group.offset and group.offset>=0 and group.offset<2.4,"missing native tab phase")
  local phase=(group.offset+clock-group.started)%2.4
  assert(math.abs(phase-clock%2.4)<.00001,"staggered unread cues left the common clock")
 end
end
local oldAnimation,oldMotion=methods.CreateAnimationGroup,Core.db.profile.chatMotion
Core.db.profile.chatMotion="normal"
function methods:CreateAnimationGroup()
 local group={plays=0,animations={}}
 function group:SetScript(event,fn)self[event]=fn end
 function group:SetLooping(mode)self.loop=mode end
 function group:CreateAnimation(kind)
  assert(kind=="Alpha")
  local animation={Target=self.owner}
  for _,key in ipairs({"FromAlpha","ToAlpha","Duration","Order","Smoothing","Target"})do
   animation["Set"..key]=function(self,value)self[key]=value end
  end
  self.animations[#self.animations+1]=animation
  return animation
 end
 function group:IsPlaying()return self.playing end
 function group:Play(reverse,offset)
  self.plays,self.playing=self.plays+1,true
  self.reverse,self.offset,self.started=reverse,offset,GetTime()
 end
 function group:Stop()self.playing=false end
 group.owner=self
 return group
end
local function checkPulse(badge,title)
 local pulse=badge.unreadPulse
 assert(pulse and pulse:IsPlaying() and pulse.loop=="REPEAT","visible unread did not keep pulsing")
 checkPhase(pulse)
 for _,label in ipairs({badge,title})do
  local color=label.textColor
  assert(color[1]==1 and color[2]==.82 and color[3]==0 and color[4]==1,
   "unread "..(label==badge and "count" or "title").." lost gold: "..table.concat(color,","))
 end
 local tracks={}
 for _,group in ipairs({pulse,pulse.titlePulse,pulse.lightPulse})do
  assert(group:IsPlaying() and group.loop=="REPEAT" and group.plays==pulse.plays,"unread animation lost sync")
  for _,a in ipairs(group.animations)do
   assert(a.Target==title or a.Target==badge.unreadGlow or a.Target==badge.unreadTitleGlow,"unrelated text or digits faded")
   tracks[a.Target]=tracks[a.Target] or {}
   tracks[a.Target][a.Order]=a
  end
 end
 for phase=1,2 do
  local light=tracks[badge.unreadGlow][phase]
  local name=title and tracks[title][phase]
  assert(light and (phase==1)==(light.ToAlpha>light.FromAlpha))
  if title then
   local back=tracks[badge.unreadTitleGlow][phase]
   assert(back and back.Duration==light.Duration and (phase==1)==(back.ToAlpha>back.FromAlpha))
   assert(name and name.Duration==light.Duration and (phase==1)==(name.ToAlpha>name.FromAlpha),
    "title and unread glow are out of sync")
  end
 end
 return pulse
end
assert(not party.unreadBadge.icon and party.unreadBadge.points.LEFT.relative==party.hubChrome)
local previous=Party.unread
Party:AcknowledgeMessages()
assert(party.hubMark.points.LEFT.x==12 and party.hubTitle.points.LEFT.x==30 and not party.hubChrome.selectionLine and not party.hubChrome.selectionLight)
assert(party.unreadBadge.points.LEFT.x==12 and not party.unreadBadge:GetFontString():IsShown())
Party.unread=1;Party:UpdateUnread()
local headerPulse=checkPulse(party.unreadBadge:GetFontString(),party.hubTitle)
Party:UpdateUnread()
assert(headerPulse.plays==1,"refresh restarted a header pulse")
assert(party.unreadBadge:GetFontString().points.LEFT.x==party.hubMark:GetWidth()+3)
assert(party.hubTitle.points.LEFT.x==party.unreadBadge.points.LEFT.x+party.unreadBadge:GetWidth()+3)
Party.unread=previous;Party:UpdateUnread()
assert(not headerPulse:IsPlaying() and not headerPulse.titlePulse:IsPlaying() and not headerPulse.lightPulse:IsPlaying(),"read room kept pulsing")
local savedMinWidth,savedMinHeight=Core.db.profile.windowMinWidth,Core.db.profile.windowMinHeight
Core.db.profile.windowMinWidth,Core.db.profile.windowMinHeight=1000,800
for _,host in ipairs({W,guild,party})do
 local w,h=wm:ClampWindowSize(1,1,host);assert(w==1000 and h==800,"room diverged from shared configured minimum")
end
local nw,nh=wm:ClampNativeWindowSize(1,1)
assert(nw==1000 and nh+Constants.DOCK_HEIGHT==800,"native minimum used a different outer size")
local mw,mh=wm:MaximizedSize(1100,900);assert(mw>=1100 and mh>=900,"maximize dropped the content minimum height")
Core.db.profile.windowMinWidth,Core.db.profile.windowMinHeight=savedMinWidth,savedMinHeight
local originalWorkspaceName=W.WorkspaceName;W.WorkspaceName=function()return "Whispers"end
function methods:SetJustifyH(value)self.justifyH=value end
assert(guild.hubActionButtons.Minimize and party.hubActionButtons.Minimize and W.hubActionButtons.Minimize)
if guild.minimized then guild:SetMinimized(false,true)end
guild.hub:Show();local width,height=guild.hub:GetWidth(),guild.hub:GetHeight()
local previousSubscribe=Core.Subscribe;local tabConfigChanged
Core.Subscribe=function(_,event,fn)assert(event==Constants.EVENTS.UPDATE_CONFIG);tabConfigChanged=fn end
wm:EnableRoomTabs()
layout(520)
wm:SetTabMinimized(guild,true)
Core.Subscribe=previousSubscribe
assert(tabConfigChanged,"minimized tabs did not subscribe to typography changes")
assert(guild.tabMinimized and guild.minimized and not guild.hub:IsShown())
assert(Core.db.char.guildChat.open and Core.db.char.guildChat.tabMinimized,"minimize was saved as close")
assert(guild.minimizedTab:IsVisible() and guild.minimizedTab:GetParent()==ui.dock.scrollFrame.child)
local targets,oldPulse={},wm.PulseUnreadText
function wm:PulseUnreadText(label) targets[#targets+1]=label end
G.unread=7;G.onlineCount=12;G:UpdateUnread()
assert(#targets==0)
G:OnGuildMessage("Guildie","Other")
assert(#targets==1 and targets[1]==guild.minimizedTab.badge,"guild arrival missed the visible tab")
assert(guild.minimizedTab.badge:GetText()=="8" and guild.minimizedTab:GetText()=="Guild")
local guildPulse=checkPulse(guild.minimizedTab.badge,guild.minimizedTab:GetFontString())
local function checkRoomWidth(button)
 local marked=Core.db.profile.chatTitleIcons~=false
   and (not button.launcher or button.roomID=="party" or button.roomID=="guild" or button.roomID=="trade")
 local mark=button.roomMark
 if marked then
  assert(mark and mark:IsShown() and mark:GetWidth()==wm:TitleIconSize(),"visible minimized room lost its symbol")
  assert(mark.roomGlyph==wm:RoomGlyph(button.roomID,button.controller),"incorrect minimized room symbol")
 else
  assert(not mark or not mark:IsShown(),"text-only tab displayed a symbol")
 end
 local advance=marked and wm:TitleIconSize()+wm:HeaderIconGap(false) or 0
 local pad=button.layoutPad
 local label=button:GetFontString()
 assert(pad>=4 and pad<=wm.MINIMIZED_TAB_PADDING)
 local tightened=2*(wm.MINIMIZED_TAB_PADDING-pad)
 assert(button:GetWidth()==button.naturalWidth+advance-tightened and button:GetWidth()>=44,
   "room width must contain exactly one label, badge and optional mark")
 if marked then assert(mark.points.LEFT.x==pad,"room icon inset must track its label") end
 assert(label.points.LEFT.x==pad+advance and label:GetWidth()==button:GetWidth()-2*pad-button.reserve-advance
   and label:GetWidth()>=button.textWidth,"room label retained a stale width")
 assert(not button.selectionLine or not button.selectionLine:IsShown(),"background room appeared selected")
end
local function checkTitle(button)
 local font="SunderWindowTitleFont"
 assert(button.normalFont==font and button.highlightFont==font and button.disabledFont==font,"native state can replace room typography")
 assert(button.pushedX==0 and button.pushedY==0,"press shifted room text")
 local width,size=button:GetWidth(),select(2,button:GetFontString():GetFont())
 checkRoomWidth(button)
 local prior,hints=GameTooltip.AddLine,{}
 function GameTooltip:AddLine(line) hints[line]=true end
 for i=1,3 do
  button:GetScript("OnEnter")(button)
  if button==guild.minimizedTab then checkPulse(button.badge,button:GetFontString()) end
  assert(button:GetWidth()==width and select(2,button:GetFontString():GetFont())==size)
  button:GetScript("OnMouseDown")(button,"LeftButton")
  checkRoomWidth(button)
  assert(button:GetWidth()==width and select(2,button:GetFontString():GetFont())==size)
  button:GetScript("OnMouseUp")(button,"LeftButton")
  button:GetScript("OnLeave")(button)
  assert(button:GetWidth()==width and select(2,button:GetFontString():GetFont())==size)
 end
 GameTooltip.AddLine=prior
 return hints
end
local savedHints=Core.db.profile.chatTabTooltips
Core.db.profile.chatTabTooltips=false
assert(checkTitle(guild.minimizedTab)[G:GuildCountText()] and G:GuildCountText():find("^12 Online · %d+ Offline$"),"Guild tooltip lost presence totals")
do
 local button=guild.minimizedTab
 local prior,hints,online=GameTooltip.AddLine,{},G.onlineCount
 function GameTooltip:AddLine(line)hints[line]=true end
 button:GetScript("OnEnter")(button)
 assert(hints[G:GuildCountText()] and hints["8 unread messages"])
 hints={}
 G.onlineCount=online-1
 wm:RefreshMinimizedTabs()
 assert(hints[G:GuildCountText()],"stationary Guild tab has old presence")
 hints={}
 wm:RefreshMinimizedTabs()
 assert(not next(hints),"unchanged tab redrew hover content")
 G.onlineCount=online
 button:GetScript("OnLeave")(button)
 GameTooltip.AddLine=prior
end
Core.db.profile.chatTabTooltips=savedHints
assert(guild.minimizedTab:GetFontString().points.RIGHT.x==-(guild.minimizedTab.badge:GetWidth()+wm.MINIMIZED_TAB_PADDING*2),"tab label overlaps its unread badge")
guild.hub:Show();assert(not guild.hub:IsShown(),"automatic presentation escaped the minimized tab")
local priorPoint=guild.minimizedTab.SetPoint
guild.minimizedTab.SetPoint=function()error("unchanged tab was repositioned")end
wm:RefreshMinimizedTabs()
guild.minimizedTab.SetPoint=priorPoint
assert(guildPulse.plays==1 and guild.minimizedTab.badge.unreadPulse==guildPulse,"hover or refresh restarted unread")
wm:RemoveMinimizedTab(guild);G:RestoreWindow();assert(guild.tabMinimized and not guild.hub:IsShown(),"reload restore lost minimized tab state")
checkTitle(guild.minimizedTab)
clock=12.35 -- Party joins after Guild, across the shared cycle boundary.
local guildStarts=guildPulse.plays
wm:SetTabMinimized(party,true);Party.unread=2;Party:UpdateUnread()
assert(#targets==1,"restoring a minimized tab flashed it")
local wasGrouped=Party.grouped;Party.grouped=true
Party:OnGroupMessage("CHAT_MSG_PARTY","Other")
Party.grouped=wasGrouped
assert(#targets==2 and targets[2]==party.minimizedTab.badge,"party arrival missed the visible tab")
assert(party.minimizedTab.badge:GetText()=="3")
local partyPulse=checkPulse(party.minimizedTab.badge,party.minimizedTab:GetFontString())
assert(guildPulse.plays==guildStarts,"a second arrival restarted Guild")
checkPhase(guildPulse)
clock=15.9
checkPhase(partyPulse);checkPhase(guildPulse)
do
 local button=party.minimizedTab
 local prior,hints=GameTooltip.AddLine,{}
 function GameTooltip:AddLine(line)hints[line]=true end
 button:GetScript("OnEnter")(button)
 assert(hints["3 unread messages"])
 hints={}
 Party.unread=0;Party:UpdateUnread()
 assert(next(hints) and not hints["3 unread messages"],"read tab left unread hint under pointer")
 button:GetScript("OnLeave")(button)
 GameTooltip.AddLine=prior
end
assert(not partyPulse:IsPlaying() and guildPulse:IsPlaying(),"reading Party changed the wrong pulse")
assert(party.minimizedTab:GetFontString().justifyH=="LEFT" and not party.minimizedTab.badge:IsShown(),"empty badge or label detached from symbol")
checkRoomWidth(party.minimizedTab)
local savedIcons=Core.db.profile.chatTitleIcons
Core.db.profile.chatTitleIcons=false
wm:LayoutRoomTabs(ui.dock,nativeWidth,520,"frameWidth")
checkRoomWidth(guild.minimizedTab)
checkRoomWidth(party.minimizedTab)
assert(party.minimizedTab:GetFontString().justifyH=="CENTER","icons off left an uncentered quiet room label")
Core.db.profile.chatTitleIcons=savedIcons
wm:LayoutRoomTabs(ui.dock,nativeWidth,520,"frameWidth")
checkRoomWidth(party.minimizedTab)
assert(party.minimizedTab:GetFontString().points.RIGHT.x==-wm.MINIMIZED_TAB_PADDING,"zero unread reserved badge space")
Party.unread=3;Party:UpdateUnread();assert(party.minimizedTab:GetFontString().justifyH=="LEFT")
assert(Party:FilterMessage(ChatFrame1,"CHAT_MSG_PARTY")==not not Party.grouped,"tab minimization changed duplicate suppression")
local oldSelected=W.selected;W.selected=nil
wm:SetTabMinimized(W,true)
assert(W.tabMinimized and not W.hub:IsShown() and wm:MinimizedToastAnchor(W)==ui.container)
assert((not W.minimizedTab or not W.minimizedTab:IsShown())
 and (not wm.roomLaunchers.whispers or not wm.roomLaunchers.whispers:IsShown()),"empty Whispers occupied the header")
local peer=conversation("ChatFrameTabPeer","Rowan-Realm")
W:Place(peer,"hub",false)
assert(W.minimizedTab and W.minimizedTab:IsVisible(),"first conversation did not reveal minimized Whispers")
W:PulseHeaderUnread()
assert(#targets==3 and targets[3]==W.minimizedTab.badge,"whispers arrival missed the visible tab")
wm.PulseUnreadText=oldPulse
assert(Core.db.char.messageWindowStates.messages.tabMinimized,"Whispers did not persist its tab state")
W:BeginMessageWindowRestore();wm:RemoveMinimizedTab(W);W:RestoreMessageWindows()
assert(W.tabMinimized and not W.hub:IsShown(),"Whispers reload restore expanded the tab")
W:StartMessageSimulation();W:StopPreview();assert(W.tabMinimized and not W.hub:IsShown(),"simulation lost real minimized tab state")
W:EnsureMinimizedWhisperTray();W:UpdateMinimizedWhispers()
assert(W.minimizedWhisperTray.anchorWindow==ui.container,"toasters did not follow General")
local function assertTabBounds()
 local visible={}
 for _,host in ipairs({guild,W,party}) do
  local b=host.minimizedTab
  if b:IsShown() then
   checkRoomWidth(b)
   assert(b:GetParent()==ui.dock.scrollFrame.child and b.points.LEFT,"room detached from native tabs")
   table.insert(visible,b)
  end
 end
 table.sort(visible,function(a,b)return a.points.LEFT.x<b.points.LEFT.x end)
 local right=nativeWidth
 for i,b in ipairs(visible) do
  local point=b.points.LEFT
  assert(point.y==0 and b:GetHeight()<=ui.dock:GetHeight(),"room escaped the single title row")
  assert(point.x>=right+(i>1 and wm.MINIMIZED_TAB_GAP or 0),"room overlaps another dock tab")
  right=point.x+b:GetWidth()
  assert(b:GetWidth()>0 and right+wm.roomLead<=ui.dock:GetWidth(),"room exceeds usable dock width after the bubble")
 end
 return #visible
end
layout(440)
assert(assertTabBounds()==3 and not wm.roomShortcut.badge:IsShown())
assert(not W.minimizedTab.badge.unreadPulse or not W.minimizedTab.badge.unreadPulse:IsPlaying(),"quiet Whispers pulsed")
local fitWidth=nativeWidth+wm.roomLead+3*wm.MINIMIZED_TAB_GAP
local normalFit=fitWidth
for _,host in ipairs({guild,W,party}) do
 local tab=host.minimizedTab
 local wide=tab.naturalWidth+tab.markWidth
 normalFit=normalFit+wide
 fitWidth=fitWidth+wide-2*math.min(4,math.floor((wide-44)/2))
end
layout(normalFit-1)
assert(assertTabBounds()==3 and not wm.roomShortcut.badge:IsShown(),"one pixel should come from padding first")
layout(fitWidth-1)
assert(assertTabBounds()==2 and guild.minimizedTab:IsShown() and W.minimizedTab:IsShown()
 and not party.minimizedTab:IsShown() and wm.roomShortcut.badge:GetText()==tostring(Party.unread),
 "partial fit must retain the first two complete tabs and count only hidden Party messages")
layout(fitWidth)
assert(assertTabBounds()==3 and not wm.roomShortcut.badge:IsShown(),"exact fit omitted a complete room")
assert(party.minimizedTab.layoutPad==4,"expected the tightest legible inset")
layout(normalFit)
local normalWidth=party.minimizedTab:GetWidth()
layout(900)
assert(party.minimizedTab:GetWidth()==normalWidth and party.minimizedTab.layoutPad==8,"tab stretched to fill unused General space")
local foundPartial=false
for width=200,440,10 do
 layout(width)
 local count=assertTabBounds()
 assert((count==3)==(width>=fitWidth),"row failed to fit whole tabs with symbols")
 if count==1 then
  foundPartial=true
  local hidden=guild.minimizedTab:IsShown() and Party.unread or G.unread
  assert(wm.roomShortcut.badge:IsVisible() and wm.roomShortcut.badge:GetText()==tostring(hidden),"visible unread counted twice")
 end
 assert(guild.minimizedTab:IsShown()==(count>=1) and W.minimizedTab:IsShown()==(count>=2)
   and party.minimizedTab:IsShown()==(count==3),"unread tabs changed the visible order")
end
assert(foundPartial,"resizing skipped intermediate room layouts")
layout(150)
local shortcut=wm.roomShortcut
assert(assertTabBounds()==0 and shortcut:IsVisible() and shortcut.badge:IsVisible(),"narrow dock lost overflow access")
assert(shortcut.badge:GetText()=="11" and shortcut.badge.textColor[2]==.82,"overflow must total unread in gold")
local overflowPulse=checkPulse(shortcut.badge)
assert(not guildPulse:IsPlaying() and not partyPulse:IsPlaying(),"hidden rooms kept pulsing behind overflow")
guild.minimizedTab:GetScript("OnClick")(guild.minimizedTab,"LeftButton")
assert(guild.tabMinimized and not guild.hub:IsShown(),"hidden tab intercepted click")
wm.PulseUnreadText=function(_,label) targets[#targets+1]=label end
G:OnGuildMessage("Guildie","Other")
assert(#targets==4 and targets[4]==shortcut.badge and shortcut.badge:GetText()=="12","arrival missed the overflow badge")
do
 local g,p=G.unread,Party.unread
 G.unread,Party.unread=4,0;wm:RefreshMinimizedTabs()
 local prior=shortcut.badge.unreadIdentity
 local pulse=checkPulse(shortcut.badge)
 local plays=pulse.plays
 wm:RefreshMinimizedTabs()
 assert(pulse:IsPlaying() and pulse.plays==plays,"an unchanged count interrupted its pulse")
 G.unread,Party.unread=0,4;wm:RefreshMinimizedTabs()
 assert(pulse.plays==plays+1 and pulse:IsPlaying() and prior~=shortcut.badge.unreadIdentity and shortcut.badge:GetText()=="4",
   "the previous room's pulse followed a different owner with the same unread total")
 G.unread,Party.unread=g,p;wm:RefreshMinimizedTabs()
end
G.unread=999;G:UpdateUnread();assert(shortcut.badge:GetText()=="99+")
clock=17.36
layout(440)
assert(assertTabBounds()==3 and guild.minimizedTab.badge:GetText()=="99+" and not shortcut.badge:IsShown())
assert(not overflowPulse:IsPlaying() and guildPulse:IsPlaying() and partyPulse:IsPlaying(),"restored tabs failed to resume")
assert(#targets==4,"reflow pulsed unread")
wm.PulseUnreadText=oldPulse
checkPhase(guildPulse);checkPhase(partyPulse)
GetTime=realClock
methods.CreateAnimationGroup,Core.db.profile.chatMotion=oldAnimation,oldMotion
local oldMeasure=methods.GetUnboundedStringWidth
function methods:GetUnboundedStringWidth()return self:GetStringWidth()*3 end
tabConfigChanged("font")
assert(assertTabBounds()<3,"larger font metrics did not reflow")
methods.GetUnboundedStringWidth=oldMeasure
tabConfigChanged("font")
local oldName=W.WorkspaceName;W.WorkspaceName=function()return string.rep("Long name ",20)end
wm:RefreshMinimizedTabs()
assert(assertTabBounds()==1 and guild.minimizedTab:IsShown() and not W.minimizedTab:IsShown()
 and not party.minimizedTab:IsShown() and shortcut.badge:GetText()==tostring(Party.unread),
 "a long name wrapped or a later unread room skipped over it")
W.WorkspaceName=oldName
layout(520)
assert(assertTabBounds()==3 and W.minimizedTab:IsShown(),"room did not return after rename")
local oldCombat=InCombatLockdown;InCombatLockdown=function()return true end
wm:SetTabMinimized(guild,false);assert(guild.tabMinimized and wm.pendingTabStates[guild]==false)
InCombatLockdown=oldCombat;wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents)
assert(not guild.tabMinimized and guild.hub:IsShown() and not guild.minimized)
assert(guild.hub:GetWidth()==width and guild.hub:GetHeight()==height,"restore lost full-size geometry")
assert(G.unread==0 and not guild.minimizedTab:IsShown())
wm:SetTabMinimized(W,false);W.selected=oldSelected
assert(W.minimizedWhisperTray.anchorWindow==W.hub,"restored toasters retained the General anchor")
local originalClaim=ui.SelectMessageInput
local claimed=false
ui.SelectMessageInput=function()claimed=true end
Party.waitingForRoster=true
Party:Open(false,true)
assert(Party.pendingOpen and party.tabMinimized)
Party.waitingForRoster=false
Party:ResumeOpen()
assert(party.hub:IsShown() and not party.tabMinimized and not party.minimized and not claimed)
ui.SelectMessageInput=originalClaim
Party:CloseRoom();assert(not party.tabMinimized and not party.minimizedTab:IsShown())
assert(not wm.roomShortcut:GetScript("OnUpdate") and not wm.roomLaunchers.party:GetScript("OnUpdate"))
checkTitle(wm.roomLaunchers.party)
do
 local grouped=Party.grouped
 Party.grouped=false;layout(520)
 local b=wm.roomLaunchers.party
 local label=b:GetFontString()
 local r,g,blue=unpack(label.textColor)
 local idle=r*label:GetAlpha()
 assert(math.max(r,g,blue)-math.min(r,g,blue)<.1 and idle<.42,"solo shortcut needs a subdued neutral label")
 b:GetScript("OnEnter")(b)
 assert(label.textColor[1]*label:GetAlpha()>idle,"closed shortcut gave no hover feedback")
 b:GetScript("OnMouseDown")(b,"LeftButton")
 layout(150)
 assert(not b:IsShown() and not b.hovered and not b.pressed,"hidden shortcut retained pointer state")
 layout(520)
 assert(b:IsVisible() and label.textColor[1]*label:GetAlpha()==idle,"reused shortcut retained hover styling")
 checkRoomWidth(b)
 local icons=Core.db.profile.chatTitleIcons
 Core.db.profile.chatTitleIcons=false;layout(520)
 checkRoomWidth(b)
 Core.db.profile.chatTitleIcons=icons
 Party.grouped=true;layout(520)
 local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
 assert(b:IsVisible() and label:GetAlpha()==1 and label.textColor[1]==(accent and accent.r or 1),
   "closed Party should regain the live theme on join")
 Party.grouped=grouped;layout(520)
end
W.WorkspaceName=function()return "Chat" end
wm:SetTabMinimized(W,true)
local foundQuiet=false
for width=210,380,10 do
 layout(width)
 if W.minimizedTab:IsShown() and not wm.roomLaunchers.party:IsShown() then foundQuiet=true end
 assert(W.minimizedTab:IsShown() or not wm.roomLaunchers.party:IsShown(),"closed Party displaced minimized Whispers")
end
assert(foundQuiet,"no layout favored minimized Whispers over the closed shortcut")
layout(520)
wm:SetTabMinimized(W,false)
assert(wm.roomLaunchers.party:IsShown() and wm.roomLaunchers.party:GetScript("OnClick"),"closed Party needs an idle clickable launcher")
local extra=W:CreateWorkspace("Tab cleanup")
wm:SetTabMinimized(extra,true)
assert(not extra.minimizedTab or not extra.minimizedTab:IsShown(),"empty group kept a minimized tab")
W:MoveToWorkspace(peer,extra.hostId)
assert(extra.minimizedTab and extra.minimizedTab:IsVisible(),"populated group did not gain a minimized tab")
wm:LeaveRoomTab()
assert(not wm.activeRoomTab and not extra.inMain and extra.minimizedTab:IsVisible(),"leaving the populated group hid its tab")
layout(520)
checkRoomWidth(extra.minimizedTab)
W:RemoveWorkspace(extra.hostId)
assert(not extra.tabMinimized and not extra.minimizedTab:IsShown() and not wm.minimizedHosts[extra],"deleted workspace retained a ghost tab")
assert(W:HubFor(peer)==W,"removed group lost its conversation")
W:OnWindowClosed(peer)
W.WorkspaceName=originalWorkspaceName
""")
print("Minimized tabs passed: shared actions, remembered state, hover typography, Guild tooltip, General toast anchor, single-row bounds, priority, overflow pulse, long names, combat deferral, exact restoration and cleanup.")

lua.execute("""
local wm,guild=Core.Components.WindowManager,Core:GetModule("GuildChat").room
local pointer=mouseDown
Party:Open(false,true)
local room=Party.room
local original={}
for _,owner in ipairs({room,guild}) do
 original[owner]={owner.hub:GetWidth(),owner.hub:GetHeight(),owner.hub:GetPoint(1)}
end
assert(wm:JoinWindows(room,guild))
local settings=guild:HubSettings()
local lock=settings.movementLocked
settings.movementLocked=true
local bar=room.hubChrome
local function begin()
 mouseDown=true
 bar:GetScript("OnDragStart")(bar,"LeftButton")
end
begin()
assert(not room.hubMoving and not room.hub.moving,"blank header moved a group with a locked background member")
settings.movementLocked=false
begin()
assert(room.hubMoving and room.hub.moving)
local saved=room.tabGroup.rect
local point,_,_,x,y=room.hub:GetPoint(1)
room.hub:ClearAllPoints();room.hub:SetPoint("TOPLEFT",UIParent,"TOPLEFT",240,-120)
settings.movementLocked=true
room.hubMoveDriver:GetScript("OnUpdate")()
local after,_,_,ax,ay=room.hub:GetPoint(1)
assert(not room.hubMoving and not room.hub.moving and room.tabGroup.rect==saved)
assert(point==after and x==ax and y==ay,"lock did not restore the original group position")
settings.movementLocked=false
begin()
local oldProfile=Core.db.profile
Core.db.profile=clone(oldProfile)
bar:GetScript("OnDragStop")(bar,"LeftButton")
Core.db.profile=oldProfile
assert(not room.hubMoving and room.tabGroup.rect==saved,"a stale press saved geometry into the new profile")
settings.movementLocked=lock
mouseDown=pointer
assert(wm:SeparateTab(room,300,400))
for owner,rect in pairs(original) do
 owner.hub:SetSize(rect[1],rect[2])
 owner.hub:ClearAllPoints();owner.hub:SetPoint(unpack(rect,3))
 owner:SaveHubGeometry();owner:LayoutHub()
end
Party:CloseRoom()
""")

from work.window_group_cases import verify_window_groups
verify_window_groups(lua)

from work.room_access_cases import verify_room_access
verify_room_access(lua)

lua.execute("""
local cfg,wm=Core.db.profile.partyChat,Core.Components.WindowManager
local ui=Core:GetModule("UIManager")
ui.container=ChatFrame1
local h,frame=Party.room,Party.frame
local function event(name,...)Party.events:GetScript("OnEvent")(Party.events,name,...)end
local onProfileUpdate
local function startup(active,open,minimized,tabbed,recover)
 Party:CloseRoom();drain()
 Party.groupInitialized=nil;Party.grouped=nil;Party.frame=nil;Party.sessionKey=nil
 partyActive=active;partyRaid=false
 Core.db.char.partyChat={open=open,minimized=minimized,tabMinimized=tabbed,fingerprint="other",lastSessionKey="prior"}
 if not recover then Core.db.char.partyChat.frameID=4 end
 frame:Show()
 GetChatWindowMessages=function(id)if id==4 then return "PARTY" end end
 cfg.autoOpen=true;cfg.autoOpenPolicyVersion=nil;cfg.autoOpenConfigured=nil
 local subscribe=Core.Subscribe
 function Core:Subscribe(key,fn,...)
   if key==Constants.EVENTS.UPDATE_CONFIG then onProfileUpdate=fn end
   return subscribe(self,key,fn,...)
 end
 Party:OnEnable()
 Core.Subscribe=subscribe
 event("GROUP_JOINED");event("PLAYER_ENTERING_WORLD",false,true)
end
startup(false,true,true,true,true);drain()
assert(Party.frame==frame and not h.hub:IsShown() and not h.tabMinimized,"solo reload surfaced recovered Party slot")
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
assert(h.tabMinimized and not h.hub:IsShown(),"late startup roster lost saved tab")
partyActive=false;event("GROUP_LEFT");drain()
partyActive=true;event("GROUP_JOINED");drain()
assert(h.tabMinimized and not h.hub:IsShown(),"real join expanded existing tab")
startup(true,false,false,false,true);drain()
assert(Party.frame==frame and not h.hub:IsShown(),"grouped reload reopened closed recovered slot")
startup(true,true,true,false);drain()
assert(h.hub:IsShown() and h.minimized and not h.tabMinimized,"grouped reload lost collapse")
startup(true,true,false,false);drain()
assert(h.hub:IsShown() and not h.minimized,"grouped reload lost floating room")
cfg.enabled=false;onProfileUpdate("font");drain()
assert(not h.hub:IsShown() and not h.tabMinimized,"Party remained visible on a disabled profile")
cfg.enabled=true;onProfileUpdate("font");drain()
assert(not h.hub:IsShown() and not h.tabMinimized,"profile change counted as a group join")
startup(false,true,false,false);Party:Open();drain()
assert(h.hub:IsShown(),"solo startup hid an explicit early Open")
startup(false,false,false,false);drain()
local editor=ui:GetChatWindow(frame).editBox
editor:SetText("Previous draft")
partyActive=true;combat=true;event("GROUP_JOINED");drain()
assert(editor:GetText()=="Previous draft","join cleared the old draft during combat")
assert(Party.pendingOpen and not h.hub:IsShown(),"join in combat mutated room")
combat=false;event("PLAYER_REGEN_ENABLED");drain()
assert(h.hub:IsShown() and not h.minimized and editor:GetText()=="","join did not open cleanly after combat")
local saved=clone(Core.db.char.partyChat)
startup(false,true,false,false)
Core.db.char.partyChat=saved
editor:SetText("Same group draft")
drain();event("GROUP_ROSTER_UPDATE");drain()
assert(not h.hub:IsShown() and saved.fingerprint,"temporary solo reading lost group identity")
local count,subcount=GetNumGroupMembers,GetNumSubgroupMembers
local expected=saved.fingerprint
partyActive=true
for _,n in ipairs({0,1})do
 GetNumGroupMembers=function()return n end;GetNumSubgroupMembers=function()return 0 end
 event("GROUP_ROSTER_UPDATE");drain()
 assert(Party.waitingForRoster and saved.fingerprint==expected and editor:GetText()=="Same group draft","incomplete startup count erased saved identity")
end
GetNumGroupMembers,GetNumSubgroupMembers=count,subcount
local guid=units.party2.guid;units.party2.guid=nil;event("GROUP_ROSTER_UPDATE");drain()
assert(Party.waitingForRoster and saved.fingerprint==expected,"missing GUID replaced saved identity with a name")
units.party2.guid=guid
local missing=units.party2;units.party2=nil
event("GROUP_ROSTER_UPDATE");drain()
assert(Party.waitingForRoster and not h.hub:IsShown(),"partial roster opened the saved room")
local beforeWait=now;now=now+30
units.party2=missing;event("GROUP_ROSTER_UPDATE");drain()
assert(h.hub:IsShown() and editor:GetText()=="Same group draft" and Party.sessionKey==saved.lastSessionKey,"same group lost its draft across startup")
now=beforeWait
-- Replaying an existing group after transient solo must not undo Close.
local signature=saved.fingerprint
startup(true,false,false,false)
Core.db.char.partyChat.fingerprint=signature;Party:RefreshRoster()
editor:SetText("Observed group")
partyActive=false;drain()
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
assert(not h.hub:IsShown() and editor:GetText()=="Observed group","transient solo observation discarded the first roster")
startup(false,false,false,false)
Core.db.char.partyChat.fingerprint=signature;drain()
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
event("GROUP_JOINED");drain()
assert(not h.hub:IsShown(),"late join replay overrode a closed room")
startup(false,false,false,false)
Core.db.char.partyChat.fingerprint=signature;drain()
editor:SetText("Same group")
partyActive=true;event("GROUP_JOINED");event("GROUP_ROSTER_UPDATE");drain()
assert(not h.hub:IsShown() and editor:GetText()=="Same group","join replay before the first roster overrode a closed room")
-- A previously open solo room has no saved group to restore. Joining
-- after the startup pass must honor the opening preference immediately.
for _,automatic in ipairs({false,true})do
 for _,first in ipairs({"roster","join"})do
  startup(false,not automatic,false,false)
  cfg.autoOpen=automatic;Core.db.char.partyChat.fingerprint=nil;drain()
  partyActive=true
  event(first=="roster" and "GROUP_ROSTER_UPDATE" or "GROUP_JOINED");drain()
  assert(not not h.hub:IsShown()==automatic,"early "..first.." bypassed the opening preference after solo startup")
  if automatic then Party:CloseRoom() end
  event(first=="roster" and "GROUP_JOINED" or "GROUP_ROSTER_UPDATE");drain()
  assert(not h.hub:IsShown(),"delayed event reopened a settled room")
 end
end
-- The last explicit choice wins even if the join arrives in a later batch.
startup(false,false,false,false);drain()
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
Party:Open();Party:CloseRoom();event("GROUP_JOINED");drain()
assert(not h.hub:IsShown(),"late join undid explicit Close during startup")
startup(false,true,false,false);drain()
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
assert(h.hub:IsShown(),"late first roster did not restore the open room")
Party:CloseRoom();event("GROUP_FORMED");drain()
assert(not h.hub:IsShown(),"late formation undid Close of the restored room")
-- A real group change long after solo login is governed by the join
-- preference, even if the roster lands before its event.
startup(false,true,false,false);cfg.autoOpen=false;drain()
local oldNow=now;now=now+120
partyActive=true;event("GROUP_ROSTER_UPDATE");drain();event("GROUP_JOINED");drain()
assert(not h.hub:IsShown(),"old startup state bypassed manual-only after a long solo session")
now=oldNow
-- Some transitions provide only GROUP_ROSTER_UPDATE. A settled solo to
-- group change should open once. A later event must not undo Close.
startup(false,false,false,false);drain()
now=now+120
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
assert(h.hub:IsShown(),"settled solo to group roster change failed to open")
Party:CloseRoom();editor:SetText("Current group")
event("GROUP_ROSTER_UPDATE");event("GROUP_JOINED");drain()
assert(not h.hub:IsShown() and editor:GetText()=="Current group","delayed join undid Close or erased the draft")
now=oldNow
startup(false,false,false,false)
event("PLAYER_ENTERING_WORLD",true,false);event("GROUP_JOINED");partyActive=true;drain()
assert(not h.hub:IsShown(),"startup join replay after entering world overrode a closed state")
for _,join in ipairs({"GROUP_FORMED","GROUP_JOINED"})do
 for _,late in ipairs({true,false})do
  startup(false,false,false,false);drain()
  partyActive=true
  if late then event("GROUP_ROSTER_UPDATE");drain();editor:SetText("Current draft")end
  event(join,1,"NewGroup");drain()
  assert(h.hub:IsShown(),join.." failed to open after solo startup")
  if late then assert(editor:GetText()=="Current draft","late join erased current draft")end
  Party:CloseRoom();editor:SetText("Current draft")
  local key=Party.sessionKey
  event("GROUP_JOINED",1,"NewGroup");event("GROUP_FORMED",1,"NewGroup");drain()
  assert(not h.hub:IsShown() and Party.sessionKey==key and editor:GetText()=="Current draft","duplicate join reopened or cleared current room")
 end
end
startup(false,false,false,false);drain()
combat=true;partyActive=true;editor:SetText("Old text");event("GROUP_JOINED");drain()
editor:SetText("New text");combat=false;event("PLAYER_REGEN_ENABLED");drain()
assert(editor:GetText()=="New text","deferred cleanup deleted current draft")
-- The first available group receiver can be voice-only. Only its real
-- editor may contain the previous group's draft.
do
 local w=ui:GetChatWindow(frame)
 local voice={disableActivate=true}
 function voice:GetText() error("read disabled voice text") end
 function voice:SetText() error("changed disabled voice text") end
 for _,joinInCombat in ipairs({false,true}) do
  startup(false,false,false,false);drain()
  w.editBox,w.replyEditBox=voice,editor
  assert(ui:GetLayoutEditBox(w)==editor)
  combat=joinInCombat;partyActive=true;editor:SetText("Loaned group draft")
  event("GROUP_JOINED");drain()
  if combat then
   assert(editor:GetText()=="Loaned group draft")
   combat=false;event("PLAYER_REGEN_ENABLED");drain()
  end
  assert(editor:GetText()=="","loaned field retained previous group text")
  w.editBox,w.replyEditBox=editor,nil
 end
end
startup(false,false,false,false);drain()
combat=true;partyActive=true;event("GROUP_JOINED");drain()
partyActive=false;combat=false;event("GROUP_LEFT");event("PLAYER_REGEN_ENABLED");drain()
assert(not Party.pendingOpen and not Party.grouped and not h.hub:IsShown(),"stale combat request opened after leaving")
startup(true,true,false,false);drain()
partyActive=false;event("GROUP_LEFT");drain()
combat=true;partyActive=true;event("GROUP_JOINED");drain()
Party:CloseRoom();combat=false;event("PLAYER_REGEN_ENABLED");drain()
assert(not h.hub:IsShown(),"deferred join reopened a room closed during combat")
-- A restore that could not touch a protected slot at login may still bind
-- the slot. Its old visibility cannot authorize a different group.
for _,initiallyGrouped in ipairs({true,false}) do
 startup(initiallyGrouped,true,false,false)
 if not initiallyGrouped then Core.db.char.partyChat.fingerprint=nil end
 combat=true;cfg.autoOpen=false;drain()
 if initiallyGrouped then partyActive=false;event("GROUP_LEFT");drain() end
 partyActive=true;event("GROUP_ROSTER_UPDATE");drain();event("GROUP_JOINED");drain()
 combat=false;event("PLAYER_REGEN_ENABLED");drain()
 assert(Party.frame==frame and not h.hub:IsShown(),"combat transferred a saved Open to a new group in manual-only mode")
 Party:RestoreWindow()
 assert(not h.hub:IsShown(),"next grouped reload resurrected a deferred Open")
end
startup(false,true,false,false);cfg.autoOpen=false;drain()
partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
assert(not h.hub:IsShown(),"another group's late roster bypassed manual-only")
event("GROUP_JOINED");drain()
assert(not h.hub:IsShown(),"another group's late join bypassed manual-only")
Party:RestoreWindow()
assert(not h.hub:IsShown(),"next grouped reload inherited another group's Open")
startup(true,false,false,false)
local oldName,oldNative=nativeNames[4],ChatFrame4
nativeNames[4]=nil;ChatFrame4=nil;drain()
assert(not Party.frame and not h.hub:IsShown())
Party:OnGroupMessage("CHAT_MSG_PARTY","TankGUID")
assert((Party.unread or 0)==0 and not wm:CycleUnreadRooms() and not Party.frame,"counted a message received only in General")
nativeNames[4],ChatFrame4=oldName,oldNative
startup(true,true,false,false)
local opens=partyOpens
nativeNames[4]=nil;ChatFrame4=nil
cfg.autoOpen=false;drain()
assert(partyOpens==opens+1 and h.hub:IsShown(),"saved grouped room missing its slot was not restored")
-- Close retires the receiver from General but preserves where the next group belongs.
local function nextGroup(defer)
 partyActive=false;event("GROUP_LEFT");drain()
 combat=defer;partyActive=true;event("GROUP_JOINED");drain()
 if defer then
  assert(Party.pendingOpen and not h.tabMinimized and not h.hub:IsShown())
  combat=false;event("PLAYER_REGEN_ENABLED");drain()
 end
end
cfg.autoOpen=true
assert(wm:SelectRoomTab(h,true) and h.inMain)
Party:CloseRoom()
event("GROUP_ROSTER_UPDATE");event("GROUP_JOINED");drain()
Party:RestoreWindow()
assert(not h.inMain and not h.tabMinimized and not wm.minimizedHosts[h] and not h.hub:IsShown())
assert(not Core.db.char.partyChat.open and not Party:FilterMessage(ChatFrame1,"CHAT_MSG_PARTY"))
local selected,slots=SELECTED_CHAT_FRAME,partyOpens
nextGroup(true)
assert(h.tabMinimized and not h.inMain and not h.hub:IsShown() and wm.minimizedHosts[h],"next group lost the closed General tab")
assert(Party:FilterMessage(ChatFrame1,"CHAT_MSG_PARTY") and SELECTED_CHAT_FRAME==selected and partyOpens==slots)
Party:CloseRoom()
-- A new complete roster can arrive before the GROUP_LEFT delay expires.
local function coalescedJoin()
 partyActive=false;event("GROUP_LEFT")
 partyActive=true;event("GROUP_ROSTER_UPDATE");drain()
end
coalescedJoin()
assert(h.tabMinimized and not h.inMain and not h.hub:IsShown(),"a quick roster-only join missed the previous tab")
Party:CloseRoom();event("GROUP_JOINED");drain()
assert(not h.tabMinimized and not h.hub:IsShown(),"a late join undid the new group's Close")
cfg.autoOpen=false;coalescedJoin()
assert(not h.tabMinimized and not h.hub:IsShown(),"a quick rejoin ignored manual-only")
nextGroup(false)
assert(not h.tabMinimized and not h.hub:IsShown(),"manual-only joined a closed tab")
cfg.autoOpen=true;nextGroup(false)
assert(h.tabMinimized and wm:SelectRoomTab(h,true))
wm:PopOutRoomTab(h)
h:SetMinimized(true,true);Party:CloseRoom();nextGroup(false)
assert(h.hub:IsShown() and h.minimized and not h.tabMinimized,"a prior tab overrode the collapsed floating room")
wm:SetTabMinimized(h,true)
do
 local source=Party.frame
 source.history={}
 for i=1,24 do source.history[i]={text="previous "..i,typeID=50} end
 Party:SaveHistory()
 source:Clear();Party.restoredFrame=nil;Party:RestoreHistory()
 assert(Party.restoringHistory)
 cfg.enabled=false;drain()
 Party:OnWindowClosed(source)
 assert(not Party.restoringHistory and not Party.restoredFrame,"closed native slot kept a paused group history")
 cfg.enabled=true
end
assert(not Party.frame and not h.tabMinimized and not wm.minimizedHosts[h])
nextGroup(false)
assert(Party.frame and h.tabMinimized and not h.hub:IsShown() and partyOpens==slots+1,"replacement slot lost the last tab placement")
-- Observe the group state at refresh time. A new session resets unread
-- before assigning the roster, so that initial refresh still sees solo.
Party:CloseRoom();cfg.autoOpen=false
local refresh,lastGroup=wm.RefreshMinimizedTabs,nil
function wm:RefreshMinimizedTabs(...)
 lastGroup=Party.grouped
 return refresh(self,...)
end
partyActive=false;Party:RefreshRoster()
assert(lastGroup==false,"solo transition did not refresh the Party shortcut")
partyActive=true;Party:RefreshRoster()
assert(lastGroup==true,"manual-only join left the Party shortcut inactive")
lastGroup=nil;Party:RefreshRoster()
assert(lastGroup==nil,"unchanged roster refreshed the Party shortcut")
wm.RefreshMinimizedTabs=refresh
-- A deferred first restore has not allocated a room to hide yet.
Party.room=nil;Core.db.char.partyChat.open=true;Party.pendingRestore=true
Party:CloseRoom();Party.room=h;Party:RestoreWindow()
assert(not h.tabMinimized and not h.hub:IsShown(),"deferred startup restored a closed room")
""")
print("Party startup passed: solo and grouped restore, join and creation ordering, partial rosters, combat and draft preservation.")

from work.practice_tray_cases import verify_practice_tray
verify_practice_tray(lua)
