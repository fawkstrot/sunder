exec(open('work/test_preview_repair.py', encoding='utf-8').read())
lua.execute('''
cfg.enabled=true;cfg.favoritesSeparate=true;cfg.mode="hub";cfg.visibility="always"
function bw.slidingMessageFrame:SetScrollPosition(index,offset) self.state.scrollIndex=index;self.state.messageOffset=offset end
W:ClearPreviewData()
local originalGroups,previousMenu=Core.db.char.messageWorkspaces,MenuUtil
local groups={group1={name="Messages 1"},group2={name="Messages"},group3={name="Messages 9"},
  group4={name="alpha"},favorites={name="Retired"},guild={name="Reserved"}}
Core.db.char.messageWorkspaces=groups
local labels
MenuUtil={CreateContextMenu=function(owner,build)
  labels={}
  build(owner,{CreateTitle=function() end,CreateDivider=function() end,
    CreateButton=function(menu,label)
      local destination=label:match("^Move to (.+)")
      if destination and destination~="Whispers" then labels[#labels+1]=destination end
      return menu
    end})
end}
W:WorkspaceMenu(W.hub,bob)
assert(table.concat(labels,"/")=="alpha/Messages/Messages 9/Whispers 1","Real destinations: "..table.concat(labels,"/"))
groups.group5,groups.group6,groups.bad={},{name=23},true
W:StartPreview()
W:PreviewConversationMenu(W.previewTabs[1],W.previewConversations[1])
assert(table.concat(labels,"/")=="alpha/Messages/Messages 9/Whispers 1/Whispers 5/Whispers 6",
  "Sample destinations: "..table.concat(labels,"/"))
assert(not W.workspaces.group1 and groups.group1.name=="Messages 1","Menu changed a saved group")
W:ClearPreviewData()
Core.db.char.messageWorkspaces,MenuUtil=originalGroups,previousMenu
local name=string.rep("a",31).."雪"
local one=W:CreateWorkspace("  "..name.."Z")
assert(one:HubSettings().name==name,"Creation split a UTF-8 name or exceeded 32 characters")
one:HubSettings().name="Messages 1"
assert(one:WorkspaceName()=="Whispers 1" and one:HubSettings().name=="Messages 1","Legacy label changed saved data")
one:HubSettings().name={}
assert(one:WorkspaceName()=="Whispers 1","Malformed names need a usable window title")
one:RenameWorkspace("Raid team")
local two=W:CreateWorkspace("Messages")
assert(two:WorkspaceName()=="Messages","A custom name was treated as the main window default")
local nickname=string.rep("é",31).."🌊"
two:RenameWorkspace(nickname.."Z")
assert(two:HubSettings().name==nickname,"Rename discarded or split non-ASCII characters")
two:RenameWorkspace("Trading")
assert(one~=W and one~=two and one.hub~=W.hub and one.hub~=two.hub,"window state fell through to main hub")
W:MoveToWorkspace(bob,one.hostId)
W:MoveToWorkspace(cara,two.hostId)
assert(one.selected==bob and two.selected==cara and W.selected~=bob,"selection leaked between groups")
assert(bw.slidingMessageFrame:GetParent()==one.hubContent and cw.slidingMessageFrame:GetParent()==two.hubContent)
assert(bw.editBox.sunderParent==one.hubContent or bw.editBox.layoutParent==one.hubContent or bw.editBox:GetParent()==one.hubContent)
assert(W:IsReading(bob) and W:IsReading(cara),"independent visible conversations not considered read")
one.hub:Hide();assert(not W:IsReading(bob) and W:IsReading(cara))
W:SelectConversation(bob,false);assert(one.hub:IsShown())
bw.slidingMessageFrame.state.scrollIndex=9;bw.slidingMessageFrame.state.messageOffset=4
W:MoveToWorkspace(bob,two.hostId)
assert(not one.hubTabs[bob] and two.hubTabs[bob] and two.selected==bob)
assert(bw.slidingMessageFrame.state.scrollIndex==9 and bw.slidingMessageFrame.state.messageOffset==4,"group move lost scrollback")
W:ToggleFavorite(bob)
assert(W:IsFavorite(bob) and W.records[bob].workspace==two.hostId and two.hubTabs[bob])
assert(Core.db.char.whisperFavorites[W.records[bob].key]==bob.chatTarget)
W:Save();assert(Core.db.char.whisperLayouts[W.records[bob].key].workspace==two.hostId)
W:ToggleFavorite(bob)
assert(not W:IsFavorite(bob) and W.records[bob].workspace==two.hostId)
W:Place(bob,"detached",true);assert(not W.hubTabs[bob] and W.records[bob].placement=="detached")
W:MoveToWorkspace(bob,one.hostId)
Core.sunderMoverUnlocked=true;W:SetHubEditMode(true)
assert(one.hubOverlay:IsShown() and two.hubOverlay:IsShown())
-- Exercise the compatibility fallback without engine movement methods.
one.hub.StartMoving=false;one.hub.StopMovingOrSizing=false
cursorX,cursorY=100,100;one:BeginHubMove();cursorX,cursorY=140,120;one:UpdateHubMove()
local point,_,_,x,y=one.hub:GetPoint()
assert(point=="TOPLEFT" and x==40 and y==20,"cursor-based group movement lost its anchor or delta")
Core.sunderMoverUnlocked=false;W:SetHubEditMode(false)
assert(not one.hubOverlay:IsShown() and not two.hubOverlay:IsShown())
assert(not one.hubMoving and one:HubSettings().hubX==40,"locking did not finish/save a group move")
one.hub:SetSize(700,450);one:SaveHubGeometry()
assert(one:HubSettings().hubWidth==700 and two:HubSettings().hubWidth~=700)
local id=one.hostId
local layouts,order=Core.db.char.chatWindowGroups,Core.db.char.chatMainOrder
local other={active=id,members={id,"guild","whispers"}}
Core.db.char.chatWindowGroups={Other={other},Another={{active="party",members={"party",id}}}}
Core.db.char.chatMainOrder={Other={"guild",id,"whispers"}}
W:RemoveWorkspace(id)
assert(other.active=="guild" and table.concat(other.members,",")=="guild,whispers"
  and #Core.db.char.chatWindowGroups.Another==0 and table.concat(Core.db.char.chatMainOrder.Other,",")=="guild,whispers",
  "Deletion left a reusable workspace ID in another profile")
Core.db.char.chatWindowGroups,Core.db.char.chatMainOrder=layouts,order
assert(W.records[bob].workspace=="messages" and not W.workspaces[id] and not Core.db.char.messageWorkspaces[id])
local recycled=W:CreateWorkspace("Reused")
assert(recycled==one,"removed group leaked a replacement shell")
assert(recycled.hubTitle:GetText()=="Reused","Reused window retained its old title: "..tostring(recycled.hubTitle:GetText()))
assert(not recycled.hubChrome.selectionLine and not recycled.hubChrome.selectionLight)
recycled:RenameWorkspace("Renamed")
assert(recycled.hubTitle:GetText()=="Renamed","Renaming an empty group left its visible title stale")
assert(not recycled.hubChrome.selectionLine,"rename created a floating selection line")
local oldWidth=recycled.hub:GetWidth()
recycled.hub:SetWidth(320)
recycled:RenameWorkspace(string.rep("W",32))
local left=recycled.hubTitle.points.LEFT.x
local available=recycled.hub:GetWidth()-left-recycled.headerActionWidth
assert(recycled.hubTitle:GetWidth()<=available and not recycled.hubChrome.selectionLine,
 ("long group title reached the action buttons (title %s, left %s, available %s, frame %s)"):format(
 recycled.hubTitle:GetWidth(),left,available,recycled.hub:GetWidth()))
recycled.hub:SetWidth(oldWidth)
recycled:RenameWorkspace("Reused")
combat=true;local originalGroup=W.records[erin].workspace
W:MoveToWorkspace(erin,two.hostId)
assert(W.records[erin].workspace==originalGroup and W.deferredPlacements[erin].workspace==two.hostId)
combat=false;W:Tick();assert(W.records[erin].workspace==two.hostId and two.hubTabs[erin])
cfg.enabled=false;W:ApplySettings(false)
for _,host in pairs(W.workspaces) do assert(not host.hub:IsShown()) end
assert(bob.isDocked and cara.isDocked and erin.isDocked,"disable stranded conversations in groups")
''')
print('Workspace checks passed: independent windows/selection/editors, moving and detaching with scrollback, persistent favorites/contact roster, per-window geometry, unified locks, safe group removal/frame reuse, protected moves and feature disable.')

