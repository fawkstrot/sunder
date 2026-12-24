from pathlib import Path
from lupa.lua51 import LuaRuntime
from work.whisper_fixture import create_whispers, root

lua = create_whispers()
lua.execute('''
assert(cvars.whisperMode=="popout_and_inline")
local normal={}
assert(filters.CHAT_MSG_WHISPER(normal,"CHAT_MSG_WHISPER","text","sender"))
assert(not filters.CHAT_MSG_WHISPER({chatType="WHISPER"},"CHAT_MSG_WHISPER","text","sender"))
local nativeSoundFrame={chatType="WHISPER"}
filters.CHAT_MSG_WHISPER(nativeSoundFrame,"CHAT_MSG_WHISPER","text","sender")
assert(nativeSoundFrame.tellTimer>now,"native ping was not suppressed")
cfg.replaceNativeSound=false;W:ApplySettings(false,"replaceNativeSound")
assert(nativeSoundFrame.tellTimer==nil,"native ping timer was not restored")
cfg.replaceNativeSound=true
assert(not filters.CHAT_MSG_WHISPER(normal,"CHAT_MSG_WHISPER","text","sender","","","","GM"))
cfg.suppress=false;assert(not filters.CHAT_MSG_WHISPER(normal));cfg.suppress=true
alice,aw=conversation("ChatFrame11","Alice-Realm")
W:OnWindowOpened(alice)
W:OnNativeMessage(alice,1)
drain()
assert(alice.isDocked and W.records[alice].placement=="main")
assert(W.records[alice].unread==1 and aw.tab.count==1 and soundsPlayed==1)
assert(GENERAL_CHAT_DOCK.selected~=alice,"incoming whisper stole selection")
W:OnNativeMessage(alice,1);assert(soundsPlayed==1,"notification cooldown failed")
W:OnNativeMessage(alice,3);assert(soundsPlayed==1,"outgoing reply played a sound")
now=13;W:OnNativeMessage(alice,1);assert(soundsPlayed==2)
cfg.muteInCombat=true;combat=true;now=20;W:OnNativeMessage(alice,1);assert(soundsPlayed==2);combat=false
cfg.muteDND=true;dnd=true;now=25;W:OnNativeMessage(alice,1);assert(soundsPlayed==2);dnd=false
cfg.mode="hub"
bob,bw=conversation("ChatFrame12","Bob-Realm")
local oldPulse=W.PulseHeaderUnread
local pulses=0
function W:PulseHeaderUnread()pulses=pulses+1;oldPulse(self)end
W:OnWindowOpened(bob);W:OnNativeMessage(bob,1)
assert(W.records[bob].pendingUnreadPulse and pulses==0,"an unplaced whisper pulsed the wrong window")
drain()
assert(not W.records[bob].pendingUnreadPulse and pulses==1,"first unread whisper did not pulse after placement")
W.PulseHeaderUnread=oldPulse
assert(W.hub:IsShown() and W.records[bob].placement=="hub" and not bob.isDocked)
assert(bw.editBox:GetParent()==W.hubContent and bw.tab:GetParent()==W.parking)
assert(W.selected==bob and bw.slidingMessageFrame:GetParent()==W.hubContent)
do
 local oldMenu,actions=MenuUtil,{}
 local title,parents
 MenuUtil={CreateContextMenu=function(owner,build)
   parents={}
   local menu={CreateDivider=function()end}
   function menu:CreateTitle(label)title=label end
   function menu:CreateButton(label,action)
     actions[label]=action
     if not action then parents[label]=true end
     return self
   end
   build(owner,menu)
 end}
 W:WorkspaceMenu(W.hub,bob)
 assert(title==W:WorkspaceName(),"Whispers window menu has no title")
 assert(not actions["Open Whispers"] and not actions["Move to Whispers"],"Whispers offered itself as a destination")
 assert(actions["New whisper group"] and not parents["Whisper groups"],"Only choice needs an extra submenu")
 local reply,detach=assert(actions["Reply to this person"]),assert(actions["Detach selected conversation"])
 assert(not actions["Close window"] and actions["Minimize to General"],"primary Whispers can only minimize")
 assert(not W.hubActionButtons.Detach:IsShown() and not W.hubActionButtons.Reply:IsShown())
 W.selected=nil
 reply();detach()
 assert(not W.selected and W.records[bob].placement=="hub","stale conversation menu acted on prior selection")
 W.selected=bob
 local oldSelect,oldMove=W.SelectConversation,W.MoveToWorkspace
 local replied,moved
 function W:SelectConversation(frame,focus)replied=frame==bob and focus end
 function W:MoveToWorkspace(frame,id)moved=frame==alice and id=="messages" end
 reply();assert(replied,"valid reply did not focus its conversation")
 W:WorkspaceMenu(W.hub,alice)
 actions["Move to Whispers"]()
 assert(moved,"native tab lost its group destinations")
 W.SelectConversation,W.MoveToWorkspace=oldSelect,oldMove
 MenuUtil=oldMenu
end
cara,cw=conversation("ChatFrame13","Cara-Realm")
do
 local badge=W.conversationNavigation.all
 local add,lines=GameTooltip.AddLine,{}
 function GameTooltip:AddLine(text)lines[#lines+1]=text end
 assert(badge:IsVisible() and badge:GetText()=="1","expected visible Whispers unread counter")
 badge:GetScript("OnEnter")(badge)
 assert(lines[1]=="1 unread message")
 lines={}
 W:OnWindowOpened(cara);W:OnNativeMessage(cara,1);drain()
 assert(W.selected==bob and not cw.slidingMessageFrame:IsShown(),"new conversation replaced current reading")
 assert(W.records[cara].unread==1)
 assert(badge:GetText()=="2")
 assert(lines[1]=="2 unread messages" and GameTooltip:IsOwned(badge) and GameTooltip:IsShown(),
   "incoming whisper left the hovered counter stale")
 lines={}
 W:OnNativeMessage(cara,1);drain()
 assert(W.records[cara].unread==2 and badge:GetText()=="3" and lines[1]=="3 unread messages",
   "a second whisper from the same sender left the hovered counter stale")
 badge:GetScript("OnLeave")(badge)
 assert(not GameTooltip:IsShown())
 GameTooltip.AddLine=add
end
W:SelectConversation(cara,false)
assert(W.selected==cara and cw.slidingMessageFrame:IsShown() and not bw.slidingMessageFrame:IsShown())
assert(W.records[cara].unread==0 and lastInput==cw.editBox)
W:SelectConversation(cara,true);assert(repliedTo==cara)
cw.editBox:SetText("For Cara")
bw.editBox:SetText("For Bob")
W:Place(cara,"detached",true);drain()
assert(W.records[cara].placement=="detached" and cw.slidingMessageFrame:GetParent()==cw.detachedLayout.container)
assert(cw.slidingMessageFrame:IsVisible(),"detaching the selected conversation hid its transcript")
assert(W.selected==bob and bw.slidingMessageFrame:IsVisible(),"the remaining conversation disappeared")
assert(cw.editBox:GetText()=="For Cara" and bw.editBox:GetText()=="For Bob")
assert(not bw.editBox:HasFocus() and lastInput==cw.editBox)
local wm=Core.Components.WindowManager
local slot=cara:GetName()
local identity=wm:SizeWindow(slot).token
local originalWidth=wm:WindowSize("messages")
assert(wm:MatchWindowSize("messages",slot,"width",true))
assert(not wm:CanEditSizeAxis("messages","width"))
cara:SetSize(642,357)
W:Place(cara,"hub",true);drain()
assert(wm:CanEditSizeAxis("messages","width"),"regrouping kept a detached owner")
W:SelectConversation(bob,false)
assert(not cw.slidingMessageFrame:IsShown())
cw.slidingMessageFrame.state.scrollAtBottom=false
W:OnNativeMessage(cara,1)
assert(W.records[cara].unread==1)
W:Place(cara,"detached",true);drain()
assert(cw.slidingMessageFrame:IsVisible(),"detaching a background conversation hid its transcript")
assert(W.selected==bob and bw.slidingMessageFrame:IsVisible())
assert(cw.editBox:GetText()=="For Cara" and bw.editBox:GetText()=="For Bob")
assert(W.records[cara].unread==1,"detaching acknowledged messages while scrolled back")
cw.slidingMessageFrame.state.scrollAtBottom=true
assert(wm:SizeWindow(slot).token~=identity,"regrouping retained a stale native target")
assert(cara:GetWidth()==642 and cara:GetHeight()==357,"detaching again lost the last live dimensions")
assert(wm:SetWindowDimension("messages","width",originalWidth))
local showIncoming=cfg.showOnIncoming
cfg.showOnIncoming=false
W:Place(cara,"detached",false)
assert(not cw.slidingMessageFrame:IsVisible(),"automatic placement ignored the hidden-on-arrival preference")
W:SelectConversation(cara,false)
assert(cw.slidingMessageFrame:IsVisible() and W.records[cara].unread==0)
cfg.showOnIncoming=showIncoming
W:Place(cara,"hub",true);drain()
assert(cw.editBox:GetParent()==W.hubContent and not cw.detachedLayout.container:IsShown())
Core.sunderMoverUnlocked=true;W:SetHubEditMode(true)
local handle=W.hubResize
handle.scripts.OnMouseDown(handle,"LeftButton")
cursorX,cursorY=200,50;handle:UpdateResize();handle:FinishResize();drain()
assert(cfg.hubWidth==640 and cfg.hubHeight==390,"hub resize did not save")
Core.sunderMoverUnlocked=false;W:SetHubEditMode(false)
W.hubOverlay.scripts.OnDragStart();assert(not W.hubMoving,"locked hub moved")
cfg.keepMessagesOpen=false;cfg.keepUnread=false;cfg.holdTime=5;cfg.fadeTime=0.5
now=200;W:Tick();assert(not W.hub:IsShown(),"inactive group did not hide")
W:OnNativeMessage(bob,1);assert(W.hub:IsShown() and W.selected==cara,"incoming reveal stole active conversation")
cfg.keepUnread=true;now=500;W:Tick();assert(W.hub:IsShown(),"unread conversation faded away")
W:MarkRead(bob);W:MarkRead(cara)
cw.slidingMessageFrame.state.scrollAtBottom=false
W:OnNativeMessage(cara,1);W:Tick();assert(W.records[cara].unread==1,"reading history cleared new unread messages")
cw.slidingMessageFrame.state.scrollAtBottom=true
W:Tick();assert(W.records[cara].unread==0)
local oldTab=W.hubTabs[cara]
FCF_Close(cara);assert(not W.records[cara] and not W.hubTabs[cara])
cara.inUse=true;cara.chatTarget="Dora-Realm";cw.active=true;cw.tab.Text:SetText("Dora-Realm")
W:OnWindowOpened(cara);drain()
assert(W.hubTabs[cara]==oldTab and W.records[cara].key=="dora-realm","pooled conversation retained old identity or leaked a new tab")
secret={}
bn,bnw=conversation("ChatFrame14",secret,"BN_WHISPER")
W:OnWindowOpened(bn);drain();assert(W.records[bn].key==nil)
do
  local target,original,account=bob.chatTarget,bw.tab.Text:GetText(),bnw.tab.Text:GetText()
  local readable=canaccessvalue
  function canaccessvalue(value) return readable(value) and value~="Restricted label" end
  bob.chatTarget=secret
  local function checkLabels(native,expected)
    bw.tab.Text:SetText(native);bnw.tab.Text:SetText(native)
    assert(W:ConversationName(bob)==expected and W:ConversationName(bn)==expected,
      "Restricted or blank native text escaped into a conversation name")
    local labels={}
    for _,entry in ipairs(W:ConversationEntries(false)) do labels[entry.value]=entry.name end
    assert(labels[bob]==expected and labels[bn]=="BN · "..expected,"Picker lost a readable label or its account prefix")
    assert(bob.chatTarget==secret and bn.chatTarget==secret,"Presentation replaced a native recipient")
  end
  checkLabels(secret,"Whisper")
  checkLabels("Restricted label","Whisper")
  checkLabels("  ","Whisper")
  checkLabels("Visible name","Visible name")
  canaccessvalue=readable
  bob.chatTarget=target;bw.tab.Text:SetText(original);bnw.tab.Text:SetText(account)
end
W:Save();assert(Core.db.char.whisperLayouts["dora-realm"] and not Core.db.char.whisperLayouts[secret])
cfg.enabled=false;W:ApplySettings(false);drain()
assert(cvars.whisperMode=="inline" and not filters.CHAT_MSG_WHISPER(normal),"disable did not restore native delivery")
assert(bob.isDocked and cara.isDocked and bn.isDocked)
local schema=Core.features.whispers.buildOptions()
assert(schema.args.routing and schema.args.visibility and schema.args.notifications and schema.args.display)
assert(schema.args.notifications.args.customSound.validate(nil,"Interface\\\\AddOns\\\\Mine\\\\ping.ogg")==true)
assert(type(schema.args.notifications.args.customSound.validate(nil,"C:/bad.exe"))=="string")
cfg.enabled=true;cfg.mode="hub"
erin,ew=conversation("ChatFrame15","Erin-Realm")
function erin:IsProtected() return true end
combat=true;W:OnWindowOpened(erin);drain()
assert(erin.isDocked and W.deferredPlacements[erin],"protected placement was not deferred")
combat=false;W:Tick();drain()
assert(W.records[erin].placement=="hub" and not erin.isDocked,"placement did not resume after combat")
local pooled,pw=conversation("ChatFrame16","Old-Realm")
Core.db.char.whisperLayouts["old-realm"]={placement="detached"}
W:OnWindowOpened(pooled)
FCF_Close(pooled)
pooled.inUse=true;pooled.chatTarget="New-Realm";pw.active=true
W:OnWindowOpened(pooled)
local originalPlace=W.Place
local placements=0
function W:Place(frame,...)
  if frame==pooled then placements=placements+1 end
  return originalPlace(self,frame,...)
end
drain()
assert(placements==1 and W.records[pooled].key=="new-realm","stale deferred callback acted on a reused frame")
''')
print('Whisper checks passed: native filters/GM exceptions, sounds/throttling/mutes, no focus stealing, main/hub/detached transitions, individual inputs, hub resizing/lock, inactivity/unread/readback, frame pooling, restricted identities, persistence and feature disable.')

