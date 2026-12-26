local Core, Constants = unpack(select(2, ...))
local Manager = Core.Components.WindowManager
-- Keep names stable across the inspector and idle preferences, including
-- disabled rooms that cannot currently be used as matching targets.
local names = {main="General", messages="Whispers", guild="Guild", party="Party & Raid", trade="Trade"}
Manager.standardWindowNames = names
local function label(text) return Core.Localize and Core:Localize(text) or text end

-- The room keeps its floating size even while its shell fills General.
-- A transition can change the frame anchors before the tab flags settle.
function Manager:UsesMainGeometry(host)
  return host and (host.inMain or host.dockTransition)
end

-- A descriptor is a short-lived view of the existing owner. Never open a
-- workspace to enumerate it, or retain its shell as a saved identifier.
function Manager:SizeWindows()
  local ui = Core:GetModule("UIManager", true)
  local controls = ui and ui.mainControls
  local main = self:Settings("main")
  local windows = {{id="main", name=label(names.main), kind="main", host=controls,
    frame=ui and ui.moverFrame, settings=main, state=main, token=Core.db.profile, opacityID="main"}}
  local groups, native = self:WindowChoices()
  local function room(id, name, settings, host, state, limits, isGroup)
    if not settings or (host and (host.previewActive or host.transientSettings)) then return end
    windows[#windows+1] = {id=id, name=name, kind="room", host=host, frame=host and host.hub,
      settings=settings, state=state or settings, token=settings, opacityID=isGroup and "workspace:"..id or id, limits=limits}
  end
  local whispers = Core:GetModule("Whispers", true)
  if whispers and whispers.Settings and whispers:Settings().enabled then
    room("messages", label(names.messages), whispers:Settings(), whispers)
    for _, group in ipairs(groups) do
      room(group.id, group.label, group.saved, whispers.workspaces and whispers.workspaces[group.id],
        nil, whispers, true)
    end
  end
  for _, id in ipairs({"guild", "party", "trade"}) do
    local controller = self.chatRooms and self.chatRooms[id]
    if controller and controller:IsRoomEnabled() then
      local settings, state = controller:RoomGeometry()
      room(id, label(names[id]), settings, controller.room, state, controller)
    end
  end
  for _, item in ipairs(native) do
    local id, frame = item.id, item.frame
    local settings = self:Settings(id)
    -- Recycled native slots must not acquire their predecessor's links.
    self.nativeSizeOwners = self.nativeSizeOwners or {}
    local owner = self.nativeSizeOwners[id]
    if not owner or owner.window ~= item.window or owner.record ~= item.record then
      owner = {window=item.window, record=item.record}
      self.nativeSizeOwners[id] = owner
    end
    windows[#windows+1] = {id=id, name=item.label, kind="native", window=item.window, frame=frame,
      settings=settings, state=settings, token=owner, opacityID=self:NativeChatOpacityID(frame)}
  end
  return windows
end

function Manager:SizeWindow(id, windows)
  if not id then return end
  for _, window in ipairs(windows or self:SizeWindows()) do
    if id == window.id or id == window.frame or id == window.host or id == window.settings then return window end
  end
end

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and type(value) == "number" and value > 0
end
local function shown(frame)
  return frame and frame.IsShown and frame:IsShown() and (not frame.IsVisible or frame:IsVisible())
end
local function dimension(frame, getter, fallback)
  local result = frame[getter](frame)
  if readable(result) then return result end
  return fallback
end

-- Every size is the outer, expanded, unmaximized rectangle. In particular,
-- collapse animation clips the visible root and must not be sampled as height.
-- Group controls always apply to the visible host. The inactive frames
-- may have stale coordinates and still own separate pop-out defaults.
function Manager:GroupedWindowHost(window)
  local detached=window.window and window.window.detachedLayout
  local host=window.host or detached and detached.dock.collapseHost
  if host and host.tabGroup then return host end
end

