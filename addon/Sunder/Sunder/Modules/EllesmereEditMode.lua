local Core,Constants,Utils=unpack(select(2,...))
local E=Core:GetModule("Ellesmere")
local function copy(t)
  if type(t)~="table" then return t end
  local out={};for k,v in pairs(t)do out[k]=copy(v)end;return out
end
local function position(frame)
  local point,_,relPoint,x,y=frame:GetPoint(1)
  return {point=point or "CENTER",relPoint=relPoint or point or "CENTER",x=x or 0,y=y or 0}
end
local function place(frame,p)
  if InCombatLockdown() then return end
  frame:ClearAllPoints();frame:SetPoint(p.point,UIParent,p.relPoint or p.point,p.x or 0,p.y or 0)
end
local function canonical(frame)
  local scale=UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
  return {point="BOTTOMLEFT",relPoint="BOTTOMLEFT",x=frame:GetLeft()-UIParent:GetLeft()*scale,y=frame:GetBottom()-UIParent:GetBottom()*scale}
end
local function refresh(key)Core:Dispatch(Constants.ACTIONS.UpdateConfig(key))end

function E:WindowMatchKey(frame)
  if self.editDisabled or not self.editAPI or self.editAPI~=_G.EllesmereUI then return end
  for key,entry in pairs(self.editElements or {})do
    if entry.frame==frame and not entry.element.isHidden() then return key end
  end
end

-- MatchGuard's public queries take a registration key, not an API receiver.
function E:WindowMatchOwner(frame,axis)
  local key=self:WindowMatchKey(frame)
  if not key then return end
  local api=self.editAPI
  local query=axis=="width" and api.GetWidthMatchTarget or axis=="height" and api.GetHeightMatchTarget
  if type(query)~="function" then return end
  local ok,target=pcall(query,key)
  if not ok or type(target)~="string" or target=="" or target==key then return end
  if type(api.GetBarLabel)=="function" then
    local found,label=pcall(api.GetBarLabel,target)
    if found and type(label)=="string" and label~="" then return label,target end
  end
  return target,target
end

-- A linked frame can synchronously trigger Ellesmere's OnSizeChanged hooks.
local notifying={}
local function geometryChanged(frame)
  local manager=Core.Components.WindowManager
  if notifying[frame] or not manager.WindowGeometryChanged or (E.editSession and E.editSession.discarding) then return end
  notifying[frame]=true
  manager:WindowGeometryChanged(frame)
  notifying[frame]=nil
end

local function temporaryRoom(host)
  return host.previewActive or host.previewWindowState or host.transientSettings
end

local function unavailableRoom(host)
  local manager=Core.Components.WindowManager
  return temporaryRoom(host) or manager:UsesMainGeometry(host) or (host.tabGroup and manager:IsParked(host))
end

local function maximized(frame)
  local host=frame.sunderWindowHost
  if host then
    local room=host.roomController
    local settings,state=host:HubSettings()
    if room and room.RoomGeometry then settings,state=room:RoomGeometry()end
    state=state or settings
    return host.maximized or state.maximized or state.roomRestore
  end
  return frame==Core:GetModule("UIManager").moverFrame and Core.db.profile.mainChatRestore
end

local function useNormalSize(host)
  return Core.Components.WindowManager:UsesMainGeometry(host)
    or host.minimized or host.tabMinimized or host.collapseAnimation or not host.hub:IsShown()
end

local function editSize(frame)
  local host=frame.sunderWindowHost
  if host and not temporaryRoom(host) and useNormalSize(host) then
    local w,h=Core.Components.WindowManager:WindowSize(frame)
    if w then return w,h end
  end
  return frame:GetWidth(),frame:GetHeight()
end

local function setRoomSize(host,width,height)
  local manager=Core.Components.WindowManager
  local frame=host.hub
  if useNormalSize(host) then
    local window=manager:SizeWindow(frame)
    if not window then return end
    local w,h=manager:ReadWindowSize(window)
    width,height=manager:ClampWindowSize(width or w,height or h,host)
    manager:WriteWindowSize(window,width,height,true)
    return
  end
  if width then frame:SetWidth(width)else frame:SetHeight(height)end
  host:SaveHubGeometry()
  host:LayoutHub()
end