create_whispers().execute("""
local wm=Core.Components.WindowManager
function W:PreviewSettingsChanged() end
local group=W:CreateWorkspace("First")
local id=group.hostId
wm:ToggleMaximized(group)
assert(group.maximized and W:RemoveWorkspace(id))
local replacement=W:CreateWorkspace("Replacement")
assert(replacement==group and not replacement.maximized,"replacement inherited maximize state")
wm:ToggleMaximized(replacement)
assert(replacement.maximized and replacement:HubSettings().roomRestore.hubWidth==540)
wm:ToggleMaximized(replacement)

W:EnsureHub()
W.hub:Show()
local first=Core.db.profile
local second=clone(first)
function Core.db:GetCurrentProfile() return self.profile==first and "First" or "Second" end
local function switch(profile)
  Core.db.profile=profile
  wm:ChangeSizeProfile("OnProfileChanged")
  W:ApplySettings(true)
end
wm:ToggleMaximized(W)
local normal=first.whispers.roomRestore.hubWidth
switch(second)
assert(not W.maximized,"new profile inherited maximize state")
switch(first)
assert(W.maximized,"returning profile forgot maximize state")
wm:ToggleMaximized(W)
assert(W.hub:GetWidth()==normal,"returning profile lost restore size")
assert(wm:MatchWindowSize(id,"messages","width",true))
switch(second)
assert(wm:SetWindowDimension(id,"width",654))
switch(first)
assert(wm:WindowSize(id)==normal,"relocation did not resume saved match")
""")
