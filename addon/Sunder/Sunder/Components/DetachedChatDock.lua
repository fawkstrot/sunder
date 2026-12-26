local Core, Constants = unpack(select(2, ...))

local CreateSeparatorFrame = Core.Components.CreateSeparatorFrame

local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local EDIT_BOX_VISIBILITY_CHANGED = Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local CreateFrame = CreateFrame
local Mixin = Mixin
-- luacheck: pop

local DetachedChatDockMixin = {}
Core.Components.DetachedChatDockMixin = DetachedChatDockMixin

function DetachedChatDockMixin:UpdateFadeSettings()
  self:SetFadeInDuration(Core.db.profile.chatFadeInDuration)
  self:SetFadeOutDuration(Core.db.profile.chatFadeOutDuration)
  self:SetFadeEasing(Core.db.profile.chatFadeEasing)
end

function DetachedChatDockMixin:UpdateAutomaticVisibility()
  if Core.db.profile.chatAlwaysVisible or self.typing or self.keepRoomVisible or self.dragFrame
    or (self.collapseHost and self.collapseHost.clipped)
    or Core.Components.WindowManager:IsChatIdleDimEnabled(self) then
    self:QuickShow()
  else
    self:HideDelay(Core.db.profile.chatHoldTime)
  end
end

function DetachedChatDockMixin:SetTyping(visible)
  self.editBoxVisible = not not visible
  local typing = self.editBoxVisible and Core.db.profile.chatShowWhileTyping or false
  if self.typing == typing then
    return
  end

  self.typing = typing
  if typing then
    self:Show()
  elseif not self.mouseOver then
    self:UpdateAutomaticVisibility()
  end
end

function DetachedChatDockMixin:UpdateStyle()
  local backgroundColor = Core.db.profile.headerBackgroundColor
  if self:GetParent().windowSurfaceRegistered then Core.Components.WindowManager:ApplyNativeSurface(self:GetParent(),self)
  else self:SetGradientBackground(backgroundColor,backgroundColor.a)end
  self.messageSeparator:SetSeparatorColor(Core:GetThemeColor("tabMessageSeparatorColor"))
end

-- Move the native frame: Sunder's detached layout is anchored to it.
-- Header dragging is always available unless this window is position-locked.
function DetachedChatDockMixin:WindowSettings()
  local frame=self.tab and self.tab.chatFrame
  return Core.Components.WindowManager:Settings(frame and frame:GetName() or "detached")
end
function DetachedChatDockMixin:StartWindowDrag(title)
  local frame = self.tab and self.tab.chatFrame
  local wm,host = Core.Components.WindowManager,self.collapseHost
  if not frame or frame.isDocked or self.pendingDragStop or not wm:CanMove(self:WindowSettings()) then
    return false
  end
  if Core.Components.WindowManager:NativeCombatBlocked(frame) then
    return false
  end
  if self.dragFrame then return true end
  local gesture=host and wm:BeginGroupMove(host,title)
  if host and not gesture then return false end
  if gesture then gesture.anchor={frame:GetPoint(1)} end
  self.dragFrame = frame
  self.dragWasMovable = frame:IsMovable()
  frame:SetMovable(true)
  self.groupDrag=gesture
  local function update()
    if wm:NativeCombatBlocked(frame) or gesture and (not wm:GroupMoveCurrent(gesture) or not wm:CanMove(self:WindowSettings())) then
      self:StopWindowDrag()
    elseif gesture and gesture.offer and IsMouseButtonDown("LeftButton") then
      gesture.drop=wm:UpdateGroupDrop(host,true)
    end
  end
  wm:StartNativeMove(self,frame,update,function(released)self:StopWindowDrag(released)end)
  self:QuickShow()
  return true
end

