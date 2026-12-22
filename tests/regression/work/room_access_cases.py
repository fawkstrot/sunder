"""Exercise the live Party, Guild and Whispers shells from the Party integration fixture."""


def verify_room_access(lua):
    lua.execute("""
local wm,ui=Core.Components.WindowManager,Core:GetModule("UIManager")
local G,W=Core:GetModule("GuildChat"),Core:GetModule("Whispers")
local guild,party=G.room,Party.room
local general=ui.container
W:CloseMessages();G:CloseRoom();Party:CloseRoom()
wm:RefreshMinimizedTabs()
local strip=assert(wm.minimizedStrip)
local buttons=assert(wm.roomLaunchers,"closed windows have no return path")
local function click(b) assert(b:IsVisible());b:GetScript("OnClick")(b,"LeftButton") end
local function openAll()
  for _,id in ipairs({"whispers","guild","party"}) do
    local button=assert(buttons[id],id)
    click(button)
    assert(not button:IsShown(),"duplicate "..id)
  end
end
assert(strip:IsShown() and not strip:GetScript("OnUpdate"))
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
assert(W.hub:IsShown() and guild.hub:IsShown() and party.hub:IsShown() and not strip:IsShown())
assert(partyOpens==n,"reopening Party created a native slot")
for _,host in ipairs({W,guild,party}) do
  host:LayoutHeaderStrip()
  local action=host.hubActionButtons.Minimize
  click(action)
  assert(host.tabMinimized and host.minimizedTab:IsShown())
end
assert(not buttons.guild:IsShown() and not buttons.whispers:IsShown() and not buttons.party:IsShown())
local remembered=general.GetTop
general.GetTop=function()return UIParent:GetTop()-1 end
wm:RefreshMinimizedTabs()
assert(strip.points.TOPLEFT and strip.points.TOPLEFT.rpoint=="BOTTOMLEFT","strip off screen at top")
general.GetTop=function()return UIParent:GetTop()-150 end
wm:RefreshMinimizedTabs()
assert(strip.points.BOTTOMLEFT and strip.points.BOTTOMLEFT.rpoint=="TOPLEFT","strip failed to return above")
general:Hide();assert(not strip:IsShown())
general:Show();assert(strip:IsShown())
general.GetTop=remembered
G.unread=2;Party.unread=7
G:UpdateUnread();Party:UpdateUnread()
assert(wm:CycleUnreadRooms() and G.unread==0 and Party.unread==7 and party.tabMinimized)
assert(wm:CycleUnreadRooms() and Party.unread==0 and not party.tabMinimized)
assert(not wm:CycleUnreadRooms() and W.tabMinimized,"empty cycle opened a room")
click(W.minimizedTab)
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
wm:PositionRoomTabs()
local tray=W.minimizedWhisperTray
assert(tray.below==strip and tray.points.TOPLEFT.relative==strip,"toasts covered General at top")
general.GetTop=function()return UIParent:GetTop()-240 end
local oldTop=strip.GetTop
strip.GetTop=function()return general:GetTop()+strip:GetHeight()+2 end
wm:PositionRoomTabs()
assert(not tray.below and tray.points.BOTTOMLEFT.relative==strip,"toasts failed to return above the strip")
strip.GetTop, general.GetTop=oldTop,remembered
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
