from work.whisper_fixture import create_whispers

lua = create_whispers()
lua.execute("""
local group=assert(W:CreateWorkspace("Team"))
local frame=conversation("HeaderPerson","Robin-Realm")
W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,group.hostId);drain()
local nav=group.conversationNavigation
local badge=nav.all
local lines,owner={},GameTooltip.SetOwner
function GameTooltip:SetOwner(...)
 lines={}
 owner(self,...)
end
function GameTooltip:AddLine(line)lines[#lines+1]=line end
local function hover(button)
 assert(button:IsVisible(),"expected visible group header")
 button:GetScript("OnEnter")(button)
 assert(GameTooltip:IsOwned(button) and GameTooltip:IsShown())
end
local function update(total,unread,hidden)
 group:UpdateConversationCounter(nav,total,unread,hidden)
end
do
 local mark,title=group.hubMark,group.hubTitle
 local alpha=mark:GetAlpha()
 hover(badge)
 assert(mark:GetAlpha()>alpha,"the clickable room mark did not brighten")
 update(0,0,0)
 assert(not badge:IsEnabled() and mark:GetAlpha()==alpha,"empty picker kept its active highlight")
 hover(badge)
 assert(mark:GetAlpha()==alpha,"disabled empty picker brightened on hover")
 badge:GetScript("OnLeave")(badge)
 update(1,0,0)
 assert(mark:GetAlpha()==alpha,"the room mark kept its hover")
 local function rgb()return table.concat({title:GetTextColor()},",",1,3)end
 local idle=rgb()
 hover(group.hubTitleButton)
 assert(rgb()~=idle,"draggable room title did not highlight")
 group.hubTitleButton:GetScript("OnLeave")(group.hubTitleButton)
 assert(rgb()==idle,"the room title kept its hover")
end
W.records[frame].unread=1
W:UpdateBadges();drain()
hover(badge)
assert(lines[1]=="1 unread message" and lines[3]=="Click to find a conversation",table.concat(lines," | "))
group:SetMinimized(true,true)
assert(lines[3]=="Click to expand this window","collapsed header still offers the picker")
update(1,1,1)
assert(not lines[4],"collapsed list described offscreen rows while every row was hidden")
badge:GetScript("OnClick")(badge,"LeftButton")
assert(not group.minimized and not GameTooltip:IsShown(),"counter click failed to restore the group")
drain()
update(3,2,0)
hover(badge)
local layout,pulse,sounds=group.LayoutHeaderStrip,group.PulseHeaderUnread,soundsPlayed
function group:LayoutHeaderStrip()error("hint change relaid out the header")end
function group:PulseHeaderUnread()error("hint change pulsed the header")end
update(4,2,0)
assert(lines[2]=="All conversations (4)","stale conversation total")
update(4,2,1)
assert(lines[4]=="1 unread conversation outside this view","stale hidden count")
update(4,2,2)
assert(lines[4]=="2 unread conversations outside this view")
update(4,2,0)
assert(not lines[4] and soundsPlayed==sounds and GameTooltip:IsOwned(badge))
group.LayoutHeaderStrip,group.PulseHeaderUnread=layout,pulse
update(4,100,0)
assert(badge:GetText()=="99+" and lines[1]=="100 unread messages")
update(4,101,0)
assert(badge:GetText()=="99+" and lines[1]=="101 unread messages","capped digits hid new arrivals")
GameTooltip:SetOwner(UIParent,"ANCHOR_NONE");GameTooltip:Show()
update(4,102,0)
badge:GetScript("OnLeave")(badge)
assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown() and #lines==0,"counter took another tooltip")
hover(badge)
badge:GetScript("OnLeave")(badge)
update(4,103,0)
assert(not GameTooltip:IsShown(),"counter reopened tooltip after leave")
hover(badge)
badge:Hide()
assert(not GameTooltip:IsShown(),"hidden counter kept tooltip")
update(4,104,0)
assert(not GameTooltip:IsShown(),"hidden counter reopened tooltip")
badge:Show()
local title=group.hubTitleButton
hover(title)
group:RenameWorkspace("Crew");drain()
assert(lines[1]=="Crew","group title retained previous name")
assert(Core.Components.WindowManager:SetWindowLocked(group.hostId,true));drain()
local hint=table.concat(lines," ")
assert(GameTooltip:IsOwned(title) and GameTooltip:IsShown() and not hint:find("Drag to move",1,true)
 and not hint:find("Double-click to maximize",1,true),"locked group still advertises movement")
""")

lua = create_whispers()
lua.execute("""
local frame=conversation("ChatFrame11","Visitor-Realm")
W:OnWindowOpened(frame);drain()
W:OpenMessages()
local groups=Core.db.char.messageWorkspaces
groups.group1,groups.group2,groups.group3={name="Team"},{name="Team"},{name="Whispers"}
local actions
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 build(owner,{CreateButton=function(menu,label,callback)
   assert(not actions[label],"duplicate action "..label)
   actions[label]=callback;return menu
 end,CreateDivider=function() end,CreateTitle=function() end})
end}
W:WorkspaceMenu(W.hub)
local first,second=assert(actions["Open Team"]),assert(actions["Open Team (2)"])
assert(actions["Open Whisper group: Whispers"])
local options=Core.features.whispers.buildOptions().args.workspaces.args
assert(options.workspace_group1.name=="Team" and options.workspace_group2.name=="Team (2)")
assert(options.workspace_group3.name=="Whisper group: Whispers")
local opened,moved
function W:GetWorkspace(id) return {OpenMessages=function()opened=id end} end
function W:MoveToWorkspace(target,id)assert(target==frame);moved=id end
first();assert(opened=="group1")
second();assert(opened=="group2")
options.workspace_group1.args.open.func();assert(opened=="group1")
W:WorkspaceMenu(W.hub,frame)
local move=assert(actions["Move to Team (2)"])
assert(actions["Move to Whispers"] and actions["Move to Whisper group: Whispers"])
move();assert(moved=="group2")
groups.group2={name="Team"}
moved=nil;second();move();options.workspace_group2.args.open.func()
assert(not moved and opened=="group1","group action followed a replacement ID")
""")

exec(open('work/test_084.py',encoding='utf-8').read())
lua.execute('''
W:ClearPreviewData();cfg.enabled=true;cfg.mode="hub";cfg.conversationLayout="list"
local frame=conversation("RetiredFavoritePerson","Saved Favorite")
W:OnWindowOpened(frame);drain()
local legacy=W:GetWorkspace("group2");legacy:OpenMessages()
W:MoveToWorkspace(frame,legacy.hostId)
local id=legacy.hostId
local saved=Core.db.char.messageWorkspaces[id]
Core.db.char.messageWorkspaces[id]=nil;Core.db.char.messageWorkspaces.favorites=saved
W.workspaces[id]=nil;W.workspaces.favorites=legacy;legacy.hostId="favorites"
W.records[frame].workspace="favorites";W.records[frame].favorite=true
Core.db.char.whisperFavorites[W.records[frame].key]=frame.chatTarget
local native=ui:GetChatWindow(frame).slidingMessageFrame
local history={ {text="Keep this real conversation"} };Core.db.char.migrationHistoryFixture=history
Core.db.char.whisperLayouts["old-favorite"]={workspace="favorites",placement="detached",pinned=true}
Core.db.char.messageTabOrders={messages={"main","shared"},favorites={"shared","old"}}
Core.db.char.messageWindowStates.favorites={open=true,minimized=true}
W.pendingWindowStates={favorites={open=true,minimized=true}}
cfg.favoritesSeparate=true
W:MigrateFavoritesWorkspace()
assert(not W.workspaces.favorites and not Core.db.char.messageWorkspaces.favorites)
assert(not legacy.hub:IsShown() and W.records[frame].workspace=="messages" and W.hubTabs[frame])
assert(native==ui:GetChatWindow(frame).slidingMessageFrame and native:GetParent()==W.hubContent)
assert(W:IsFavorite(frame) and Core.db.char.whisperFavorites[W.records[frame].key]==frame.chatTarget)
assert(Core.db.char.migrationHistoryFixture==history and history[1].text=="Keep this real conversation")
local layout=Core.db.char.whisperLayouts["old-favorite"]
assert(layout.workspace=="messages" and layout.placement=="detached" and layout.pinned)
local order=Core.db.char.messageTabOrders.messages
assert(table.concat(order,",")=="main,shared,old" and not Core.db.char.messageTabOrders.favorites)
assert(not Core.db.char.messageWindowStates.favorites and not W.pendingWindowStates.favorites and W.pendingWindowStates.messages.open)
assert(cfg.favoritesSeparate==nil)
W:MigrateFavoritesWorkspace();assert(W:GetWorkspace("favorites")==W)
W:MoveToWorkspace(frame,"favorites");assert(W.records[frame].workspace=="messages")
W:ToggleFavorite(frame);assert(W.records[frame].workspace=="messages" and not W:IsFavorite(frame))
W:OpenFavoritesView();assert(W.peopleFilter=="favorites" and not W.workspaces.favorites)
local options=Core.features.whispers.buildOptions()
local groups=options.args.workspaces
assert(groups.name=="Groups" and groups.args.create and not groups.args.selected)
assert(not groups.args.favoritesSeparate and not groups.args.favorites and not groups.args.workspace_favorites)
assert(not W.RefreshFavoriteRoster)
''')
print('Favorites retirement passed: live native-frame migration, saved layout/order/visibility cleanup, idempotence, preserved contacts/history/detached placement, canonical legacy IDs and removal of separate-window controls/roster.')