function DetachedChatDockMixin:StopWindowDrag(released)
  local frame = self.dragFrame
  if not frame then return end
  local wm,gesture = Core.Components.WindowManager,self.groupDrag
  local host = gesture and gesture.host
  local movable,blocked=self.dragWasMovable,wm:NativeCombatBlocked(frame)
  self.dragFrame,self.groupDrag,self.dragWasMovable=nil,nil,nil
  if host then wm:ClearGroupDrop(host) end
  wm:StopNativeMove(self,frame,blocked)
  local function restore()
    if gesture and gesture.anchor[1] then
      frame:ClearAllPoints()
      frame:SetPoint(unpack(gesture.anchor))
    end
  end
  if blocked then
    -- Retire pointer work now. Only the original detached slot may receive
    -- the deferred native stop. Never replay a drop or save this move.
    local driver,tab=self.windowMoveDriver,self.tab
    self.pendingDragStop=true
    driver:RegisterEvent("PLAYER_REGEN_ENABLED")
    driver:SetScript("OnEvent",function()
      if InCombatLockdown() then return end
      driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
      driver:SetScript("OnEvent",nil)
      self.pendingDragStop=nil
      if not tab or self.tab~=tab or tab.chatFrame~=frame or frame.isDocked or self.collapseHost~=host then return end
      if gesture and not select(2,wm:GroupMoveCurrent(gesture)) then return end
      wm:StopNativeMove(self,frame)
      frame:SetMovable(movable)
      restore()
      self:UpdateAutomaticVisibility()
    end)
    return
  end
  frame:SetMovable(movable)
  local current,same=true,true
  if gesture then current,same=wm:GroupMoveCurrent(gesture) end
  local drop=released and gesture and gesture.drop
  if not same or not self.tab or self.tab.chatFrame~=frame or frame.isDocked then return end
  if gesture and (not current or not wm:CanMove(self:WindowSettings()) or drop) then
    restore()
    if current and drop and wm:CommitGroupDrop(host,drop,true) then return end
    self:UpdateAutomaticVisibility()
    return
  end
  if not frame.isDocked and not frame.isTemporary and FCF_SavePositionAndDimensions then
    FCF_SavePositionAndDimensions(frame)
  end
  if self.collapseHost and self.collapseHost.tabGroup then wm:GroupGeometryChanged(self.collapseHost) end
  wm:WindowPositionChanged()
  self:UpdateAutomaticVisibility()
end

function DetachedChatDockMixin:UpdateMoverBounds()
  local parent = self:GetParent()
  local left, bottom, width, height = parent:GetRect()
  if not (left and bottom and width and height) then return end
  local top, right = bottom + height, left + width
  local scale = parent:GetEffectiveScale()
  local function include(region)
    if not region then return end
    local l, b, w, h = region:GetRect()
    if not (l and b and w and h) then return end
    local ratio = region:GetEffectiveScale() / scale
    l, b, w, h = l * ratio, b * ratio, w * ratio, h * ratio
    left, bottom = math.min(left, l), math.min(bottom, b)
    right, top = math.max(right, l + w), math.max(top, b + h)
  end
  local frame = self.tab and self.tab.chatFrame
  local manager = Core:GetModule("UIManager")
  local window = frame and manager:GetChatWindow(frame)
  local editBox = window and window.editBox
  -- Below-chat input space is reused by messages while the input is closed.
  -- Above-chat input should only expand the outline while it is visible.
  if editBox and editBox.sunderParent == parent and (Core.db.profile.editBoxAnchor.position == "BELOW" or editBox.sunderEntryVisible) then
    include(editBox)
  end
  if frame == _G.ChatFrame2 and window and window.slidingMessageFrame:IsShown()
    and Core.db.profile.combatLogBarPosition ~= "HIDDEN" then
    include(manager.combatLogBar)
  end
  local parentLeft, parentBottom, _, parentHeight = parent:GetRect()
  local topOffset = top - (parentBottom + parentHeight)
  local bottomOffset = bottom - parentBottom
  local bounds = self.moverBounds
  if bounds and bounds.left == left and bounds.right == right
    and bounds.top == top and bounds.bottom == bottom then return end
  self.moverBounds = {left = left, right = right, top = top, bottom = bottom}
  self.moverOverlay:ClearAllPoints()
  self.moverOverlay:SetPoint("TOPLEFT", parent, "TOPLEFT", left - parentLeft, topOffset)
  self.moverOverlay:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", right - parentLeft, bottomOffset)
end

