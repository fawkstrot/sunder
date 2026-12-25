"""Startup with a native chat cache that completes after Guild's login timer."""
from work.guild_fixture import create_guild, root


def check_guild_recall(case):
    lua = create_guild(open_room=False)
    lua.execute((root / "Whitelist.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
    lua.execute("""
local case=...
WOW_PROJECT_CAMELOT,WOW_PROJECT_ID=42,42
function IsInGuild()return true end
function GetRealmName()return "" end
GUILD_MOTD_TEMPLATE="Guild Message of the Day: %s"
local mixed=false
function GetChatWindowMessages(id)
  if id==3 and mixed then return "GUILD","SAY" end
  if id==3 then return "GUILD" end
end
local frame=FCF_OpenNewWindow("Guild Chat",true)
frame:RemoveAllMessageGroups();frame:RemoveAllChannels();frame:AddMessageGroup("GUILD")
FCF_UnDockFrame(frame)
Core.db.char.guildChat={open=true,frameID=3,tabMinimized=false,minimized=false}
local key="Test Guild@"
local lines={}
local total=case=="fresh_zone" and 200 or 20
for i=1,total do lines[i]={"Guild line "..i,1,1,1,typeID=40,receivedAt=1000+i} end
Core.db.char.guildRoomHistory={key=key,lines=lines}
local function fire(event,...)
  G.events:GetScript("OnEvent")(G.events,event,...)
end
G:OnEnable()
if case=="slow_zone" or case=="same_second" or case=="lost_logout" or case=="mixed_tail" then
  drain()
  local function arrive()
    frame.history[#frame.history+1]={text="same",typeID=40,serverTime=1300}
    G:OnNativeMessage(frame)
  end
  if case=="same_second" then arrive() end
  frame:Clear()
  if case=="mixed_tail" then
    mixed=true
    frame.history[1]={text="Unrelated SAY",typeID=1}
  end
  arrive()
  if case=="slow_zone" then drain() end
  if case=="lost_logout" then
    fire("PLAYER_LOGOUT")
  else
    fire("PLAYER_ENTERING_WORLD");fire("UPDATE_CHAT_WINDOWS");drain()
    G:SaveHistory(true)
  end
  local saved=Core.db.char.guildRoomHistory.lines
  local expected=mixed and 20 or case=="same_second" and 22 or 21
  assert(#saved==expected,case.." saved "..#saved.." instead of "..expected)
  for i=1,expected do
    local row=i>20 and "same" or "Guild line "..i
    assert(saved[i][1]==row,case.." lost saved message "..i)
    if not mixed and case~="lost_logout" then
      assert(frame.history[i] and frame.history[i].text==row,case.." wrong receiver order at "..i)
    end
  end
  return
end
if case=="first_wiped" or case=="two_wiped" or case=="live_mid" then
  if case=="live_mid" then
    G:RestoreWindow()
    assert(#frame.history==12)
  else
    Core.db.char.guildRoomHistory=nil
    drain()
  end
  local function arrive(body)
    frame.history[#frame.history+1]={text=body,typeID=40,serverTime=1300}
    G:OnNativeMessage(frame)
    fire("CHAT_MSG_GUILD",body,"Mira Spring")
  end
  arrive("first")
  if case=="two_wiped" then arrive("first") end
  frame:Clear()
  if case=="two_wiped" then arrive("last") end
  fire("PLAYER_ENTERING_WORLD");fire("UPDATE_CHAT_WINDOWS");drain()
  G:SaveHistory(true)
  local saved=Core.db.char.guildRoomHistory
  local offset=case=="live_mid" and 20 or 0
  local total=offset+(case=="two_wiped" and 3 or 1)
  assert(saved and #saved.lines==total and #frame.history==total,case.." lost an arrival before the delayed save")
  for i=1,total do
    local expected=i<=offset and "Guild line "..i or i==3 and "last" or "first"
    assert(saved.lines[i][1]==expected and frame.history[i].text==expected,case.." replaced line "..i)
  end
  return
end
if case=="mixed_wiped" or case=="gap_logout" or case=="mixed_logout" or case=="gap_resume" or case=="gap_close" then
  G:RestoreWindow()
  assert(G.restoringHistory and #frame.history==12)
  local function arrive(text)
    frame.history[#frame.history+1]={text=text,typeID=40,serverTime=1300}
    G:OnNativeMessage(frame)
  end
  if case~="mixed_wiped" then arrive("Verified before refresh") end
  local messages=GetChatWindowMessages
  if case=="mixed_wiped" or case=="mixed_logout" then
    mixed=true
    arrive("Unverified Guild")
    if case=="mixed_wiped" then frame:Clear() end
  else
    function GetChatWindowMessages()end
  end
  fire("UPDATE_CHAT_WINDOWS")
  if case=="gap_close" then
    G:OnWindowClosed(frame)
  elseif case=="gap_resume" then
    G:SaveHistory()
    GetChatWindowMessages=messages
    fire("UPDATE_CHAT_WINDOWS")
    drain()
  end
  fire("PLAYER_LOGOUT")
  callbacks.OnDatabaseShutdown()
  local saved=Core.db.char.guildRoomHistory.lines
  local expected=case=="mixed_wiped" and 20 or 21
  assert(#saved==expected,case.." wrong pending count "..#saved)
  for i=1,expected do
    assert(saved[i][1]==(i==21 and "Verified before refresh" or "Guild line "..i),case.." invalid line "..i)
  end
  return
end
if case=="notice_repeat_logout" then
  drain()
  frame:Clear()
  vars[3].clearFrameReceipts(frame)
  frame.history[1]={text=GUILD_MOTD_TEMPLATE:format("Welcome"),typeID=40}
  vars[3].trackReceipt(frame,frame.history[1].text,1020)
  frame.history[2]={text="Guild line 20",typeID=40,serverTime=1020}
  vars[3].trackReceipt(frame,"Guild line 20",1020)
  G:OnNativeMessage(frame)
  fire("PLAYER_LOGOUT")
  local saved=Core.db.char.guildRoomHistory.lines
  assert(#saved==21 and saved[20][1]=="Guild line 20" and saved[21][1]=="Guild line 20",
    "login notice swallowed a verified same-second repeat on logout")
  return
end
if case=="equal_mid" or case=="equal_text_mid" or case=="equal_receipt_mid" then
  G:RestoreWindow()
  assert(#frame.history==12)
  frame:Clear()
  vars[3].clearFrameReceipts(frame)
  local function body(i)
    if i==1 and case=="equal_text_mid" then return "Guild line 9" end
    if case=="equal_receipt_mid" then return "Guild line 20" end
    return "new "..i
  end
  local incoming=case=="equal_receipt_mid" and 1 or 12
  local receipt=case=="equal_receipt_mid" and 1020 or 1300
  for i=1,incoming do
    frame.history[i]={text=body(i),typeID=40,serverTime=receipt}
    vars[3].trackReceipt(frame,body(i),receipt)
    G:OnNativeMessage(frame)
  end
  fire("PLAYER_ENTERING_WORLD");fire("UPDATE_CHAT_WINDOWS");drain()
  G:SaveHistory(true)
  local saved=Core.db.char.guildRoomHistory.lines
  assert(#saved==20+incoming and #frame.history==20+incoming,case.." lost a replay chunk "..#saved.."/"..#frame.history)
  for i=1,20+incoming do
    local expected=i<=20 and "Guild line "..i or body(i-20)
    assert(saved[i][1]==expected and frame.history[i].text==expected,case.." reordered line "..i)
  end
  return
end
if case=="clear_mid" or case=="mixed_mid" or case=="fresh_zone" then
  G:RestoreWindow()
  assert(G.restoringHistory and #frame.history==12,"expected one Guild replay chunk")
  G:SaveHistory(true);G:SaveHistory(true)
  assert(#Core.db.char.guildRoomHistory.lines==total,"repeated partial saves changed recall length")
  if case=="fresh_zone" then drain() end
  frame:Clear()
  if case=="mixed_mid" then
    mixed=true
    frame.history[1]={text="Unrelated SAY",typeID=1}
  elseif case=="fresh_zone" then
    frame.history[1]={text="Fresh Guild line",typeID=40,serverTime=1300}
    G:OnNativeMessage(frame)
  end
  fire("PLAYER_ENTERING_WORLD");fire("UPDATE_CHAT_WINDOWS");drain()
  fire("UPDATE_FLOATING_CHAT_WINDOWS");drain()
  G:SaveHistory(true)
  local saved=Core.db.char.guildRoomHistory
  if mixed then
    assert(#frame.history==1 and frame.history[1].text=="Unrelated SAY","pending Guild replay wrote into a mixed slot")
  else
    local fresh=case=="fresh_zone" and 1 or 0
    local recalled=#frame.history-fresh
    assert(recalled>=total-fresh and recalled<=total,case.." lost or duplicated Guild lines after reset")
    for i=1,recalled do
      assert(frame.history[i].text=="Guild line "..(total-recalled+i),case.." reordered Guild replay")
    end
    if fresh==1 then assert(frame.history[#frame.history].text=="Fresh Guild line","lost new Guild message") end
  end
  assert(saved.key==key and #saved.lines==total,case.." truncated or exceeded bounded Guild recall")
  for i=1,total do
    local expected="Guild line "..i
    if case=="fresh_zone" then expected=i==total and "Fresh Guild line" or "Guild line "..(i+1) end
    assert(saved.lines[i][1]==expected,case.." lost or duplicated saved Guild line "..i)
  end
  return
end
if case=="logout" then
  G:RestoreWindow()
  assert(G.restoringHistory and #frame.history==12,"expected a partial Guild replay")
  frame.history[13]={text="Fresh during replay",typeID=40,serverTime=1100}
  G:OnNativeMessage(frame)
  fire("PLAYER_LOGOUT")
  local saved=Core.db.char.guildRoomHistory
  assert(saved.key==key and #saved.lines==21 and saved.lines[21][1]=="Fresh during replay",
    "logout during Guild replay lost a live message")
  for i=1,20 do assert(saved.lines[i][1]=="Guild line "..i,"logout duplicated or lost earlier recall") end
  return
end
drain()
local host=G.room
assert(G.frame==frame and host.hub:IsVisible() and not host.tabMinimized and G.onlineCount==4,
  "missing floating regional Guild room or online roster")
assert(#frame.history==20 and G.currentGuild==key,"missing regional Guild recall at login")
if case=="renderer" then
  local smf=ui:GetChatWindow(frame).slidingMessageFrame
  local rebuilt=0
  function smf:ReloadMessagesFromChatFrame()
    rebuilt=rebuilt+1;self.state.incomingMessages={{}}
  end
  smf.state.messages,smf.state.incomingMessages,smf.state.incomingScrollbackMessages={},{},{}
  fire("PLAYER_ENTERING_WORLD");drain()
  assert(rebuilt==1 and #frame.history==20,"empty renderer missed the intact receiver")
  fire("UPDATE_CHAT_WINDOWS");drain()
  assert(rebuilt==1,"queued messages were discarded on repeated repair")
  smf.state.incomingMessages={};smf.state.messages={{}}
  fire("UPDATE_FLOATING_CHAT_WINDOWS");drain()
  assert(rebuilt==1,"healthy renderer reset on world entry")
  return
end
frame:Clear()
if case=="zone_logout" or case=="zone_close" or case=="zone_shutdown" then
  fire("PLAYER_ENTERING_WORLD")
  frame.history[1]={text="Fresh before repair",typeID=40,serverTime=1500}
  G:OnNativeMessage(frame)
  if case=="zone_close" then
    G:OnWindowClosed(frame)
  else
    if case=="zone_shutdown" then callbacks.OnDatabaseShutdown() end
    fire("PLAYER_LOGOUT")
    if case=="zone_logout" then callbacks.OnDatabaseShutdown() end
  end
  drain()
  local saved=Core.db.char.guildRoomHistory.lines
  assert(#saved==21 and saved[1][1]=="Guild line 1" and saved[21][1]=="Fresh before repair",
    case.." lost recall before the next frame")
  return
end
if case=="late_identity" then
  currentGuildName=nil
  fire("PLAYER_ENTERING_WORLD");drain()
  assert(#frame.history==0,"replayed without verified guild membership")
  currentGuildName="Test Guild"
  fire("GUILD_ROSTER_UPDATE");drain()
  assert(#frame.history==20,"late guild identity left the room blank")
  return
end
if case=="repeat" then
  -- The native adapter clears the old receipt index and timestamps AddMessage.
  vars[3].clearFrameReceipts(frame)
  frame.history[1]={text="Guild line 20",typeID=40,serverTime=1500}
  vars[3].trackReceipt(frame,"Guild line 20",1500)
  fire("PLAYER_ENTERING_WORLD");drain()
  assert(#frame.history==21 and frame.history[20].serverTime==1020 and frame.history[21].serverTime==1500,
    "a genuinely repeated message kept earlier lines from returning")
  return
end
if case=="notice" then
  G:SaveHistory()
  assert(#Core.db.char.guildRoomHistory.lines==20,"empty Guild slot replaced recall")
  frame.history[1]={text=GUILD_MOTD_TEMPLATE:format("Welcome"),typeID=40}
  G:SaveHistory()
  local saved=Core.db.char.guildRoomHistory
  assert(saved.key==key and #saved.lines==20 and saved.lines[20][1]=="Guild line 20",
    "notice-only Guild slot replaced recall")
  return
end
mixed=case=="mixed"
fire("PLAYER_ENTERING_WORLD")
fire("UPDATE_CHAT_WINDOWS")
if case=="stale" then currentGuildName="Next Guild" end
drain()
if case~="zone" then
  assert(#frame.history==0,case.." native slot received old Guild recall")
  return
end
assert(#frame.history==20,"world and settings refresh left the floating Guild transcript empty")
fire("UPDATE_FLOATING_CHAT_WINDOWS");fire("PLAYER_ENTERING_WORLD");drain()
assert(G.frame==frame and G.room==host and openCalls==1 and G.onlineCount==4 and host.hub:IsVisible())
assert(#frame.history==20,"repeated world refresh duplicated Guild recall")
for i=1,20 do assert(frame.history[i].text=="Guild line "..i,"Guild replay reordered messages") end
""", case)


def check_guild_reload():
    for case in ("mixed", "stale", "notice", "zone", "logout", "clear_mid", "mixed_mid", "fresh_zone",
                 "late_identity", "repeat", "renderer", "zone_logout", "zone_shutdown", "zone_close",
                 "equal_mid", "equal_text_mid", "equal_receipt_mid", "first_wiped", "two_wiped", "live_mid",
                 "gap_logout", "mixed_logout", "mixed_wiped", "gap_resume", "gap_close",
                 "slow_zone", "lost_logout", "same_second", "mixed_tail", "notice_repeat_logout"):
        check_guild_recall(case)
    for case in ("title", "mixed", "combat", "legacy", "settings", "roster", "disable", "logout"):
        lua = create_guild(open_room=False)
        lua.execute("""
local case=...
local frame=FCF_OpenNewWindow("Guild Chat",true)
frame:RemoveAllMessageGroups();frame:RemoveAllChannels();frame:AddMessageGroup("GUILD")
local mixed=case=="mixed"
if not mixed and case~="legacy" then nativeNames[3]=nil end
if case=="legacy" then Core.db.char.guildChat={open=false,frameID=3} end
function GetChatWindowMessages(id)
  if id==3 and mixed then return "GUILD","SAY" end
  if id==3 or id==4 then return "GUILD" end
end
local previous={}
lastInput=previous
frame.editBox:SetText("Saved draft")
local function untouched()
  assert(openCalls==1 and lastInput==previous and frame.editBox:GetText()=="Saved draft",
    case.." created a slot, selected input or changed the draft")
end
local function unbound()
  untouched()
  assert(not G.frame and not G.room,case.." claimed an ineligible slot")
end
drain()
local after,login=C_Timer.After
C_Timer.After=function(delay,fn)
  if delay==1 then login=fn else after(delay,fn) end
end
G:OnEnable()
C_Timer.After=after
assert(login and not G.frame)
login();drain()
local events=G.events
local function fire(event)
  assert(events:IsEventRegistered(event),"missing "..event)
  events:GetScript("OnEvent")(events,event)
end
local update="UPDATE_CHAT_WINDOWS"
local floating="UPDATE_FLOATING_CHAT_WINDOWS"
if case~="legacy" then
  unbound()
  nativeNames[3]="Guild Chat"
end
if mixed then
  fire(update);drain();unbound()
  mixed=false
elseif case=="title" then
  FCF_UnDockFrame(frame);frame:Hide();ui:GetChatWindow(frame).slidingMessageFrame:Hide()
  fire(update);drain();unbound()
  FCF_DockFrame(frame)
  ChatFrame4=CreateFrame("Frame",nil,UIParent);nativeNames[4]="Guild Chat";ChatFrame4:Show()
  fire(update);drain();unbound()
  nativeNames[4]=nil
end
if case=="legacy" then
  assert(G.frame==frame and not frame.isDocked,"mapped closed slot remained in the native dock on login")
  untouched()
end
combat=case=="combat"
local event=case=="settings" and "SETTINGS_LOADED" or case=="roster" and "PLAYER_GUILD_UPDATE" or case=="mixed" and floating or update
if case~="legacy" then
  for i=1,8 do fire(event) end
  assert(#timers<=1,"Guild scheduled duplicate work for one cache update")
end
if case=="disable" then G:OnDisable();drain();unbound();return end
if case=="logout" then fire("PLAYER_LOGOUT");drain();unbound();return end
drain()
if combat then
  unbound();combat=false;fire("PLAYER_REGEN_ENABLED");drain()
end
assert(G.frame==frame and G.room and not frame.isDocked,case.." failed to recover late docked Guild slot")
untouched()
local wm=Core.Components.WindowManager
local host=G.room
if case~="legacy" then wm:SetTabMinimized(host,true);drain() end
assert(host.tabMinimized and not host.hub:IsShown(),"Guild was not parked")
FCF_DockFrame(frame)
fire(floating);fire(update);drain()
assert(G.frame==frame and G.room==host and host.tabMinimized and not frame.isDocked,
  "native redock left a second Guild tab or replaced the room")
untouched()
""", case)


def check_guild_ownership():
    for case in ("fresh", "unmapped", "mapped", "late", "unreadable", "changed"):
        lua = create_guild(open_room=False)
        lua.execute("""
local case=...
local function seed()
  local frame=FCF_OpenNewWindow("Guild Chat",true)
  frame:RemoveAllMessageGroups();frame:RemoveAllChannels();frame:AddMessageGroup("GUILD")
  FCF_SelectDockFrame(frame)
  return frame
end
local frame
if case~="fresh" then frame=seed() end
if case=="mapped" or case=="late" or case=="unreadable" then
  Core.db.char.guildChat={open=false,frameID=3}
end
if case=="late" then nativeNames[3]=nil end
if case=="changed" then nativeNames[3]="Personal" end
function GetChatWindowMessages(id) if id==3 then return "GUILD" end end
function GetChatWindowChannels(id)
  if id==3 then
    if case=="unreadable" then error("settings not ready") end
    if case~="fresh" and case~="changed" then return "Trade",2 end
  end
end
G:OnEnable();drain()
assert(not G.frame and not G.room,case.." claimed a mixed or unavailable slot at login")
now=now+120
if not frame then frame=seed() end
nativeNames[3]="Guild Chat"
G.events:GetScript("OnEvent")(G.events,"UPDATE_CHAT_WINDOWS");drain()
assert(not G.frame and not G.room and frame.isDocked and openCalls==1,case.." stole a custom slot on refresh")
""", case)


def check_guild_selection():
    for case in ("selected", "mounted", "switched", "parked", "late_selected", "floating",
                 "redock", "redock_layout", "redock_switched", "redock_mixed", "guild_late",
                 "regional", "regional_late"):
        lua = create_guild(open_room=False)
        if case.startswith("regional"):
            lua.execute((root / "Whitelist.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
        lua.execute("""
local case=...
local wm=Core.Components.WindowManager
local native=conversation("ChatFrame1","General","SAY")
local frame=FCF_OpenNewWindow("Guild Chat",true)
frame:RemoveAllMessageGroups();frame:RemoveAllChannels();frame:AddMessageGroup("GUILD")
function GetChatWindowMessages(id) if id==3 then return "GUILD" end end
local mounted=case=="mounted" or case=="switched"
local redock=case:find("^redock")~=nil
local parked=case=="parked" or redock
local floating=case=="floating"
local regional=case=="regional" or case=="regional_late"
local selected=case=="selected" or case=="late_selected" or case=="guild_late" or regional
local saved={frameID=3,open=mounted or parked or floating,tabMinimized=mounted or parked,minimized=parked}
saved.roomGeometry={hubWidth=689,hubHeight=345,hubPoint="TOPLEFT",hubX=11,hubY=-44}
Core.db.char.guildChat=saved
if not selected then FCF_UnDockFrame(frame) end
FCF_SelectDockFrame(selected and frame or native)
function FCFDock_GetSelectedWindow(dock)return dock.selected end
local remove=FCF_UnDockFrame
function FCF_UnDockFrame(f)
  remove(f)
  if GENERAL_CHAT_DOCK.selected==f then FCF_SelectDockFrame(native) end
end
ui.container:SetSize(490,257)
ui.dock:SetSize(490,28)
Core.db.profile.frameWidth,Core.db.profile.frameHeight=490,257
Core.db.profile.messageFontSize,Core.db.profile.windowTitleFontSize=12,12
local main={}
ui.mainControls=main
local function noop() end
local controls=wm:CreateNativeHeader(ui.dock,{host=main,settings=function()return wm:Settings("main")end,
  start=noop,stop=noop,collapse=noop,maximize=noop,searchAction=noop,settingsAction=noop})
wm:EnableRoomTabs()
function ui.dock:UpdateTabOrder()
  wm:LayoutRoomTabs(self,177,490-self.windowActionWidth)
end
ui.dock:UpdateTabOrder()
local previous={}
lastInput=previous
frame.editBox:SetText("Guild draft")
drain()
local realm
if regional then
  currentGuildName="Example Guild"
  local joined=true
  function IsInGuild()return joined end
  function GetRealmName()return realm end
  realm=""
  assert(not G:GuildKey(),"empty realm outside a regional client")
  if case=="regional" then
    WOW_PROJECT_CAMELOT,WOW_PROJECT_ID=42,42
    joined=false
    assert(not G:GuildKey(),"a stale guild name survived confirmed departure")
    joined=true
    Core.db.char.guildRoomHistory={key="Example Guild@",lines={{"Regional recall",1,1,1,typeID=40}}}
  else
    function RegionalUniqueNamesEnabled()return true end
    realm="Forever"
    assert(G:GuildKey()=="Example Guild@Forever","lost a readable realm on a regional client")
    function canaccessvalue(value)return value~="Restricted" end
    function issecretvalue(value)return value=="Secret" end
    for _,invalid in ipairs({"Restricted","Secret","  ","|Khidden","bad|realm","bad\\nrealm",string.rep("x",257),false,123}) do
      realm=invalid
      assert(not G:GuildKey(),"invalid realm became a regional key")
    end
    realm=nil
  end
end
G:OnEnable()
if case=="switched" then wm:CancelRoomSelection() end
if case=="late_selected" then nativeNames[3]="" end
if case=="guild_late" then currentGuildName=nil end
drain()
if case=="late_selected" or case=="guild_late" or case=="regional_late" then
  assert(not G.frame)
  if regional then realm="" else currentGuildName="Test Guild" end
  nativeNames[3]="Guild Chat"
  G.events:GetScript("OnEvent")(G.events,"UPDATE_CHAT_WINDOWS");drain()
end
local host=G.room
assert(host and G.frame==frame and openCalls==1 and not frame.isDocked,case.." did not claim slot")
if regional then assert(G:GuildKey()=="Example Guild@","changed the historical regional key") end
if case=="regional" then
  assert(frame.history[1] and frame.history[1].text=="Regional recall","lost the previous regional room history")
end
assert(frame.editBox:GetText()=="Guild draft" and lastInput==previous,"restore selected an editor")
local pop=controls.popOut
if redock then
  assert(host.tabMinimized and not host.inMain)
  if case=="redock_switched" then wm:CancelRoomSelection() end
  if case=="redock_mixed" then
    GetChatWindowMessages=function()return "GUILD","SAY" end
  end
  FCF_DockFrame(frame,nil,true)
  if case=="redock_layout" or case=="redock_mixed" then ui:RefreshChatFrameLayout(frame) end
  G.events:GetScript("OnEvent")(G.events,"UPDATE_FLOATING_CHAT_WINDOWS");drain()
  if case=="redock_mixed" then
    assert(frame.isDocked and not host.inMain,"redock changed a mixed native slot")
    return
  end
  assert(not frame.isDocked,"stale docked Guild receiver")
  parked=case=="redock_switched"
end
if floating then
  assert(host.hub:IsShown() and not host.tabMinimized and not pop:IsShown(),"moved a floating Guild room")
elseif parked or case=="switched" then
  assert(host.tabMinimized and not host.inMain and not pop:IsShown(),"stole the main chat selection")
else
  assert(host.inMain and wm.activeRoomTab==host and host.tabMinimized,case.." lost the selected Guild room")
  assert(G.panel:IsVisible() and G.rows[1]:IsVisible() and G.guildTabs.chat:IsVisible(),"missing member list or Guild navigation")
  assert(host.minimizedTab.roomMark.roomGlyph=="guild" and host.minimizedTab:IsVisible(),"wrong selected mark")
  assert(pop:IsVisible() and not pop.disabled,"missing Pop out on reload")
  FCF_DockFrame(frame)
  G.events:GetScript("OnEvent")(G.events,"UPDATE_CHAT_WINDOWS");drain()
  assert(not frame.isDocked and host.inMain and pop:IsVisible() and frame.editBox:GetText()=="Guild draft","native redock lost Guild")
  for _,key in ipairs({"PreClick","OnClick","PostClick"}) do
    local run=pop:GetScript(key)
    if run then run(pop,"LeftButton") end
  end
  assert(host.hub:IsVisible() and host.hub:GetParent()==UIParent and not host.inMain and not host.tabMinimized,"pop out failed")
  assert(host.hub:GetWidth()==689 and host.hub:GetHeight()==345,"pop out forgot the floating size")
  assert(frame.editBox:GetText()=="Guild draft" and openCalls==1,"pop out replaced the draft or slot")
end
""", case)
