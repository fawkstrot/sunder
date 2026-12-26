exec(open('work/test_message_appearance.py', encoding='utf-8').read())
lua.execute('''
W:ClearPreviewData();cfg.previewConversations=10;cfg.previewLines=8;cfg.favoritesSeparate=true
local favoriteCount=0;for _ in pairs(Core.db.char.whisperFavorites) do favoriteCount=favoriteCount+1 end
local recordCount=0;for _ in pairs(W.records) do recordCount=recordCount+1 end
W:StartPreview();local names={}
for _,c in ipairs(W.previewConversations) do assert(not names[c.name]);names[c.name]=true end
assert(#W.previewSamples==10 and #W.previewConversations==10)
local sample=W.previewConversations[1]
W:PreviewAction("Pin",sample);assert(sample.pinned and not W.hubActionButtons.Pin.disabled)
W.previewTabs[1].favoriteButton:GetScript("OnClick")()
local favorites=W
assert(sample.favorite and sample.host==W and #W.previewConversations==10)
assert(#W.previewSamples==10 and #W.previewConversations==10,"moving sample mutated the notification pool")
favorites.previewTabs[1].favoriteButton:GetScript("OnClick")()
assert(not sample.favorite and sample.host==W)
W:PreviewAction("Detach",sample)
local detached=sample.host;assert(detached~=W and detached.transientSettings and detached.hub:IsShown())
assert(detached.previewConversations[1]==sample and detached.hubTitleButton:GetScript("OnDragStart"))
local group=W:CreateWorkspace("Sample group")
W:MovePreviewConversation(sample,group);assert(sample.host==group and #group.previewConversations==1)
W:PreviewAction("Favorite",sample);assert(sample.host==group)
W:PreviewAction("Detach",sample)
assert(sample.host.previewConversations[1]==sample)
local reused=sample.host
W:ClearPreviewData()
assert(not W.previewSamples and not W.previewActive and not favorites.previewActive and not group.previewActive)
assert(not reused.hub:IsShown() and not W.workspaces[reused.hostId])
local afterFavorites=0;for _ in pairs(Core.db.char.whisperFavorites) do afterFavorites=afterFavorites+1 end
local afterRecords=0;for _ in pairs(W.records) do afterRecords=afterRecords+1 end
assert(favoriteCount==afterFavorites and recordCount==afterRecords,"samples changed real contacts or records")
W:StartPreview();W:PreviewAction("Detach",W.previewConversations[1]);assert(#W.previewDetachedHosts==1,"sample detached shells were not reused")
W:ClearPreviewData()
''')
print('Interactive preview passed: 10 distinct people, tab stars, pins, Favorites routing, detach/group transfers, pooled detached shells, full sample cleanup and real-data isolation.')

lua.execute("""
local previousMenu=MenuUtil
local actions
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 build(owner,{CreateButton=function(menu,label,fn)actions[label]=fn;return menu end,
   CreateTitle=function()end,CreateDivider=function()end})
end}
local char=Core.db.char
local function groupCount()
 local n=0;for _ in pairs(char.messageWorkspaces) do n=n+1 end;return n
end
local count=groupCount()
local savedCount=cfg.previewConversations
local real=W:GetWorkspace("group1")
real:OpenMessages();real:SetMinimized(true,true)
local state=char.messageWindowStates[real.hostId]
assert(state and state.minimized)
local anchor=real:HubSettings().hubPoint
local originalEdge=real.collapsedEdge
real:HubSettings().minimizeEdge=originalEdge=="TOP" and "BOTTOM" or "TOP"
cfg.previewConversations=12;W:StartPreview()
assert(#W.previewConversations==12 and cfg.previewConversations==12,"preview rewrote a chosen sample count")
local first,second=W.previewConversations[1],W.previewConversations[2]
local beforeWidth,beforeHeight=W.hub:GetWidth(),W.hub:GetHeight()
local realLock,realEdge,realMax=cfg.movementLocked,cfg.minimizeEdge,cfg.maximized
W:WorkspaceMenu(W.hub)
assert(not actions["Window settings"] and not actions["Match size…"] and not actions["Copy size to…"])
local staleLock=assert(actions["Lock position and size"],"missing sample lock")
local staleSettings=assert(actions["Whispers settings"],"missing sample settings")
local staleMax=assert(actions["Maximize window"],"missing sample maximize")
local staleDown=assert(actions["Collapse downward"],"missing alternate edge in sample menu")
assert(actions["Collapse upward"])
staleLock();assert(W:HubSettings().movementLocked and W.movementLockButton:IsShown() and cfg.movementLocked==realLock)
W:WorkspaceMenu(W.hub);assert(not actions["Maximize window"])
actions["Unlock position and size"]()
staleDown();assert(W.minimized and W.collapsedEdge=="BOTTOM" and cfg.minimizeEdge==realEdge)
W:WorkspaceMenu(W.hub);actions["Expand window"]();if W.finishCollapse then W.finishCollapse()end
W:WorkspaceMenu(W.hub);actions["Collapse upward"]();assert(W.minimized and W.collapsedEdge=="TOP")
W:SetMinimized(false,true)
staleMax();assert(W.maximized and cfg.maximized==realMax)
W:WorkspaceMenu(W.hub);actions["Restore window size"]();assert(not W.maximized)
staleMax();assert(W.maximized and cfg.maximized==realMax)
W:PreviewConversationMenu(W.previewTabs[1],first)
assert(not actions["Lock position and size"],"person menu unexpectedly contained window operations")
local staleSort=assert(actions["Sort by name"])
local staleDetach=assert(actions["Detach sample conversation"])
actions["New group with this sample"]()
local group=first.host
assert(group~=W and group.transientSettings and groupCount()==count,"sample group persisted as a real group")
assert(not char.messageWorkspaces[group.hostId] and not char.messageWindowStates[group.hostId])
W:PreviewConversationMenu(W.previewTabs[1],second)
actions["Move to "..group:WorkspaceName()]()
assert(second.host==group and #group.previewConversations==2,"temporary group was not a sample destination")
local third=W.previewConversations[1]
W:PreviewConversationMenu(W.previewTabs[1],third)
actions["Move to "..real:WorkspaceName()]()
assert(third.host==real and not real.minimized and char.messageWindowStates[real.hostId]==state,"sample changed a real group's saved visibility")
W:ClearPreviewData()
assert(real.minimized and char.messageWindowStates[real.hostId].minimized,"sample cleanup lost a minimized group")
staleMax();staleDown();staleLock();staleSettings()
assert(not W.minimized and not W.maximized and cfg.movementLocked==realLock and cfg.minimizeEdge==realEdge)
assert(W.hub:GetWidth()==beforeWidth and W.hub:GetHeight()==beforeHeight,"sample geometry leaked out of the session")
assert(real:HubSettings().hubPoint==anchor,"restoring the sample destination moved the saved group")
assert(real.collapsedEdge==originalEdge,"sampling changed a previously collapsed group's direction")
real:HubSettings().minimizeEdge=originalEdge
real:SetMinimized(false,true)
local order=char.messageTabOrders and char.messageTabOrders.messages
staleSort();staleDetach()
assert(not group.hub:IsShown() and not W.workspaces[group.hostId] and not W.previewActive)
assert((char.messageTabOrders and char.messageTabOrders.messages)==order and groupCount()==count,"old sample menu changed real order or groups")
cfg.previewConversations=savedCount
local auto=cfg.previewAutoNotify
cfg.previewAutoNotify=true
W:StartMessageSimulation()
now=now+301;W:TickMessageSimulation()
assert(not W.previewSimulation and cfg.previewAutoNotify,"automatic sample cleanup changed notification settings")
cfg.previewAutoNotify=auto
MenuUtil=previousMenu
""")
print("Sample group lifetime, delayed sample menus, chosen counts and automatic cleanup preferences passed.")