function DetachedChatDockMixin:SetEditMode(unlocked)
  self.editMode = not not unlocked
  if not self.editMode then
    self:StopWindowDrag()
    if self.resizeHandle then self.resizeHandle:FinishResize() end
  end
  local frame = self.tab and self.tab.chatFrame
  local expanded=frame and not frame.isDocked and not (self.collapseHost and self.collapseHost.clipped)
  self.moverOverlay:SetShown(self.editMode and expanded)
  if self.roomResize then self.roomResize:SetShown(not self.editMode and expanded)end
  if self.editMode and expanded then self:UpdateMoverBounds() end
end

-- Only the presentation shell collapses. The native frame remains the
-- expanded geometry and docking owner, including for Combat Log.
function DetachedChatDockMixin:SetDetachedMinimized(minimized, edge, instant)
  local host,root,frame=self.collapseHost,self:GetParent(),self.tab.chatFrame
  local wm=Core.Components.WindowManager
  local bar=Core:GetModule("UIManager").combatLogBar
  local from=root:GetHeight()
  local target=Constants.DOCK_HEIGHT+(minimized and 0 or frame:GetHeight())
  local previous=host.collapsedEdge
  self:StopWindowDrag()
  self.resizeHandle:FinishResize()
  self.roomResize:FinishResize()
  if minimized then
    host.collapsedEdge=edge
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.sunderParent==root and focus.ClearFocus then focus:ClearFocus() end
  end
  local shift=wm:RetargetHeight(root,previous,host.collapsedEdge,from,Constants.DOCK_HEIGHT+frame:GetHeight(),instant)
  host.minimized=minimized
  host.clipped=true
  root.mainBodyClipped,root.mainBodyHidden=true,false
  root:SetClipsChildren(true)
  self:SetEditMode(self.editMode)
  self:QuickShow()
  self.windowControls.fitMainActions(true)
  if not frame.isDocked and self.tab.UpdateTitleDecoration then self.tab:UpdateTitleDecoration() end
  local function refresh()
    if bar and bar.sunderParent==root then bar:UpdateVisibility() end
    wm:ApplyNativeSurface(root,self)
  end
  local function finish()
    if not minimized then
      root:ClearAllPoints()
      root:SetPoint("TOPLEFT",frame,"TOPLEFT",0,Constants.DOCK_HEIGHT)
      root:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT")
      host.collapsedEdge=nil
    end
    host.clipped=minimized
    root.mainBodyClipped,root.mainBodyHidden=minimized,minimized
    root:SetClipsChildren(minimized)
    self:SetEditMode(self.editMode)
    refresh()
    if not minimized then self:UpdateAutomaticVisibility() end
  end
  if instant and not minimized then finish();return end
  local pin=host.collapsedEdge=="BOTTOM" and "BOTTOM" or "TOP"
  local offset=pin=="TOP" and Constants.DOCK_HEIGHT or 0
  local function anchor()
    local y=offset+(root.sunderHeightShift or 0)
    root:SetPoint(pin.."LEFT",frame,pin.."LEFT",0,y)
    root:SetPoint(pin.."RIGHT",frame,pin.."RIGHT",0,y)
  end
  root:ClearAllPoints()
  anchor()
  if instant then root:SetHeight(target);finish();return end
  root:SetHeight(from)
  refresh()
  wm:AnimateHeight(root,from,target,function(height)
    if shift~=0 then anchor() end
    root:SetHeight(height)
  end,finish)
end

function DetachedChatDockMixin:ResetDetachedCollapse()
  if self.collapseHost and self.collapseHost.clipped then self:SetDetachedMinimized(false,nil,true) end
end

