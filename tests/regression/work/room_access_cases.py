"""Exercise the live Party, Guild and Whispers shells from the Party integration fixture."""


def verify_room_access(lua):
    lua.execute("""
local wm,ui=Core.Components.WindowManager,Core:GetModule("UIManager")
local G,W=Core:GetModule("GuildChat"),Core:GetModule("Whispers")
local guild,party=G.room,Party.room
local general=ui.container
W:CloseMessages();G:CloseRoom();Party:CloseRoom()
wm:RefreshMinimizedTabs()
local shortcut=assert(wm.roomShortcut)
local buttons=assert(wm.roomLaunchers,"closed windows have no return path")
local function click(b) assert(b:IsVisible());b:GetScript("OnClick")(b,"LeftButton") end
local function openAll()
  for _,id in ipairs({"whispers","guild","party"}) do
    local button=assert(buttons[id],id)
    click(button)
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
G:CloseRoom()
assert(not wm:CycleUnreadRooms() and not Party.frame,"unread without a receiver created an empty room")
Party.unread=0
Party.room,Party.frame=partyHost,partyFrame
Party:RefreshRoster()
local whisperLabel=buttons.whispers:GetFontString()
local width=whisperLabel.GetUnboundedStringWidth
local measured=0
whisperLabel.GetUnboundedStringWidth=function(self)measured=measured+1;return self:GetStringWidth()end
for i=1,10 do wm:RefreshMinimizedTabs() end
assert(measured==0,"unchanged closed shortcuts remeasured text on every incoming event")
whisperLabel.GetUnboundedStringWidth=width
local n=partyOpens
openAll()
assert(W.hub:IsShown() and guild.hub:IsShown() and party.hub:IsShown())
for _,host in ipairs({W,guild,party}) do
  assert(not host.minimizedTab:IsShown(),"floating room kept a duplicate tab")
end
assert(partyOpens==n,"reopening Party created a native slot")
for _,host in ipairs({W,guild,party}) do
  host:LayoutHeaderStrip()
  local action=host.hubActionButtons.Minimize
  click(action)
  assert(host.tabMinimized and host.minimizedTab:IsShown())
end
assert(not buttons.guild:IsShown() and not buttons.whispers:IsShown() and not buttons.party:IsShown())
local remembered=general.GetTop
general:Hide();assert(not shortcut:IsVisible() and not guild.minimizedTab:IsVisible())
general:Show();assert(shortcut:IsVisible() and guild.minimizedTab:IsVisible())
G.unread=2;Party.unread=7
G:UpdateUnread();Party:UpdateUnread()
assert(wm:CycleUnreadRooms() and G.unread==0 and Party.unread==7 and party.tabMinimized)
assert(wm:CycleUnreadRooms() and Party.unread==0 and not party.tabMinimized)
assert(not wm:CycleUnreadRooms() and W.tabMinimized,"empty cycle opened a room")
click(W.minimizedTab)
do
  W:CloseMessages()
  wm:SetTabMinimized(guild,true)
  local fonts=Core:GetModule("Fonts")
  local create=fonts.CreateContextMenu
  local entries={}
  function fonts:CreateContextMenu(owner,build)
    assert(owner==shortcut)
    local menu={}
    function menu:CreateButton(label,callback)
      local room,state=label:match("^(.-)%s*·%s*(%a+)")
      if label=="Window settings" then room=label end
      if room then
        assert(not entries[room],"duplicate room menu entry")
        entries[room]={state=state,click=callback}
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
  assert(stale.Guild.state=="Minimized" and stale.Whispers.state=="Closed" and stale.Party.state=="Open")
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
  assert(guild.tabMinimized and G.unread==1,"right-click consumed unread instead of opening the menu")
  unread.click()
  assert(guild.hub:IsShown() and not guild.tabMinimized,"room menu did not restore Guild")
  menu().Whispers.click()
  assert(W.hub:IsShown(),"room menu did not open Whispers")
  menu().Party.click()
  assert(party.hub:IsShown() and not party.tabMinimized,"menu closed an open Party")
  wm:LayoutRoomTabs(ui.dock,140,900)
  local original=W:CreateWorkspace("Guild friends")
  local id=original.hostId
  original:CloseMessages()
  local old=menu()["Guild friends"]
  assert(old and old.state=="Closed")
  local firstLauncher=buttons[id]
  assert(firstLauncher and firstLauncher:IsVisible() and not firstLauncher.badge:IsShown(),"closed custom room missing a quiet shortcut")
  assert(W:RemoveWorkspace(id))
  assert(not firstLauncher:IsShown(),"removed custom room left a shortcut")
  local replacement=W:CreateWorkspace("Raid friends")
  assert(replacement==original and replacement.hostId==id,"fixture missed pooled group reuse")
  replacement:CloseMessages()
  old.click()
  assert(not replacement.hub:IsShown(),"stale menu reopened a replacement group with the same ID and shell")
  local borrowed=buttons[id]
  assert(borrowed==firstLauncher,"pooled workspace discarded its reusable launcher")
  assert(borrowed:IsVisible() and borrowed:GetText()=="Raid friends","reused launcher retained the previous label")
  click(borrowed)
  assert(replacement.hub:IsShown() and not borrowed:IsShown(),"launcher did not open its current group")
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
  local launcher=buttons[cold]
  assert(launcher and launcher:IsVisible() and launcher:GetText()=="Saved group","saved group missing its shortcut")
  assert(not W.workspaces[cold],"reading the menu allocated a saved group")
  entry.click()
  local group=assert(W.workspaces[cold],"saved group did not allocate on click")
  assert(group.hub:IsShown() and not launcher:IsShown() and menu()["Saved group"].state=="Open")
  wm:SetTabMinimized(group,true)
  assert(group.minimizedTab:IsVisible() and not launcher:IsShown())
  group:CloseMessages()
  assert(launcher:IsVisible() and not group.minimizedTab:IsShown())
  click(launcher)
  assert(group.hub:IsShown() and not launcher:IsShown())
  assert(W:RemoveWorkspace(cold))
  assert(not launcher:IsShown() and not group.minimizedTab:IsShown(),"removed group retained dock controls")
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
local oldTitle,oldLine=ChatFrame1Tab,GameTooltip.AddLine
ChatFrame1Tab={chatFrame=ChatFrame1,titleIcon=CreateFrame("Frame")}
local hints={}
function GameTooltip:AddLine(line)hints[line]=true end
W.minimizedTab:GetScript("OnEnter")(W.minimizedTab)
assert(hints["Click General’s icon for the next unread room."],"the unread tab did not explain how to cycle")
W.minimizedTab:GetScript("OnLeave")(W.minimizedTab)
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
assert(wm:CycleUnreadRooms() and W.selected==b and W.hub:IsShown() and not W.tabMinimized)
assert(first.unread==1 and second.unread==3 and not wb.slidingMessageFrame.state.scrollAtBottom,"cycle read a scrolled conversation")
assert(wm:CycleUnreadRooms() and party.hub:IsShown() and Party.unread==0,"stuck in scrolled Whispers")
assert(wm:CycleUnreadRooms() and W.selected==a and first.unread==0 and second.unread==3)
assert(wa.editBox:GetText()=="Draft for Lina" and wb.editBox:GetText()=="Draft for Rin","cycle changed drafts")
b.chatTarget="Reused slot"
assert(not wm:CycleUnreadRooms() and W.selected==a,"stale unread cycle selected a reused recipient")
b.chatTarget="Rin"
wb.slidingMessageFrame.state.scrollAtBottom=true
W:CloseMessages()
assert(wm:CycleUnreadRooms() and W.selected==b and second.unread==0 and not wm:CycleUnreadRooms())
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
W:OnWindowClosed(a);W:OnWindowClosed(b);W:OnWindowClosed(c)

-- A later, explicit Open wins over restoring a tab after combat.
W:OpenMessages();wm:SetTabMinimized(W,true);W:StartPreview()
combat=true;W:StopPreview()
assert(buttons.whispers:IsVisible() and wm.pendingTabStates[W])
click(buttons.whispers)
assert(W.hub:IsShown())
combat=false;wm.tabStateEvents:GetScript("OnEvent")(wm.tabStateEvents)
assert(W.hub:IsShown() and not W.tabMinimized,"queued state overrode explicit Open")
""")
    print("Room access passed: direct reopen, shared actions, active tabs, placement, unread cycling and availability.")