function E:AddEditElement(key,label,frame,section,setWidth,setHeight,save,load,apply,hidden,live,locked,clampSize,getOwner,getMatchPad,getNativeHost)
  local api=_G.EllesmereUI
  local manager=Core.Components.WindowManager
  local function groupedHost()
    local host=getNativeHost and getNativeHost() or frame.sunderWindowHost
    return host and host.tabGroup and host
  end
  local destination=self.EditOptions and self:EditOptions(key,section,frame)
  local existing=self.editElements[key]
  -- Preserve the original geometry through refreshes, but never across owners.
  local snapshots=self.editSession and self.editSession.snapshots
  local host=groupedHost()
  local sizeNote=maximized(frame) and "Restore this window before editing its layout."
    or (host and not manager:CanGroup(host,true) or locked and locked()) and "Unlock this window before editing its layout."
  if snapshots and host then
    -- Selection may change before Discard. Capture the shared outer bounds
    -- once, independently of which member currently owns the mover.
    local groups=self.editSession.groups
    if not groups[host.tabGroup] then
      groups[host.tabGroup]={profile=Core.db.profile,rect=copy(host.tabGroup.rect)}
    end
  elseif snapshots and not sizeNote then
    local owner=getOwner and getOwner() or frame
    if not snapshots[key] or snapshots[key].owner~=owner or snapshots[key].profile~=Core.db.profile then
      local width,height=editSize(frame)
      snapshots[key]={owner=owner,profile=Core.db.profile,position=copy(load()),width=width,height=height}
    end
  end
  if existing and existing.frame==frame then
    existing.element.sizeNote=sizeNote
    existing.element.label=label
    existing.element.elementOptions=destination
    return
  end
  clampSize=clampSize or function(w,h)return manager:ClampWindowSize(w,h,frame.sunderWindowHost)end
  local function canEdit(axis)
    if notifying[frame] or InCombatLockdown() or (hidden and hidden()) or maximized(frame) or (locked and locked()) then return false end
    local current=groupedHost()
    if current and (current.minimized or not manager:CanGroup(current,true)) then return false end
    return not axis or not manager.CanEditSizeAxis or manager:CanEditSizeAxis(frame,axis,true)~=false
  end
  local element={key=key,label=label,group="Sunder",order=700,ownsPosition=true,noSpecLayout=true,
    elementOptions=destination,getMatchPad=getMatchPad,sizeNote=sizeNote,
    getFrame=function()return frame end,getSize=function()return editSize(frame)end,
    isHidden=hidden or function()return false end,
    setWidth=function(_,value)
      value=tonumber(value)
      if not value or value~=value or not canEdit("width") then return end
      setWidth((clampSize(math.min(UIParent:GetWidth(),value),frame:GetHeight())))
      geometryChanged(frame)
    end,
    setHeight=function(_,value)
      value=tonumber(value)
      if not value or value~=value or not canEdit("height") then return end
      local _,height=clampSize(frame:GetWidth(),math.min(UIParent:GetHeight(),value))
      setHeight(height)
      geometryChanged(frame)
    end,
    savePosition=function(_,point,relPoint,x,y)
      if not canEdit() then return end
      place(frame,{point=point,relPoint=relPoint,x=x,y=y});save(canonical(frame));geometryChanged(frame)
    end,
    -- Ellesmere can reapply CENTER from a delayed resize even for hidden
    -- movers. Only the active tab has an anchor, and its solo settings
    -- describe a different rectangle from the one shared by the group.
    loadPosition=function()
      if hidden and hidden() then return nil end
      return (frame.sunderResizeState or groupedHost()) and position(frame) or copy(load())
    end,
    clearPosition=function()if not canEdit()then return end;place(frame,{point="CENTER",x=0,y=0});save(canonical(frame));geometryChanged(frame)end,
    applyPosition=function()if not frame.sunderResizeState and not groupedHost() and canEdit() then apply();geometryChanged(frame)end end,
    onLiveMove=function()if live and canEdit() then live()end end,
  }
  frame:SetClampedToScreen(true)
  -- A discard restores the original geometry even if a lock was toggled or
  -- the existing dimensions exceeded the screen bounds used for new edits.
  local function restore(snapshot)
    if snapshot.profile~=Core.db.profile or element.isHidden() or groupedHost() or maximized(frame) then return end
    local w,h=clampSize(snapshot.width,snapshot.height)
    local width,height=editSize(frame)
    if width~=w then setWidth(w)end
    if height~=h then setHeight(h)end
    if snapshot.position then save(snapshot.position);apply()end
  end
  self.editElements[key]={element=element,frame=frame,getOwner=getOwner,restore=restore}
  api:RegisterUnlockElements({element},"Sunder")