function Manager:ReadWindowSize(window)
  local host, frame = window.host, window.frame
  local grouped=self:GroupedWindowHost(window)
  if grouped then
    local rect=grouped.tabGroup.restoreRect or grouped.tabGroup.rect
    local factor=UIParent:GetEffectiveScale()/self:GroupRoot(grouped):GetEffectiveScale()
    return rect.width*factor,rect.height*factor
  end
  if window.kind == "main" then
    local profile = Core.db.profile
    local restore = profile.mainChatRestore
    local root = Core:GetModule("UIManager").container
    local width, height = profile.frameWidth, profile.frameHeight
    if restore then
      width, height = restore.width, restore.height
    elseif host and not host.minimized and not host.collapseAnimation and shown(root) and not root.mainBodyClipped then
      width = dimension(root, "GetWidth", width)
      height = dimension(root, "GetHeight", height)
    end
    return self:ClampWindowSize(width, height)
  end
  if window.kind == "native" then
    local width, height = dimension(frame, "GetWidth"), dimension(frame, "GetHeight")
    if not width or not height then return end
    width, height = self:ClampNativeWindowSize(width, height)
    return width, height + self:HeaderHeight()
  end
  local restore = window.state.roomRestore
  local settings = restore or window.settings
  local width, height = settings.hubWidth, settings.hubHeight
  if not restore and not self:UsesMainGeometry(host) and shown(frame) and not host.tabMinimized then
    width = dimension(frame, "GetWidth", width)
    if not host.minimized and not host.collapseAnimation then height = dimension(frame, "GetHeight", height) end
  end
  return self:ClampWindowSize(width, height, host or window.limits)
end

function Manager:WindowSize(id)
  local window = self:SizeWindow(id)
  if window then return self:ReadWindowSize(window) end
end

function Manager:ChatSizeSource(source)
  local window = self:SizeWindow((not source or source.isDocked) and "main" or source)
  if not window then return end
  local width, height = self:ReadWindowSize(window)
  if not width then return end
  return {id=window.id, token=window.token, source=window.host or window.frame, width=width, height=height}
end

local function finish(handle)
  if handle and handle.FinishResize then handle:FinishResize() end
end
local function stop(window)
  local host = window.host
  if window.kind == "main" then
    local ui = Core:GetModule("UIManager")
    if ui.moverFrame then
      ui.moverFrame:StopDragging()
      finish(ui.moverFrame.resizeHandle)
    end
    finish(ui.mainResize)
  elseif window.kind == "native" then
    local dock = window.window.detachedLayout.dock
    if dock then
      dock:StopWindowDrag()
      finish(dock.resizeHandle)
      finish(dock.roomResize)
    end
  elseif host and host.hub then
    if host.peopleDivider then host.peopleDivider:Refresh() end
    if Manager:UsesMainGeometry(host) then return end
    host:StopHubMove()
    finish(host.hubResize)
    finish(host.roomResize)
  end
end

-- A direct command restores maximized destinations. A background link only
-- updates their restore rectangle, leaving the current presentation intact.
function Manager:WriteWindowSize(window, width, height, following)
  local host, settings, state = window.host, window.settings, window.state
  if not self:CanMove(settings) then return end
  local grouped=self:GroupedWindowHost(window)
  if grouped then
    if self:IsParked(grouped) or not self:CanGroup(grouped,true) then return end
    stop(window)
    local group=grouped.tabGroup
    local factor=self:GroupRoot(grouped):GetEffectiveScale()/UIParent:GetEffectiveScale()
    if following and group.restoreRect then
      group.restoreRect.width,group.restoreRect.height=width*factor,height*factor
      self:SaveWindowGroups()
      return
    end
    -- A folded room restores its height from the shared rectangle.
    -- Resize the header only and remeasure from the pinned edge.
    if following and grouped.minimized and not grouped.nativeHeader then
      group.rect.width,group.rect.height=width*factor,height*factor
      grouped.hub:SetWidth(width)
      self:GroupGeometryChanged(grouped)
      self:GroupRefresh(grouped)
      return
    end
    if grouped.minimized and not following then
      if grouped.nativeHeader then grouped.nativeHeader:SetDetachedMinimized(false,nil,true)
      else grouped:SetMinimized(false,true) end
    end
    local rect=group.restoreRect or group.rect
    local top=rect.top
    if following and grouped.minimized and grouped.collapsedEdge=="BOTTOM" then
      -- Native tabs fold only their shell. Preserve the receiver's bottom.
      top=top+height*factor-rect.height
    end
    self:RestoreGroupGeometry(group,{left=rect.left,top=top,width=width*factor,height=height*factor})
    return
  end
  stop(window)
  local ui = Core:GetModule("UIManager")
  if window.kind == "main" then
    local profile = Core.db.profile
    local restore = profile.mainChatRestore
    if restore and following then
      restore.width, restore.height = width, height
      return
    end
    profile.frameWidth, profile.frameHeight = width, height
    profile.mainChatRestore = nil
    if restore and restore.anchor then
      profile.positionAnchor = restore.anchor
      Core:Dispatch(Constants.ACTIONS.UpdateConfig("framePosition"))
    end
    Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameWidth"))
    Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameHeight"))
    if ui.moverFrame then ui.moverFrame:UpdateLayoutBounds() end
  elseif window.kind == "native" then
    local frame = window.frame
    self:ApplyNativeWindowMinimums(frame)
    frame:SetSize(width, height - self:HeaderHeight())
    ui:RefreshDetachedLayoutSize(window.window, width, height)
    if not window.window.temporary and not frame.isTemporary and FCF_SavePositionAndDimensions then
      FCF_SavePositionAndDimensions(frame)
    end
    local whispers = Core:GetModule("Whispers")
    if whispers.records and whispers.records[frame] then whispers:Save() end
  else
    local hub = window.frame
    if self:UsesMainGeometry(host) then hub = nil end
    local restore = state.roomRestore
    if restore and following then
      restore.hubWidth, restore.hubHeight = width, height
      return
    end
    if hub then
      if host.finishCollapse then host.finishCollapse() end
      self:ClearMaximized(host)
    elseif self:UsesMainGeometry(host) then
      -- A direct size command replaces the floating restore rectangle too.
      -- Leave General's anchors, size and header alone until pop-out.
      host.maximized, settings.maximized, settings.roomRestore = false, false, nil
    end
    if restore and restore.hubPoint then
      settings.hubPoint, settings.hubX, settings.hubY = restore.hubPoint, restore.hubX, restore.hubY
      if hub then
        hub:ClearAllPoints()
        hub:SetPoint(settings.hubPoint, UIParent, settings.hubPoint, settings.hubX, settings.hubY)
      end
    end
    settings.hubWidth, settings.hubHeight = width, height
    state.maximized, state.roomRestore = false, nil
    if hub then
      if host.minimized or host.tabMinimized then hub:SetWidth(width) else hub:SetSize(width, height) end
      host:LayoutHub()
      host:SaveMessageWindowState()
    end
  end