# Exercise the full reply and toast adapters without changing the legacy fixture above.
from work.room_fixture import create_room
create_room().execute("""
local wm=Core.Components.WindowManager
cfg.conversationLayout="tabs";W:RefreshHubStyle()
local person,target=conversation("ChatFrameWindowGroupPeer","Peer-Realm")
W:OnWindowOpened(person);drain();W:MoveToWorkspace(person,"messages")
local other=W:CreateWorkspace("Team")
assert(W:SingleRowHeader())
assert(wm:JoinWindows(other,W))
assert(wm:SelectGroupTab(other) and wm:IsParked(W))
assert(not W:IsReading(person) and not W:IsConversationDisplayed(person,true),"Parked member retained input or read eligibility")
-- A temporary window can already be visible before its first placement.
local unplaced,native=conversation("ChatFrameBeforePlace","Early-Realm")
unplaced.isDocked=false
W:Record(unplaced)
assert(native.slidingMessageFrame:IsVisible() and not W:IsReading(unplaced) and not W:IsConversationDisplayed(unplaced),
  "First whisper acknowledged before reaching its parked workspace")
W:OnWindowClosed(unplaced)
cfg.autoSelect,cfg.showOnIncoming,cfg.minimizedPreviews=true,true,true
W.minimizedWhispers={}
target.editBox:SetText("Waiting draft")
W:OnNativeMessage(person,ChatTypeInfo.WHISPER.id,{nil,"Incoming"})
W:Tick()
assert(wm:IsParked(W) and wm:GroupTabInfo(W).unread==1 and #W.minimizedWhispers==1)
assert(target.editBox:GetText()=="Waiting draft" and W.hub:IsShown() and not W.hub:IsVisible())
local _,source=conversation("ChatFrameWindowGroupSource","General","SAY")
local box=source.editBox
box.focus=true;box:SetText("Draft")
function box:GetChatType() return "WHISPER" end
function box:GetTellTarget() return "Peer-Realm" end
function source.slidingMessageFrame:SetTyping(value) self.typing=value end
combat=true;W:RouteReplyEditor(box)
assert(wm:IsParked(W) and box:GetParent()==ui.container and not target.replyEditBox and not wm.pendingRoomAction)
combat=false;W:RouteReplyEditor(box)
assert(not wm:IsParked(W) and target.replyEditBox==box and box:GetParent()==W.hubContent)
assert(not W:SingleRowHeader() and W:ContentTop()==W:HeaderHeight() and not W.conversationNavigation:IsShown(),
  "Conversation controls overlap shared window tabs")
assert(box:HasFocus() and box:GetText()=="Draft")
box.focus=false;W:ReleaseReplyEditor(box,true);W:Tick()
assert(#W.minimizedWhispers==0 and W.records[person].unread==0 and target.editBox:GetText()=="Waiting draft")
assert(wm:SelectGroupTab(other))
W:OnNativeMessage(person,ChatTypeInfo.WHISPER.id,{nil,"Next"})
W:OpenMinimizedWhisper(W.minimizedWhispers[1])
assert(not wm:IsParked(W) and #W.minimizedWhispers==0 and W.records[person].unread==0)
local methods=getmetatable(UIParent).__index
function methods:SetAutoFocus(value) self.autoFocus=value end
function methods:SetMaxLetters(value) self.maxLetters=value end
function methods:SetFocus() self.focus=true end
function methods:ClearFocus() self.focus=false end
local function clickWhispers()
  local tab=W.groupTabButton
  assert(tab:IsVisible())
  tab:GetScript("OnClick")(tab,"LeftButton")
end
W:SetMinimized(true,true)
clickWhispers()
assert(not W.minimized and not (W.conversationPicker and W.conversationPicker:IsShown()),"First click should only expand")
clickWhispers()
local picker=assert(W.conversationPicker,"The selected Whispers tab did not open the conversation picker")
assert(picker:IsVisible() and select(2,picker:GetPoint())==W.groupTabButton and picker.rows[1].entry.value==person,
  "Picker did not use the visible grouped title and live person")
picker:Hide()
local left,right=W:CreateWorkspace("Left"),W:CreateWorkspace("Right")
assert(wm:JoinWindows(left,right) and wm:SelectGroupTab(other))
W:StartPreview()
assert(W.previewActive and not W.tabGroup and other.hub:IsVisible())
assert(wm:SelectGroupTab(right),"Could not change the independent window during preview")
W:OnNativeMessage(person,ChatTypeInfo.WHISPER.id,{nil,"While previewing"})
assert(not W.previewActive and W.tabGroup and W.tabGroup==other.tabGroup and wm:IsParked(W),
  "Preview did not immediately return the borrowed workspace to its background tab")
assert(wm:GroupTabInfo(W).unread==1 and #W.minimizedWhispers==1 and not W:IsReading(person),
  "Incoming whisper was acknowledged before the background tab was restored")
assert(right.tabGroup.active==right and target.editBox:GetText()=="Waiting draft")
drain()
assert(wm:IsParked(W) and W.records[person].unread==1,"Deferred restore changed the unread conversation")
W:StartPreview()
assert(W.previewActive and not W.tabGroup)
combat=true
W:OnNativeMessage(person,ChatTypeInfo.WHISPER.id,{nil,"During combat"})
assert(not W.previewActive and not W:IsReading(person) and W.records[person].unread==2,
 "Ending a preview in combat lost the hidden whisper")
combat=false
drain()
wm:RestoreWindowGroups()
assert(wm:IsParked(W) and W.records[person].unread==2)
-- Whole groups keep their internal order on merging. Dragging one out
-- must neither revive the old group nor transfer another person's draft.
assert(wm:JoinWindows(right,other,other,true))
local merged=other.tabGroup
assert(#wm.windowGroups==1 and #merged.members==4 and merged.active==right)
assert(merged.members[1]==W and merged.members[2]==right and merged.members[3]==left and merged.members[4]==other)
assert(wm:SeparateTab(left,450,500) and wm:SeparateTab(right,320,280))
assert(not left.tabGroup and not right.tabGroup and W.tabGroup==other.tabGroup and W.records[person].unread==2)
assert(target.editBox:GetText()=="Waiting draft")
cfg.mode="inline";W:ApplySettings(true,"mode")
assert(not W.tabGroup and not other.tabGroup and W:SingleRowHeader() and person.isDocked,"Inline routing stranded a floating member")
""")
