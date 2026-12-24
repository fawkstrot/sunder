"""Startup with a native chat cache that completes after Guild's login timer."""
from work.guild_fixture import create_guild, root


def check_guild_reload():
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
