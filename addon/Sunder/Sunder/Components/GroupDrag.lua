local Core = unpack(select(2, ...))
local Manager = Core.Components.WindowManager

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and type(value)=="number"
end

-- Compare physical pixels, then convert the marker and tear-off to UIParent.
local function cursor()
  local x,y=GetCursorPosition()
  local scale=UIParent:GetEffectiveScale()
  if readable(x) and readable(y) and readable(scale) and scale>0 then return x,y,scale end
end

local function bounds(frame)
  local left,width,scale=frame:GetLeft(),frame:GetWidth(),frame:GetEffectiveScale()
  if readable(left) and readable(width) and readable(scale) and scale>0 then
    return left*scale,(left+width)*scale
  end
end

-- The dock can contain both room shortcuts and native tabs. Use the actual
-- visible slot positions, including any viewport scroll offset.
local function insertion(header,target,source,x)
  local origin=bounds(header)
  local first,last=bounds(header.scrollFrame or header)
  if not origin or not first then return end
  local nearest,edge,before=nil,first,nil
  local function consider(button,member)
    if not member or member==source or not button or not button:IsVisible() then return end
    local left,right=bounds(button)
    if not left or right<=first or left>=last then return end
    left,right=math.max(left,first),math.min(right,last)
    local center=(left+right)/2
    if x<center and (not nearest or center<nearest) then
      nearest,before,edge=center,member,left
    elseif not nearest then edge=math.max(edge,right) end
  end
  if target then
    if target.tabGroup then
      for _,button in ipairs(target.groupButtons or {}) do consider(button,button.host) end
    else
      consider(header.tab or target.hubTitleButton or header,target)
    end
  else
    for _,frame in ipairs(header.nativeTabFrames or {}) do
      consider(_G[frame:GetName().."Tab"],frame)
    end
    for _,button in ipairs(header.preparedRoomTabs or {}) do
      consider(button,button.launcher and button.roomID or button.host)
    end
  end
  -- The marker is parented to UIParent, independently of the target scale.
  return before,(math.max(first+1,math.min(last-3,edge))-origin)/UIParent:GetEffectiveScale()
end

local function allowed(host,whole)
  if InCombatLockdown() then return false end
  local frame=host.draggedFrame
  if (host.tabMinimized or frame) and not Manager:CanMove(Manager:Settings("main")) then return false end
  if frame then
    return frame~=ChatFrame1 and host.tab.chatFrame==frame and host.profile==Core.db.profile
      and Manager:CanDetachGroupFrame(frame)
  end
  return Manager:CanGroup(host,whole)
end

local function identity(host)
  return host.draggedFrame or Manager:GroupID(host)
end

-- If a target goes away under the pointer, cancel the gesture instead of
-- treating the newly empty space as a request to detach.
function Manager:GroupDropCurrent(drop)
  if not drop then return true end
  if not drop.header:IsVisible() or drop.profile~=Core.db.profile then return false end
  local target=drop.target
  if not target then return true end
  return target.tabGroup==drop.group and self:CanGroup(target,true) and identity(target)==drop.targetID
    and (not drop.before or identity(drop.before)==drop.beforeID)
end

-- Moving a header carries every parked member. Keep a gesture tied to the
-- layout that received the press, even while it is between destinations.
function Manager:BeginGroupMove(host,offer)
  local eligible=self:CanGroup(host,true)
  if host.tabGroup and not eligible then return end
  return {host=host,profile=Core.db.profile,group=host.tabGroup,id=self:GroupID(host),
    eligible=eligible,offer=offer and eligible}
end

function Manager:GroupMoveCurrent(gesture)
  local host=gesture.host
  if gesture.profile~=Core.db.profile or gesture.group~=host.tabGroup
    or gesture.group and gesture.group.active~=host or gesture.id~=self:GroupID(host) then
    return false,false
  end
  return (not gesture.eligible or self:CanGroup(host,true)) and self:GroupDropCurrent(gesture.drop),true
end

