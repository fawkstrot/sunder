local Core, Constants, Utils = unpack(select(2,...))
local Manager=Core.Components.WindowManager
local L=Core.Translate or string.format

-- Minimized rooms remain live receivers. The dock owns presentation only;
-- each host retains its existing geometry, history, editor and unread policy.
-- The native dock keeps its real selection. Only the foreground room lends
-- its existing hub to the main frame. A tab owns no renderer or editor.
local function roomFrame(host)
  return host.roomController and host.roomController.frame or host.selected
end

local function available(host)
  local controller=host.roomController
  if controller then
    return controller.room==host and controller:IsRoomEnabled()
      and (not controller.CanOpenRoom or controller:CanOpenRoom())
  end
  local whispers=Core:GetModule("Whispers")
  return whispers:Settings().enabled and (host==whispers or
    whispers.workspaces and whispers.workspaces[host.hostId]==host and host:HubSettings()~=nil)
end

-- A real click supersedes a selection waiting for combat or a roster.
-- Passive startup, automatic join and saved window restore are independent.
function Manager:CancelRoomSelection(nativeFrame)
  self.lastTabChoice=nativeFrame or true
  self.pendingRoomAction=nil
  for _,controller in pairs(self.chatRooms or {}) do
    if controller.pendingOpenInMain then controller:CancelRoomOpen() end
  end
end

-- A native slot can be selected before its owner is ready. Capture that
-- intent before undocking, when Blizzard will select a different frame.
function Manager:ShouldRestoreRoomTab(frame,wasSelected)
  if self.activeRoomTab or self.pendingRoomAction or self.lastTabChoice and self.lastTabChoice~=frame then return false end
  local ui=Core:GetModule("UIManager")
  if ui.mainControls and ui.mainControls.minimized then return false end
  local dock=_G.GENERAL_CHAT_DOCK
  local selected=dock and (FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(dock) or dock.selected)
  return frame.isDocked and selected==frame or wasSelected and not self.lastTabChoice
end

local function refreshDock(manager)
  local ui=Core:GetModule("UIManager")
  local dock=ui.dock
  if ui.RefreshRoomTabPresentation then ui:RefreshRoomTabPresentation() end
  if dock and dock.windowControls then dock.windowControls.fitMainActions(true) end
  if dock and dock.UpdateTabOrder then dock:UpdateTabOrder() else manager:RefreshMinimizedTabs() end
  if ui.container and ui.container.windowSurfaceRegistered then
    manager:ApplyNativeSurface(ui.container,dock)
    manager:UpdateChatWindowOpacity(ui.container)
  end
  manager:RefreshRoomToasts()
end

local function waitForCombat(manager)
  if not manager.tabStateEvents then
    local events=CreateFrame("Frame")
    manager.tabStateEvents=events
    events:SetScript("OnEvent",function(frame)
      frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
      local pending,action,drafts=manager.pendingTabStates,manager.pendingRoomAction,manager.pendingNativeDrafts
      manager.pendingTabStates,manager.pendingRoomAction,manager.pendingNativeDrafts={},nil,nil
      -- A disabled or closed room must always give the frame back, even
      -- if a newer selection was queued and then cancelled during combat.
      if manager.activeRoomTab and not manager.activeRoomTab.tabMinimized then manager:LeaveRoomTab() end
      for owner,wanted in pairs(pending or {}) do
        if available(owner) then manager:SetTabMinimized(owner,wanted) end
      end
      local placements=manager.pendingGroupPlacements
      manager.pendingGroupPlacements=nil
      for _,apply in pairs(placements or {}) do apply() end
      if action and action.profile==Core.db.profile then action.run() end
      if drafts then for _,finish in pairs(drafts) do finish() end end
    end)
  end
  manager.tabStateEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- The most recent click wins selection, but each protected editor keeps
-- its own draft. A repeated click on an empty box cannot replace that draft.
function Manager:DeferNativeDraft(editor,finish)
  self.pendingNativeDrafts=self.pendingNativeDrafts or {}
  self.pendingNativeDrafts[editor]=finish
  waitForCombat(self)
end

function Manager:DeferGroupPlacement(host,apply)
  self.pendingGroupPlacements=self.pendingGroupPlacements or {}
  self.pendingGroupPlacements[host]=apply
  waitForCombat(self)
end

function Manager:DeferRoomAction(host,run,owner)
  -- A later action for this host must resolve against its current shape,
  -- without first replaying an older Minimize or Pop out on the same hub.
  if host and self.pendingTabStates then self.pendingTabStates[host]=nil end
  self.pendingRoomAction={profile=Core.db.profile,host=host,run=run,owner=owner}
  waitForCombat(self)
end

function Manager:RefreshRoomTabBody()
  local host=self.activeRoomTab
  if not host or not host.tabMinimized or host.dockTransition or self.refreshingRoomBody then return end
  if not available(host) then self:RemoveMinimizedTab(host);return end
  local ui=Core:GetModule("UIManager")
  local root,hub=ui.container,host.hub
  if root.mainBodyHidden then
    host.dockWasHidden=true
    ui:ReleaseMessageInput(roomFrame(host))
    hub:Hide()
    return
  end
  self.refreshingRoomBody=true
  -- During a collapse the main window clips the full-height room as one
  -- piece. Reflow only when the expanded geometry changes.
  local height=root.mainBodyClipped and Core.db.profile.frameHeight or root:GetHeight()
  if hub:GetWidth()~=root:GetWidth() or hub:GetHeight()~=height then
    hub:SetSize(root:GetWidth(),height)
  end
  hub:Show()
  host:PresentWindowBody(true,1)
  host:SyncWorkspacePresentation()
  host.hubChrome:Hide()
  if host.roomResize then host.roomResize:Hide() end
  if hub.windowSurface then hub.windowSurface.frame:Hide() end
  if root.windowResizeGrip then self:RaiseWindowResizer(root,host.hubContent) end
  if host.dockWasHidden and not root.mainBodyClipped then
    host.dockWasHidden=nil
    local controller=host.roomController
    if controller then
      if controller.AcknowledgeMessages and controller:IsRoomConversationVisible() then controller:AcknowledgeMessages() end
    elseif host.selected then
      local whispers=Core:GetModule("Whispers")
      if whispers:IsReading(host.selected) then whispers:MarkRead(host.selected);whispers:UpdateBadges() end
      whispers:UpdateMinimizedWhispers()
    end
  end
  self.refreshingRoomBody=nil
end

