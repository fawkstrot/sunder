"""Exercise the live Party, Guild and Whispers shells from the Party integration fixture."""


def verify_room_access(lua):
    from work.party_fixture import root
    lua.execute((root / "Components/ChatDock.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
    lua.execute((root / "Components/ChatDockTabs.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
    lua.execute("""
local wm,ui=Core.Components.WindowManager,Core:GetModule("UIManager")
local G,W=Core:GetModule("GuildChat"),Core:GetModule("Whispers")
local guild,party=G.room,Party.room
local general=ui.container
local nativeWindow=ui:GetChatWindow(ChatFrame1)
-- The minimal dock's UpdateTabOrder stub skips RoomAccess entirely.
local updateOrder=ui.dock.UpdateTabOrder
function ui.dock:UpdateTabOrder() wm:RefreshMinimizedTabs() end
FCF_SelectDockFrame(ChatFrame1)
-- Record independent expanded bounds before closing or cycling any room.
-- An inactive tab only retains a header-sized hub until the next pop-out.
local hosts={whispers=W,guild=guild,party=party}
for id,host in pairs(hosts) do
  assert(host.hubMark.roomGlyph==id,"floating title has the wrong room mark for "..id)
end
local geometry={}
for _,host in pairs(hosts) do
  assert(not host.minimized and not host.tabMinimized)
  geometry[host]={host.hub:GetWidth(),host.hub:GetHeight(),host.hub:GetPoint()}
end
W:CloseMessages();G:CloseRoom();Party:CloseRoom()
wm:RefreshMinimizedTabs()
local shortcut=assert(wm.roomShortcut)
local buttons=assert(wm.roomLaunchers,"closed windows have no return path")
local function hiddenTabs(unread,...)
  local hidden=assert(ui.dock.hiddenRoomTabs,"dock did not report omitted room tabs")
  local names={}
  for i,t in ipairs(hidden)do names[i]=t.roomID end
  assert(#hidden==select("#",...),"unexpected omitted tabs: "..table.concat(names,","))
  for i,button in ipairs({...}) do
    assert(hidden[i]==button and not button:IsShown(),"wrong omitted tab at "..i..", expected "..button.roomID)
  end
  assert(shortcut.unreadCount==unread,"General counted the wrong hidden messages")
end
assert(not buttons.whispers or not buttons.whispers:IsShown(),"empty Whispers left a shortcut")
assert(buttons.party:IsVisible(),"Party must remain available without a conversation")
local function titleRed(tab)
  local label=tab:GetFontString()
  return label.textColor[1]*label:GetAlpha()
end
local function checkShortcutColors()
  local grouped,raid=Party.grouped,Party.raid
  -- Simulate a fresh dock with no reusable marks and no room hosts.
  buttons.party:Hide();buttons.guild:Hide()
  buttons.party,buttons.guild=nil,nil
  G.room,Party.room=nil,nil
  Party.grouped,Party.raid=false,false
  wm:RefreshMinimizedTabs()
  local mark=assert(buttons.party.roomMark,"missing Party mark before room creation")
  local castle=assert(buttons.guild.roomMark,"missing Guild mark before room creation")
  assert(mark:IsVisible() and mark.roomGlyph=="party" and castle:IsVisible() and castle.roomGlyph=="guild")
  for _,button in ipairs({buttons.guild,buttons.party}) do
    assert(button:GetWidth()==button.naturalWidth+wm:TitleIconSize()+wm:HeaderIconGap(false))
    assert(button:GetFontString():GetWidth()>=button.textWidth)
  end
  assert(mark:GetAlpha()<castle:GetAlpha(),"solo launcher icon stayed bright")
  local initial=mark:GetAlpha()
  assert(initial>=castle:GetAlpha()*.80 and initial>=.15,"solo Party glyph faded away before first hover")
  wm:LayoutRoomTabs(ui.dock,140,195,"frameWidth")
  assert(not buttons.party:IsShown(),"narrow header failed to send Party to More")
  wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
  assert(mark:IsVisible() and mark:GetAlpha()==initial and mark.roomGlyph=="party","lost solo icon leaving More")
  buttons.party:GetScript("OnEnter")(buttons.party)
  assert(mark:GetAlpha()>initial and mark:IsVisible())
  buttons.party:GetScript("OnLeave")(buttons.party)
  assert(mark:GetAlpha()==initial and mark.roomGlyph=="party","leaving changed the startup glyph")
  local savedOpacity=Core.db.profile.chatTitleIconOpacity
  Core.db.profile.chatTitleIconOpacity=.15
  wm:RefreshMinimizedTabs()
  assert(mark:IsVisible() and mark:GetAlpha()>=.15,"solo icon below minimum opacity")
  Core.db.profile.chatTitleIconOpacity=savedOpacity
  wm:RefreshMinimizedTabs()
  local dim=titleRed(buttons.party)
  assert(dim<.42 and dim>.37,"the inactive room needs a quieter, legible label")
  Party.grouped=true
  wm:RefreshMinimizedTabs()
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  assert(titleRed(buttons.party)==(accent and accent.r or 1),"a grouped Party shortcut looked solo after Close or a manual-only join")
  assert(titleRed(buttons.guild)==titleRed(buttons.party),"a Guild shortcut during membership looked inactive")
  assert(mark:GetAlpha()==castle:GetAlpha(),"grouped launcher icon stayed dim")
  Party.raid=true
  wm:RefreshMinimizedTabs()
  assert(mark.roomGlyph=="raid" and buttons.party:GetText()=="Raid")
  assert(not G.room and not Party.room and not buttons.party.host and not buttons.guild.host)
  G.room,Party.room=guild,party
  Party.grouped,Party.raid=grouped,raid
  wm:RefreshMinimizedTabs()
  return dim
end
local soloColor=checkShortcutColors()
local anchor=conversation("ChatFrameHeader","Header-Realm")
W:Place(anchor,"hub",false)
W:CloseMessages()
assert(buttons.whispers and buttons.whispers:IsVisible(),"first conversation did not enable a closed shortcut")
local function click(b)
  assert(b:IsVisible())
  for _,name in ipairs({"PreClick","OnClick","PostClick"}) do
    local script=b:GetScript(name)
    if script then script(b,"LeftButton") end
  end
end
local function active(host)
  assert(wm.activeRoomTab==host and host.inMain and host.tabMinimized and not host.minimized,
    "room selection restored a floating window instead of selecting its tab")
  assert(host.hub:IsVisible() and host.hub:GetParent()==general and host.hubContent:IsVisible(),
    "selected room did not present its actual body under General")
  assert(not host.hubChrome:IsVisible(),"second title appeared in the shared window")
  local labels={}
  local menu={}
  function menu:CreateButton(text,run) labels[text]=run or true;return self end
  function menu:CreateDivider()end
  function menu:SetEnabled()end
  wm:AddMountedRoomActions(menu,host)
  if host==W or host==guild then
    assert(not labels["Close room"],"permanent room has a Close command under General")
  elseif host==party then
    assert(labels["Close room"],"Party lost Close under General")
  end
  assert(host.hub:GetWidth()==general:GetWidth() and host.hub:GetHeight()==general:GetHeight(),
    "active room bounds diverged from the main window")
  assert(not host.roomResize:IsVisible(),"a second resize handle appeared inside the shared window")
  assert(not host.hub.windowSurface or not host.hub.windowSurface.frame:IsVisible(),"room painted over the main surface")
  assert(GENERAL_CHAT_DOCK.selected==ChatFrame1 and not nativeWindow.slidingMessageFrame:IsVisible(),
    "room replaced the native receiver or leaked General's transcript")
  local tab=host.minimizedTab
  assert(tab:IsVisible() and tab.selectionLine and tab.selectionLine:IsVisible(),"active room lost its selection line")
  for other in pairs(wm.minimizedHosts) do
    if other~=host then
      assert(not other.inMain and other.minimized and not other.hub:IsShown(),"background room remained visible")
      local line=other.minimizedTab and other.minimizedTab.selectionLine
      assert(not line or not line:IsVisible(),"multiple tabs marked active")
    end
  end
end
local function openAll()
  for _,id in ipairs({"whispers","guild","party"}) do
    local button=assert(buttons[id],id)
    local host=hosts[id]
    click(host.tabMinimized and host.minimizedTab or button)
    active(host)
    assert(not button:IsShown(),"duplicate "..id)
  end
end
assert(shortcut:IsVisible() and not shortcut:GetScript("OnUpdate"))
local partyHost,partyFrame=Party.room,Party.frame
Party.room,Party.frame=nil,nil
local originalRaid,originalActive=partyRaid,partyActive
partyActive=true
partyRaid=not originalRaid;Party:RefreshRoster()
assert(buttons.party:GetText()==(partyRaid and "Raid" or "Party"),"closed shortcut missed a group conversion")
partyRaid=originalRaid;Party:RefreshRoster()
assert(not Party.room,"a passive update allocated a room")
assert(buttons.party:GetText()==(partyRaid and "Raid" or "Party"),"wrong return shortcut: "..buttons.party:GetText())
partyActive=originalActive
Party.unread=1
G:OnGuildMessage("Test Guild Member")
wm.lastUnreadRoom="whispers"
assert(wm:CycleUnreadRooms() and guild.hub:IsShown() and not Party.frame,"empty Party slot intercepted reachable Guild unread")
active(guild)
G:CloseRoom()
assert(not wm.activeRoomTab and not guild.inMain and buttons.guild:IsVisible(),"close left an attached room")
assert(not wm:CycleUnreadRooms() and not Party.frame,"unread without a receiver created an empty room")
Party.unread=0
Party.room,Party.frame=partyHost,partyFrame
Party:RefreshRoster()
do
  local function regen()
    combat=false
    wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents,"PLAYER_REGEN_ENABLED")
  end
  -- Use the native overflow button hook even when General is already selected.
  local dock=Core.Components.ChatDockMixin
  local native=CreateFrame("Button",nil,ui.dock)
  native.chatFrame=ChatFrame1
  local deactivate
  native:SetScript("OnClick",function(owner)
    FCF_SelectDockFrame(owner.chatFrame)
    if deactivate then deactivate(owner.chatFrame) end
  end)
  dock:BindOverflowSelection({buttons={native}})
  local oldCtrl,oldAlt=IsControlKeyDown,IsAltKeyDown
  IsControlKeyDown,IsAltKeyDown=function()return false end,function()return false end
  combat=true
  click(buttons.party)
  assert(wm.pendingRoomAction and not wm.activeRoomTab)
  click(native)
  regen()
  assert(not wm.activeRoomTab and buttons.party:IsVisible() and nativeWindow.slidingMessageFrame:IsVisible(),
    "queued Party selection overrode a later General click")

  -- With a room over a docked whisper, the native click has selected the
  -- real receiver even though the body swap has to wait until after combat.
  local target,window=conversation("ChatFramePeerReturn","Vale-Realm")
  W:Place(target,"main",false)
  native.chatFrame=target
  local edit=window.editBox
  edit:SetText("Draft for Vale")
  edit.cursor=5
  function edit:GetCursorPosition() return self.cursor end
  function edit:SetCursorPosition(n) self.cursor=n end
  -- Forever's IM mode shows and deactivates the destination before
  -- Sunder's selection hook. The fallback SetLastActiveWindow can repeat it.
  local setLast=ChatFrameUtil.SetLastActiveWindow
  function ChatFrameUtil.SetLastActiveWindow(input)
    setLast(input)
    if input==edit then input:SetText("");input.cursor=0 end
  end
  deactivate=function(frame)
    if frame==target then ChatFrameUtil.SetLastActiveWindow(edit) end
  end
  local function choose(combatClick)
    local button=guild.tabMinimized and guild.minimizedTab or buttons.guild
    click(button);active(guild)
    assert(ui.inputFrame==G.frame,"Guild input missing")
    combat=combatClick
    click(native)
    if combatClick then
      assert(wm.activeRoomTab==guild and ui.inputFrame==G.frame)
      regen()
    end
    assert(not wm.activeRoomTab and GENERAL_CHAT_DOCK.selected==target and ui:IsMessageInputAvailable(target))
    local destination,original=nil,ui.OpenMessageInput
    function ui:OpenMessageInput(frame) destination=frame end
    ui:HandleChatInputBinding(false)
    ui.OpenMessageInput=original
    assert(destination==target,"Enter reached "..(destination and destination:GetName() or "nothing").." after "..(combatClick and "combat" or "normal").." return")
    assert(edit:GetText()=="Draft for Vale" and edit.cursor==5 and not edit:HasFocus(),
      "native IM deactivation lost the docked draft or cursor")
    native.chatFrame=ChatFrame1;click(native);native.chatFrame=target
  end
  choose(false)
  choose(true)
  local bindings=ui.chatInputBindingsInstalled
  ui.chatInputBindingsInstalled=true
  choose(true)
  local record=W.records[target]
  W.records[target]=nil
  choose(true)
  W.records[target]=record
  click(guild.minimizedTab);active(guild)
  combat=true;click(native)
  target.chatTarget="Recycled-Realm"
  regen()
  assert(not wm.activeRoomTab and ui.inputFrame~=target,"recycled whisper took the next Enter")
  native.chatFrame=ChatFrame1;click(native)
  target.chatTarget="Vale-Realm"
  click(guild.minimizedTab);active(guild)
  combat=true;native.chatFrame=target;click(native)
  native.chatFrame=ChatFrame1;click(native)
  regen()
  assert(not wm.activeRoomTab and ui.inputFrame==ChatFrame1,"newer native click lost to a deferred selection")
  assert(edit:GetText()=="Draft for Vale" and edit.cursor==5,"superseding a click erased the draft")
  -- Never write to a protected editor in combat. Even if the selection
  -- changes, restore only to the same empty editor with the same recipient.
  local protection=edit.IsProtected
  function edit:IsProtected() return true end
  local function protectedClick()
    click(guild.minimizedTab);active(guild)
    combat=true;native.chatFrame=target;click(native);click(native)
    assert(wm.pendingNativeDrafts[edit] and edit:GetText()=="","draft written in combat")
  end
  protectedClick()
  native.chatFrame=ChatFrame1;click(native)
  regen()
  assert(not wm.pendingNativeDrafts and edit:GetText()=="Draft for Vale" and edit.cursor==5)
  assert(ui.inputFrame==ChatFrame1 and not edit:HasFocus())
  protectedClick()
  edit:SetText("New draft")
  regen()
  assert(edit:GetText()=="New draft","restored over newer text")
  native.chatFrame=ChatFrame1;click(native)
  protectedClick()
  target.chatTarget="Reused-Realm"
  regen()
  assert(edit:GetText()=="" and ui.inputFrame~=target,"recycled editor inherited a draft")
  target.chatTarget="Vale-Realm"
  native.chatFrame=ChatFrame1;click(native)
  edit.IsProtected=protection
  ChatFrameUtil.SetLastActiveWindow=setLast
  deactivate=nil
  ui.chatInputBindingsInstalled=bindings
  W:OnWindowClosed(target);FCF_UnDockFrame(target)
  G:CloseRoom()

  IsControlKeyDown,IsAltKeyDown=oldCtrl,oldAlt

  if not G.events then G:OnEnable();drain() end
  Party.waitingForRoster=true
  click(buttons.party)
  assert(Party.pendingOpen and not wm.activeRoomTab)
  -- OnEnable can restore the previously closed, mapped Guild slot as a live tab.
  click(guild.tabMinimized and guild.minimizedTab or buttons.guild);active(guild)
  Party.waitingForRoster=nil;Party:ScheduleRoster();drain()
  assert(wm.activeRoomTab==guild and buttons.party:IsVisible(),"late Party roster stole the selected Guild tab")

  local name,joined,oldHistory=currentGuildName,IsInGuild,Core.db.char.guildRoomHistory
  local gp=Core.db.profile.guildChat
  local remember=gp.remember
  gp.remember=true
  G.frame.history={{text="Waiting by the stone",typeID=40}}
  G:SaveHistory()
  local saved=assert(Core.db.char.guildRoomHistory)
  assert(saved.key==G.currentGuild and #saved.lines==1)
  G:OnNativeMessage(G.frame)
  IsInGuild=function()return true end
  currentGuildName=nil
  G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE");drain()
  assert(Core.db.char.guildRoomHistory==saved,"unresolved guild overwrote a valid history")
  assert(G.frame:GetNumMessages()==1 and wm.activeRoomTab==guild and guild.tabMinimized,
    "temporary guild lookup erased chat or dismounted the active tab")
  assert(not wm:CanCloseWindow(guild) and not G.completeRoster,"unknown guild re-enabled Close or stale members")
  local secret,unreadable=issecretvalue,{}
  issecretvalue=function(value)return value==unreadable or secret and secret(value) end
  IsInGuild=function()return unreadable end
  G.events:GetScript("OnEvent")(G.events,"PLAYER_GUILD_UPDATE","player");drain()
  issecretvalue=secret
  assert(G.frame:GetNumMessages()==1 and wm.activeRoomTab==guild and guild.tabMinimized,
    "inaccessible membership discarded the active guild chat")
  IsInGuild=function()return true end
  currentGuildName=name
  G.events:GetScript("OnEvent")(G.events,"GUILD_ROSTER_UPDATE");drain()
  assert(G.frame:GetNumMessages()==1 and wm.activeRoomTab==guild and G:IsReceiveRoomOpen(),
    "the same guild lost its transcript after a temporary lookup failure")
  -- A real departure invalidates the receiver and must remember that this was a tab.
  IsInGuild=function()return false end
  currentGuildName=nil
  G.events:GetScript("OnEvent")(G.events,"PLAYER_GUILD_UPDATE","player")
  drain();wm:RefreshMinimizedTabs()
  assert(not wm.activeRoomTab and not guild.hub:IsVisible() and nativeWindow.slidingMessageFrame:IsVisible(),
    "leaving the guild stranded its transcript under General")
  G:SaveHistory()
  assert(Core.db.char.guildRoomHistory==saved,"a history without guild scope displaced the saved transcript")
  currentGuildName=name
  IsInGuild=joined
  G.events:GetScript("OnEvent")(G.events,"PLAYER_GUILD_UPDATE","player")
  drain()
  assert(guild.tabMinimized and not guild.inMain and not guild.hub:IsShown(),"rejoin after mounted departure lost Guild")
  gp.remember=remember
  Core.db.char.guildRoomHistory=oldHistory
  G:CloseRoom()

  local partyEnabled=Core.features.partyChat.buildOptions().args.enabled
  local guildEnabled=Core.features.guildChat.buildOptions().args.enabled
  click(buttons.party);active(party)
  combat=true
  partyEnabled.set(nil,false)
  wm:RefreshRoomTabBody()
  assert(not party.hub:IsShown(),"body refresh revived disabled Party during combat")
  click(buttons.guild)
  guildEnabled.set(nil,false)
  regen();wm:RefreshRoomTabBody()
  assert(not wm.activeRoomTab and not party.inMain and not guild.inMain and nativeWindow.slidingMessageFrame:IsVisible(),
    "cancelling Guild selection discarded the required Party teardown")
  partyEnabled.set(nil,true);guildEnabled.set(nil,true)
  assert(guild.tabMinimized and not guild.hub:IsShown(),"re-enabling the saved Guild room must park its tab")
  do
    local source=G.frame
    local hide,protected=source.Hide,source.IsProtected
    local blocked,hides,unsafe=0,0,0
    local layout=ui.RefreshChatFrameLayout
    function ui:RefreshChatFrameLayout(frame,...)
      if combat and frame==source and not G:IsRoom(frame) then unsafe=unsafe+1 end
      return layout(self,frame,...)
    end
    function source:IsProtected()return true end
    function source:Hide()
      if combat then blocked=blocked+1;return end
      hides=hides+1
      hide(self)
    end
    local function recovered()
      G.events:GetScript("OnEvent")(G.events,"PLAYER_REGEN_ENABLED")
    end
    for _,first in ipairs({true,false})do
      click(guild.minimizedTab);active(guild)
      combat=true
      guildEnabled.set(nil,false);guildEnabled.set(nil,true)
      assert(blocked==0,"attempted to hide a protected receiver in combat")
      assert(unsafe==0,"disabled protected Guild receiver entered detached layout in combat")
      combat=false
      if first then recovered();regen() else regen();recovered() end
      drain()
      assert(guild.tabMinimized and not guild.inMain and not guild.hub:IsShown() and G:IsReceiveRoomOpen(),
        "a Guild disable and enable in combat lost the live tab")
    end
    for _,first in ipairs({true,false})do
      click(guild.minimizedTab);active(guild)
      combat=true
      IsInGuild=function()return false end;currentGuildName=nil
      G.events:GetScript("OnEvent")(G.events,"PLAYER_GUILD_UPDATE","player")
      IsInGuild=joined;currentGuildName=name
      G.events:GetScript("OnEvent")(G.events,"PLAYER_GUILD_UPDATE","player")
      combat=false
      if first then recovered();regen() else regen();recovered() end
      drain()
      assert(guild.tabMinimized and not guild.inMain and G:IsReceiveRoomOpen(),"lost the Guild tab on a combat rejoin")
    end
    combat=true;guildEnabled.set(nil,false)
    local before=hides
    regen();recovered();drain()
    assert(blocked==0 and hides>before and not source:IsShown(),"receiver hide did not wait for the end of combat")
    source.Hide,source.IsProtected=hide,protected
    ui.RefreshChatFrameLayout=layout
    guildEnabled.set(nil,true);drain()
  end
end
local whisperLabel=buttons.whispers:GetFontString()
local width=whisperLabel.GetUnboundedStringWidth
local measured=0
whisperLabel.GetUnboundedStringWidth=function(self)measured=measured+1;return self:GetStringWidth()end
for i=1,10 do wm:RefreshMinimizedTabs() end
assert(measured==0,"unchanged closed shortcuts remeasured text on every incoming event")
whisperLabel.GetUnboundedStringWidth=width
local n=partyOpens
local native=GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
local previous={}
for i,frame in ipairs(native) do previous[i]=frame end
openAll()
assert(#native==#previous)
for i,frame in ipairs(previous) do assert(native[i]==frame,"room displaced a native chat slot") end
local gw,pw=ui:GetChatWindow(G.frame),ui:GetChatWindow(Party.frame)
local originalG,originalP=gw.editBox:GetText(),pw.editBox:GetText()
gw.editBox:SetText("Guild draft");pw.editBox:SetText("Party draft")
click(guild.minimizedTab);active(guild)
assert(gw.slidingMessageFrame:IsVisible() and not pw.slidingMessageFrame:IsVisible(),"wrong roster renderer")
assert(ui.inputFrame==G.frame and not gw.editBox:HasFocus(),"Guild selection missed Enter or stole focus")
G:OnGuildMessage("Test Guild Member")
assert(G.unread==0,"active Guild counted visible traffic")
click(party.minimizedTab);active(party)
wm:PopOutRoomTab(guild)
active(party)
G:OnGuildMessage("Test Guild Member")
assert(G.unread==1 and guild.minimizedTab.badge:GetText()=="1","background Guild lost unread")
assert(pw.slidingMessageFrame:IsVisible() and not gw.slidingMessageFrame:IsVisible())
assert(gw.editBox:GetText()=="Guild draft" and pw.editBox:GetText()=="Party draft","switching discarded a room draft")
gw.editBox:SetText(originalG);pw.editBox:SetText(originalP)
wm:LeaveRoomTab()
assert(not wm.activeRoomTab and not party.inMain and party.minimized and not party.hub:IsShown())
assert(GENERAL_CHAT_DOCK.selected==ChatFrame1 and nativeWindow.slidingMessageFrame:IsVisible(),
  "leaving a room failed to restore the selected native transcript")
assert(ui.dock.visualRefreshes and ui.dock.visualRefreshes>0,"native selection decoration was never refreshed")
assert(ui.inputFrame~=G.frame and ui.inputFrame~=Party.frame,"return to native chat retained room input")
local width,height=general:GetWidth(),general:GetHeight()
for _,host in ipairs({W,guild,party}) do
  click(host.minimizedTab);active(host)
  general:SetSize(width+80,height+60);wm:RefreshRoomTabBody();active(host)
  general.mainBodyHidden=true;general.mainBodyClipped=true;wm:RefreshRoomTabBody()
  assert(wm.activeRoomTab==host and not host.hub:IsShown() and host.minimizedTab:IsVisible(),
    "collapsed General lost its selection or exposed room content")
  if host==guild then
    G:OnGuildMessage("Test Guild Member")
    assert(G.unread==1,"collapsed General acknowledged unseen Guild traffic")
    general.mainBodyHidden=false;wm:RefreshRoomTabBody()
    assert(G.unread==1,"Guild acknowledged traffic while General was still clipped")
  end
  general.mainBodyHidden=nil;general.mainBodyClipped=nil;wm:RefreshRoomTabBody();active(host)
  if host==guild then assert(G.unread==0,"expanded General failed to acknowledge visible Guild traffic") end
  general:SetSize(width,height);wm:RefreshRoomTabBody()
  wm:PopOutRoomTab(host)
  assert(not wm.activeRoomTab and not host.inMain and not host.tabMinimized and not host.minimized)
  assert(nativeWindow.slidingMessageFrame:IsVisible(),"pop-out left the native transcript hidden")
  assert(host.hub:IsVisible() and host.hub:GetParent()==UIParent and host.hubChrome:IsVisible())
  assert(not host.minimizedTab:IsShown(),"floating room kept a duplicate tab")
  local actual={host.hub:GetWidth(),host.hub:GetHeight(),host.hub:GetPoint()}
  for i=1,7 do assert(actual[i]==geometry[host][i],
    "pop-out overwrote floating geometry: "..host.hostId.." / "..i.." expected "..tostring(geometry[host][i]).." got "..tostring(actual[i])) end
end
assert(W.hub:IsShown() and guild.hub:IsShown() and party.hub:IsShown())
assert(partyOpens==n,"reopening Party created a native slot")
for _,host in ipairs({W,guild,party}) do
  host:LayoutHeaderStrip()
  local action=host.hubActionButtons.Minimize
  click(action)
  assert(host.tabMinimized and host.minimizedTab:IsShown())
end
assert(not buttons.guild:IsShown() and not buttons.whispers:IsShown() and not buttons.party:IsShown())
-- A delayed login restore must not undo a selection or pop-out that
-- happened after the saved state was captured.
W:BeginMessageWindowRestore()
click(W.minimizedTab);active(W)
W:RestoreMessageWindows();active(W)
wm:LeaveRoomTab()
W:BeginMessageWindowRestore()
click(W.minimizedTab);active(W)
wm:PopOutRoomTab(W)
W:RestoreMessageWindows()
assert(W.hub:IsVisible() and not W.tabMinimized and W.hub:GetParent()==UIParent,
  "late Whispers restore reversed the user's pop-out")
click(W.hubActionButtons.Minimize)
local remembered=general.GetTop
general:Hide();assert(not shortcut:IsVisible() and not guild.minimizedTab:IsVisible())
general:Show();assert(shortcut:IsVisible() and guild.minimizedTab:IsVisible())
G.unread=2;Party.unread=7
G:UpdateUnread();Party:UpdateUnread()
assert(wm:CycleUnreadRooms() and G.unread==0 and Party.unread==7 and party.tabMinimized)
active(guild)
assert(wm:CycleUnreadRooms() and Party.unread==0)
active(party)
assert(not wm:CycleUnreadRooms() and W.tabMinimized,"empty cycle opened a room")
click(W.minimizedTab);active(W)
do
  W:CloseMessages()
  click(party.minimizedTab);active(party)
  local fonts=Core:GetModule("Fonts")
  local create=fonts.CreateContextMenu
  local entries={}
  function fonts:CreateContextMenu(owner,build)
    assert(owner==shortcut)
    local menu={}
    function menu:CreateButton(label,callback)
      local room,state=label:match("^(.-)%s*·%s*(.-)%s*·")
      if not room then room,state=label:match("^(.-)%s*·%s*(.+)$") end
      if label=="Window settings" then room=label end
      if room then
        assert(not entries[room],"duplicate room menu entry")
        entries[room]={state=state,click=callback,label=label}
      end
      return {}
    end
    build(owner,menu)
  end
  local function menu(button)
    entries={}
    shortcut:GetScript("OnClick")(shortcut,button or "RightButton")
    return entries
  end
  local stale=menu("LeftButton")
  assert(stale.Guild.state=="Minimized" and stale.Whispers.state=="Closed" and stale.Party.state=="In main chat")
  general:Hide();stale.Whispers.click();general:Show()
  assert(not W.hub:IsShown(),"hidden bubble callback opened Whispers")
  local cfg=W:Settings()
  cfg.enabled=false
  assert(not menu().Whispers,"disabled room remained in the menu")
  local open=W.OpenMessages
  W.OpenMessages=function()error("disabled room received a stale Open")end
  stale.Whispers.click()
  W.OpenMessages=open;cfg.enabled=true
  assert(not W.hub:IsShown(),"disabled menu entry opened Whispers")
  G.room=nil;stale.Guild.click()
  assert(not G.room and guild.tabMinimized,"stale callback reopened a replaced room")
  G.room=guild
  G:OnGuildMessage("Test Guild Member")
  local unread=menu().Guild
  assert(unread.state=="Minimized" and unread.label:match("1 unread message$"),unread.label)
  assert(guild.tabMinimized and G.unread==1,"right-click consumed unread instead of opening the menu")
  unread.click()
  active(guild)
  local function checkMark(host,id)
    wm:LayoutRoomTabs(ui.dock,140,900)
    local tab=host.minimizedTab
    local mark=assert(tab.roomMark,"spacious active room missing its mark")
    assert(mark:IsShown() and mark.roomGlyph==id and mark:GetWidth()==wm:TitleIconSize())
    local natural=tab.naturalWidth
    local withMark=natural+wm:TitleIconSize()+wm:HeaderIconGap(false)
    assert(tab:GetWidth()==withMark)
    local enabled=Core.db.profile.chatTitleIcons
    Core.db.profile.chatTitleIcons=false
    wm:LayoutRoomTabs(ui.dock,140,900)
    assert(not mark:IsShown() and tab:GetWidth()==natural,"icons off left a gap")
    Core.db.profile.chatTitleIcons=enabled
    wm:LayoutRoomTabs(ui.dock,300,280,"frameWidth")
    assert(ui.dock.roomOverflow==tab and mark:IsShown() and tab:GetWidth()==withMark,
      "the selected icon fit inside the scrolling viewport but disappeared")
    wm:LayoutRoomTabs(ui.dock,140,60,"frameWidth")
    assert(not mark:IsShown() and tab:IsShown(),"decoration displaced tab access")
    wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
    assert(mark:IsShown() and tab:GetWidth()==withMark and tab.naturalWidth==natural)
  end
  checkMark(guild,"guild")
  menu().Whispers.click()
  active(W)
  checkMark(W,"whispers")
  do
    local savedName=W:HubSettings().name
    W:RenameWorkspace("Party")
    local roster=menu()
    assert(roster.Party and roster["Whispers: Party"] and roster["Whispers: Party"].state=="In main chat")
    assert(W:WorkspaceName()=="Party" and W.minimizedTab:GetText()=="Whispers: Party",
      "renaming the primary room hid the distinction between it and Party")
    roster.Party.click()
    active(party)
    menu()["Whispers: Party"].click()
    active(W)
    W:RenameWorkspace("General")
    assert(menu()["Whispers: General"] and W.minimizedTab:GetText()=="Whispers: General")
    W:RenameWorkspace("Inbox")
    assert(menu().Inbox and W.minimizedTab:GetText()=="Inbox")
    local native=ui.dock.nativeTabOffsets
    local conflict={GetName=function()return "ChatFrameConflict" end,name="Inbox"}
    ui.dock.nativeTabOffsets={[conflict]=0}
    wm:RefreshMinimizedTabs()
    assert(menu()["Whispers: Inbox"] and W.minimizedTab:GetText()=="Whispers: Inbox")
    conflict.name="Party"
    wm:RefreshMinimizedTabs()
    assert(menu()["Party Chat"] and party.minimizedTab:GetText()=="Party Chat")
    ui.dock.nativeTabOffsets=native
    W:HubSettings().name=savedName
    W:UpdateBadges()
    assert(menu().Whispers and W.minimizedTab:GetText()=="Whispers")
  end
  assert(guild.minimizedTab.roomMark:IsVisible() and guild.minimizedTab.roomMark.roomGlyph=="guild",
    "switching tabs hid the background Guild symbol")
  menu().Party.click()
  active(party)
  checkMark(party,"party")
  do
    local wasGrouped=partyActive
    partyActive=true;partyRaid=false;Party:RefreshRoster();drain()
    wm:LayoutRoomTabs(ui.dock,140,900)
    menu().Whispers.click()
    local b=party.minimizedTab
    local lit,mark=titleRed(b),b.roomMark:GetAlpha()
    assert(lit==titleRed(guild.minimizedTab) and b:GetFontString():GetAlpha()==1 and b.roomMark:IsVisible(),
      "a background live Party tab should match the active theme")
    partyActive=false;Party:RefreshRoster();drain()
    assert(b:IsVisible() and titleRed(b)==soloColor and b.roomMark:GetAlpha()<mark,
      "solo status did not dim both the tab and its mark")
    b:GetScript("OnEnter")(b)
    assert(titleRed(b)>.7 and b.roomMark:GetAlpha()>=mark,"solo hover stayed dim")
    b:GetScript("OnLeave")(b)
    click(b)
    assert(titleRed(b)==lit and b.roomMark:GetAlpha()==mark,"the selected solo history stayed dim")
    menu().Whispers.click()
    partyActive=true;Party:RefreshRoster();drain()
    assert(titleRed(b)==lit and b.roomMark:GetAlpha()==mark,"the new group inherited solo styling")
    menu().Party.click()
    partyRaid=true;Party:RefreshRoster()
    wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
    assert(party.minimizedTab:GetText()=="Raid" and party.minimizedTab.roomMark.roomGlyph=="raid",
      "active conversion showed inconsistent title and icon before next tick")
    partyRaid=false;Party:RefreshRoster()
    wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
    assert(party.minimizedTab:GetText()=="Party" and party.minimizedTab.roomMark.roomGlyph=="party")
    partyActive=wasGrouped;Party:RefreshRoster();drain()
  end
  wm:LayoutRoomTabs(ui.dock,140,900)
  local original=W:CreateWorkspace("Guild friends")
  local id=original.hostId
  original:CloseMessages()
  local old=menu()["Guild friends"]
  assert(old and old.state=="Closed")
  assert(not buttons[id] or not buttons[id]:IsShown(),"empty new group kept a shortcut")
  local peer=conversation("ChatFrameGroupPeer","Group-Realm")
  W:Place(peer,"hub",false)
  W:MoveToWorkspace(peer,id)
  original:CloseMessages()
  local firstLauncher=buttons[id]
  assert(firstLauncher and firstLauncher:IsVisible() and not firstLauncher.badge:IsShown(),"closed custom room missing a quiet shortcut")
  original:RenameWorkspace("Renamed friends")
  wm:LayoutRoomTabs(ui.dock,140,890,"frameWidth")
  assert(firstLauncher:GetText()=="Renamed friends","width update restored a stale workspace title")
  assert(W:RemoveWorkspace(id))
  wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
  assert(not firstLauncher:IsShown(),"removed custom room left a shortcut")
  local replacement=W:CreateWorkspace("Raid friends")
  assert(replacement==original and replacement.hostId==id,"fixture missed pooled group reuse")
  replacement:CloseMessages()
  old.click()
  assert(not replacement.hub:IsShown(),"stale menu reopened a replacement group with the same ID and shell")
  assert(not firstLauncher:IsShown(),"replacement without a conversation inherited a shortcut")
  W:MoveToWorkspace(peer,id)
  replacement:CloseMessages()
  local borrowed=buttons[id]
  wm:LayoutRoomTabs(ui.dock,140,890,"frameWidth")
  assert(borrowed==firstLauncher,"pooled workspace discarded its reusable launcher")
  assert(borrowed:IsVisible() and borrowed:GetText()=="Raid friends","reused launcher retained the previous label")
  click(borrowed)
  active(replacement)
  checkMark(replacement,"whispers")
  assert(replacement.hub:IsShown() and not borrowed:IsShown(),"launcher did not open its current group")
  local tab=replacement.minimizedTab
  local natural=tab:GetWidth()
  do
    local g,w,p=guild.minimizedTab,W.minimizedTab,party.minimizedTab
    local lead=wm:LayoutRoomTabs(ui.dock,140,900)
    local gap=wm.MINIMIZED_TAB_GAP
    -- Even with four units per side, only the shorter Party tab could
    -- fit after Guild. It cannot jump ahead of Whispers.
    local function tight(button)
      local wide=button:GetWidth()
      return wide-2*math.min(4,math.floor((wide-44)/2))
    end
    local width=140+lead+tight(tab)+tight(g)+tight(p)+3*gap
    assert(w:GetWidth()>p:GetWidth() and g.tabX<w.tabX and w.tabX<p.tabX and p.tabX<tab.tabX)
    wm:LayoutRoomTabs(ui.dock,140,width,"frameWidth")
    assert(g:IsShown() and tab:IsShown() and not p:IsShown(),"Party skipped a wider Whispers tab")
    hiddenTabs(0,w,p)
    Party.unread=7;Party:UpdateUnread()
    wm:LayoutRoomTabs(ui.dock,140,width)
    assert(g:IsShown() and tab:IsShown(),"later unread Party displaced Guild or the selection")
    hiddenTabs(7,w,p)
    wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
    assert(g:IsShown() and w:IsShown() and p:IsShown() and tab:IsShown())
    hiddenTabs(0)
    Party.unread=0;Party:UpdateUnread()
  end
  wm:LayoutRoomTabs(ui.dock,140,60,"frameWidth")
  hiddenTabs(0,guild.minimizedTab,W.minimizedTab,party.minimizedTab)
  assert(ui.dock.roomOverflow==tab and tab:GetWidth()<natural,"selected room did not compact")
  wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
  assert(not ui.dock.roomOverflow and tab:GetWidth()==natural and tab.tabWidth==natural,"selected room stayed compact")
  replacement:CloseMessages()
  assert(W:RemoveWorkspace(id))
  assert(not borrowed:IsShown() and not menu()["Raid friends"],"deleted group left a ghost launcher")
  borrowed:GetScript("OnClick")(borrowed,"LeftButton")
  assert(not replacement.hub:IsShown() and not W.workspaces[id],"deleted group was resurrected")

  local cold="group8"
  local saved=Core.db.char.messageWorkspaces
  assert(not saved[cold] and not W.workspaces[cold])
  saved[cold]={name="Saved group",hubWidth=540,hubHeight=340,hubPoint="CENTER",hubX=40,hubY=30,keepMessagesOpen=true}
  local listed=false
  for _,item in ipairs(W:WorkspaceGroups()) do
    if item.id==cold and item.saved==saved[cold] and item.name=="Saved group" then listed=true end
  end
  assert(listed,"fixture missing the saved group")
  wm:RefreshMinimizedTabs()
  local entry=menu()["Saved group"]
  assert(entry and entry.state=="Closed","saved group missing from the room menu")
  assert(not buttons[cold] or not buttons[cold]:IsShown(),"saved empty group displayed a shortcut")
  assert(not W.workspaces[cold],"reading the menu allocated a saved group")
  entry.click()
  local group=assert(W.workspaces[cold],"saved group did not allocate on click")
  active(group)
  assert(group.hub:IsShown() and menu()["Saved group"].state=="In main chat")
  click(W.minimizedTab);active(W)
  assert(not group.minimizedTab:IsShown() and menu()["Saved group"].state=="Minimized",
    "empty background group should only be in the menu")
  W:MoveToWorkspace(peer,cold)
  assert(group.minimizedTab:IsVisible(),"first conversation did not restore the group tab")
  group:CloseMessages()
  local launcher=assert(buttons[cold])
  assert(launcher:IsVisible() and not group.minimizedTab:IsShown())
  wm:LayoutRoomTabs(ui.dock,140,60,"frameWidth")
  hiddenTabs(0,guild.minimizedTab,W.minimizedTab,party.minimizedTab,launcher)
  W:MoveToWorkspace(peer,"messages")
  wm:LayoutRoomTabs(ui.dock,140,60,"frameWidth")
  hiddenTabs(0,guild.minimizedTab,party.minimizedTab)
  wm:LayoutRoomTabs(ui.dock,140,900,"frameWidth")
  assert(not launcher:IsShown(),"moving the final conversation left an empty shortcut")
  W:MoveToWorkspace(peer,cold)
  group:CloseMessages()
  assert(launcher:IsVisible() and launcher:GetText()=="Saved group","saved group missing its shortcut")
  click(launcher)
  active(group)
  assert(group.hub:IsShown() and not launcher:IsShown())
  assert(W:RemoveWorkspace(cold))
  assert(not wm.activeRoomTab and not group.inMain,"removed workspace retained the main body")
  assert(not launcher:IsShown() and not group.minimizedTab:IsShown(),"removed group retained dock controls")
  W:OnWindowClosed(peer)
  wm:LayoutRoomTabs(ui.dock,140,520)

  local pcfg=Core.db.profile.partyChat
  local member=currentGuildName
  cfg.enabled,pcfg.enabled,currentGuildName=false,false,nil
  local fallback=menu()
  assert(not fallback.Guild and not fallback.Party and not fallback.Whispers)
  assert(fallback["Window settings"] and type(fallback["Window settings"].click)=="function","no settings fallback when all rooms are unavailable")
  local config=Core:GetModule("Config")
  local inspect,opened=config.InspectWindow
  function config:InspectWindow(window)opened=window end
  fallback["Window settings"].click()
  config.InspectWindow=inspect
  assert(opened=="main","empty room menu missed General settings")
  cfg.enabled,pcfg.enabled,currentGuildName=true,true,member
  click(W.minimizedTab);wm:PopOutRoomTab(W)
  assert(menu().Whispers.state=="Floating")
  fonts.CreateContextMenu=create
end
G:CloseRoom();Party:CloseRoom()
local cfg=Core.db.profile.partyChat
cfg.enabled=false;wm:WindowAvailabilityChanged()
assert(not buttons.party:IsShown(),"disabled Party retained a shortcut")
buttons.party:GetScript("OnClick")(buttons.party,"LeftButton")
assert(not party.hub:IsShown(),"hidden shortcut reopened its room")
cfg.enabled=true;wm:WindowAvailabilityChanged();assert(buttons.party:IsShown())
local member=currentGuildName
currentGuildName=nil;wm:RefreshMinimizedTabs()
assert(not buttons.guild:IsShown(),"guildless player got unusable shortcut")
currentGuildName=member;wm:RefreshMinimizedTabs()
assert(buttons.guild:IsShown())
W:OnWindowClosed(anchor)
assert(not buttons.whispers:IsShown(),"last conversation left a closed Whispers shortcut")

-- Cycling opens the actual unread whisper, preserves readback and drafts,
-- and moves on to another room even when the selected whisper stays unread.
local a,wa=conversation("ChatFrame7","Lina")
local b,wb=conversation("ChatFrame8","Rin")
W:Place(a,"hub",true);W:Place(b,"hub",false)
W:SelectConversation(a,false)
wa.editBox:SetText("Draft for Lina");wb.editBox:SetText("Draft for Rin")
click(W.hubActionButtons.Minimize)
local first,second=W.records[a],W.records[b]
first.unread=1;second.unread=3
wb.slidingMessageFrame.state.scrollAtBottom=false
W:UpdateBadges()
assert(W.minimizedTab.badge:GetText()=="4","Whispers did not total the two conversations")
do
  drain()
  local dock,mixin=ui.dock,Core.Components.ChatDockMixin
  local previous,width={},dock:GetWidth()
  for _,key in ipairs({"ScheduleTabOrder","UpdateTabOrder","LayoutDockedTabs","GetOrderedDockFrames","LayoutTabViewport"}) do
    previous[key]=dock[key] or false
    dock[key]=mixin[key]
  end
  function dock:GetOrderedDockFrames() return {} end
  function dock:LayoutTabViewport() end
  local order,records,saved=W.hubOrder,W.records,Core.db.char.messageWorkspaces
  local groups,visits,sorts=W.WorkspaceGroups,0,0
  Core.db.char.messageWorkspaces={}
  for i=1,8 do Core.db.char.messageWorkspaces["group"..i]={name="Saved "..i} end
  function W:WorkspaceGroups() sorts=sorts+1;return groups(self) end
  W.hubOrder={a,b}
  for i=3,12 do W.hubOrder[i]={} end
  W.records=setmetatable({},{__index=function(_,key)visits=visits+1;return records[key] end})
  local function resize(n)
    dock:SetWidth(n)
    dock:ScheduleTabOrder("frameWidth")
    drain()
  end
  dock:UpdateTabOrder()
  assert(visits==12 and sorts==1,"missing warmup scans")
  visits,sorts=0,0
  for i=1,108 do resize(280+i*4) end
  assert(visits==0 and sorts==0,"width-only scans: "..visits.." visits, "..sorts.." sorts")
  resize(60)
  assert(not W.minimizedTab:IsShown() and shortcut.unreadCount==4)
  dock:ScheduleTabOrder("frameWidth")
  first.unread=2;wm:RefreshMinimizedTabs();drain()
  assert(shortcut.unreadCount==5,"pending width update discarded new unread")
  first.unread=0
  dock:ScheduleTabOrder("frameWidth");dock:ScheduleTabOrder();drain()
  assert(shortcut.unreadCount==3,"coalesced refresh lost read")
  first.unread=1
  dock:ScheduleTabOrder();resize(900)
  assert(W.minimizedTab:IsShown() and W.minimizedTab.unreadCount==4 and shortcut.unreadCount==0)
  assert(visits==36 and sorts==3,"unexpected full refresh count")
  wm.roomTabFontRevision=(wm.roomTabFontRevision or 0)+1
  resize(850)
  assert(visits==48 and sorts==4 and W.minimizedTab.fontRevision==wm.roomTabFontRevision,"width update reused old title metrics")
  W.hubOrder,W.records,W.WorkspaceGroups=order,records,groups
  Core.db.char.messageWorkspaces=saved
  for key,value in pairs(previous) do dock[key]=value or nil end
  dock:SetWidth(width)
  wm:LayoutRoomTabs(dock,140,520)
end
local oldTitle,oldLine=ChatFrame1Tab,GameTooltip.AddLine
ChatFrame1Tab={chatFrame=ChatFrame1,titleIcon=CreateFrame("Frame")}
local hints={}
function GameTooltip:AddLine(line)hints[line]=true end
W.minimizedTab:GetScript("OnEnter")(W.minimizedTab)
assert(hints["Click the bubbles for the next unread room."],"the unread tab did not explain how to cycle")
do
  local events=assert(wm.chatOpacityEvents)
  local function toggleCombat(active)
    hints={}
    combat=active
    events:GetScript("OnEvent")(events,active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
  end
  toggleCombat(true)
  assert(hints["Click the bubbles for the room list."] and not hints["Click the bubbles for the next unread room."],
    "an unread tab still suggested cycling during combat")
  toggleCombat(false)
  assert(hints["Click the bubbles for the next unread room."])
  W.minimizedTab:GetScript("OnLeave")(W.minimizedTab)
  shortcut:GetScript("OnEnter")(shortcut)
  toggleCombat(true)
  assert(hints["Click for the room list."] and not hints["Click for the next unread room or the room list."])
  toggleCombat(false)
  assert(hints["Click for the next unread room or the room list."])
  shortcut:GetScript("OnLeave")(shortcut)
  assert(not wm.combatTooltipOwner,"an exited shortcut retained the tooltip watcher")
end
guild.hubTitleButton:GetScript("OnEnter")()
assert(hints["Drag this title onto General to minimize."],"title did not explain the drop target")
ChatFrame1Tab,GameTooltip.AddLine=oldTitle,oldLine
local oldMin=W:Settings().minimizedPreviews
W:Settings().minimizedPreviews=true
W:QueueMinimizedWhisper(b,false,"Hello")
general.GetTop=function()return UIParent:GetTop()-1 end
wm:RefreshRoomToasts()
local tray=W.minimizedWhisperTray
assert(tray.below==general and tray.points.TOPLEFT.relative==general,"toasts covered General at top")
general.GetTop=function()return UIParent:GetTop()-240 end
wm:RefreshRoomToasts()
assert(not tray.below and tray.points.BOTTOMLEFT.relative==general,"toasts failed to return above General")
general.GetTop=remembered
Party.unread=2;Party:UpdateUnread()
combat=true
assert(not wm:CycleUnreadRooms() and W.tabMinimized and second.unread==3)
combat=false
assert(wm:CycleUnreadRooms() and W.selected==b)
active(W)
assert(first.unread==1 and second.unread==3 and not wb.slidingMessageFrame.state.scrollAtBottom,"cycle read a scrolled conversation")
assert(wm:CycleUnreadRooms() and party.hub:IsShown() and Party.unread==0,"stuck in scrolled Whispers")
active(party)
local wcSettings=W:Settings()
local auto,reveal=wcSettings.autoSelect,wcSettings.showOnIncoming
wcSettings.autoSelect,wcSettings.showOnIncoming=true,true
W:OnNativeMessage(a,ChatTypeInfo.WHISPER.id)
active(party)
assert(first.unread==2 and W.selected==b and W.minimizedTab.badge:GetText()=="5","background whisper stole selection or lost its count")
assert(wm:CycleUnreadRooms() and W.selected==a and first.unread==0 and second.unread==3)
active(W)
assert(W:IsConversationDisplayed(a) and W:IsReading(a) and not W:IsConversationDisplayed(b))
W:OnNativeMessage(a,ChatTypeInfo.WHISPER.id)
assert(first.unread==0 and second.unread==3 and W.selected==a,"live foreground whisper became unread")
wcSettings.autoSelect,wcSettings.showOnIncoming=auto,reveal
assert(wa.editBox:GetText()=="Draft for Lina" and wb.editBox:GetText()=="Draft for Rin","cycle changed drafts")
b.chatTarget="Reused slot"
assert(not wm:CycleUnreadRooms() and W.selected==a,"stale unread cycle selected a reused recipient")
b.chatTarget="Rin"
wb.slidingMessageFrame.state.scrollAtBottom=true
W:CloseMessages()
assert(wm:CycleUnreadRooms() and W.selected==b and second.unread==0 and not wm:CycleUnreadRooms())
active(W)
local c,wc=conversation("ChatFrame9","Liv")
W:Place(c,"hub",false)
for _,frame in ipairs({a,b,c}) do
  W.records[frame].unread=1
  ui:GetChatWindow(frame).slidingMessageFrame.state.scrollAtBottom=false
end
local seen={}
for i=1,3 do
  assert(wm:CycleUnreadRooms() and not seen[W.selected],"cycle skipped a third whisper while reading older messages")
  seen[W.selected]=true
end
assert(seen[a] and seen[b] and seen[c])
W:Settings().minimizedPreviews=oldMin
wm:PopOutRoomTab(W)
W:OnWindowClosed(a);W:OnWindowClosed(b);W:OnWindowClosed(c)

-- A later, explicit Open wins over restoring a tab after combat.
W:Place(anchor,"hub",false)
W:OpenMessages();wm:SetTabMinimized(W,true);W:StartPreview()
combat=true;W:StopPreview()
assert(buttons.whispers:IsVisible() and wm.pendingTabStates[W])
click(buttons.whispers)
assert(not W.hub:IsShown() or W.inMain,"combat click floated Whispers")
combat=false;wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents)
active(W)
wm:PopOutRoomTab(W)
W:OnWindowClosed(anchor)
ui.dock.UpdateTabOrder=updateOrder
""")
    print("Room access passed: shared body selection, native return, pop-out geometry, custom groups, unread cycling, draft and menu ownership.")