end

-- UIManager prepares every built-in slot; active means initialized, not open.
function E:IsDetachedEditWindow(window)
  return Core.Components.WindowManager:IsOpenDetachedWindow(window)
end

function E:RefreshEditElements()
  local api=_G.EllesmereUI
  if not (api and api.RegisterUnlockElements) or InCombatLockdown() then return end
  self.editElements=self.editElements or {}
  local ui=Core:GetModule("UIManager")
  local W=Core:GetModule("Whispers")
  local seen={}
  local main=ui.moverFrame
  -- Reserve active built-ins first. Names are display-only, never mover keys.
  local manager=Core.Components.WindowManager
  local used,hosts,labels={},{},{}
  local groups,detached,primary=manager:WindowChoices()
  local function available(room)
    if room.CanEditRoom then return room:CanEditRoom() end
    return room.frame and room:IsRoom(room.frame)
  end
  if main then used.chat=true end
  for id,controller in pairs(manager.chatRooms or {})do
    local host=controller.room
    if host and available(controller)then
      hosts[id.."_room"]=host
      if host.hub and not unavailableRoom(host)then
        labels[host]=manager:UniqueWindowLabel(host:WorkspaceName(),used)
      end
    end
  end
  local hasGroups=false
  for id,host in pairs(W.workspaces or {})do
    hosts[id]=host
    if id~="messages" and host.hub then hasGroups=true end
  end
  if hosts.messages and W.hub and not unavailableRoom(W) and W:Settings().enabled then
    labels[W]=primary
  end
  if main then
    local key="Sunder_Chat";seen[key]=true
    self:AddEditElement(key,"Chat",main,"windows",
      function(value)Core.db.profile.frameWidth=value;refresh("frameWidth");main:UpdateLayoutBounds()end,
      function(value)local extra=main:GetHeight()-Core.db.profile.frameHeight;local _,minimum=Core.Components.WindowManager:MinimumWindowSize();Core.db.profile.frameHeight=math.max(minimum,value-extra);refresh("frameHeight");main:UpdateLayoutBounds()end,
      function(p)Core.db.profile.positionAnchor={point=p.point,xOfs=p.x,yOfs=p.y};refresh("framePosition")end,
      function()local p=Core.db.profile.positionAnchor;return {point=p.point,relPoint=p.point,x=p.xOfs,y=p.yOfs}end,
      function()refresh("framePosition")end,function()return ui.moverFrame~=main end,nil,function()return Core.Components.WindowManager:Settings("main").movementLocked end)
    if self.editSession then main:Show();main.boundsFrame:Hide() end
  end
  for _,item in ipairs(detached)do labels[item.frame]=item.label end
  for _,window in pairs(ui.state and ui.state.windows or {})do
    local frame=window.chatFrame
    if labels[frame] then
      local key="Sunder_"..frame:GetName();seen[key]=true
      local function nativeHost(current)
        current=current or ui:GetChatWindow(frame)
        local layout=current and current.detachedLayout
        return layout and layout.dock and layout.dock.collapseHost
      end
      local function hidden()
        local current=ui:GetChatWindow(frame)
        if not current or current.chatFrame~=frame or not self:IsDetachedEditWindow(current) then return true end
        local host=nativeHost(current)
        return host and host.tabGroup and manager:IsParked(host) or false
      end
      local function save(p)
        if hidden() then return end
        place(frame,p)
        local host=nativeHost()
        if host and host.tabGroup then manager:GroupGeometryChanged(host);return end
        -- A native slot can outlive the conversation that registered its mover.
        local record=W.records and W.records[frame]
        if record then record.saved=record.saved or {};record.saved.point=p.point;record.saved.x=p.x;record.saved.y=p.y;record.saved.width=frame:GetWidth();record.saved.height=frame:GetHeight()end
        if not frame.isTemporary and FCF_SavePositionAndDimensions then FCF_SavePositionAndDimensions(frame)end
        if W.Save then W:Save()end
      end
      local label=labels[frame]
      local room=Core.Components.WindowManager:GetChatRoom(frame)
      local record=W.records and W.records[frame]
      local section=room and room.roomSettings or record and "whispers" or "windows"
      self:AddEditElement(key,label,frame,section,
        function(value)frame:SetWidth(value);ui:RefreshChatFrameLayout(frame);save(canonical(frame))end,
        function(value)frame:SetHeight(value);ui:RefreshChatFrameLayout(frame);save(canonical(frame))end,
        save,function()return position(frame)end,function()ui:RefreshChatFrameLayout(frame)end,
        hidden,nil,function()return Core.Components.WindowManager:Settings(frame:GetName()).movementLocked end,
        function(w,h)Core.Components.WindowManager:ApplyNativeWindowMinimums(frame);return Core.Components.WindowManager:ClampNativeWindowSize(w,h)end,
        function()
          -- A dock and re-detach can reuse both the frame and its record.
          local owner=Core.Components.WindowManager:SizeWindow(frame)
          return owner and owner.token
        end,
        function()return 0,Core.Components.WindowManager:HeaderHeight()end,nativeHost)
      self.editElements[key].element.getInsets=function()
        local dock=window.detachedLayout and window.detachedLayout.dock
        local overlay=dock and dock.moverOverlay
        if not overlay then return 0,0,0,0 end
        dock:UpdateMoverBounds()
        local l,b,w,h=overlay:GetRect();local fl,fb,fw,fh=frame:GetRect()
        if not(l and b and w and h and fl and fb and fw and fh)then return 0,0,0,0 end
        local scale=overlay:GetEffectiveScale()/frame:GetEffectiveScale()
        return l*scale-fl,fl+fw-(l+w)*scale,fb+fh-(b+h)*scale,b*scale-fb
      end
    end
  end
  if hasGroups and W:Settings().enabled then
    for _,group in ipairs(groups)do
      local host=hosts[group.id]
      if host and host.hub and not unavailableRoom(host)then
        labels[host]=group.label
      end
    end
  end
  for id,host in pairs(hosts)do
    local room=host.roomController
    local key=room and room.editKey or "Sunder_Whispers_"..id
    if host.hub and unavailableRoom(host) then
      -- Removing a mover during preview or docking would prune its external links.
      seen[key]=true
    elseif host.hub and (room or W:Settings().enabled)then
      local frame=host.hub;seen[key]=true
      if self.editSession and not self.editSession.views[host] then
        self.editSession.views[host]={key=key,shown=frame:IsShown(),alpha=frame:GetAlpha(),
          minimized=host.minimized,tabMinimized=host.tabMinimized,closed=host.windowManuallyClosed}
        if host.finishCollapse then host.finishCollapse()end
        -- Edit the floating rectangle without selecting a tab in General.
        if host.tabMinimized then Core.Components.WindowManager:RemoveMinimizedTab(host)end
        if host.minimized then host:SetMinimized(false,true)end
      end
      self:AddEditElement(key,labels[host] or host:WorkspaceName(),frame,room and room.roomSettings or "whispers",
        function(value)setRoomSize(host,value,nil)end,
        function(value)setRoomSize(host,nil,value)end,
        function(p)place(frame,p);host:SaveHubGeometry()end,
        function()local c=host:HubSettings();return {point=c.hubPoint,relPoint=c.hubPoint,x=c.hubX,y=c.hubY}end,
        function()local c=host:HubSettings();place(frame,{point=c.hubPoint,x=c.hubX,y=c.hubY});host:LayoutHub()end,
        function()
          if host.hub~=frame or unavailableRoom(host) then return true end
          if room then return room.room~=host or not available(room)end
          return W.workspaces[id]~=host or not W:Settings().enabled
        end,
        function()host:RefreshWorkspaceClipRects()end,function()return host:HubSettings().movementLocked end)
      if self.editSession then host.windowManuallyClosed=false;host.lastUserInteraction=GetTime();host.hubOpenedAt=GetTime();frame:SetAlpha(1);frame:Show();host.hubOverlay:Hide()end
    end
  end
  for key,entry in pairs(self.editElements)do
    if not seen[key] then
      if api.UnregisterUnlockElement then api:UnregisterUnlockElement(key)end
      self.editElements[key]=nil
    end
  end