local function unmount(manager)
  local host=manager.activeRoomTab
  if not host then return end
  local hub,home=host.hub,host.dockHome
  local ui=Core:GetModule("UIManager")
  ui:ReleaseMessageInput(roomFrame(host))
  host.dockTransition=true
  if host.peopleDivider then host.peopleDivider:Hide() end
  hub:Hide()
  manager.activeRoomTab=nil
  host.inMain,host.inMainSidebar,host.inMainListTop,host.dockWasHidden=nil,nil,nil,nil
  host.minimized=true
  hub:ClearAllPoints()
  hub:SetParent(home.parent)
  hub:SetFrameStrata(home.strata)
  hub:SetFrameLevel(home.level)
  hub:SetToplevel(true)
  hub:SetClampedToScreen(true)
  hub:EnableMouse(true)
  local settings=host:HubSettings()
  hub:SetSize(settings and settings.hubWidth or home.width,home.height)
  hub:SetPoint(unpack(home.anchor))
  if hub.windowSurface then hub.windowSurface.frame:Show() end
  host.hubChrome:Show()
  if home.opacity then manager:RegisterChatOpacity(hub,home.opacity.id,home.opacity.exempt) end
  host.dockHome,host.dockTransition=nil,nil
  if not settings then return end
  if not host.roomController then host:ApplyWorkspaceMetrics() end
  host:PresentWindowBody(false,1)
  host:PresentCollapsedHeader()
  if host.tabMinimized then host:SaveMessageWindowState() end
end

function Manager:LeaveRoomTab(afterCombat)
  local host=self.activeRoomTab
  if not host then return end
  if InCombatLockdown() then
    Manager:DeferRoomAction(host,function()
      if self.activeRoomTab~=host then return end
      self:LeaveRoomTab()
      if afterCombat then afterCombat() end
    end)
    return
  end
  unmount(self)
  refreshDock(self)
end

function Manager:RemoveMinimizedTab(host)
  if self.pendingRoomAction and self.pendingRoomAction.host==host then self.pendingRoomAction=nil end
  if self.pendingTabStates then self.pendingTabStates[host]=nil end
  if not host.tabMinimized and not (self.minimizedHosts and self.minimizedHosts[host]) then return end
  host.tabMinimized=nil
  if self.minimizedHosts then self.minimizedHosts[host]=nil end
  if host.minimizedTab then host.minimizedTab:Hide() end
  if host.inMain then
    if not InCombatLockdown() then self:LeaveRoomTab();return end
    host.hub:Hide()
    waitForCombat(self)
  end
  self:RefreshMinimizedTabs()
end
function Manager:SetTabMinimized(host,value,passive)
  if host and host.tabGroup and value then return self:MinimizeGroup(host) end
  if not host or not host.hub or value and (host.previewActive or host.isolatedRoom) then return end
  if InCombatLockdown() then
    local action=self.pendingRoomAction
    if action and (action.host==host or action.owner and action.owner==host.roomController) then
      self.pendingRoomAction=nil
    end
    self.pendingTabStates=self.pendingTabStates or {};self.pendingTabStates[host]=not not value
    waitForCombat(self);return
  end
  if value then
    local ui=Core:GetModule("UIManager")
    if not ui.container then return end
    if host.inMain then self:LeaveRoomTab();return end
    if host.finishCollapse then host.finishCollapse()end
    host:SetMinimized(true,true)
    host.tabMinimized=true;host.windowManuallyClosed=false
    self.minimizedHosts=self.minimizedHosts or {};self.minimizedHosts[host]=true
    local frame=host.roomController and host.roomController.frame or host.selected
    if frame then ui:ReleaseMessageInput(frame)end
    host.hub:Hide()
  else
    self:RemoveMinimizedTab(host)
    host:SetMinimized(false,true)
    local cfg=host:HubSettings()
    if cfg.hubPoint then
      host.hub:ClearAllPoints()
      host.hub:SetPoint(cfg.hubPoint,UIParent,cfg.hubPoint,cfg.hubX,cfg.hubY)
    end
    host.hub:Show();self:SetChatWindowBaseAlpha(host.hub, 1);host:LayoutHub()
    if not passive then
      if host.roomController then host.roomController:SelectInput()
      elseif host.selected then Core:GetModule("Whispers"):SelectConversation(host.selected,false)end
    end
  end
  if not passive and not self.changingGroups and not host.tabGroup and not host.transientSettings then
    self:RetirePendingSeat(self:GroupID(host))
  end
  host:SaveMessageWindowState();self:RefreshMinimizedTabs()
  if host.UpdateMinimizedWhispers and not host.roomController then host:UpdateMinimizedWhispers()end
end

function Manager:SelectRoomTab(host,skipInput)
  if not host or not host.hub or host.previewActive or host.transientSettings or host.isolatedRoom then return false end
  if host.tabGroup then return self:SelectGroupTab(host,skipInput) end
  local ui=Core:GetModule("UIManager")
  local root,hub=ui.container,host.hub
  if not root or not ui.dock or not available(host) then return false end
  self:CancelRoomSelection()
  if InCombatLockdown() then
    local settings=host:HubSettings()
    Manager:DeferRoomAction(host,function()
      if host:HubSettings()==settings then self:SelectRoomTab(host,skipInput) end
    end)
    return false
  end
  if self.pendingTabStates then self.pendingTabStates[host]=nil end
  if ui.mainControls and ui.mainControls.minimized then ui:SetMainMinimized(false,true) end
  if self.activeRoomTab~=host then
    if not host.tabMinimized then self:SetTabMinimized(host,true) end
    unmount(self)
    host.dockHome={parent=hub:GetParent(),anchor={hub:GetPoint(1)},width=hub:GetWidth(),height=hub:GetHeight(),
      strata=hub:GetFrameStrata(),level=hub:GetFrameLevel(),opacity=hub.chatOpacityState}
    host.dockTransition=true
    self.activeRoomTab=host
    host.inMain,host.minimized,host.windowManuallyClosed=true,false,false
    self:RegisterChatOpacity(hub,nil)
    hub:ClearAllPoints()
    hub:SetClampedToScreen(false)
    hub:SetToplevel(false)
    hub:EnableMouse(false)
    hub:SetParent(root)
    hub:SetFrameStrata(root:GetFrameStrata())
    hub:SetFrameLevel(root:GetFrameLevel()+1)
    hub:SetPoint("TOPLEFT",root,"TOPLEFT")
    host.hubChrome:Hide()
    if hub.windowSurface then hub.windowSurface.frame:Hide() end
    host.dockTransition=nil
    if not host.roomController then host:ApplyWorkspaceMetrics() end
  end
  self:RefreshRoomTabBody()
  refreshDock(self)
  local controller=host.roomController
  if controller then
    if controller.AcknowledgeMessages and controller:IsRoomConversationVisible() then controller:AcknowledgeMessages() end
    if not skipInput then controller:SelectInput() end
  elseif host.selected and not skipInput then
    Core:GetModule("Whispers"):SelectConversation(host.selected,false)
  end
  host:SaveMessageWindowState()
  return true
end

function Manager:PopOutRoomTab(host)
  if not host or host~=self.activeRoomTab or host.dockTransition or InCombatLockdown() then return end
  self:SetTabMinimized(host,false)