function DetachedChatDockMixin:CreateMoverOverlay(parent)
  -- Parent to the layout, not the fading header, so edit handles remain visible.
  local overlay = CreateFrame("Frame", nil, parent)
  self.moverOverlay = overlay
  overlay:SetAllPoints(parent)
  overlay:SetFrameStrata("DIALOG")
  overlay:SetFrameLevel(parent:GetFrameLevel() + 20)
  overlay:EnableMouse(true)
  overlay:RegisterForDrag("LeftButton")
  local fill = overlay:CreateTexture(nil, "BACKGROUND")
  fill:SetAllPoints()
  fill:SetColorTexture(0.22, 0.62, 0.78, 0.35)
  for _, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
    local border = overlay:CreateTexture(nil, "BORDER")
    if side == "TOP" or side == "BOTTOM" then
      border:SetPoint(side.."LEFT")
      border:SetPoint(side.."RIGHT")
      border:SetHeight(2)
    else
      border:SetPoint("TOP"..side)
      border:SetPoint("BOTTOM"..side)
      border:SetWidth(2)
    end
    border:SetColorTexture(0.22, 0.62, 0.78, 1)
  end
  overlay:SetScript("OnEnter", function () fill:SetColorTexture(0.22, 0.62, 0.78, 0.5) end)
  overlay:SetScript("OnLeave", function () fill:SetColorTexture(0.22, 0.62, 0.78, 0.35) end)
  overlay:SetScript("OnDragStart", function () self:StartWindowDrag() end)
  overlay:SetScript("OnDragStop", function () self:StopWindowDrag() end)
  overlay:SetScript("OnHide", function () self:StopWindowDrag() end)
  local resizeOptions = {
    settings=function()return self:WindowSettings()end,
    allowed = function ()
      local frame = self.tab and self.tab.chatFrame
      local host=self.collapseHost
      return frame and not frame.isDocked
        and (not host or not host.tabGroup or host.tabGroup.active==host and Core.Components.WindowManager:CanGroup(host,true))
        and not (InCombatLockdown() and frame:IsProtected())
    end,
    begin = function ()
      self:StopWindowDrag()
      local frame = self.tab.chatFrame
      Core.Components.WindowManager:ApplyNativeWindowMinimums(frame)
      return frame, frame:GetWidth(), frame:GetHeight()+Constants.DOCK_HEIGHT
    end,
    apply = function (width, height)
      local native=self.tab.chatFrame
      native:SetSize(width,height-Constants.DOCK_HEIGHT)
      local ui=Core:GetModule("UIManager")
      ui:RefreshDetachedLayoutSize(ui:GetChatWindow(native),native:GetWidth(),native:GetHeight()+Constants.DOCK_HEIGHT)
    end,
    finish = function ()
      local frame = self.tab and self.tab.chatFrame
      if frame and not frame.isDocked and not frame.isTemporary and FCF_SavePositionAndDimensions then
        FCF_SavePositionAndDimensions(frame)
      end
      if self.collapseHost and self.collapseHost.tabGroup then
        Core.Components.WindowManager:GroupGeometryChanged(self.collapseHost)
      end
    end,
  }
  self.resizeHandle=Core.Components.CreateResizeHandle(overlay,resizeOptions)
  self.roomResize=Core.Components.WindowManager:CreateWindowResizer(parent,resizeOptions)
  overlay:Hide()
  self.editMode = not not Core.sunderMoverUnlocked
end

-- Match the native tab menu. PopIn also restores subscribed chats to General.
local function nativeClose(frame)
  if not frame or frame.isDocked or not IsBuiltinChatWindow or IsBuiltinChatWindow(frame) then return end
  if frame.isTemporary and frame.chatType ~= "WHISPER" and frame.chatType ~= "BN_WHISPER" then
    return FCF_Close
  end
  return FCF_PopInWindow
end

function DetachedChatDockMixin:SetTab(tab)
  if tab == nil then
    return
  end
  self.tab = tab
  self:SetEditMode(self.editMode)
  tab:SetParent(self)
  tab:SetFrameStrata(self:GetFrameStrata());tab:SetFrameLevel(self:GetFrameLevel()+2)
  local wm = Core.Components.WindowManager
  local function source() return self.tab and self.tab.chatFrame end
  self.collapseHost=self.collapseHost or {}
  local function enabledClose(frame)
    if not InCombatLockdown() and wm:CanMove(self:WindowSettings()) then return nativeClose(frame) end
  end
  wm:CreateNativeHeader(self,{
    source=source,
    -- The detached header survives docking. Only refit its current native
    -- title, after the header actions have reserved their actual width.
    fitTitle=function()
      local current=self.tab
      if current and current.UpdateTextLayout and current:GetParent()==self and not current.chatFrame.isDocked then
        current:UpdateTextLayout()
      end
    end,
    collapseHost=self.collapseHost,
    collapse=function(edge)
      local frame=source()
      if frame and not frame.isDocked and not InCombatLockdown() then
        self:SetDetachedMinimized(not self.collapseHost.minimized,edge)
      end
    end,
    closeAvailable=function()return nativeClose(source()) ~= nil end,
    closeEnabled=function()return enabledClose(source()) ~= nil end,
    closeAction=function()
      local frame = source()
      local close = enabledClose(frame)
      if close then close(frame) end
    end,
    settings=function()return self:WindowSettings()end,
    dockAction=function()Core:GetModule("UIManager"):DockWindow(self.tab.chatFrame)end,
    searchAction=function()
      local frame=self.tab and self.tab.chatFrame
      if frame then Core:GetModule("ChatCopy"):ShowSearch(frame) end
    end,
    start=function()self:StartWindowDrag(true)end,stop=function()self:StopWindowDrag(true)end,
    onLockChanged=function()self:StopWindowDrag()end,
  })
  tab:ClearAllPoints()
  tab:SetPoint("LEFT", self, "LEFT", self.windowTitleInset, 0)
  if tab.UpdateVisualState then
    tab:UpdateVisualState()
  end
  if self.collapseHost.tabGroup then wm:SetNativeGroupTabs(self.collapseHost,not wm:IsParked(self.collapseHost)) end
  if Core.Components.WindowManager:IsChatIdleDimEnabled(self) then self:QuickShow() end