# The unified sidebar must be scrollable beyond the last native tab. Exercise
# the same scroll frame, wheel, rail and refresh paths used in play.
lua.execute("""
local original=Core.GetModule
local history={}
function Core:GetModule(name,...)
 if name=="WhisperTabs" then return history end
 return original(self,name,...)
end
restorePeopleHistory=function() Core.GetModule=original end
""")
lua.execute(root.joinpath('Modules/WhisperTabs.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local char=Core.db.char
local previousArchive,previousFavorites,previousFilter=char.whisperArchive,char.whisperFavorites,W.peopleFilter
char.whisperArchive={};char.whisperFavorites={}
for i=1,600 do
 local target=string.format("Archive%03d-Realm",i)
 char.whisperArchive["WHISPER:"..target:lower()]={kind="WHISPER",target=target,lines={{"Preserved line"}},closed=true}
end
W:OpenMessages();W:SetPeopleFilter("all");drain()
local selected=W.selected
local scroll,step=W.tabScroll,W:ConversationRowStep()
local function shown(name)
 for _,row in ipairs(W.savedFavoriteRows) do
  if row:IsShown() and row.contact.target==name then return row end
 end
end
local wheel=scroll:GetScript("OnMouseWheel")
for i=1,30 do wheel(scroll,-1) end
local before=scroll:GetVerticalScroll()
assert(before==60*step and before>#W.hubOrder*step)
W:LayoutPeopleRows(false)
assert(scroll:GetVerticalScroll()==before,"live-only layout reset the saved list offset")
W:LayoutHub();W:RefreshHubStyle();drain()
assert(scroll:GetVerticalScroll()==before and W.selected==selected,"refresh lost archive position or changed the recipient")
local rail=scroll.scrollRail
local oldMouse,oldY=mouseDown,cursorY
mouseDown=true;cursorY=rail:GetTop()-rail:GetHeight()
rail:GetScript("OnMouseDown")(rail,"LeftButton")
rail:GetScript("OnMouseUp")(rail)
mouseDown,cursorY=oldMouse,oldY
assert(scroll:GetVerticalScroll()==rail.maximum and shown("Archive600-Realm"),"rail did not populate the last saved row")
assert(#W.savedFavoriteRows<=math.ceil(scroll:GetHeight()/step)+3,"one control was allocated per archived contact")
-- Reflow the visible pool while reading older contacts. A horizontal drag
-- must not scan the entire saved archive on every cursor update.
do
 local divider=W.peopleDivider
 local history=Core:GetModule("WhisperTabs")
 local import,reads=history.ImportArchive,0
 function history:ImportArchive(...)reads=reads+1;return import(self,...)end
 local x,held=cursorX,mouseDown
 local row=shown("Archive600-Realm")
 local width=row:GetWidth()
 cursorX,mouseDown=200,true
 divider:GetScript("OnMouseDown")(divider,"LeftButton")
 for step=1,3 do
  cursorX=cursorX+10
  divider:GetScript("OnUpdate")(divider,.016)
  assert(row:GetWidth()==width+10*step and row==shown("Archive600-Realm"))
  assert(scroll:GetVerticalScroll()==rail.maximum and W.selected==selected)
 end
 divider:GetScript("OnMouseUp")(divider,"LeftButton")
 assert(reads==0,"divider reread saved contacts "..reads.." times")
 history.ImportArchive=import
 cursorX,mouseDown=x,held
 divider:GetScript("OnDoubleClick")(divider,"LeftButton")
end
local previousMenu,previousPopup,previousDialogs=MenuUtil,StaticPopup_Show,StaticPopupDialogs
local actions,deleteName={}
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 build(owner,{CreateButton=function(menu,label,callback) actions[label]=callback;return menu end,CreateDivider=function() end})
end}
StaticPopupDialogs={}
StaticPopup_Show=function(_,name) deleteName=name end
local chosen=shown("Archive600-Realm")
chosen:GetScript("OnClick")(chosen,"RightButton")
local delete=assert(actions["Delete saved history…"])
local oldStar=chosen.favoriteButton
W:RememberPersonDetails(chosen.contact.target,{level=41,class="Mage"})
local lines,add={},GameTooltip.AddLine
function GameTooltip:AddLine(line) lines[#lines+1]=line end
chosen:GetScript("OnEnter")(chosen)
assert(lines[1]:find("Archive600-Realm",1,true) and lines[2]=="41 · Mage" and lines[4]:find("Right-click",1,true),"contact "..table.concat(lines," / "))
lines={}
W:RememberPersonDetails(chosen.contact.target,{level=42,class="Mage"})
W:QueuePersonRefresh();drain()
assert(lines[2]=="42 · Mage" and GameTooltip:IsOwned(chosen),"saved person detail did not refresh")

oldStar:GetScript("OnMouseDown")(oldStar,"LeftButton")
oldStar:Hide()
local opened,oldOpen=nil,FCF_OpenTemporaryWindow
FCF_OpenTemporaryWindow=function(kind,target)opened=target end
local open=assert(actions["Open conversation"])
local sort,sorts=table.sort,0
table.sort=function(t,...) if #t>1 then sorts=sorts+1 end return sort(t,...) end
for i=1,10 do wheel(scroll,1) end
W:LayoutHub();W:LayoutPeopleRows(false);W:RefreshConversationNavigation(false)
table.sort=sort
assert(sorts==0,"scroll or geometry refresh sorted an unchanged people list")
assert(not shown("Archive600-Realm") and shown("Archive580-Realm"),"wheel did not rebind the saved controls")
assert(chosen:IsShown() and chosen.contact and chosen.contact.target~="Archive600-Realm")
assert(not GameTooltip:IsShown(),"recycled contact retained an open tooltip")
lines={}
chosen:GetScript("OnEnter")(chosen)
assert(lines[1]:find(chosen.contact.target,1,true) and lines[2]:find("Click to open"))
chosen:GetScript("OnLeave")(chosen)
GameTooltip.AddLine=add
oldStar:GetScript("OnClick")(oldStar,"LeftButton")
assert(not next(char.whisperFavorites),"hidden star applied a stale press to a rebound archive row")
delete();open()
assert(opened=="Archive600-Realm","delayed menu followed a recycled row")
assert(deleteName=="Archive600-Realm","deletion prompt did not identify the original saved person")
deleteName=nil
char.whisperArchive["WHISPER:archive600-realm"]={kind="WHISPER",target="Archive600-Realm",lines={{"New transcript"}},closed=true}
delete()
assert(not deleteName,"old saved menu offered to delete a replacement transcript")
FCF_OpenTemporaryWindow=oldOpen
cfg.conversationLayout="tabs";W:RefreshHubStyle()
for _,row in ipairs(W.savedFavoriteRows) do assert(not row:IsShown() and not row.contact,"archived action leaked into horizontal tabs") end
cfg.conversationLayout="list";W:RefreshHubStyle()
W:SetPeopleFilter("unread")
assert(scroll:GetVerticalScroll()==0 and not shown("Archive580-Realm"))
for _,row in ipairs(W.savedFavoriteRows)do assert(not row:IsShown() and not row.contact,"hidden row retained an actionable contact") end
do
 local archive,names,add=char.whisperArchive,W.battleNetCharacterNames,GameTooltip.AddLine
 char.whisperArchive={["BN_WHISPER:friend#1234"]={kind="BN_WHISPER",battleTag="Friend#1234",lines={{"saved"}},closed=true}}
 W.battleNetCharacterNames={["friend#1234"]="First Character"}
 W:SetPeopleFilter("all");drain()
 scroll:SetVerticalScroll(scroll.scrollRail.maximum);W:RefreshSavedPeopleRows()
 local row,lines=assert(shown("Friend#1234")),{}
 function GameTooltip:AddLine(line) lines[#lines+1]=line end
 row:GetScript("OnEnter")(row)
 assert(lines[1]=="First Character" and lines[2]=="Friend#1234")
 lines={}
 W.battleNetCharacterNames["friend#1234"]="Second Character"
 W:QueuePersonRefresh();drain()
 assert(row.savedDisplayName=="Second Character" and lines[1]==row.savedDisplayName and lines[2]=="Friend#1234","stale saved Battle.net tooltip")
 lines={}
 W:LayoutPeopleRows(false);W:QueuePersonRefresh();drain()
 assert(#lines==0 and GameTooltip:IsOwned(row),"unchanged saved tooltip was rebuilt")
 GameTooltip:SetOwner(scroll,"ANCHOR_TOP");GameTooltip:Show()
 W.battleNetCharacterNames["friend#1234"]=nil
 W:QueuePersonRefresh();drain()
 row:GetScript("OnLeave")(row)
 assert(#lines==0 and GameTooltip:IsOwned(scroll) and GameTooltip:IsShown(),"saved contact interfered with another tooltip")
 GameTooltip:Hide()
 char.whisperArchive,W.battleNetCharacterNames,GameTooltip.AddLine=archive,names,add
 W:SetPeopleFilter("unread");drain()
end
char.whisperArchive,char.whisperFavorites=previousArchive,previousFavorites
restorePeopleHistory();restorePeopleHistory=nil
W:SetPeopleFilter(previousFilter);drain()
local frame,window=conversation("LiveMenuTest","First-Realm")
W:OnWindowOpened(frame);drain()
local source=W:HubFor(frame)
source:ConversationMenu(frame,source.hubTabs[frame])
local close=assert(actions["Close conversation"])
local star=assert(actions["Add to Favorites"])
local moveMenu=assert(actions["Move to another whisper group"])
moveMenu()
local destination=assert(char.messageWorkspaces.group1)
local move=assert(actions["Move to "..destination.name])
local create=assert(actions["New whisper group"])
local function groupCount()
 local n=0;for _ in pairs(char.messageWorkspaces) do n=n+1 end;return n
end
local count=groupCount()
frame.chatTarget="Replacement-Realm"
star()
assert(not char.whisperFavorites["first-realm"] and not char.whisperFavorites["replacement-realm"],"changed recipient accepted old favorite action")
FCF_Close(frame);frame.inUse=true;window.active=true
W:OnWindowOpened(frame);drain()
local record=W.records[frame]
local workspace=record.workspace
move();create();close();drain()
assert(frame.inUse and W.records[frame]==record and record.workspace==workspace and groupCount()==count,"stale menu closed or moved a recycled native slot")
source:ConversationMenu(frame,source.hubTabs[frame])
actions["Add to Favorites"]()
assert(char.whisperFavorites["replacement-realm"]=="Replacement-Realm","fresh menu lost its valid callback")
W:ToggleFavorite(frame);FCF_Close(frame);drain()
MenuUtil,StaticPopup_Show,StaticPopupDialogs=previousMenu,previousPopup,previousDialogs
""")
print("Whispers passed wheel and rail scrolling, bounded controls, stable relayout and delayed menu actions across saved and native slot reuse.")

lua.execute("""
local previousMenu,previousPopup,previousDialogs=MenuUtil,StaticPopup_Show,StaticPopupDialogs
local actions,dialog
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 build(owner,{CreateButton=function(menu,label,callback) actions[label]=callback;return menu end,CreateDivider=function() end})
end}
StaticPopupDialogs={}
StaticPopup_Show=function(key,_,_,data)
 dialog=CreateFrame("Frame",nil,UIParent)
 dialog.data=data
 dialog.definition=assert(StaticPopupDialogs[key])
 dialog.editBox=CreateFrame("EditBox",nil,dialog)
 function dialog.editBox:HighlightText() end
 if dialog.definition.OnShow then dialog.definition.OnShow(dialog,data) end
end
local original=assert(W:CreateWorkspace("Original"))
local id,settings=original.hostId,original:HubSettings()
original:WorkspaceMenu(original.hub)
assert(actions["Open Whispers"] and not actions["Open Original"],"Group menu forgot Whispers or offered itself")
local rename,delete,collapse=assert(actions["Rename this window"]),assert(actions["Delete this group"]),assert(actions["Collapse upward"])
rename()
local old=dialog
old.editBox:SetText("Obsolete")
delete()
local pendingDelete=dialog
W:RemoveWorkspace(id)
local replacement=assert(W:CreateWorkspace("Replacement"))
assert(replacement==original and replacement.hostId==id and replacement:HubSettings()~=settings)
old.definition.OnAccept(old,old.data)
assert(replacement:WorkspaceName()=="Replacement","stale rename confirmation changed a replacement group")
old.definition.EditBoxOnEnterPressed(old.editBox)
assert(replacement:WorkspaceName()=="Replacement","stale rename Enter changed a replacement group")
pendingDelete.definition.OnAccept(pendingDelete,pendingDelete.data)
assert(W.workspaces[id]==replacement)
dialog=nil
rename();delete();collapse()
assert(not dialog and not replacement.minimized,"old menu opened a confirmation or collapsed a replacement group")
replacement:WorkspaceMenu(replacement.hub)
actions["Rename this window"]()
dialog.editBox:SetText("Fresh name")
dialog.definition.OnAccept(dialog,dialog.data)
assert(replacement:WorkspaceName()=="Fresh name")
actions["Rename this window"]()
dialog.editBox:SetText("From Enter")
dialog.definition.EditBoxOnEnterPressed(dialog.editBox)
assert(replacement:WorkspaceName()=="From Enter")
actions["Delete this group"]()
dialog.definition.OnAccept(dialog,dialog.data)
assert(not W.workspaces[id] and not Core.db.char.messageWorkspaces[id])
MenuUtil,StaticPopup_Show,StaticPopupDialogs=previousMenu,previousPopup,previousDialogs
""")
print("Workspace menus, rename by button or Enter, and deletion confirmations stayed bound to the original group.")

lua.execute("""
local function press(button,mouse)
 local down=button:GetScript("OnMouseDown")
 if down then down(button,mouse) end
end
local function click(button,mouse) button:GetScript("OnClick")(button,mouse) end
local char=Core.db.char
W:SetPeopleFilter("all")
for _,layout in ipairs({"list","tabs"}) do
 cfg.conversationLayout=layout;W:RefreshHubStyle()
 local frame,window=conversation("LivePress"..layout,"Pressed-Realm")
 W:OnWindowOpened(frame);drain()
 local tab=assert(W:HubFor(frame).hubTabs[frame])
 local function pressRow()
  press(tab.favoriteButton,"LeftButton");press(tab.pinControl,"LeftButton");press(tab,"MiddleButton")
 end
 local function releaseRow(record)
  click(tab.favoriteButton,"LeftButton");click(tab.pinControl,"LeftButton");click(tab,"MiddleButton")
  assert(not char.whisperFavorites["pressed-realm"] and not char.whisperFavorites["later-realm"] and not record.favorite,layout.." stale star wrote a different recipient")
  assert(not record.pinned,layout.." stale pin toggled a replacement")
  assert(frame.inUse and W.records[frame]==record,layout.." stale middle click closed the wrong conversation")
 end
 pressRow()
 frame.chatTarget="Later-Realm"
 releaseRow(W.records[frame])
 frame.chatTarget="Pressed-Realm"
 local source,targetAt=W:HubFor(frame),W.TabDropTarget
 local target=W:GetWorkspace("group1")
 W.TabDropTarget=function()return target end
 press(tab,"LeftButton")
 tab:GetScript("OnDragStart")()
 frame.chatTarget="Later-Realm"
 tab:GetScript("OnDragStop")();drain()
 W.TabDropTarget=targetAt
 assert(W:HubFor(frame)==source,layout.." interrupted drag moved a different recipient")
 frame.chatTarget="Pressed-Realm"
 pressRow()
 FCF_Close(frame);frame.chatTarget="Later-Realm";frame.inUse=true;window.active=true
 W:OnWindowOpened(frame);drain()
 assert(W:HubFor(frame).hubTabs[frame]==tab,"test requires the same pooled tab")
 releaseRow(W.records[frame])
 for _,button in ipairs({tab.favoriteButton,tab.pinControl}) do press(button,"LeftButton");click(button,"LeftButton") end
 assert(char.whisperFavorites["later-realm"]=="Later-Realm" and W.records[frame].pinned)
 W:ToggleFavorite(frame);W:ToggleConversationPin(frame)
 press(tab,"MiddleButton");click(tab,"MiddleButton")
 assert(not frame.inUse)
end
cfg.conversationLayout="list";W:RefreshHubStyle()
""")
print("Whispers live list and tab actions reject changed recipients and reused slots between press and release.")

lua.execute("""
local oldBN,oldResolver=C_BattleNet,BNet_GetBNetIDAccount
cfg.conversationLayout="tabs";W:RefreshHubStyle();W:OpenMessages()
local other=conversation("StillOpen","Other-Realm")
W:OnWindowOpened(other);drain()
for i,target in ipairs({"|Kopaque|k","Alias",42}) do
 local account={bnetAccountID=42,battleTag="Offline#1234",accountName="|Kopaque|k"}
 local available,id=true,42
 C_BattleNet={GetAccountInfoByID=function()if available then return account end end}
 BNet_GetBNetIDAccount=function(token)if token==target or token==account.accountName then return id end end
 local bn,window=conversation("PresenceLoss"..i,target,"BN_WHISPER")
 W:OnWindowOpened(bn);drain()
 local record,tab=W.records[bn],W.hubTabs[bn]
 local function press(mouse)tab:GetScript("OnMouseDown")(tab,mouse)end
 local function click(mouse)tab:GetScript("OnClick")(tab,mouse)end
 local function pickerRow()
  W:ShowConversationPicker(false,tab)
  local picker=W.conversationPicker
  picker.search:SetText("Offline#1234");W:RefreshConversationPicker()
  local row=picker.rows[1]
  assert(row.entry and row.entry.value==bn)
  row:GetScript("OnMouseDown")()
  return row
 end
 assert(record.verifiedAccountID==42 and W:GetInputDestination(bn)=="BN_WHISPER")
 W:SelectConversation(other,false)
 local row=pickerRow()
 available=false;id=nil;record.verifiedAccountID=nil
 row:GetScript("OnClick")()
 assert(W.selected==bn,"presence loss blocked reading the same pane from the picker")
 W:SelectConversation(other,false)
 press("LeftButton");click("LeftButton")
 assert(W.selected==bn and bn.chatTarget==target,"presence loss blocked reading the same tab")
 assert(not W:GetInputDestination(bn) and not W:ConversationGuard(bn)(),"local pane became a verified recipient")
 local pinned,shift=record.pinned,IsShiftKeyDown
 IsShiftKeyDown=function()return true end
 press("LeftButton");click("LeftButton");IsShiftKeyDown=shift
 assert(record.pinned==pinned,"an unverified tab accepted a pin")
 W:SelectConversation(other,false)
 row=pickerRow()
 bn.chatTarget="Changed";row:GetScript("OnClick")()
 assert(W.selected==other,"picker followed a changed target")
 press("MiddleButton");click("MiddleButton")
 assert(bn.inUse,"changed target accepted a fresh press on a stale tab")
 bn.chatTarget=target
 local previousSecret=secret;secret="|Krestricted|k"
 for _,invalid in ipairs({secret,"","Changed",99}) do
  press("MiddleButton");bn.chatTarget=invalid;click("MiddleButton");bn.chatTarget=target
  assert(bn.inUse,"changed or restricted target accepted a stale release")
 end
 secret=target;press("MiddleButton");secret=previousSecret;click("MiddleButton")
 assert(bn.inUse,"restricted press accepted a readable release")
 local function checkConflict(reason)
  press("MiddleButton");click("MiddleButton")
  assert(bn.inUse,"fresh close forgot "..reason)
  press("LeftButton");click("LeftButton")
  assert(W.selected==other,"fresh tab read forgot "..reason)
  pickerRow():GetScript("OnClick")()
  assert(W.selected==other,"fresh picker read forgot "..reason)
  id=42
  assert(not W:ConversationGuard(bn)() and not W:GetInputDestination(bn),"unverified resolver cleared "..reason)
  local resolver=BNet_GetBNetIDAccount;BNet_GetBNetIDAccount=nil
  assert(not W:GetInputDestination(bn),"missing resolver erased "..reason)
  BNet_GetBNetIDAccount=resolver
  available=true
  assert(W:ConversationGuard(bn)() and W:GetInputDestination(bn)=="BN_WHISPER","original tag failed to clear "..reason)
  available=false;id=nil;record.verifiedAccountID=nil
  press("LeftButton");click("LeftButton")
  assert(W.selected==bn,"verified recovery did not restore offline reads")
  W:SelectConversation(other,false)
 end
 if type(target)=="string" then
  id=96;press("MiddleButton");click("MiddleButton");id=nil
  assert(bn.inUse,"reassigned alias accepted a local action")
  id=96;press("MiddleButton");id=nil;click("MiddleButton")
  assert(bn.inUse,"presence loss erased a known ID conflict")
  checkConflict("a changed alias ID")
 end
 record.accountConflict=true;available=true;id=42
 assert(not W:AccountTag(bn) and not W:GetInputDestination(bn),"correct tag cleared an event conflict")
 press("MiddleButton");click("MiddleButton");record.accountConflict=nil
 assert(bn.inUse,"conflicting recipient accepted an action")
 available=true;id=42;account.battleTag="Another#9988"
 press("MiddleButton");click("MiddleButton")
 assert(bn.inUse,"changed BattleTag accepted a local action")
 press("MiddleButton")
 available=false;id=nil;account.battleTag="Offline#1234"
 click("MiddleButton")
 assert(bn.inUse,"presence loss erased a known BattleTag conflict")
 checkConflict("a changed BattleTag")
 available=true;id=42;account.bnetAccountID=96
 assert(not W:AccountTag(bn))
 available=false;id=nil;account.bnetAccountID=42
 checkConflict("a contradictory account response")
 available=true;id=42;account.battleTag="Another#9988"
 W:ConversationName(bn)
 available=false;id=nil;account.battleTag="Offline#1234"
 checkConflict("a changed BattleTag observed in the label")
 press("MiddleButton");tab:Hide();click("MiddleButton");tab:Show()
 assert(bn.inUse,"hidden tab accepted a stale click")
 press("MiddleButton");window.active=false;click("MiddleButton");window.active=true
 assert(bn.inUse,"inactive slot accepted a stale click")
 press("MiddleButton");FCF_Close(bn);bn.inUse=true;window.active=true
 W:OnWindowOpened(bn);drain()
 assert(W.hubTabs[bn]==tab and W.records[bn]~=record)
 click("MiddleButton")
 assert(bn.inUse,"a reused slot accepted the previous press")
 press("MiddleButton");click("MiddleButton")
 assert(not bn.inUse,"unsupported presence blocked closing an unchanged pane")
end
-- Login may provide the account ID only after the tab was constructed.
local lateID,resolutions=nil,0
local lateInfo={bnetAccountID=42,battleTag="Late#9876"}
BNet_GetBNetIDAccount=function(token)if token=="Late" then resolutions=resolutions+1;return lateID end end
C_BattleNet={GetAccountInfoByID=function(id)if id==42 then return lateInfo end end}
local late=conversation("LateIdentity","Late","BN_WHISPER")
W:OnWindowOpened(late);drain()
lateID=42;assert(W:AccountTag(late)=="Late#9876")
resolutions=0
assert(W:ConversationGuard(late)() and resolutions==2,"guard resolved its alias more than once per check")
W.records[late].verifiedAccountID=nil
lateID=96;W:ConversationName(late)
lateID=nil
local lateTab=W.hubTabs[late]
lateTab:GetScript("OnMouseDown")(lateTab,"MiddleButton")
lateTab:GetScript("OnClick")(lateTab,"MiddleButton")
assert(late.inUse,"disconnect forgot a late account binding after an alias changed owners")
FCF_Close(late)
-- A live receipt can confirm an alias before a full BattleTag is available.
-- Reconnect clears verification but must preserve the original binding.
C_BattleNet={}
for i,event in ipairs({"CHAT_MSG_BN_WHISPER","CHAT_MSG_BN_WHISPER_INFORM"}) do
 local owner=42
 BNet_GetBNetIDAccount=function(token)if token=="Receipt" then return owner end end
 local pane=conversation("ReceiptIdentity"..i,"Receipt","BN_WHISPER")
 W:OnWindowOpened(pane);drain()
 local record=W.records[pane]
 local function receipt(id)
  W.messageFilter(pane,event,"synthetic","Receipt",nil,nil,nil,nil,nil,nil,nil,nil,123,nil,id)
 end
 receipt(42)
 assert(not record.battleTag and W:GetInputDestination(pane)=="BN_WHISPER")
 record.verifiedAccountID=nil
 assert(not W:GetInputDestination(pane))
 receipt(42)
 assert(W:GetInputDestination(pane)=="BN_WHISPER","same account failed to recover after reconnect")
 record.verifiedAccountID=nil;owner=96
 receipt(96)
 assert(not W:GetInputDestination(pane),"new receipt authorized a reassigned alias")
 assert(record.paneAccountID==42 and not record.verifiedAccountID,"new receipt overwrote the original account")
 owner=42;receipt(42)
 assert(not W:GetInputDestination(pane) and not W:ConversationGuard(pane)(true),"a subsequent receipt cleared a conflicting event")
 assert(record.paneAccountID==42 and not record.verifiedAccountID,"a subsequent receipt rewrote a blocked binding")
 FCF_Close(pane)
end
local previousSecret=secret
secret="|Krestricted|k"
local restricted=conversation("RestrictedAtCreation",secret,"BN_WHISPER")
W:OnWindowOpened(restricted);drain()
secret=previousSecret
local button=assert(W.hubTabs[restricted])
button:GetScript("OnMouseDown")(button,"MiddleButton")
button:GetScript("OnClick")(button,"MiddleButton")
assert(restricted.inUse,"unverified pane acquired a target after a restricted open")
FCF_Close(restricted)
FCF_Close(other)
C_BattleNet,BNet_GetBNetIDAccount=oldBN,oldResolver
cfg.conversationLayout="list";W:RefreshHubStyle()
""")
print("Battle.net local navigation survives missing presence and rejects changed, hidden or recycled panes.")

lua.execute("""
local previousMenu,oldCount,oldLines=MenuUtil,cfg.previewConversations,cfg.previewLines
local actions
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 build(owner,{CreateButton=function(menu,label,callback) actions[label]=callback;return menu end,
   CreateDivider=function() end,CreateTitle=function() end})
end}
cfg.previewConversations=30;cfg.previewLines=200;W:StartPreview()
local first,second,third=unpack(W.previewConversations)
W:PreviewAction("Group",first)
local group=first.host
W:PreviewConversationMenu(W.previewTabs[1],second)
local transfer=assert(actions["Move to "..group:WorkspaceName()])
local savedGroups=Core.db.char.messageWorkspaces
Core.db.char.messageWorkspaces={group1={name=group:WorkspaceName()},group2={name=group:WorkspaceName()}}
W:PreviewConversationMenu(W.previewTabs[1],second)
local moveSample=assert(actions["Move to "..group:WorkspaceName()])
assert(actions["Move to Whisper group: "..group:WorkspaceName()])
local moveCopy=assert(actions["Move to Whisper group: "..group:WorkspaceName().." (2)"])
Core.db.char.messageWorkspaces.group2={name=group:WorkspaceName()}
moveCopy()
assert(second.host==W,"sample moved to replacement saved group")
moveSample()
assert(second.host==group,"saved group shadowed the temporary destination")
W:MovePreviewConversation(second,W)
Core.db.char.messageWorkspaces=savedGroups
W:MovePreviewConversation(first,W)
W:PreviewAction("Group",third)
assert(third.host==group,"test requires a recycled temporary group")
transfer()
assert(second.host==W,"old menu sent the sample to a replacement temporary group")
for _,host in ipairs({W,group}) do
 host:ShowConversationPicker(true,host.previewNavigation.all)
 local picker=host.conversationPicker
 picker.rows[1]:GetScript("OnMouseDown")()
 local row=host.previewTabs[1]
 assert(#row.previewBound.lines==200 and row.personRowOptions and picker.matches[1])
 row:GetScript("OnMouseDown")(row,"LeftButton")
 row.favoriteButton:GetScript("OnMouseDown")(row.favoriteButton,"LeftButton")
end
local mainRow,groupRow=W.previewTabs[1],group.previewTabs[1]
W:ClearPreviewData()
for _,host in ipairs({W,group}) do
 for _,row in ipairs(host.previewTabs) do
  assert(not row.previewBound and not row.pinRecord and not row.pressedConversation and not row.personRowOptions,
    "hidden preview row retained its previous sample")
  assert(not row.favoriteButton.personPressedIdentity and not row.pinControl.personPressedIdentity)
  assert(not row.favoriteButton.pressedSample and not row.pinControl.pressedSample)
 end
 assert(not host.previewSelected and not host.previewConversations and not host.previewRenderPending)
 local picker=host.conversationPicker
 assert(not picker:IsShown() and not picker.preview and #(picker.matches or {})==0)
 for _,row in ipairs(picker.rows) do assert(not row.entry and not row.pressed) end
end
assert(not first.host and not second.host and not third.host,"old sample can still reach a live host")
assert(not group.sampleGroup and not group.transientSettings.name,"retired shell kept a sample name")
cfg.previewConversations=oldCount;cfg.previewLines=oldLines
W:StartPreview()
local fresh=W.previewConversations[1]
assert(W.previewTabs[1]==mainRow and mainRow.previewBound==fresh)
W:PreviewAction("Group",fresh)
assert(fresh.host==group and group.previewTabs[1]==groupRow and groupRow.previewBound==fresh)
groupRow.favoriteButton:GetScript("OnClick")(groupRow.favoriteButton,"LeftButton")
assert(fresh.favorite and not third.favorite)
W:ClearPreviewData()
cfg.conversationLayout="tabs";W:RefreshHubStyle();W:StartPreview()
local old=mainRow.previewBound
local function action(button,event)
 local script=button:GetScript(event)
 if script then script(button,"LeftButton") end
end
action(mainRow.favoriteButton,"OnMouseDown");action(mainRow.pinControl,"OnMouseDown")
W:PreviewAction("Group",old)
local rebound=mainRow.previewBound
assert(rebound~=old)
action(mainRow.favoriteButton,"OnClick");action(mainRow.pinControl,"OnClick")
assert(not rebound.favorite and not rebound.pinned,"recycled horizontal sample tab acted on a different person")
action(mainRow.favoriteButton,"OnMouseDown");action(mainRow.favoriteButton,"OnClick")
assert(rebound.favorite)
W:ClearPreviewData();cfg.conversationLayout="list";W:RefreshHubStyle()
MenuUtil=previousMenu
""")
print("Recycled sample groups reject stale moves and return cleared rows and pickers to their pools.")

lua.execute("""
local previousMenu,rootMenu=MenuUtil
local function menu()
 local m={}
 function m:CreateButton(label,action)
  local entry=menu()
  entry.action=action
  self[label]=entry
  return entry
 end
 function m:CreateDivider() end
 function m:SetEnabled(enabled) self.disabled=not enabled end
 function m:SetTooltip(show) self.showTooltip=show end
 return m
end
MenuUtil={CreateContextMenu=function(owner,build) rootMenu=menu();build(owner,rootMenu) end}
local function sortMenu()
 W:WorkspaceMenu(W.hub)
 return assert(rootMenu["Sort open conversations"],"sort commands must identify their scope")
end
W:OpenMessages()
local function add(slot,name)
 local frame=conversation("WhisperOrder"..slot,name)
 W:OnWindowOpened(frame);drain()
 return frame
end
local a=add("A","Ren-Zulu")
local hidden=add("Hidden","Ren-Birch")
W.records[hidden].displayName="Ren Birch"
local b=add("B","Ren-Alpha")
local c=add("C","Ren-Oak")
local pin=add("Pin","Pinned-Realm")
for _,frame in ipairs(W.hubOrder) do W.records[frame].unread=0 end
local ar,br,cr,pr=W.records[a],W.records[b],W.records[c],W.records[pin]
ar.displayName,br.displayName,cr.displayName="Ren Amber","Ren Willow","Ren Oak"
ar.unread,br.unread,cr.unread,pr.unread=3,8,6,1
ar.lastActivity,br.lastActivity,cr.lastActivity=200,100,300
br.favorite,cr.pinned,pr.favorite,pr.pinned=true,true,true,true
W:UpdateBadges();W:LayoutHubTabs();W:SetPeopleFilter("unread")
local disabled=sortMenu()
assert(disabled.disabled and disabled.showTooltip,"one row per priority offered a sort that cannot move anything")
local reason={}
function reason:SetText(text) self.text=text end
disabled.showTooltip(reason)
assert(reason.text:find("favorite") and reason.text:find("pin"),"disabled sort did not explain priority")
br.favorite,cr.pinned=false,false
W:LayoutHubTabs()
local selected=W.selected
local function position(frame)
 for i,item in ipairs(W.hubOrder) do if item==frame then return i end end
end
local hiddenIndex=position(hidden)
local function sort(label,first,second,third)
 local choices=sortMenu()
 assert(not choices.disabled)
 choices[label].action()
 local rows=W.peopleRows
 assert(#rows==4 and rows[1].record==pr and rows[2].record==first and rows[3].record==second and rows[4].record==third,label)
 assert(W.selected==selected and W.peopleFilter=="unread" and position(hidden)==hiddenIndex,"sort changed selection, filter or a hidden row")
end
sort("Sort by name",ar,cr,br)
sort("Most unread first",br,cr,ar)
sort("Recent activity first",cr,ar,br)
local stale=sortMenu()["Sort by name"].action
W:SetPeopleFilter("all")
stale()
assert(position(c)<position(a),"a delayed sort applied to a different filter")
W:SetPeopleFilter("unread")
stale=sortMenu()["Sort by name"].action
local filtered=assert(W.hubTabs[hidden])
assert(not filtered:IsShown() and not filtered.underline:IsShown() and W.hubTabs[b]:IsShown())
local function switch(layout)
 cfg.conversationLayout=layout;W:ApplySettings(false,"conversationLayout");drain()
end
switch("tabs")
assert(filtered:IsShown() and W.hubTabs[b]:IsShown(),"Unread kept a read conversation hidden in horizontal tabs")
local tab=W.hubTabs[b]
local glow=tab.unread.unreadTitleGlow
assert(glow and glow:IsShown() and tab:GetFontString().textColor[2]==.82,"unread conversation title missed gold")
assert(not filtered.unread.unreadTitleGlow or not filtered.unread.unreadTitleGlow:IsShown(),"quiet conversation lit up")
local function color(label)return table.concat({label:GetTextColor()},",",1,3)end
local quiet=filtered:GetFontString()
local before,face=color(quiet),table.concat({quiet:GetFont()},",")
filtered:GetScript("OnEnter")(filtered)
assert(color(quiet)~=before,"horizontal conversation has no text response with the backdrop off")
assert(table.concat({quiet:GetFont()},",")==face,"tab hover changed type")
filtered:GetScript("OnLeave")(filtered)
assert(color(quiet)==before,"leaving a conversation changed its resting color")
tab:GetScript("OnEnter")(tab)
assert(glow:IsShown() and tab:GetFontString().textColor[2]==.82,"hover suppressed an unread cue")
tab:GetScript("OnLeave")(tab)
stale()
assert(position(c)<position(a),"a delayed filter sort applied to all tabs")
W:SelectConversation(hidden,false,true)
local line=filtered.underline
assert(W.selected==hidden and line:IsShown() and line.rgba[4]>0 and line.points.BOTTOMLEFT and line.points.BOTTOMRIGHT,
 "a selected horizontal tab kept its list indicator hidden")
switch("list")
assert(not glow:IsShown() and tab.unread:IsShown(),"list row kept the title pulse or lost its count")
assert(tab:GetHighlightTexture().tint[4]>0,"tab-to-list reuse lost its pointer highlight")
assert(W.peopleFilter=="unread" and not filtered:IsShown() and W.hubTabs[b]:IsShown(),
 "returning to the list did not restore the Unread filter")
switch("tabs")
assert(tab.unread.unreadTitleGlow==glow and glow:IsShown(),"switching back failed to reuse the unread glow")
assert(filtered:IsShown() and line:IsShown() and line.rgba[4]>0,"a second layout switch lost the selected tab")
local previousBattleNet=C_BattleNet
local account={bnetAccountID=42,battleTag="Abbey#1234",gameAccountInfo={isOnline=true,clientProgram="WoW",characterName="Ren Hazel"}}
C_BattleNet={GetAccountInfoByID=function(id) if id==42 then return account end end}
local bn=conversation("WhisperOrderBN",42,"BN_WHISPER")
W:OnWindowOpened(bn);drain()
sortMenu()["Sort by name"].action()
assert(position(a)<position(hidden) and position(hidden)<position(c) and position(c)<position(b),"tab sort still used the people filter")
assert(position(hidden)<position(bn) and position(bn)<position(c),"Battle.net sort used the account instead of the displayed character")
assert(bn.chatTarget==42 and W.records[bn].battleTag=="Abbey#1234" and not W.records[bn].key)
local saved=table.concat(Core.db.char.messageTabOrders.messages,",")
assert(saved:find("ren-zulu,ren-birch,ren-oak,ren-alpha",1,true),"display names replaced the saved character keys")
MenuUtil,C_BattleNet=previousMenu,previousBattleNet
""")
print("Open conversation menu sorts visible names, unread counts and activity within priority, preserves hidden rows and saves tab identities.")

lua.execute("""
-- Count actual shared row layouts. An appearance pass and a positioning pass
-- may each lay out a row once. A reassigned sample also binds its new actions.
local manager=Core.Components.WindowManager
local function layouts(row,refresh)
 local layout,count=manager.LayoutPersonRow,0
 function manager:LayoutPersonRow(host,current,options)
  if current==row then count=count+1 end
  return layout(self,host,current,options)
 end
 refresh()
 manager.LayoutPersonRow=layout
 assert(count>0 and row:IsShown(),"expected a visible person row to be laid out")
 return count
end
local oldLayout,oldBadges,oldFilter=cfg.conversationLayout,cfg.unreadBadges,W.peopleFilter
cfg.conversationLayout="list";cfg.unreadBadges=true
W:RefreshHubStyle();W:SetPeopleFilter("all")
local group=assert(W:CreateWorkspace("Row layout"))
local frame=conversation("WhisperLayout","Row-Realm")
W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,group.hostId);drain()
local row=assert(group.hubTabs[frame])
W:RememberPersonDetails("Row-Realm",{level=37})
local hints,add={},GameTooltip.AddLine
function GameTooltip:AddLine(line)hints[#hints+1]=line end
row:GetScript("OnEnter")(row)
assert(hints[1]:find("Row-Realm",1,true) and hints[2]=="37" and hints[3]:find("Click: read"))
row:GetScript("OnLeave")(row)
GameTooltip.AddLine=add
local function checkLiveHint(tab,level)
 local api=C_FriendList
 local friend={name="Row-Realm",level=level,className="Mage",connected=true}
 C_FriendList={GetNumFriends=function()return 1 end,GetFriendInfoByIndex=function()return friend end}
 local function update(expected)
  hints={}
  W:RefreshPersonMetadata();drain()
  assert(tab:IsVisible() and GameTooltip:IsOwned(tab) and GameTooltip:IsShown())
  if expected then
   assert(#hints==4 and hints[2]==expected,"live tooltip expected "..expected.." got "..tostring(hints[2]))
  else assert(#hints==0,"unchanged tooltip repainted") end
 end
 function GameTooltip:AddLine(line)hints[#hints+1]=line end
 tab:GetScript("OnEnter")(tab)
 update(level.." · Mage")
 friend.level=level+1;update(friend.level.." · Mage")
 friend.className="Warrior";update(friend.level.." · Warrior")
 update()
 -- Hold the display label constant while replacing the record's lookup key.
 local record=W.records[frame]
 local key,target=record.key,record.target
 record.key,record.target="row-elsewhere",nil
 hints={};W:UpdateBadges()
 assert(hints[1]:find("Row-Realm",1,true) and hints[2]:find("Click: read"),"kept a different contact's level")
 record.key,record.target=key,target
 update(friend.level.." · Warrior")
 hints={}
 W:ToggleConversationPin(frame)
 assert(hints[4]:find("Shift-click: unpin",1,true))
 hints={};W:ToggleConversationPin(frame)
 assert(hints[4]:find("Shift-click: pin",1,true))
 hints={};GameTooltip:SetOwner(UIParent,"ANCHOR_NONE")
 friend.level=level+2;W:RefreshPersonMetadata();drain()
 tab:GetScript("OnLeave")(tab)
 assert(#hints==0 and GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown(),"stole another tooltip")
 tab:GetScript("OnEnter")(tab)
 tab:Hide()
 assert(not GameTooltip:IsShown(),"hidden live row kept its tooltip")
 tab:Show()
 GameTooltip.AddLine=add
 C_FriendList=api
end
checkLiveHint(row,38)
W.records[frame].unread=7
local badges=layouts(row,function() W:UpdateBadges() end)
assert(row.unread:IsShown() and row.unread:GetText()=="7" and row.personRowOptions.identity==W.records[frame])
do
 local label=row:GetFontString()
 local old=label.GetUnboundedStringWidth
 function label:GetUnboundedStringWidth()return #self:GetText()*self:GetWidth()/6 end
 group:LayoutPeopleRows(false)
 assert(label:GetText():sub(-3)=="…" and label:GetUnboundedStringWidth()<=label:GetWidth(),"whisper name clipped by unread badge")
 assert(row.unread:GetText()=="7" and row.unread:IsShown())
 hints={}
 function GameTooltip:AddLine(line)hints[#hints+1]=line end
 row:GetScript("OnEnter")(row)
 row:GetScript("OnLeave")(row)
 GameTooltip.AddLine=add
 assert(hints[1]:find("Row-Realm",1,true),"hover lost the full name")
 local previous=canaccessvalue
 canaccessvalue=function(value)return value~=99999 end
 function label:GetUnboundedStringWidth()return 99999 end
 group:LayoutPeopleRows(false)
 assert(label:GetText()==W:ConversationLabel(frame),"a restricted measurement changed the name")
 canaccessvalue=previous
 function label:GetUnboundedStringWidth()return #self:GetText() end
 group:LayoutPeopleRows(false)
 assert(label:GetText()==W:ConversationLabel(frame),"name did not expand after reflow")
 label.GetUnboundedStringWidth=old
end
assert(row.underline:IsShown()==row.personRowOptions.selected,"live unread edge disagrees with selection")
local people=layouts(row,function() group:LayoutPeopleRows(false) end)
local tabs=layouts(row,function() group:LayoutHubTabs() end)
local oldCount=cfg.previewConversations
cfg.previewConversations=4;W:StartPreview()
local unused=assert(W.previewTabs[4])
cfg.previewConversations=3;W:StartPreview()
local sample=assert(W.previewTabs[1])
local first,second=unpack(W.previewConversations)
local stable=layouts(sample,function() W:UpdatePreviewBadges() end)
local rebound=layouts(sample,function() W:ReorderConversation(first,3,true) end)
assert(sample.personRowOptions.identity==second and sample:GetText()==second.name)
assert(W.previewConversations[W.previewSelected]==first and not sample.personRowOptions.selected)
local selectedTab=W.previewTabs[2]
assert(selectedTab.previewBound==first and W.previewTabs[4]==unused and not unused:IsShown())
assert(selectedTab.underline:IsShown() and not sample.underline:IsShown(),"recycled unread row kept the selected edge")
assert(sample.unread:IsShown() and sample.selection.rgba[4]>0 and sample.selection.rgba[4]<selectedTab.selection.rgba[4],
 "unread row needs a badge and a subtler fill than selection")
W:SetPeopleFilter("unread")
assert(not selectedTab:IsShown() and sample:IsShown(),"preview needs one filtered and one visible row")
local show,shows=selectedTab:GetScript("OnShow"),0
selectedTab:SetScript("OnShow",function(...) shows=shows+1;if show then show(...) end end)
W:UpdatePreviewBadges()
selectedTab:SetScript("OnShow",show)
assert(shows==0 and not selectedTab:IsShown(),"badge refresh briefly exposed a filtered preview row")
-- In horizontal mode, selection changes alone do not size the tab.
cfg.conversationLayout="tabs";W:ApplySettings(false,"conversationLayout");drain()
assert(selectedTab:IsShown() and not unused:IsShown() and not W.tabScroll:IsShown(),
 "switching layout exposed unused slots or hid an active preview tab")
local point=selectedTab.points.TOPLEFT
assert(point.relative==W.previewTabChild and point.x==W:TabStep() and point.y==0,
 "a bound preview tab kept its vertical list anchor")
assert(selectedTab.underline:IsShown() and selectedTab.underline.rgba[4]>0 and selectedTab.underline.points.BOTTOMRIGHT)
sample:SetWidth(1);W:UpdatePreviewBadges()
assert(sample:GetWidth()==W:TabWidth(),"sample tab did not regain its horizontal width")
local oldMatch,oldWidth=cfg.hubMatchChat,cfg.conversationTabWidth
cfg.hubMatchChat=false;cfg.conversationTabWidth=selectedTab:GetWidth()==220 and 160 or 220
W:ApplySettings(false,"conversationTabWidth");drain()
assert(selectedTab.points.TOPLEFT.x==cfg.conversationTabWidth+1,"a bound preview tab ignored a width change")
cfg.hubMatchChat,cfg.conversationTabWidth=oldMatch,oldWidth
cfg.conversationLayout="list";W:ApplySettings(false,"conversationLayout");drain()
assert(not selectedTab:IsShown() and sample:IsShown() and not unused:IsShown() and W.peopleFilter=="unread")
W:SetPeopleFilter("all")
assert(selectedTab:IsShown() and selectedTab.points.TOPLEFT.y<0 and selectedTab.underline.points.TOPLEFT)
cfg.conversationLayout="tabs";W:ApplySettings(false,"conversationLayout");drain()
assert(selectedTab.points.TOPLEFT.x==W:TabStep() and selectedTab.points.TOPLEFT.y==0)
W:ClearPreviewData()
cfg.previewConversations=oldCount
row:SetWidth(1);group:LayoutHubTabs()
assert(row:GetWidth()==group:TabWidth(),"group layout did not size a horizontal tab")
row:SetWidth(1);W:UpdateBadges()
assert(row:GetWidth()==group:TabWidth(),"badge refresh did not size a horizontal tab")
assert(badges<=1 and people<=1 and tabs<=2 and stable<=2 and rebound<=3,
 string.format("repeated person layouts per refresh (badges %d, group rows %d, tabs %d, preview %d, rebound %d)",
  badges,people,tabs,stable,rebound))
checkLiveHint(row,42)
W:MoveToWorkspace(frame,"messages");drain()
checkLiveHint(W.hubTabs[frame],46)
cfg.conversationLayout="list";W:ApplySettings(false,"conversationLayout");drain()
checkLiveHint(W.hubTabs[frame],50)
W:RefreshPersonMetadata();drain()
FCF_Close(frame);W:RemoveWorkspace(group.hostId);drain()
cfg.conversationLayout,cfg.unreadBadges,W.peopleFilter=oldLayout,oldBadges,oldFilter
""")
print("Whisper rows passed layout limits, live and sample tab visibility, selection indicators, anchors and reverse filtering.")

# The floating position must survive every dock layout, even when a saved
# tab has a different height than General and an editor grows inside it.
lua.execute("""
local group=W:CreateWorkspace("Docked group")
local frame=conversation("DockedMessage","Docked-Realm")
W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,group.hostId);drain()
local cfg=group:HubSettings()
local priorPoint,priorWidth=cfg.hubPoint,cfg.hubWidth
group.inMain,group.tabMinimized,group.dockTransition=true,true,true
group.hub:ClearAllPoints()
group.hub:SetPoint("TOPLEFT",UIParent,"TOPLEFT",14,-25)
group.hub:SetWidth(371)
group.dockTransition=nil
group:SaveHubGeometry()
assert(cfg.hubPoint==priorPoint and cfg.hubWidth==priorWidth,"docked geometry overwrote floating anchor")
group.hub:Hide();group.hub:Show()
assert(group.hub:IsShown(),"active tab rejected its own presentation")
group.inMain=nil;group.hub:Hide();group.hub:Show()
assert(not group.hub:IsShown(),"background tab surfaced on automatic Show")
group.minimized=true
local settings=W:Settings()
local auto,show=settings.autoSelect,settings.showOnIncoming
settings.autoSelect,settings.showOnIncoming=true,true
local unread=W.records[frame].unread
W:OnNativeMessage(frame,ChatTypeInfo.WHISPER.id)
assert(group.tabMinimized and not group.hub:IsShown() and W.records[frame].unread==unread+1,
 "incoming message selected a background tab")
settings.autoSelect,settings.showOnIncoming=auto,show
group.tabMinimized,group.minimized=nil,nil

-- A docked hub can remain locally shown under a hidden General. Its tray
-- lives under UIParent and must follow General without losing the queue.
local previews=settings.minimizedPreviews
settings.minimizedPreviews=true
W:OpenMessages()
W.inMain,W.tabMinimized=true,true
W:QueueMinimizedWhisper(frame,false,"While docked")
local tray=assert(W.minimizedWhisperTray)
assert(tray:IsShown())
ui.container:Hide();W:UpdateMinimizedWhispers()
assert(not tray:IsShown() and #W.minimizedWhispers>0,"hidden General left a visible notification")
ui.container:Show();W:UpdateMinimizedWhispers()
assert(tray:IsShown())
W.inMain,W.tabMinimized=nil,nil
settings.minimizedPreviews=previews
FCF_Close(frame)
W:RemoveWorkspace(group.hostId)
""")

lua.execute("""
local manager=Core.Components.WindowManager
local layout=manager.LayoutPersonRow
local frames={}
local previous={}
for f in pairs(W.records)do previous[#previous+1]=f end
for _,f in ipairs(previous)do FCF_Close(f)end
drain()
cfg.conversationLayout="list"
W:OpenMessages();W:SetPeopleFilter("all")
for i=1,12 do
 local name="Long Character Name"..i.."-Realm"
 W:RememberPersonDetails(name,{level=58,class="Mage"})
 frames[i]=conversation("HoverLive"..i,name)
 W:OnWindowOpened(frames[i])
end
drain()
local function check(row,name,person)
 assert(row:IsShown() and row.favoriteButton:IsShown())
 local button=row.favoriteButton
 local calls=0
 function manager:LayoutPersonRow(...) calls=calls+1;return layout(self,...) end
 for i=1,100 do
  button:GetScript("OnEnter")(button)
  button:GetScript("OnLeave")(button)
 end
 manager.LayoutPersonRow=layout
 local lines,add={},GameTooltip.AddLine
 function GameTooltip:AddLine(line)lines[#lines+1]=line end
 row:GetScript("OnEnter")(row)
 GameTooltip.AddLine=add
 assert(lines[1]:find(name,1,true) and lines[2]==manager:FormatPersonDetail(person),table.concat(lines," / "))
 row:GetScript("OnLeave")(row)
 assert(calls==0 and not button.hovered,"favorite hover exits caused "..calls.." person layouts")
 button:GetScript("OnMouseDown")(button,"LeftButton")
 button:GetScript("OnClick")(button,"LeftButton")
end
local frame=frames[1]
check(W.hubTabs[frame],W:ConversationLabel(frame),{level=58,class="Mage"})
assert(W:IsFavorite(frame))
for _,f in ipairs(frames)do FCF_Close(f)end
drain()
cfg.previewConversations=10;W:StartPreview()
local row=W.previewTabs[1]
local sample=row.previewBound
local before=sample.favorite
check(row,sample.name,sample)
assert(not sample.favorite~=not before)
W:ClearPreviewData()
""")

lua.execute("""
local methods=getmetatable(UIParent).__index
function methods:SetJustifyH(value) self.align=value end
function methods:SetColorTexture(_,_,_,a) self.fillAlpha=a end
W.conversationPicker=nil
cfg.previewConversations=30;W:StartPreview()
W:ShowConversationPicker(true,W.previewNavigation.all)
local picker=W.conversationPicker
assert(picker.backgroundRegions[1].fillAlpha==1,"transcript visible through conversation picker")
local row=picker.rows[1]
local label=row:GetFontString()
for _,size in ipairs({13,32}) do
 Core.db.profile.memberListFontSize=size
 picker.search.align,label.align="CENTER","CENTER"
 row.entry.unread=147
 W:RenderConversationPicker()
 assert(picker.search.align=="LEFT" and label.align=="LEFT","font refresh centered the search or results")
 assert(picker.search.points.TOPLEFT.x==row.points.TOPLEFT.x+label.points.LEFT.x,"query and results start in different columns")
 assert(label.points.LEFT.x+label:GetWidth()+8<=row:GetWidth()+row.badge.points.RIGHT.x-row.badge:GetWidth())
 local width=label:GetWidth()
 row.entry.unread=0
 W:RenderConversationPicker()
 assert(label:GetWidth()>width and not row.badge:IsShown())
end
W:ClearPreviewData()
""")
