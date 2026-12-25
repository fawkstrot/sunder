local Core, Constants, Utils = unpack(select(2, ...))
local WM = Core.Components.WindowManager

-- Blizzard owns one dock. A grouped secondary remains genuinely undocked,
-- with the same receiver, editor, history and filter controls throughout.
local function nativeWindow(frame)
  if not frame or frame == _G.ChatFrame1 or frame.isTemporary
    or (frame == _G.ChatFrame2 and Core.db.profile.combatLogHidden)
    or WM:GetChatRoom(frame) then return end
  local key = frame:GetName()
  if not key or not key:match("^ChatFrame%d+$") or _G[key] ~= frame then return end
  local ui = Core:GetModule("UIManager",true)
  local window = ui and ui.state and ui:GetChatWindow(frame)
  if not window or window.temporary or window.chatFrame ~= frame then return end
  local tab = window.tab
  if not tab or _G[key.."Tab"] ~= tab or tab.chatFrame ~= frame
    or not window.slidingMessageFrame or tab.slidingMessageFrame ~= window.slidingMessageFrame
    or window.slidingMessageFrame.chatFrame ~= frame then return end
  local whispers = Core:GetModule("Whispers",true)
  if whispers and ((whispers.records and whispers.records[frame])
    or (whispers.IsWhisper and whispers:IsWhisper(frame))) then return end
  return window
end

local function boundWindow(host)
  local frame = host and host.nativeSource and host.nativeSource()
  local window = frame and not frame.isDocked and nativeWindow(frame)
  local layout = window and window.detachedLayout
  if layout and layout.dock == host.nativeHeader and layout.dock.collapseHost == host
    and layout.dock.tab == window.tab and window.tab:GetParent() == layout.dock
    and window.slidingMessageFrame.detachedContainer == layout.container
    and window.slidingMessageFrame:GetParent() == layout.container
    and WM:IsOpenDetachedWindow(window) then return window end
end

function WM:NativeGroupValid(host)
  return boundWindow(host) ~= nil
end