end

function DetachedChatDockMixin:Init(parent)
  parent:HookScript("OnHide",function()
    self:StopWindowDrag()
    self:ResetDetachedCollapse()
  end)
  self.editBoxVisible = false
  self.mouseOver = false
  self.typing = false
  self:SetHeight(Constants.DOCK_HEIGHT)
  self:SetPoint("TOPLEFT", parent, "TOPLEFT")
  self:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
  self:UpdateFadeSettings()
  self:CreateMoverOverlay(parent)

  self.messageSeparator = CreateSeparatorFrame(self)
  self.messageSeparator:SetPoint("BOTTOMLEFT")
  self.messageSeparator:SetPoint("BOTTOMRIGHT")
  self:UpdateStyle()
  self:SetScript("OnSizeChanged", function () self:UpdateStyle() end)

  self.subscriptions = {
    Core:Subscribe(Constants.EVENTS.LOCK_MOVER, function () self:SetEditMode(false) end),
    Core:Subscribe(Constants.EVENTS.UNLOCK_MOVER, function () self:SetEditMode(true) end),
    Core:Subscribe(MOUSE_ENTER, function ()
      self.mouseOver = true
      self:Show()
    end),
    Core:Subscribe(MOUSE_LEAVE, function ()
      self.mouseOver = false
      self:UpdateAutomaticVisibility()
    end),
    Core:Subscribe(EDIT_BOX_VISIBILITY_CHANGED, function (visible, editBox)
      if visible and editBox and editBox.sunderParent==parent then self:ResetDetachedCollapse() end
      if not editBox or editBox.sunderParent == self:GetParent() then self:SetTyping(visible) end
    end),
    Core:Subscribe(UPDATE_CONFIG, function (key)
      if key == "headerBackgroundColor" or key == "tabMessageSeparatorColor" or key == "backgroundFade" then
        self:UpdateStyle()
      elseif key == "chatFadeInDuration" or key == "chatFadeOutDuration" or key == "chatFadeEasing" then
        self:UpdateFadeSettings()
      elseif (key == "chatAlwaysVisible" or key == "chatOpacity")
        and (Core.db.profile.chatAlwaysVisible or Core.Components.WindowManager:IsChatIdleDimEnabled(self) or not self.mouseOver) then
        self:UpdateAutomaticVisibility()
      elseif key == "chatShowWhileTyping" then
        self:SetTyping(self.editBoxVisible)
      end
    end),
  }

  if Core.db.profile.chatAlwaysVisible or Core.Components.WindowManager:IsChatIdleDimEnabled(self) then
    self:QuickShow()
  else
    self:QuickHide()
  end
end

Core.Components.CreateDetachedChatDock = function (parent, tab)
  local FadingFrameMixin = Core.Components.FadingFrameMixin
  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin
  local frame = CreateFrame("Frame", nil, parent)
  local object = Mixin(frame, FadingFrameMixin, GradientBackgroundMixin, DetachedChatDockMixin)
  FadingFrameMixin.Init(object)
  GradientBackgroundMixin.Init(object)
  object:Init(parent)
  object:SetTab(tab)
  return object
end