lua.execute("""
-- A transfer changes up to two visible selections, never a live recipient.
local live = assert(next(W.records))
local liveUnread, liveSelection = W.records[live].unread, W.selected
local draft = bw.editBox:GetText()
bw.editBox:SetText("Hold this draft")
W:StartPreview()
local first, moved, replacement, waiting = unpack(W.previewConversations)
local movedUnread, replacementUnread, waitingUnread = moved.unread, replacement.unread, waiting.unread
assert(movedUnread > 0 and replacementUnread > 0 and waitingUnread > 0)
W:PreviewAction("Detach", moved)
local detached = moved.host
assert(detached.previewBody:IsVisible() and detached.previewConversations[detached.previewSelected] == moved)
assert(moved.unread == 0 and moved.readMarker == #moved.lines - movedUnread + 1,
    "Detached sample still counted the conversation being displayed")
assert(detached.previewNavigation.unreadTotal == 0 and W.previewConversations[W.previewSelected] == first)
W:MovePreviewConversation(first, detached)
assert(W.previewConversations[W.previewSelected] == replacement and replacement.unread == 0
    and replacement.readMarker == #replacement.lines - replacementUnread + 1,
    "The visible replacement stayed unread")
assert(waiting.unread == waitingUnread, "Moving one sample acknowledged an unrelated conversation")
detached:SetMinimized(true,true)
first.unread = 2
W:SetMinimized(true,true)
local foldedUnread = W.previewConversations[2].unread
W:MovePreviewConversation(replacement,detached)
assert(W.minimized and W.previewConversations[1] == waiting and waiting.unread == foldedUnread,
    "Transferring from a folded sample acknowledged its hidden replacement")
assert(not detached.minimized and detached.previewConversations[detached.previewSelected] == replacement
    and first.unread == 2 and detached.previewNavigation.unreadTotal == 2,
    "Opening a folded destination acknowledged the previous selection")
W:SetMinimized(false,true)
drain()
assert(waiting.unread == 0 and first.unread == 2, "Deferred restore acknowledged the wrong sample")
local held, hovered = mouseDown, detached.hub.hovered
mouseDown, detached.hub.hovered = true, true
local pending = W.previewConversations[2]
local pendingUnread = pending.unread
W:MovePreviewConversation(pending, detached)
assert(pendingUnread > 0 and pending.unread == pendingUnread and detached.previewRenderPending,
    "A held transfer marked the sample read before the visible transcript changed")
mouseDown, detached.hub.hovered = held, hovered
detached:RenderPreview()
assert(pending.unread == 0 and detached.previewNavigation.unreadTotal == 2,
    "Rendering the held sample lost the previous selection's unread count")
W:ClearPreviewData()
assert(W.selected == liveSelection and W.records[live].unread == liveUnread
    and bw.editBox:GetText() == "Hold this draft", "A sample transfer changed a real draft or record")
bw.editBox:SetText(draft)
""")
print("Visible, folded and deferred sample transfers preserve other unread counts and live drafts.")