-- IsMouseOver is geometric. A second window behind the one being pointed
-- at may also report true, even if the visible window is locked.
local strata={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
local function compareHeaders(candidate,current)
  if not current then return true end
  local a,b=candidate:GetFrameStrata(),current:GetFrameStrata()
  if canaccessvalue and (not canaccessvalue(a) or not canaccessvalue(b)) then return end
  if a~=b then
    if not strata[a] or not strata[b] then return end
    return strata[a]>strata[b]
  end
  local x,y=candidate:GetFrameLevel(),current:GetFrameLevel()
  if not readable(x) or not readable(y) then return end
  return x>y
end

local function destination(host,whole)
  local x=cursor()
  if not x or not allowed(host,whole) then return nil,true end
  local ui=Core:GetModule("UIManager")
  local dock=ui.dock
  local target,header
  for _,other in ipairs(Manager:GroupHosts()) do
    local own=other==host or host.tabGroup and host.tabGroup==other.tabGroup
    if not (whole and own) then
      local candidate=Manager:GroupHeader(other)
      if candidate and candidate:IsVisible() and candidate:IsMouseOver() then
        local above=compareHeaders(candidate,header)
        if above==nil then return nil,true end
        if above then target,header=other,candidate end
      end
    end
  end
  if dock and dock:IsVisible() and dock:IsMouseOver() then
    local above=compareHeaders(dock,header)
    if above==nil then return nil,true end
    if above then target,header=nil,dock end
  end
  if not header then return end
  if target then
    if not Manager:CanGroup(target,true) then return nil,true end
  elseif not ui.container:IsVisible() or not Manager:CanMove(Manager:Settings("main")) then return nil,true end
  local before,offset=insertion(header,target,host.draggedFrame or host,x)
  if not offset then return nil,true end
  return {owner=host,sourceID=identity(host),profile=Core.db.profile,target=target,header=header,
    targetID=target and identity(target),before=before,offset=offset,whole=whole,
    group=target and target.tabGroup,beforeID=target and before and identity(before)}
end

function Manager:ClearGroupDrop(host)
  self:ClearRoomDrop(host)
  local hint=self.groupDropHint
  if hint and hint.owner==host then
    hint.owner,hint.target,hint.before=nil,nil,nil
    hint:Hide()
    hint:ClearAllPoints()
  end
end

function Manager:UpdateGroupDrop(host,whole)
  local drop,blocked=destination(host,whole)
  if not drop then
    self:ClearGroupDrop(host)
    return nil,blocked
  end
  if not drop.target and whole and not host.nativeHeader then self:UpdateRoomDrop(host)
  else self:ClearRoomDrop(host) end
  local hint=self.groupDropHint
  if not hint then
    hint=CreateFrame("Frame",nil,UIParent)
    self.groupDropHint=hint
    hint:SetFrameStrata("TOOLTIP")
    hint:EnableMouse(false)
    hint:SetWidth(2)
    local bar=hint:CreateTexture(nil,"OVERLAY")
    bar:SetAllPoints()
    bar:SetColorTexture(1,.73,.29,1)
  end
  if hint.target~=drop.header or hint.offset~=drop.offset then
    hint:ClearAllPoints()
    hint:SetPoint("TOPLEFT",drop.header,"TOPLEFT",drop.offset,-3)
    hint:SetPoint("BOTTOMLEFT",drop.header,"BOTTOMLEFT",drop.offset,3)
  end
  hint.owner,hint.target,hint.before,hint.offset=host,drop.header,drop.before,drop.offset
  hint:Show()
  return drop
end

local function sameDrop(a,b)
  return a and b and a.owner==b.owner and a.sourceID==b.sourceID and a.profile==b.profile
    and a.target==b.target and a.targetID==b.targetID and a.header==b.header and a.group==b.group
    and a.before==b.before and a.beforeID==b.beforeID and a.whole==b.whole
end

-- Native frames stay docked throughout the gesture. Undo the detach if
-- the owning slot or destination rejects the handoff.
function Manager:CommitGroupDrop(host,drop,whole)
  if not sameDrop(drop,destination(host,whole)) then return false end
  local frame=host.draggedFrame
  if not drop.target then
    if frame or host.tabMinimized then return self:ReorderMainTab(frame or host,drop.before) end
    return self:ReturnToMain(host,whole,drop.before,true)
  end
  local source=host
  if frame then source=self:DetachGroupFrame(frame) end
  if not source then return false end
  if self:JoinWindows(source,drop.target,drop.before,whole) then return true end
  if frame then self:DockGroupFrame(source) end
  return false
end

function Manager:SeparateDraggedTab(host)
  local x,y,scale=cursor()
  if not x or not allowed(host,false) then return false end
  local source=host
  if host.draggedFrame then source=self:DetachGroupFrame(host.draggedFrame) end
  if not source then return false end
  if self:SeparateTab(source,x/scale,y/scale) then return true end
  if host.draggedFrame then self:DockGroupFrame(source) end
  return false
end

local function current(drag)
  local button,host=drag.button,drag.host
  return button:IsVisible() and button.host==host and Core.db.profile==drag.profile
    and host.tabGroup==drag.group and allowed(host,false) and identity(host)==drag.id
    and Manager:GroupDropCurrent(drag.drop)
end

local function finish(button,release)
  local driver=Manager.groupDragDriver
  local drag=driver and driver.drag
  if not drag or drag.button~=button then return end
  driver.drag=nil
  driver:SetScript("OnUpdate",nil)
  driver:Hide()
  Manager:ClearGroupDrop(drag.host)
  if not release or not current(drag) then return end
  local drop,blocked=destination(drag.host,false)
  if blocked then return end
  if drop then Manager:CommitGroupDrop(drag.host,drop,false)
  else Manager:SeparateDraggedTab(drag.host) end
end

local function update(driver)
  local drag=driver.drag
  if not current(drag) then finish(drag.button,false)
  elseif not IsMouseButtonDown("LeftButton") then finish(drag.button,true)
  else drag.drop=Manager:UpdateGroupDrop(drag.host,false) end
end

function Manager:BindGroupDrag(button)
  if button.groupDragBound then return end
  button.groupDragBound=true
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnDragStart",function(b)
    local host=b.host
    if not host or b.launcher or not allowed(host,false) then return end
    local driver=self.groupDragDriver or CreateFrame("Frame",nil,UIParent)
    self.groupDragDriver=driver
    if driver.drag then finish(driver.drag.button,false) end
    driver.drag={button=b,host=host,profile=Core.db.profile,group=host.tabGroup,id=identity(host),
      drop=self:UpdateGroupDrop(host,false)}
    driver:Show()
    driver:SetScript("OnUpdate",update)
  end)
  button:SetScript("OnDragStop",function(b)finish(b,true)end)
  button:HookScript("OnHide",function(b)finish(b,false)end)
end