end

local function isOpen(host)
  return host and host.hub and host.hub:IsShown() and not host.tabMinimized
end

-- A closed room has no reason to allocate a native slot or even a shell.
-- Resolve current owners on each pass, including after a profile switch.
local function rooms(manager,includeOpen)
  local list={}
  local whispers=Core:GetModule("Whispers")
  local controllers=manager.chatRooms or {}
  local function add(id,host,controller,group)
    if host and (host.previewActive or host.transientSettings or host.isolatedRoom) then return end
    if not includeOpen and isOpen(host) then return end
    list[#list+1]={id=id,host=host,controller=controller,group=group}
  end
  local guild,party,trade=controllers.guild,controllers.party,controllers.trade
  if guild and guild:CanOpenRoom() then add("guild",guild.room,guild) end
  local showWhispers=whispers:Settings().enabled
  if showWhispers then add("whispers",whispers) end
  if party and party:IsRoomEnabled() then add("party",party.room,party) end
  if trade and trade:IsRoomEnabled() and (includeOpen or trade.room and trade.room.tabMinimized or trade:HasRecentOffers()) then
    add("trade",trade.room,trade)
  end
  local groups=showWhispers and whispers:WorkspaceGroups() or {}
  for _,group in ipairs(groups) do
    local host=whispers.workspaces and whispers.workspaces[group.id]
    add(group.id,host,nil,group)
  end
  return list,groups
end

local function roomState(room,selecting)
  local controller=room.controller
  if not controller then
    return Core:GetModule("Whispers"):RoomTabState(room.host,selecting)
  end
  local count=controller.unread or 0
  if selecting and count>0 then
    local frame=controller.frame
    if not (frame and Core:GetModule("UIManager"):GetChatWindow(frame))
      and not (controller.CanRecallUnread and controller:CanRecallUnread()) then return true,0 end
  end
  return true,count
end

-- Move the cursor by room, even when the first conversation is scrolled
-- back and intentionally stays unread. Only its normal presenter can read it.
function Manager:CycleUnreadRooms()
  if InCombatLockdown() then return false end
  local list=rooms(self,true)
  local start=0
  for i,room in ipairs(list) do if room.id==self.lastUnreadRoom then start=i end end
  for step=1,#list do
    local room=list[(start+step-1)%#list+1]
    local _,unread,frame=roomState(room,true)
    if unread>0 then
      self:CancelRoomSelection()
      local controller=room.controller
      if controller then
        if controller.historyMode then controller:ToggleHistory(false) end
        controller.openInMain=not isOpen(room.host)
        if controller:Open() then self.lastUnreadRoom=room.id;return true end
      elseif frame and Core:GetModule("UIManager"):GetChatWindow(frame) then
        if not isOpen(room.host) and not room.host.tabMinimized then
          room.host.selected=frame
          self:SelectRoomTab(room.host,true)
        end
        room.host:SelectConversation(frame,false)
        self.lastUnreadRoom=room.id
        return true
      end
    end
  end
  self.lastUnreadRoom=nil
  return false
end

-- Include docked tabs in the names reserved on this surface only.
function Manager:UniqueWindowLabel(name,used)
  local label,index=name,2
  while used[label:lower()] do
    label=name.." ("..index..")"
    index=index+1
  end
  used[label:lower()]=true
  return label
end

-- Native tabs and saved groups can be absent from a particular menu. Assign
-- the full set before hiding anything. A caption is never a saved ID.
local GROUP_LABEL="Whisper group: %s"
local DETACHED_LABEL="Detached: %s"
local MAIN_LABEL="Whispers: %s"

local function prefixed(pattern,name)
  local prefix=L(pattern,"")
  return prefix~="" and name:sub(1,#prefix):lower()==prefix:lower()
end

local function qualified(pattern,name)
  return prefixed(pattern,name) and name or L(pattern,name)
end

-- A group called Trade (2) should be as easy to distinguish from the
-- board as one called Trade. Keep literal suffixes in the player's name.
local function reserved(used,name)
  local key=name:lower()
  if used[key] then return true end
  local base=key:match("^(.+) %([1-9]%d*%)$")
  return base and used[base]
end

-- Give literal numbered names priority over a generated suffix. Attach the
-- same suffix to the short and long forms, even if only one will be shown.
local function numberChoices(items,pattern)
  local count,taken={},{}
  for _,item in ipairs(items) do
    local full=qualified(pattern,item.name)
    item.qualified=full
    local key=full:lower()
    count[key]=(count[key] or 0)+1
  end
  for _,item in ipairs(items) do
    local key=item.qualified:lower()
    local suffix=""
    if taken[key] then
      local i=taken[key]
      repeat
        suffix=" ("..i..")"
        i=i+1
      until not count[key..suffix]
      taken[key]=i
    else
      taken[key]=2
    end
    item.qualified=item.qualified..suffix
    item.short=item.name..suffix
    item.duplicate=count[key]>1
  end
end

local function detachedChoices(manager,whispers)
  local ui=Core:GetModule("UIManager",true)
  local native={}
  for _,window in pairs(ui and ui.state and ui.state.windows or {}) do
    if manager:IsOpenDetachedWindow(window) then
      local frame=window.chatFrame
      local id=frame:GetName()
      local tab=_G[id.."Tab"]
      local record=whispers and whispers.records and whispers.records[frame]
      local title=record and record.name
      local slot=tonumber(id:match("^ChatFrame(%d+)$"))
      if not record and slot and FCF_GetChatWindowInfo then
        local ok,value=pcall(FCF_GetChatWindowInfo,slot)
        if ok then title=value end
      end
      local configured=Utils.chatWindowLabel(frame,title)
      local name=not record and tab and tab.Text and Utils.chatWindowLabel(frame) or configured
      native[#native+1]={id=id,frame=frame,window=window,record=record,name=name,configured=configured}
    end
  end
  table.sort(native,function(a,b)return a.id<b.id end)
  numberChoices(native,DETACHED_LABEL)
  return native
end

-- Saved groups and their open settings cards outlive native tabs. Reserve
-- both forms of their names first so detaching a tab never changes a card's
-- target. Keep the prefixes of the other window types unambiguous too.
function Manager:WindowChoices(options)
  local whispers=Core:GetModule("Whispers",true)
  local groups=options and options.groups or whispers and whispers.WorkspaceGroups and whispers:WorkspaceGroups() or {}
  local used=options and options.used or {}
  local primary=whispers and whispers.WorkspaceName and whispers:WorkspaceName() or L("Whispers")
  local default=L("Whispers"):lower()
  local keepDefault=primary:lower()==default and not used[default]
  for _,name in ipairs({"Chat","General","Guild","Guild Chat","Party","Raid","Party Chat","Raid Chat","Party & Raid","Trade","Trade board","Whispers","Detached whispers (default)"}) do
    used[L(name):lower()]=true
  end
  for _,host in ipairs(options and options.samples or {}) do
    if host.sampleGroup and host.previewActive then used[host:WorkspaceName():lower()]=true end
  end
  -- A native Whispers tab needs a distinct room label without repeating
  -- the default name. Preserve the normal prefix for renamed workspaces.
  local full=not keepDefault and primary:lower()==default and ("Sunder · "..primary) or qualified(MAIN_LABEL,primary)
  if not keepDefault and (reserved(used,primary) or prefixed(GROUP_LABEL,primary) or prefixed(DETACHED_LABEL,primary)) then
    primary=self:UniqueWindowLabel(full,used)
  end
  used[primary:lower()]=true
  used[full:lower()]=true
  numberChoices(groups,GROUP_LABEL)
  for _,group in ipairs(groups) do
    local key=group.qualified:lower()
    group.conflict=used[key]
    used[key]=true
  end
  for _,group in ipairs(groups) do
    if group.conflict then group.qualified=self:UniqueWindowLabel(group.qualified,used) end
    local name=group.name
    local busy=reserved(used,name) or used[group.short:lower()] or prefixed(DETACHED_LABEL,name) or prefixed(MAIN_LABEL,name)
    group.label=busy and group.qualified or group.short
  end
  if options and (options.dock or options.groupsOnly) then return groups,nil,primary end
  for _,group in ipairs(groups) do used[group.label:lower()]=true end
  local native=detachedChoices(self,whispers)
  for _,item in ipairs(native) do used[item.qualified:lower()]=true end
  for _,item in ipairs(native) do
    item.label=(item.duplicate or reserved(used,item.short)) and item.qualified or item.short
    used[item.label:lower()]=true
  end
  if options and options.visibility then
    for _,item in ipairs(native) do
      local id=self:NativeChatOpacityID(item.frame)
      if id and id~="detached-whispers" then
        -- A native tab may show a longer live caption than the configured
        -- name. Keep the existing preference text only if it is unambiguous.
        local caption=id:match("^whisper:") and Utils.chatWindowLabel(item.frame,whispers:ConversationName(item.frame)) or item.configured
        local alias=qualified(DETACHED_LABEL,caption)
        item.opacityID=id
        item.opacityLabel=not used[alias:lower()] and alias or item.qualified
        used[item.opacityLabel:lower()]=true
      end
    end
  end
  return groups,native,primary
end

local function fixedLabel(room)
  if room.id=="trade" then return L("Trade"),L("Open Trade"),"Trade board" end
  if room.id=="guild" then return L("Guild"),L("Open Guild Chat"),"Guild Chat" end
  if room.controller.raid then return L("Raid"),L("Open Party Chat for your raid"),"Raid Chat" end
  return L("Party"),L("Open Party Chat"),"Party Chat"
end

-- Give the native tabs and built-in rooms first choice, even though
-- Whispers is listed before Party and Trade. Keep a lone tab short.
local function namedRooms(manager,dock,includeOpen,used)
  local list,groups=rooms(manager,includeOpen)
  used=used or {}
  used[L("General"):lower()]=true
  for frame in pairs(dock and dock.nativeTabOffsets or {}) do
    used[Utils.chatWindowLabel(frame):lower()]=true
  end
  for _,room in ipairs(list) do
    if room.controller then
      local label,hint,long=fixedLabel(room)
      room.label=manager:UniqueWindowLabel(used[label:lower()] and L(long) or label,used)
      room.hint=hint
    end
  end
  -- A lone Trade group can keep its compact tab until the channel earns
  -- a tab. The bubbles always list the channel and use the qualified name.
  local trade=L("Trade"):lower()
  local lone=not includeOpen and not used[trade]
  local _,_,primary=manager:WindowChoices({groups=groups,used=used,dock=true})
  for _,room in ipairs(list) do
    if room.group then
      local group=room.group
      room.label=lone and not group.duplicate and group.short:lower()==trade and group.short or group.label
      room.hint=room.label
    elseif room.id=="whispers" then
      room.label,room.hint=primary,L("Open Whispers")
    end
  end
  return list
end

-- Floating windows use exactly the same live owners and labels as General.
function Manager:GroupRoomIndex(members)
  local index,native,used={},{},{}
  for _,member in ipairs(members or {}) do
    if member.nativeHeader then
      local info=self:NativeGroupInfo(member)
      if info then
        native[member]=info
        used[info.label:lower()]=true
      end
    end
  end
  for _,room in ipairs(namedRooms(self,nil,true,used)) do
    if room.host then index[room.host]=room end
  end
  return index,native
end
function Manager:GroupRoomInfo(host,index)
  local room=(index or self:GroupRoomIndex())[host]
  if not room then return end
  local _,count=roomState(room)
  return {label=room.label,roomID=room.id,controller=room.controller,unread=count,
    watchSignal=room.controller and room.controller.watchSignal}
end

-- Resolve the owner again at click time. A profile, workspace or room may
-- have disappeared while a menu was open or a mouse button was down.
local function openRoom(id,host,controller,saved,profile,character)
  if profile and (Core.db.profile~=profile or Core.db.char~=character) then return end
  if InCombatLockdown() then
    Manager:CancelRoomSelection()
    Manager:DeferRoomAction(host,function()openRoom(id,host,controller,saved,profile,character)end,controller)
    return
  end
  for _,room in ipairs(rooms(Manager,true)) do
    if room.id==id and room.host==host and room.controller==controller
      and (room.group and room.group.saved)==saved then
      Manager:CancelRoomSelection()
      if host and host.tabMinimized then
        Manager:SelectRoomTab(host)
      elseif controller then
        controller.openInMain=not isOpen(host)
        controller:Open()
      else
        local workspace=host or Core:GetModule("Whispers"):GetWorkspace(id)
        if isOpen(workspace) then workspace:OpenMessages()
        else
          workspace:EnsureHub()
          Manager:SelectRoomTab(workspace)
        end
      end
      return
    end
  end
end

-- More is a snapshot of the omitted buttons. Never dispatch a held
-- selection through a launcher reused by another profile or workspace.
function Manager:OpenOverflowRoom(row)
  local list=row:GetParent()
  local dock=self.roomShortcut:GetParent()
  local source=dock.hiddenRoomTabs[row.roomIndex]
  if not row:IsVisible() or source~=row.source or not source or source:IsShown()
    or source.roomID~=row.roomID or source.host~=row.host or source.controller~=row.controller
    or source.savedGroup~=row.savedGroup then return end
  local profile,character=row.profile,row.character
  list:Hide()
  openRoom(source.roomID,source.host,source.controller,source.savedGroup,profile,character)
end

function Manager:ShowRoomMenu(owner)
  local profile=Core.db.profile
  Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
    if menu.CreateTitle then menu:CreateTitle(L("Chat rooms")) end
    local list=namedRooms(self,owner:GetParent(),true)
    local function current()
      return profile==Core.db.profile and owner==self.roomShortcut and owner:IsVisible()
    end
    if #list==0 then
      menu:CreateButton(L("Window settings"),function()
        if current() then Core:GetModule("Config"):InspectWindow("main") end
      end)
    end
    for _,room in ipairs(list) do
      local host,controller,id=room.host,room.controller,room.id
      local saved=room.group and room.group.saved
      local live=host and host.tabMinimized
      local state=host and host.inMain and L("In main chat") or live and L("Minimized")
        or isOpen(host) and L("Floating") or L("Closed")
      local count=live and select(2,roomState(room)) or 0
      local suffix=count>0 and ("  ·  "..self:UnreadMessageText(count,id)) or ""
      if controller and controller.watchSignal then suffix=suffix.."  ·  "..L("Watched item") end
      menu:CreateButton(room.label.."  ·  "..state..suffix,function()
        if current() then openRoom(id,host,controller,saved) end
      end)
    end
  end)
end

function Manager:HasRoomShortcut(tab)
  return self.roomShortcut and tab and tab.chatFrame and tab.chatFrame==_G.ChatFrame1 and tab.chatFrame.isDocked
end
function Manager:ShowRoomShortcutHint(tab)
  if self:HasRoomShortcut(tab) then
    local hint=InCombatLockdown() and L("Click the bubbles for the room list.") or L("Click the bubbles for the next unread room.")
    GameTooltip:AddLine(hint,.75,.8,.85)
  end
end

local function tooltip(button)
  local hints=Core.db.profile.chatTabTooltips~=false
  if button~=Manager.roomShortcut and button.launcher and not hints then Manager:HideOwnedTooltip(button);return end
  local top=button:GetTop()
  local below=top and UIParent:GetTop()-top*button:GetEffectiveScale()/UIParent:GetEffectiveScale()<96
  GameTooltip:SetOwner(button,below and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
  if button==Manager.roomShortcut then
    Manager:WatchCombatTooltip(button,tooltip)
    GameTooltip:AddLine(L("Chat rooms"),1,1,1)
    if InCombatLockdown() then
      GameTooltip:AddLine(L("Click for the room list."),.85,.82,.76)
    else
      GameTooltip:AddLine(L("Click for the next unread room or the room list."),.85,.82,.76)
      GameTooltip:AddLine(L("Right-click for the room list."),.75,.8,.85)
    end
  elseif button.launcher then
    GameTooltip:AddLine(button.openLabel,1,1,1)
    GameTooltip:AddLine(L("Closed"),.70,.73,.78)
  else
    GameTooltip:AddLine(button.controller and button.host:WorkspaceName() or button.roomLabel,1,1,1)
    if button.roomID=="guild" then
      button.hoverPresence=button.controller:GuildCountText()
      GameTooltip:AddLine(button.hoverPresence,.75,.8,.85)
    end
    if button.unreadCount>0 then GameTooltip:AddLine(Manager:UnreadMessageText(button.unreadCount,button.roomID),1,.8,.4) end
    if hints then
      local member=button.host
      if button.selectedGroupTab and member.minimized then
        GameTooltip:AddLine(L("Click to expand this window"),.75,.8,.85)
      elseif button.selectedGroupTab and not member.roomController and not member.nativeHeader and #(member.hubOrder or {})>0 then
        GameTooltip:AddLine(L("Click to find a conversation"),.75,.8,.85)
      elseif not button.selectedGroupTab then
        GameTooltip:AddLine(button.groupFrame and L("Select tab") or L("Select room"),.75,.8,.85)
      end
      if member and not InCombatLockdown() and Manager.CanGroup and Manager:CanGroup(member)
        and (not member.tabMinimized or Manager:CanMove(Manager:Settings("main"))) then
        GameTooltip:AddLine(L("Drag to another header or into open space."),.75,.8,.85)
      end
      if button.unreadCount>0 then
        Manager:WatchCombatTooltip(button,tooltip)
        Manager:ShowRoomShortcutHint(_G.ChatFrame1Tab)
      end
    end
  end
  if button.controller and button.controller.watchSignal then
    GameTooltip:AddLine(L("New offer for a watched item"),1,.8,.4)
  end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function styleTab(button)
  local label=button:GetFontString()
  local hover=button.hovered
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  local active=button.host and (button.host.inMain or button.selectedGroupTab) and not button.launcher
  -- For membership rooms the color answers "am I in this group?".
  local quiet=button.launcher
  if button.roomID=="party" and button.controller then
    quiet=not button.controller.grouped and not active and button.unreadCount==0
  elseif button.roomID=="guild" and button.controller then
    quiet=false -- The room list already requires membership.
  end
  if button.roomMark and button.roomMark:IsShown() then
    Manager:StyleTitleIcon(button.roomMark,hover,quiet)
  end
  local padding=button.compactPadding or Manager.MINIMIZED_TAB_PADDING
  Manager:StyleTitleLine(button,active and not button.singleTitle,padding,padding,
    accent and accent.r or 1,accent and accent.g or .8,accent and accent.b or .4)
  button.hoverWash:SetShown(Core.db.profile.chatHoverWash and hover or false)
  if Manager:StyleUnreadTab(button.badge,label) then return end
  if quiet then
    if hover then label:SetTextColor(.81,.84,.88) else label:SetTextColor(.45,.48,.52) end
  elseif hover then
    label:SetTextColor(1,.95,.82)
  elseif accent then
    label:SetTextColor(accent.r,accent.g,accent.b)
  else
    label:SetTextColor(1,.88,.67)
  end
  label:SetAlpha(button.pressed and .72 or quiet and not hover and .9 or 1)
end

local function newTab(parent,launcher)
  local button=CreateFrame("Button",nil,parent)
  button.launcher=launcher
  Manager:BindTitleButtonFont(button)
  button.hoverWash=button:CreateTexture(nil,"BACKGROUND")
  button.hoverWash:SetAllPoints();button.hoverWash:SetColorTexture(1,.84,.62,.05)
  button.badge=button:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  button.badge:SetPoint("RIGHT",-Manager.MINIMIZED_TAB_PADDING,0)
  button:SetScript("OnClick",function(b)
    if b:IsVisible() then openRoom(b.roomID,b.host,b.controller,b.savedGroup) end
  end)
  Manager:BindFilterButton(button,styleTab,tooltip)
  return button
end

function Manager:CreateRoomTabButton(parent)
  return newTab(parent,false)
end

local function prepareTab(manager,room,parent,size)
  local host=room.host
  local populated,unread=roomState(room)
  -- Explicitly opening an empty pane from the bubbles still needs a
  -- selected tab and Pop out. It leaves the row as soon as we switch away.
  if not populated and not (host and host.inMain) then return end
  local launcher=not (host and host.tabMinimized)
  local button
  if launcher then
    unread=0
    button=manager.roomLaunchers[room.id] or newTab(parent,true)
    manager.roomLaunchers[room.id]=button
  else
    button=host.minimizedTab or newTab(parent,false)
    if not host.minimizedTab and manager.BindGroupDrag then manager:BindGroupDrag(button,host) end
    host.minimizedTab=button
  end
  return manager:PrepareRoomTabButton(button,room,size,unread,launcher)
end

function Manager:PrepareRoomTabButton(button,room,size,unread,launcher)
  local manager,host=self,room.host
  local label,openLabel=room.label,room.hint
  local revision=manager.roomTabFontRevision
  local renamed=button.roomLabel~=label
  local countChanged=button.unreadCount~=unread
  if renamed or button.fontRevision~=revision or button.titleSize~=size then
    button.roomLabel,button.fontRevision,button.titleSize=label,revision,size
    button:SetText(label)
    local font=button:GetFontString()
    manager:ApplyWindowTitle(font)
    manager:CenterHeaderLabel(font)
    button.textWidth=manager:TextWidth(font,label,size)
    button.layoutWidth=nil
    manager:ApplyWindowTitle(button.badge)
    button.unreadCount=nil
  end
  local saved=room.group and room.group.saved
  if button.unreadCount~=unread or button.host~=host or button.savedGroup~=saved then
    manager:UpdateUnreadBadge(button.badge,unread,size,true,saved or host)
    manager:CenterHeaderLabel(button.badge)
    button.unreadCount=unread
  end
  button.roomID,button.host,button.controller,button.openLabel=room.id,host,room.controller,openLabel
  button.savedGroup=saved
  local signal=room.controller and room.controller.watchSignal
  local signalChanged=button.watchSignal~=signal
  button.watchSignal=signal
  if button.hovered and (renamed or countChanged or signalChanged or
      not launcher and room.id=="guild" and button.hoverPresence~=room.controller:GuildCountText()) then
    manager:RefreshOwnedTooltip(button,tooltip)
  end
  local pad=manager.MINIMIZED_TAB_PADDING
  button.badgeReserve=unread>0 and button.badge:GetWidth()+pad or 0
  button.reserve=button.badgeReserve+(signal and 16 or 0)
  button.naturalWidth=math.max(manager.MINIMIZED_TAB_MIN_WIDTH,button.textWidth+pad*2+button.reserve)
  return button
end

local function placeTab(manager,button,x,parent,markWidth)
  local width,height=button.tabWidth,manager:HeaderRowHeight()
  local pad,reserve=button.compactPadding or manager.MINIMIZED_TAB_PADDING,button.reserve
  local level=parent:GetFrameLevel()+1
  if button:GetFrameLevel()~=level then button:SetFrameLevel(level) end
  if markWidth>0 then
    if not button.roomMark then
      button.roomMark=button:CreateTexture(nil,"ARTWORK")
    end
    local size=manager:TitleIconSize()
    if button.groupFrame then
      button.roomMark:SetTexture(manager:NativeGroupIcon(button.groupFrame))
      button.roomMark.roomGlyph=nil
    else
      manager:ApplyRoomIcon(button.roomMark,button.host,button.roomID,button.controller)
    end
    if button.roomMark:GetWidth()~=size then button.roomMark:SetSize(size,size) end
    button.roomMark:Show()
  elseif button.roomMark then button.roomMark:Hide() end
  if button.tabX~=x or button.layoutWidth~=width or button.layoutReserve~=reserve
    or button.layoutPad~=pad or button.layoutMarkWidth~=markWidth then
    if markWidth>0 then
      button.roomMark:ClearAllPoints()
      button.roomMark:SetPoint("LEFT",pad,0)
    end
    button.badge:ClearAllPoints()
    button.badge:SetPoint("RIGHT",-pad,0)
    button.layoutPad,button.layoutMarkWidth=pad,markWidth
    button.tabX,button.layoutWidth,button.layoutReserve=x,width,reserve
    button:ClearAllPoints();button:SetPoint("LEFT",parent,"LEFT",x,0)
    button:SetSize(width,height)
    local font=button:GetFontString()
    font:ClearAllPoints();font:SetPoint("LEFT",pad+markWidth,0);font:SetPoint("RIGHT",-pad-reserve,0)
    -- Reanchoring can leave the label's own width at the previous font size.
    local labelWidth=math.max(1,width-pad*2-reserve-markWidth)
    font:SetWidth(labelWidth)
    if labelWidth<button.textWidth then
      manager:FitPlainLabel(font,button.roomLabel,labelWidth)
      button.shortTitle=true
    elseif button.shortTitle then
      font:SetText(button.roomLabel)
      button.shortTitle=nil
    end
    font:SetJustifyH(reserve+markWidth>0 and "LEFT" or "CENTER")
  end
  local star=manager:RoomWatchStar(button,button.watchSignal and width>=button.textWidth+pad*2+reserve)
  if star then star:SetPoint("RIGHT",button,"RIGHT",-pad-button.badgeReserve,0) end
  styleTab(button)
  if not button:IsShown() then button:Show() end
  return x+width
end

Manager.PlaceRoomTabButton=placeTab

local function createShortcut(manager,dock)
  -- The bubbles move with General but keep a separate hit target.
  -- Blizzard still owns native tab selection, modifiers, menus and dragging.
  local button=CreateFrame("Button",nil,dock)
  button.icon=button:CreateTexture(nil,"ARTWORK")
  button.icon:SetTexture(manager.CHAT_TITLE_TEXTURE)
  button.badge=button:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
  button.badge:SetPoint("LEFT",button.icon,"RIGHT",manager.HEADER_TITLE_GAP,0)
  button:RegisterForClicks("LeftButtonUp","RightButtonUp")
  button:SetScript("OnClick",function(b,mouse)
    if not b:IsVisible() then return end
    if mouse=="RightButton" or not manager:CycleUnreadRooms() then manager:ShowRoomMenu(b) end
  end)
  manager:BindFilterButton(button,function(b)manager:StyleTitleIcon(b.icon,b.hovered)end,tooltip)
  return button
end

local function shortcutMetrics(manager,button,size,first)
  if button.titleSize~=size or button.fontRevision~=manager.roomTabFontRevision then
    button.titleSize,button.fontRevision=size,manager.roomTabFontRevision
    manager:ApplyWindowTitle(button.badge)
    button.unreadCount=nil
  end
  local pad=manager:HeaderTextPadding()
  local icon,gap=manager:TitleIconSize(),manager:HeaderIconGap(false)
  -- The first tab can use the dock inset for the edge of its hit target.
  -- After a reorder the entire target has to clear the preceding label.
  local left=first and math.max(-manager:HeaderTitleInset(),math.min(0,pad+icon+gap-manager:HeaderButtonSize())) or 0
  pad=pad-left
  local lead=math.max(icon+gap,manager:HeaderButtonSize()-pad)
  return lead,pad,left,lead-gap-icon,icon
end

local function placeShortcut(manager,button,anchor,left,start,icon)
  if button.markStart~=start or button.iconSize~=icon or button.tabAnchor~=anchor or button.markLeft~=left then
    button.markStart,button.iconSize,button.tabAnchor,button.markLeft=start,icon,anchor,left
    button:ClearAllPoints();button:SetPoint("LEFT",anchor,"LEFT",left,0)
    button.icon:ClearAllPoints();button.icon:SetPoint("LEFT",button,"LEFT",start,0)
    button.icon:SetSize(icon,icon)
  end
  manager:StyleTitleIcon(button.icon,button.hovered)
end

-- Always retain the selection. Take the longest prefix of the remaining
-- measured tabs, in their actual display order. An unread badge can use
-- space but must never promote a later room over an earlier one.
local function fitTabs(manager,list,available,size)
  local shortcut,gap=manager.roomShortcut,manager.MINIMIZED_TAB_GAP
  local admitted,visible={},{}
  local total,hidden=0,0
  for _,button in ipairs(list) do
    if button.selectedRoom then
      visible[button]=true
      total=total+gap+button.tabWidth
    else
      hidden=hidden+button.unreadCount
    end
  end
  for _,button in ipairs(list) do
    if not button.selectedRoom then
      if total+gap+button.tabWidth>available then break end
      admitted[#admitted+1]=button
      visible[button]=true
      total=total+gap+button.tabWidth
      hidden=hidden-button.unreadCount
    end
  end
  local badgeWidth=0
  repeat
    if shortcut.unreadCount~=hidden then
      manager:UpdateUnreadBadge(shortcut.badge,hidden,size,true,shortcut.badge.unreadIdentity)
      manager:CenterHeaderLabel(shortcut.badge)
      shortcut.unreadCount=hidden
    end
    badgeWidth=hidden>0 and shortcut.badge:GetWidth()+manager.HEADER_TITLE_GAP or 0
    if #admitted==0 or total+badgeWidth<=available then break end
    local last=table.remove(admitted)
    visible[last]=nil
    total=total-gap-last.tabWidth
    hidden=hidden+last.unreadCount
  until false
  return visible,badgeWidth,#admitted,total
end

-- Only borrow space left after the native slots, including a held drag gap.
function Manager:LayoutRoomTabs(dock,nativeWidth,available,reason)
  local shortcut=self.roomShortcut
  dock.roomOverflow=nil
  local omitted={}
  dock.hiddenRoomTabs=omitted
  if not shortcut or shortcut:GetParent()~=dock then return 0 end
  self.roomNativeWidth,self.roomAvailable=nativeWidth,available
  local parent=dock.scrollFrame.child
  local size,gap=self:WindowTitleSize(),self.MINIMIZED_TAB_GAP
  local general=dock.nativeTabOffsets and dock.nativeTabOffsets[_G.ChatFrame1] and _G.ChatFrame1Tab
  if not dock.SetNativeInsets or not (general and general.UpdateTextLayout) then general=nil end
  -- Room and badge changes refresh synchronously. Only the explicit dock
  -- width notification may reuse the last complete set of prepared buttons.
  local prepared=dock.preparedRoomTabs
  if reason~="frameWidth" or not prepared or prepared.parent~=parent or prepared.size~=size
    or prepared.revision~=self.roomTabFontRevision or prepared.profile~=Core.db.profile
    or prepared.character~=Core.db.char then
    prepared={parent=parent,size=size,revision=self.roomTabFontRevision,profile=Core.db.profile,character=Core.db.char}
    local list=namedRooms(self,dock,false)
    for _,room in ipairs(list) do
      local button=prepareTab(self,room,parent,size)
      if button then
        prepared[#prepared+1]=button
        button.selectedRoom=not button.launcher and button.host.inMain
      end
    end
    if dock.OrderMainRooms then dock:OrderMainRooms(prepared) end
    dock.preparedRoomTabs=prepared
  end
  local list=prepared
  local first=general and dock:IsLeadingTab(general)
  local edges,lastWidth=0,0
  if dock.MeasureNativeInsets then nativeWidth,edges,lastWidth=dock:MeasureNativeInsets(nativeWidth) end
  local lead,inset,left,slack,icon=shortcutMetrics(self,shortcut,size,first)
  local frames=dock.nativeTabFrames
  local single=frames and #frames+#list<=1 or false
  if dock.singleTitle~=single then
    dock.singleTitle=single
    for _,frame in ipairs(frames or {}) do
      local tab=_G[frame:GetName().."Tab"]
      if tab and tab.UpdateTitleDecoration then tab:UpdateTitleDecoration() end
    end
  end
  -- A Guild, Party or Trade controller can have a shortcut before it has
  -- a window. Keep its mark on that first layout, even on a dim tab.
  -- Reserve the entire label, icon and count before admitting any tab.
  local mark=Core.db.profile.chatTitleIcons~=false and self:TitleIconSize()+self:HeaderIconGap(false) or 0
  local needed,selection=nativeWidth+lead,nil
  for _,button in ipairs(list) do
    button.markWidth=(button.controller or not button.launcher) and mark or 0
    local full=button.naturalWidth+button.markWidth
    -- Measure admission at the tightest safe inset. Share any spare space
    -- between admitted tabs below. Never shrink the font, mark or count.
    button.insetBudget=self:TabInsetBudget(full)
    button.tabWidth=full-2*button.insetBudget
    needed=needed+gap+button.tabWidth
    if button.selectedRoom then selection=button.tabWidth end
  end
  local more=0
  if dock.overflowButton then
    more=dock:OverflowSpace(1)
    if dock.FitTabActions then
      available=dock:FitTabActions(available,needed,lead,selection,more)
      self.roomAvailable=available
    end
    if needed>available then available=available-more end
  end
  local visible,badgeWidth,admitted,used=fitTabs(self,list,available-nativeWidth-lead,size)
  -- A long custom group list can cross a digit boundary. Only charge
  -- that extra width when the actual omitted suffix requires it.
  if more>0 then
    local hidden=#list-admitted-(selection and 1 or 0)
    if selection and frames and #frames>0 then
      if lastWidth+selection+gap+lead+badgeWidth>available then hidden=hidden+#frames end
    end
    if hidden>=10 then
      available=available+more-dock:OverflowSpace(hidden)
      visible,badgeWidth,admitted,used=fitTabs(self,list,available-nativeWidth-lead,size)
    end
  end
  local shown=admitted+(selection and 1 or 0)
  -- Restore the same amount on either side of each seam. In a reordered
  -- General slot some of that space already belongs to the picker target.
  local spare=available-nativeWidth-used-badgeWidth-lead
  local flexible=general and not first and slack or 0
  local extra=self.MINIMIZED_TAB_PADDING-self.TAB_COMPACT_PADDING
  while extra>0 and extra*(edges+2*shown)-math.min(extra,flexible)>spare do
    extra=extra-1
  end
  local reclaimed=math.min(extra,flexible)
  if general and not first then inset=inset+extra end
  placeShortcut(self,shortcut,general or dock,left,inset+slack-reclaimed,icon)
  lead=lead+badgeWidth-reclaimed
  local roomInset=extra
  if selection and admitted==0 and nativeWidth+lead+used>available then
    roomInset=math.max(0,math.floor((available-lead-selection)/2))
  end
  if shortcut.hitWidth~=inset+lead then
    shortcut.hitWidth=inset+lead
    shortcut:SetSize(shortcut.hitWidth,self:HeaderButtonSize())
  end
  -- Admission changes under pressure, but a tab never jumps to the left
  -- of another visible room just because it changed from closed to open.
  if dock.SetNativeInsets then
    nativeWidth=dock:SetNativeInsets(general,lead,extra)
    self.roomNativeWidth=nativeWidth
    if general then lead=0 end
  end
  local x=nativeWidth
  for _,button in ipairs(list) do
    if not visible[button] then
      omitted[#omitted+1]=button
    else
      local roomExtra=math.min(button.insetBudget,roomInset)
      button.compactPadding=self.MINIMIZED_TAB_PADDING-button.insetBudget+roomExtra
      button.tabWidth=button.tabWidth+2*roomExtra
      local markWidth=button.markWidth
      if button.selectedRoom and x+gap+button.tabWidth>available-lead then
        -- Keep the active room at the end of the scrolling row, leaving
        -- the native overflow control free to select General or Combat Log.
        local width=available-lead
        if width<button.tabWidth then
          -- Sacrifice the selected icon only if the tab itself cannot fit
          -- in the viewport even after scrolling the native labels away.
          markWidth=0
          button.tabWidth=math.max(1,math.min(button.naturalWidth,width))
          button.compactPadding=math.max(1,math.min(self.MINIMIZED_TAB_PADDING,
            math.floor((button.tabWidth-button.textWidth-button.reserve)/2)))
        end
        dock.roomOverflow=button
      end
      button.singleTitle=single
      x=placeTab(self,button,x+gap,parent,markWidth)
    end
  end
  for _,button in pairs(self.roomLaunchers) do if not visible[button] then button:Hide() end end
  for host in pairs(self.minimizedHosts or {}) do
    local button=host.minimizedTab
    if button then
      button.overflow=nil
      if not visible[button] then button:Hide() end
    end
  end
  if badgeWidth>0 then
    -- A different set of rooms can have the same total.
    local owners={}
    for _,button in ipairs(list) do
      if not visible[button] and button.unreadCount>0 then
        button.overflow=true
        owners[#owners+1]=button.roomID
      end
    end
    local identity=table.concat(owners,",")
    if shortcut.badge.unreadIdentity~=identity then
      self:StyleUnreadText(shortcut.badge,shortcut.unreadCount,nil,identity)
    end
  end
  self:StyleUnreadTab(shortcut.badge)
  self.roomLead=lead
  return lead
end

function Manager:RefreshRoomToasts()
  for host in pairs(self.minimizedHosts or {}) do
    if not host.roomController and host.minimizedWhisperTray then host:UpdateMinimizedWhispers() end
  end
end

function Manager:EnableRoomTabs()
  local ui=Core:GetModule("UIManager")
  local root,dock=ui.container,ui.dock
  if not root or not dock or self.roomShortcut then return end
  self.roomShortcut=createShortcut(self,dock)
  self.roomLaunchers={}
  if dock.windowControls then self:RaiseNativeActions(dock) end
  local general=_G.ChatFrame1Tab
  if general and general.UpdateTextLayout then general:UpdateTextLayout() end
  -- Frame notifications can arrive after a settings change. Keep both
  -- paths synchronous without laying the room out twice at the same size.
  local function syncSize()
    local room=self.activeRoomTab
    if not room or root.mainBodyClipped then return end
    if room.hub:GetWidth()~=root:GetWidth() or room.hub:GetHeight()~=root:GetHeight() then
      self:RefreshRoomTabBody()
    end
  end
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if key=="framePosition" then self:RefreshRoomToasts()
    elseif key=="frameWidth" or key=="frameHeight" then syncSize()
    elseif not key or key=="font" or key=="messageFontSize" then
      self.roomTabFontRevision=(self.roomTabFontRevision or 0)+1
      self:RefreshMinimizedTabs()
    elseif key=="chatHeaderStyle" or key=="tabHighlightTextColor" or key=="windowFrameStyle"
      or key=="chatTitleIcons" or key=="chatTitleIconOpacity" or key=="chatTitleIconSize" or key=="chatTitleIconGap" then
      self:RefreshMinimizedTabs()
    end
  end)
  root:HookScript("OnHide",function()self:RefreshRoomToasts()end)
  root:HookScript("OnSizeChanged",syncSize)
  root:HookScript("OnShow",function()self:RefreshMinimizedTabs();self:RefreshRoomToasts()end)
end

function Manager:RefreshMinimizedTabs()
  if self.changingGroups then return end
  if self.windowGroups and #self.windowGroups>0 then self:RefreshWindowGroups() end
  if not self.roomShortcut or not self.roomNativeWidth then return end
  local host=self.activeRoomTab
  if host and host.tabMinimized and not host.dockTransition and not available(host) then
    self:RemoveMinimizedTab(host)
    return
  end
  local dock=self.roomShortcut:GetParent()
  local previous,overflow=self.roomLead,dock.roomOverflow
  local nativeWidth=self.roomNativeWidth
  local width=overflow and overflow.tabWidth
  local hidden=#(dock.hiddenRoomTabs or {})
  local actions=dock.windowActionWidth
  local more=dock.overflowButton
  local moreWidth=more and more.width
  local lead=self:LayoutRoomTabs(dock,self.roomNativeWidth,self.roomAvailable)
  if dock.LayoutTabViewport and (dock.mainTabRanks or nativeWidth~=self.roomNativeWidth or previous~=lead or actions~=dock.windowActionWidth or overflow~=dock.roomOverflow
    or overflow and width~=overflow.tabWidth or hidden~=#dock.hiddenRoomTabs
    or more and (moreWidth~=more.width or more.list:IsShown())) then
    dock:LayoutTabViewport(lead,not dock.tabDrag)
  end
end

function Manager:MinimizedToastAnchor(host)
  if host.tabGroup then return self:GroupRoot(host.tabGroup.active) end
  if host.tabMinimized then return Core:GetModule("UIManager").container end
  return host.hub
end