end

function E:OnEllesmereEditSession(active,action)
  if not active and InCombatLockdown() then self.pendingEditClose=action or "exit";return end
  if active then
    if self.editSession or InCombatLockdown() then return end
    local W=Core:GetModule("Whispers")
    self.editSession={wasUnlocked=Core.sunderMoverUnlocked,snapshots={},groups={},views={},restoring=W.restoringWindowState}
    Core.sunderEllesmereEditing=true
    if Core.sunderMoverUnlocked then Core:Dispatch(Constants.ACTIONS.LockMover())end
    W.restoringWindowState=true
    if W:Settings().enabled and W:Settings().mode=="hub" then
      local created=not W.hub;W:EnsureHub()
      if created then self.editSession.views[W]={shown=false,alpha=1,minimized=false,closed=W.windowManuallyClosed}end
    end
    -- Existing elements also need a fresh session snapshot.
    self:RefreshEditElements()
    self.editTicker=C_Timer.NewTicker(.2,function()self:RefreshEditElements()end)
  else
    local session=self.editSession;if not session then return end
    if self.editTicker then self.editTicker:Cancel();self.editTicker=nil end
    if action=="discard" and not InCombatLockdown() then
      session.discarding=true
      for group,snapshot in pairs(session.groups)do
        if snapshot.profile==Core.db.profile and group.active and group.active.tabGroup==group then
          Core.Components.WindowManager:RestoreGroupGeometry(group,snapshot.rect)
        end
      end
      for key,snapshot in pairs(session.snapshots)do
        local entry=self.editElements[key]
        if entry and (entry.getOwner and entry.getOwner() or entry.frame)==snapshot.owner then
          entry.restore(snapshot)
        end
      end
    end
    self.editSession=nil;Core.sunderEllesmereEditing=nil
    local W=Core:GetModule("Whispers");W.restoringWindowState=session.restoring
    for host,view in pairs(session.views)do
      local entry=view.key and self.editElements[view.key]
      if not unavailableRoom(host) and (not view.key or (entry and entry.frame==host.hub and not entry.element.isHidden())) then
        if view.tabMinimized then Core.Components.WindowManager:SetTabMinimized(host,true)
        elseif view.minimized then host:SetMinimized(true,true)end
        host.windowManuallyClosed=view.closed;host.hub:SetAlpha(view.alpha);host.hub:SetShown(view.shown)
      end
    end
    local ui=Core:GetModule("UIManager")
    if ui.moverFrame then ui.moverFrame.boundsFrame:Show();ui.moverFrame:Hide()end
    if session.wasUnlocked and not InCombatLockdown() then Core:Dispatch(Constants.ACTIONS.UnlockMover())end
    for _,entry in pairs(self.editElements)do
      if not entry.element.isHidden() then geometryChanged(entry.frame)end
    end
  end