function WM:NativeGroupHosts()
  local list = {}
  local ui = Core:GetModule("UIManager",true)
  for _,window in pairs(ui and ui.state and ui.state.windows or {}) do
    local layout = window.detachedLayout
    local host = layout and layout.dock.collapseHost
    if host and boundWindow(host) == window then list[#list+1] = host end
  end
  return list
end

-- The slot is stable through renames. A real close invalidates saved references
-- to its former occupant, including arrangements in other profiles.
function WM:GroupFrameID(frame)
  if not frame or frame.isTemporary then return end
  local name = frame:GetName()
  if not name or not name:match("^ChatFrame%d+$") or _G[name] ~= frame then return end
  local serials = Core.db.char and Core.db.char.nativeGroupSerials
  return "native:"..name..":"..(serials and tonumber(serials[name]) or 0)
end

function WM:NativeGroupID(host)
  local window = boundWindow(host)
  if window then return self:GroupFrameID(window.chatFrame) end
end

function WM:CloseNativeGroupFrame(frame)
  local window = nativeWindow(frame)
  if not window then return end
  local layout = window.detachedLayout
  local host = layout and layout.dock.collapseHost
  if host and host.tabGroup then self:RemoveGroupMember(host) end
  if frame == _G.ChatFrame2 then return end
  self:ForgetGroupID(self:GroupFrameID(frame))
  local char = Core.db.char
  char.nativeGroupSerials = char.nativeGroupSerials or {}
  local name = frame:GetName()
  char.nativeGroupSerials[name] = (tonumber(char.nativeGroupSerials[name]) or 0)+1
end

function WM:NativeGroupInfo(host)
  local window = boundWindow(host)
  if not window then return end
  local frame = window.chatFrame
  return {frame=frame, label=Utils.chatWindowLabel(frame), roomID=frame:GetName(),
    unread=Core.db.profile.tabUnreadCount and window.tab.sunderUnreadCount or 0}
end

function WM:NativeGroupIcon(frame)
  local window = nativeWindow(frame)
  local icon = window and window.tab.titleIcon
  local key = icon and icon:IsShown() and icon.sunderTitleKey
  if key then
    return key == "inbox" and self.CHAT_TITLE_TEXTURE or "Interface\\AddOns\\Sunder\\Media\\Icons\\"..key..".tga"
  end
end

function WM:CanDetachGroupFrame(frame)
  return not InCombatLockdown() and FCF_UnDockFrame ~= nil and FCF_DockFrame ~= nil
    and frame and frame.isDocked and nativeWindow(frame) ~= nil
    and self:CanMove(self:Settings("main")) and self:CanMove(self:Settings(frame:GetName()))
end

function WM:DetachGroupFrame(frame,rollback)
  if rollback then
    if InCombatLockdown() or not FCF_UnDockFrame or not frame.isDocked or not nativeWindow(frame) then return end
  elseif not self:CanDetachGroupFrame(frame) then return end
  local ui = Core:GetModule("UIManager")
  FCF_UnDockFrame(frame)
  if frame.isDocked then return end
  if FCF_SetLocked then FCF_SetLocked(frame,false) end
  if frame == _G.ChatFrame2 and Blizzard_CombatLog_Update_QuickButtons then
    Blizzard_CombatLog_Update_QuickButtons()
  end
  ui:RefreshChatFrameLayout(frame)
  local window = ui:GetChatWindow(frame)
  local layout = window and window.detachedLayout
  local host = layout and layout.dock.collapseHost
  if self:NativeGroupValid(host) then return host end
  ui:DockWindow(frame)
end

-- The receiver owns geometry. Anchored shell dimensions can still describe
-- the old dock when a second transfer runs in the same update.
local function syncFrame(window)
  local root,frame=window.detachedLayout.container,window.chatFrame
  if not root.mainBodyClipped then
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",frame,"TOPLEFT",0,Constants.DOCK_HEIGHT)
    root:SetPoint("BOTTOMRIGHT",frame,"BOTTOMRIGHT")
  end
  local factor=frame:GetEffectiveScale()/UIParent:GetEffectiveScale()
  Core:GetModule("UIManager"):RefreshDetachedLayoutSize(window,frame:GetWidth()*factor,frame:GetHeight()*factor+Constants.DOCK_HEIGHT)
end

-- A hidden root need not have a screen rect. If a later native transfer
-- fails, restore the receiver's original constraints, including both anchors.
function WM:CaptureGroupFrame(host)
  local frame=host.nativeSource()
  local state={frame=frame,host=host,width=frame:GetWidth(),height=frame:GetHeight(),
    locked=frame.isLocked,uninteractable=frame.isUninteractable,points={}}
  for i=1,frame:GetNumPoints() do state.points[i]={frame:GetPoint(i)} end
  return state
end

function WM:RestoreGroupFrame(state)
  local frame=state.frame
  local host=self:DetachGroupFrame(frame,true)
  if not host or host~=state.host then return false end
  frame:ClearAllPoints()
  frame:SetSize(state.width,state.height)
  for _,point in ipairs(state.points) do frame:SetPoint(unpack(point,1,5)) end
  if state.locked and FCF_SetLocked then FCF_SetLocked(frame,true) end
  if state.uninteractable~=frame.isUninteractable and FCF_SetExpandedUninteractable then
    FCF_SetExpandedUninteractable(frame,not not state.uninteractable)
  end
  local window=boundWindow(host)
  if not window then return false end
  syncFrame(window)
  return true
end

function WM:DockGroupFrame(host)
  local window = boundWindow(host)
  if not window or InCombatLockdown() or not FCF_DockFrame then return false end
  local ui = Core:GetModule("UIManager")
  local frame = window.chatFrame
  local hidden = window.tab.sunderSoloHidden
  -- FCFDock_UpdateTabs hides an unselected receiver synchronously.
  ui:ParkNativeGroupEditor(window)
  if hidden then self:SetNativeGroupTabs(host,false) end
  ui:DockWindow(frame,true)
  if not frame.isDocked then
    if hidden then self:SetNativeGroupTabs(host,true) end
    return false
  end
  ui:RefreshChatFrameLayout(frame)
  return true
end

function WM:PlaceGroupFrame(host,rect,transferring)
  local window = boundWindow(host)
  if not window or not rect or InCombatLockdown() then return false end
  local frame = window.chatFrame
  local parentScale,frameScale = UIParent:GetEffectiveScale(),frame:GetEffectiveScale()
  if (canaccessvalue and (not canaccessvalue(parentScale) or not canaccessvalue(frameScale)))
    or not parentScale or not frameScale or frameScale<=0 or parentScale<=0 then return false end
  local scale = parentScale/frameScale
  self:ApplyNativeWindowMinimums(frame)
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",rect.left*scale,(rect.top-Constants.DOCK_HEIGHT)*scale)
  frame:SetSize(self:ClampNativeWindowSize(rect.width*scale,(rect.height-Constants.DOCK_HEIGHT)*scale))
  syncFrame(window)
  if not transferring and not host.tabGroup and FCF_SavePositionAndDimensions then FCF_SavePositionAndDimensions(frame) end
  return true
end

function WM:ParkGroupFrame(host,parked)
  local header = host.nativeHeader
  if not host.tabGroup and header and header.tab and header.tab.sunderGroupHost == host then
    header.tab.sunderGroupHost = nil
    if header.tab.sunderSoloHidden then self:SetNativeGroupTabs(host,false) end
  end
  local window = boundWindow(host)
  if not window then return end
  -- The first active shell can be a room, so a parked native never has to
  -- draw its own group controls before its first real receipt.
  window.tab.sunderGroupHost = host.tabGroup and host or nil
  if parked then
    Core:GetModule("UIManager"):ParkNativeGroupEditor(window)
  elseif window.slidingMessageFrame.nativeCombatLog then
    window.slidingMessageFrame:ApplyCombatLogVisibility()
  end
end

function WM:SetNativeGroupTabs(host,grouped)
  local dock = host and host.nativeHeader
  local tab = dock and dock.tab
  if not tab or tab:GetParent() ~= dock then return end
  tab.sunderGroupHost = host.tabGroup and host or nil
  tab.sunderSoloHidden = grouped or nil
  if grouped then
    tab:Hide()
  elseif not tab.chatFrame.isDocked and not (tab.chatFrame == _G.ChatFrame2 and Core.db.profile.combatLogHidden) then
    tab:Show()
  end
end

function WM:ReadGroupFrame(host)
  local window = boundWindow(host)
  if not window or self:IsParked(host) then return end
  if (window.tab.sunderUnreadCount or 0)>0 then window.tab:SetUnreadCount(0) end
  if FCF_StopAlertFlash then FCF_StopAlertFlash(window.chatFrame) end
  Core:GetModule("UIManager"):SelectMessageInput(window.chatFrame,true)
end

function WM:ClickNativeGroupTab(host,button,mouse)
  local window = boundWindow(host)
  if not window or not host.tabGroup or button.host ~= host then return end
  -- The stock menu uses the owning button's numeric slot and anchors to it.
  if mouse == "RightButton" and not InCombatLockdown() and FCF_Tab_OnClick then
    button:SetID(window.chatFrame:GetID())
    FCF_Tab_OnClick(button,mouse)
  elseif mouse == "MiddleButton" and not InCombatLockdown() and self:CanGroup(host) then
    window.tab:Click(mouse)
  elseif mouse == "LeftButton" and IsShiftKeyDown() then
    Core:GetModule("ChatCopy"):Show(window.chatFrame)
  end
end