end

local function refreshHeader(window)
  local host=window.host
  if Manager:UsesMainGeometry(host) then return end
  local header=host and host.nativeHeader or window.window and window.window.detachedLayout.dock
  if header and header.windowControls and header.windowControls.fitMainActions then
    header.windowControls.fitMainActions(true)
    if header.ScheduleTabOrder then header:ScheduleTabOrder() end
  elseif host and host.hubChrome and host.hubActionButtons and host.LayoutHeaderStrip then
    host:LayoutHeaderStrip()
  elseif host and host.hubActionButtons then
    Manager:RefreshRoomActions(host)
  end
end

function Manager:SetWindowLocked(id, locked)
  local window = self:SizeWindow(id)
  if not window then return false end
  window.settings.movementLocked = not not locked
  stop(window)
  local grouped=self:GroupedWindowHost(window)
  if grouped and self:IsParked(grouped) then
    local active=grouped.tabGroup.active
    local owner=self:SizeWindow(active.nativeHeader and active.nativeSource() or active)
    if owner then stop(owner);refreshHeader(owner) end
  end
  local host = window.host
  local dock = window.window and window.window.detachedLayout.dock
  local button = host and host.movementLockButton or dock and dock.windowControls and dock.windowControls.lock
  if button then button:Refresh() end
  refreshHeader(window)
  local tab = dock and dock.tab
  if tab and tab.RefreshTabTooltip then tab:RefreshTabTooltip() end
  if window.kind == "main" then
    local ui = Core:GetModule("UIManager")
    if ui.mainControls and ui.mainResize and ui.mainResize.SetShown then ui:RefreshMainResizeGrips() end
  end
  self:WindowGeometryChanged(window.id)
  self:WindowControlsChanged()
  return true
end

function Manager:CollapseEdgeValues()
  return {TOP=label("Top edge"), BOTTOM=label("Bottom edge")}
end

-- A preference affects the next collapse. Never expand a window to edit
-- this value, which could steal a tab, move a hidden room or clear unread.
function Manager:SetWindowCollapseEdge(id, edge, expected)
  if edge ~= "TOP" and edge ~= "BOTTOM" then return end
  local window = self:SizeWindow(id)
  local settings = window and window.settings
  if window and window.kind == "native" then return end
  -- A disabled feature can still edit its saved preference. Resolve the
  -- current table first, since a group ID or profile could have been reused.
  if not window and expected then
    local controller = self.chatRooms and self.chatRooms[id]
    if controller then settings = controller:RoomGeometry()
    elseif id == "messages" then settings = Core.db.profile.whispers
    else settings = Core.db.char.messageWorkspaces and Core.db.char.messageWorkspaces[id] end
  end
  if not settings or expected and settings ~= expected then return end
  settings.minimizeEdge = edge
  if window then refreshHeader(window) end
  self:WindowControlsChanged()
end