end
function E:SetupEditModeIntegration()
  if self.editDisabled then return false end
  if self.pendingEditClose and not InCombatLockdown() then local action=self.pendingEditClose;self.pendingEditClose=nil;self:OnEllesmereEditSession(false,action)end
  local api=_G.EllesmereUI
  if not (api and api.RegisterUnlockElements and api.RegisterUnlockModeListener) then return false end
  if self.editAPI~=api then
    self.editAPI=api
    api:RegisterUnlockModeListener("Sunder",function(active,action)self:OnEllesmereEditSession(active,action)end)
  end
  self:RefreshEditElements()
  return true
end
local enable=E.OnEnable
function E:OnEnable()
  self.editDisabled=nil
  if enable then enable(self)end
  self.editEvents=self.editEvents or CreateFrame("Frame")
  for _,event in ipairs({"ADDON_LOADED","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"})do self.editEvents:RegisterEvent(event)end
  self.editEvents:SetScript("OnEvent",function(_,event,addon)
    if event=="ADDON_LOADED" and addon=="EllesmereUI" and self.RegisterOptions then self:RegisterOptions() end
    C_Timer.After(0,function()self:SetupEditModeIntegration()end)
  end)
  C_Timer.After(0,function()self:SetupEditModeIntegration()end)
end

local disable=E.OnDisable
function E:OnDisable()
  self.editDisabled=true
  if self.editSession then self:OnEllesmereEditSession(false,"discard")end
  local api=self.editAPI
  if api then
    if api.UnregisterUnlockModeListener then api:UnregisterUnlockModeListener("Sunder")end
    for key in pairs(self.editElements or {})do
      if api.UnregisterUnlockElement then api:UnregisterUnlockElement(key)end
    end
  end
  if self.editEvents then self.editEvents:UnregisterAllEvents()end
  self.editAPI=nil;self.editElements=nil
  if disable then disable(self)end
end
