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
local id=one.hostId;W:RemoveWorkspace(id)
assert(W.records[bob].workspace=="messages" and not W.workspaces[id] and not Core.db.char.messageWorkspaces[id])
local recycled=W:CreateWorkspace("Reused")
assert(recycled==one,"removed group leaked a replacement shell")
assert(recycled.hubTitle:GetText()=="Reused","Reused window retained its old title: "..tostring(recycled.hubTitle:GetText()))
local line=recycled.hubChrome.selectionLine
local before=line:GetWidth()
recycled:RenameWorkspace("Renamed")
assert(recycled.hubTitle:GetText()=="Renamed","Renaming an empty group left its visible title stale")
assert(line:GetWidth()>before,"empty group underline missed a rename")
local oldWidth=recycled.hub:GetWidth()
recycled.hub:SetWidth(320)
recycled:RenameWorkspace(string.rep("W",32))
local left=recycled.hubTitle.points.LEFT.x
local available=recycled.hub:GetWidth()-left-recycled.headerActionWidth
assert(recycled.hubTitle:GetWidth()<=available and line:GetWidth()<=available+left-recycled.hubMark.points.LEFT.x,
 ("long group title reached the action buttons (title %s, left %s, available %s, line %s, frame %s)"):format(
 recycled.hubTitle:GetWidth(),left,available,line:GetWidth(),recycled.hub:GetWidth()))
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
