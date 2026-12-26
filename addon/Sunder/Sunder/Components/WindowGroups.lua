local Core, Constants, Utils = unpack(select(2,...))
local Manager=Core.Components.WindowManager
local L=Core.Translate or string.format

-- A group is an ordered set of existing hosts. Only their presentation roots
-- are parked. The chat receivers, editors, filters and unread state stay put.
Manager.windowGroups={}
function Manager:GroupRoot(host)
  if host.nativeHeader then return host.nativeHeader:GetParent() end
  return host.hub
end

function Manager:GroupHeader(host)
  return host.nativeHeader or host.hubChrome
end

function Manager:GroupID(host)
  if not host then return end
  if host.nativeHeader then return self:NativeGroupID(host) end
  if host==Core:GetModule("Whispers") then return "whispers" end
  return host.hostId
end

function Manager:GroupTabInfo(host,rooms)
  if host.nativeHeader then return self:NativeGroupInfo(host) end
  return self:GroupRoomInfo(host,rooms)
end

local function eligible(host)
  if not host or host.previewActive or host.transientSettings or host.isolatedRoom or host.isMainHeader then return false end
  if host.nativeHeader then return Manager:NativeGroupValid(host) end
  if not host.hub or not host.hubChrome or not (host.tabMinimized or host.hub:IsShown()) then return false end
  local controller=host.roomController
  if controller then
    return controller.room==host and controller:IsRoomEnabled()
      and (not controller.CanOpenRoom or controller:CanOpenRoom())
  end
  local w=Core:GetModule("Whispers")
  return w:Settings().enabled and (host==w or w.workspaces and w.workspaces[host.hostId]==host)
end

local function movable(host)
  if not eligible(host) or host.dockTransition or host.collapseAnimation or host.clipped and not host.minimized then return false end
  local settings=host:HubSettings()
  return settings and Manager:CanMove(settings) and (not host.nativeHeader or not Manager:NativeCombatBlocked(host.nativeSource()))
end

function Manager:GroupLocked(host)
  if not host or not host.tabGroup then return false end
  for _,member in ipairs(host.tabGroup.members) do
    local cfg=member:HubSettings()
    if not cfg or not self:CanMove(cfg) then return true end
  end
  return false
end

function Manager:CanGroup(host,whole)
  if self.changingGroups or InCombatLockdown() or not movable(host) or self:GroupLocked(host) then return false end
  if host.tabGroup then
    if whole then
      for _,member in ipairs(host.tabGroup.members) do
        if not movable(member) then return false end
      end
    elseif not movable(host.tabGroup.active) then return false end
  end
  return true
end

local function hosts(includeParked)
  local list={}
  local function add(host)
    if host and not host.tabMinimized and (includeParked or not Manager:IsParked(host)) and eligible(host) then
      list[#list+1]=host
    end
  end
  -- A drag checks headers every frame. Do not sort saved workspaces or
  -- build names and unread summaries for invisible launchers here.
  local whispers=Core:GetModule("Whispers")
  add(whispers)
  for _,host in pairs(whispers.workspaces or {}) do if host~=whispers then add(host) end end
  for _,controller in pairs(Manager.chatRooms or {}) do add(controller.room) end
  for _,host in ipairs(Manager:NativeGroupHosts()) do add(host) end
  return list
end

function Manager:GroupHosts()
  return hosts(false)
end

function Manager:GroupHeaderChanged(host)
  if host.tabGroup and not self.changingGroups and not self.refreshingGroups and host.tabGroup.active==host then
    self:GroupRefresh(host)
  end
end

function Manager:GroupRefresh(host)
  if self.changingGroups or self.refreshingGroups then return end
  local group=host.tabGroup
  if group and group.active then
    self.refreshingGroups=true
    self:LayoutGroupTabs(group.active)
    self.refreshingGroups=nil
  end
end

function Manager:RefreshWindowGroups()
  if self.changingGroups or self.refreshingGroups then return end
  for _,group in ipairs(self.windowGroups) do self:GroupRefresh(group.active) end
end

local function profileKey()
  local db=Core.db
  return db.GetCurrentProfile and db:GetCurrentProfile() or "Default"
end

function Manager:IsParked(host)
  if not host then return false end
  if host.tabGroup then return host.tabGroup.active~=host end
  -- Login and practice can expose a live recipient for one frame (or the
  -- rest of combat) before the saved group is allowed to reparent it.
  if (self.restoreScheduled or self.groupRestoreDeferred) and not host.tabMinimized and not host.inMain then
    local groups=Core.db.char.chatWindowGroups
    local id=self:GroupID(host)
    for _,record in ipairs(groups and groups[profileKey()] or {}) do
      if type(record)=="table" and record.active and record.active~=id and type(record.members)=="table" then
        for _,member in ipairs(record.members) do if id==member then return true end end
      end
    end
  end
  return false
end

local function remove(list,item)
  for i,entry in ipairs(list) do
    if entry==item then table.remove(list,i);return i end
  end
end

-- A player may place the only loaded member before its peers return.
-- Retire that seat in this profile only. A slot deletion, below, is global.
local function removeSeat(list,id)
  if not id or type(list)~="table" then return end
  for index=#list,1,-1 do
    local record=list[index]
    if type(record)=="table" and type(record.members)=="table" and remove(record.members,id) then
      if #record.members<2 then table.remove(list,index)
      elseif record.active==id then record.active=record.members[1] end
    end
  end
end

function Manager:RetirePendingSeat(id)
  local layouts=Core.db.char and Core.db.char.chatWindowGroups
  if layouts then removeSeat(layouts[profileKey()],id) end
end

function Manager:ForgetGroupID(host)
  local id=type(host)=="string" and host or self:GroupID(host)
  if not id then return end
  if type(host)=="table" and host.tabGroup then self:RemoveGroupMember(host) end
  for _,group in ipairs(self.windowGroups) do
    if group.pendingActive==id then group.pendingActive=nil end
  end
  local character=Core.db.char
  for _,list in pairs(character.chatWindowGroups or {}) do removeSeat(list,id) end
  for _,order in pairs(character.chatMainOrder or {}) do remove(order,id) end
end

-- Restoring a layout is event-driven. A login can deliver a roster or a
-- detached native binding after the first two rooms have already appeared.
function Manager:ScheduleGroupRestore()
  local char=Core.db and Core.db.char
  if self.restoreScheduled or self.changingGroups or not char or not char.chatWindowGroups
    or not char.chatWindowGroups[profileKey()] then return end
  self.restoreScheduled=true
  C_Timer.After(0,function()
    Manager.restoreScheduled=nil
    Manager:RestoreWindowGroups()
  end)
end

local function accessible(number)
  return (not canaccessvalue or canaccessvalue(number)) and (not issecretvalue or not issecretvalue(number))
    and type(number)=="number" and number==number and math.abs(number)<1e6
end

-- Store the full outer bounds, independent of the current tab's scale and
-- without borrowing its sidebar settings or its independent pop-out anchor.
local function measure(host)
  local root=host.nativeHeader and host.nativeSource() or Manager:GroupRoot(host)
  if not root then return end
  local left,top=root:GetLeft(),root:GetTop()
  local width,height=root:GetWidth(),root:GetHeight()
  local scale,parent=root:GetEffectiveScale(),UIParent:GetEffectiveScale()
  if not (accessible(left) and accessible(top) and accessible(width) and accessible(height)
    and accessible(scale) and scale>0 and accessible(parent) and parent>0) then return end
  local factor=scale/parent
  if host.nativeHeader then
    -- The title is anchored on the UIParent shell, not on the scaled
    -- receiver. Convert the body first so switching tabs cannot grow it.
    return {left=left*factor,top=top*factor+Constants.DOCK_HEIGHT,
      width=width*factor,height=height*factor+Constants.DOCK_HEIGHT}
  elseif host.minimized or host.collapseAnimation then
    -- A collapsed group still moves. Convert the visible header's anchor
    -- back to the expanded rectangle while preserving its saved outer size.
    local group=host.tabGroup
    if group and host.collapseAnimation then return group.rect end
    if group then width=group.rect.width/factor end
    local full=group and group.rect.height/factor or host:HubSettings().hubHeight
    if not accessible(full) then return end
    if Manager:CollapseEdge(host)=="BOTTOM" then top=top+full-height end
    height=full
  end
  if width>0 and height>0 then
    return {left=left*factor,top=top*factor,width=width*factor,height=height*factor}
  end
end

local function validRect(rect)
  return type(rect)=="table" and accessible(rect.left) and accessible(rect.top)
    and accessible(rect.width) and accessible(rect.height) and rect.width>0 and rect.height>0
end

local function copyRect(r)
  return {left=r.left,top=r.top,width=r.width,height=r.height}
end

-- Keep live membership separate from saved slots. A delayed owner is not
-- a removal. Only a tab we actually bound can have been moved or torn off.
local function bindLayout(group,record,ids)
  group.layout=record
  Manager.boundLayouts=Manager.boundLayouts or {}
  Manager.boundLayouts[record]=ids
end

function Manager:SaveWindowGroups(joined,order)
  if self.changingGroups or self.restoringGroups then return end
  local char,key=Core.db.char,profileKey()
  char.chatWindowGroups=char.chatWindowGroups or {}
  local previous=self.boundLayouts or {}
  self.boundLayouts={}
  local list,live,replacements={},{},{}
  for _,group in ipairs(self.windowGroups) do
    local record={members={},active=group.pendingActive or self:GroupID(group.active),rect=copyRect(group.rect)}
    if group.restoreRect then record.restoreRect=copyRect(group.restoreRect) end
    local ids={}
    for _,host in ipairs(group.members) do
      local id=self:GroupID(host)
      if id then
        ids[id],live[id]=true,true
        record.members[#record.members+1]=id
      end
    end
    if #record.members>=2 and record.active then
      -- Only real owners are bound. Reserve any delayed seats from the
      -- complete insertion order before reconciling the previous records.
      if group==joined and order then
        for i,id in ipairs(order) do
          if type(id)=="string" and not live[id] then
            table.insert(record.members,math.min(i,#record.members+1),id)
            live[id]=true
          end
        end
      end
      if group.layout then replacements[group.layout]=record end
      bindLayout(group,record,ids)
      list[#list+1]=record
    end
  end
  for _,old in ipairs(char.chatWindowGroups[key] or {}) do
    local bound,replacement=previous[old],replacements[old]
    if replacement or not bound and type(old)=="table" and type(old.members)=="table" and validRect(old.rect) then
      local record=replacement or {members={},rect=old.rect,active=old.active,restoreRect=old.restoreRect}
      local retained,offset=false,0
      local remaining=self.boundLayouts[replacement]
      for index,id in ipairs(old.members) do
        if bound and bound[id] and remaining and not remaining[id] then
          -- A departure ahead of a delayed member moves its seat left.
          offset=offset+1
        elseif type(id)=="string" and not live[id] and not (bound and bound[id]) then
          if id==record.active then retained=true end
          table.insert(record.members,math.min(index-offset,#record.members+1),id)
          live[id]=true
        end
      end
      if not replacement and #record.members>=2 then
        if not retained then record.active=record.members[1] end
        list[#list+1]=record
      end
    end
  end
  char.chatWindowGroups[key]=#list>0 and list or nil
end

function Manager:GroupGeometryChanged(host)
  local group=host.tabGroup
  if not group or group.active~=host or self.changingGroups or host.collapseAnimation then return end
  local rect=measure(host)
  if rect then
    if group.restoreRect and group.rect
      and (math.abs(group.rect.width-rect.width)>.5 or math.abs(group.rect.height-rect.height)>.5) then
      group.restoreRect=nil
    end
    group.rect=rect
  end
  self:SaveWindowGroups()
end

local function park(host,hidden)
  local root=Manager:GroupRoot(host)
  -- Native IM deactivation can clear text on OnHide, so preserve the draft
  -- before the presentation root acquires its hidden parent.
  if host.nativeHeader and hidden then Manager:ParkGroupFrame(host,true) end
  if hidden and not host.groupParent then
    if not Manager.groupParking then
      Manager.groupParking=CreateFrame("Frame",nil,UIParent)
      Manager.groupParking:Hide()
    end
    host.groupParent=root:GetParent() or UIParent
    local frame=host.roomController and host.roomController.frame or host.selected
    if frame and not host.nativeHeader then
      local ui=Core:GetModule("UIManager")
      if ui.ParkGroupMessageInput then ui:ParkGroupMessageInput(frame) else ui:ReleaseMessageInput(frame) end
    end
    root:SetParent(Manager.groupParking)
  elseif not hidden and host.groupParent then
    local parent=host.groupParent
    host.groupParent=nil
    root:SetParent(parent)
  end
  if host.nativeHeader and not hidden then Manager:ParkGroupFrame(host,false) end
end

local function expand(host)
  if host.finishCollapse then host.finishCollapse() end
  if not host.minimized then return end
  if host.nativeHeader then host.nativeHeader:SetDetachedMinimized(false,nil,true)
  else host:SetMinimized(false,true) end
end

local function present(host,rect)
  local root=Manager:GroupRoot(host)
  if host.nativeHeader then
    if rect and not Manager:PlaceGroupFrame(host,rect) then return false end
    local controls=host.nativeHeader.windowControls
    if controls then controls.fitMainActions(true) end
    return true
  end
  if rect then
    local factor=UIParent:GetEffectiveScale()/root:GetEffectiveScale()
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",rect.left*factor,rect.top*factor)
    root:SetSize(Manager:ClampWindowSize(rect.width*factor,rect.height*factor,host))
  end
  if host.roomController then host:LayoutHeaderStrip();host:LayoutHub()
  else host:ApplyWorkspaceMetrics() end
  if not host.tabGroup and rect then host:SaveHubGeometry() end
  host:SaveMessageWindowState()
  return true
end

function Manager:RestoreGroupGeometry(group,rect)
  local host=group and group.active
  if not host or host.tabGroup~=group or not validRect(rect) or self.changingGroups
    or InCombatLockdown() or not eligible(host) then return false end
  if not present(host,rect) then return false end
  self:GroupGeometryChanged(host)
  self:GroupRefresh(host)
  return true
end

function Manager:ToggleGroupMaximized(host)
  local group=host.tabGroup
  if not group or group.active~=host or not self:CanGroup(host,true) then return end
  expand(host)
  host:StopHubMove()
  host.hubResize:FinishResize()
  local restore=group.restoreRect
  local before=measure(host) or group.rect
  local rect=restore
  if not rect then
    local w,h=self:MaximizedSize(self:MinimumWindowSize(host))
    local scale=host.hub:GetEffectiveScale()/UIParent:GetEffectiveScale()
    w,h=w*scale,h*scale
    rect={left=(UIParent:GetWidth()-w)/2,top=(UIParent:GetHeight()+h)/2,width=w,height=h}
  end
  if not self:RestoreGroupGeometry(group,rect) then return end
  group.restoreRect=not restore and before or nil
  self:SaveWindowGroups()
  self:RefreshRoomActions(host)
  self:WindowControlsChanged()
end

local function refreshToasts(group)
  for _,member in ipairs(group.members) do
    if not member.nativeHeader and not member.roomController and member.minimizedWhisperTray then
      member:UpdateMinimizedWhispers()
    end
  end
end

local function showMember(group,member,placed)
  -- Native placement is the only client operation here that can decline.
  -- Complete it before hiding the old selection or transferring ownership.
  if member.nativeHeader and not placed and not Manager:PlaceGroupFrame(member,group.rect,true) then return false end
  local old=group.active
  if old then Manager:HideGroupTabs(old) end
  group.active,group.pendingActive=member,nil
  for _,host in ipairs(group.members) do
    host.tabGroup=group
    if host~=member then
      -- Restore while the old root still has screen coordinates. Once
      -- parked, a collapsed room may no longer report its top or left.
      expand(host)
      park(host,true)
    end
  end
  expand(member)
  if member.nativeHeader then present(member) else present(member,group.rect) end
  park(member,false)
  local root=Manager:GroupRoot(member)
  if root.Raise then root:Raise() end
  if member.nativeHeader then member.nativeHeader:QuickShow()
  else Manager:SetChatWindowBaseAlpha(root,1) end
  group.rect=measure(member) or group.rect
  return true
end

-- Only an explicit selection may change the next editor or mark messages read.
local function readMember(host)
  if not host or host.minimized or not Manager:GroupRoot(host):IsVisible() then return end
  if host.nativeHeader then return Manager:ReadGroupFrame(host) end
  local room=host.roomController
  if room then
    host:LayoutHub()
    if room.AcknowledgeMessages and room:IsRoomConversationVisible() then room:AcknowledgeMessages() end
    if room.SelectInput then room:SelectInput() end
  elseif host.selected then
    Core:GetModule("Whispers"):SelectConversation(host.selected,false)
  end
end

local function finish(active,passive,order)
  Manager.changingGroups=nil
  Manager:SaveWindowGroups(active and active.tabGroup,order)
  -- A join can resize the incoming tab, the destination or the survivor
  -- of its old group. Reconcile links once both sides have settled.
  if not Manager.restoringGroups then Manager:WindowGeometryChanged() end
  if not passive then readMember(active) end
  Manager:RefreshMinimizedTabs()
  for _,group in ipairs(Manager.windowGroups) do refreshToasts(group) end
end

function Manager:SelectGroupTab(host,passive)
  local group=host and host.tabGroup
  if not group or self.changingGroups or not eligible(host) then return false end
  if InCombatLockdown() then
    if not passive then
      local id=self:GroupID(host)
      self:DeferRoomAction(host,function()
        if host.tabGroup==group and self:GroupID(host)==id then self:SelectGroupTab(host) end
      end)
    end
    return false
  end
  if not passive then self:CancelRoomSelection() end
  if group.active==host and not host.minimized then
    if group.pendingActive then
      group.pendingActive=nil
      self:SaveWindowGroups()
    end
    if not passive then readMember(host) end
    return true
  end
  self.changingGroups=true
  local previous=group.active
  group.rect=measure(previous) or group.rect
  if not showMember(group,host) then
    finish(previous,true)
    return false
  end
  finish(host,passive)
  return true
end

local function dissolve(group)
  remove(Manager.windowGroups,group)
  for _,host in ipairs(group.members) do
    host.tabGroup=nil
    Manager:HideGroupTabs(host)
    park(host,false)
  end
end

-- When closing a tab in combat, a native survivor cannot change its
-- receiver's anchors yet. Only retry for the original slot and group.
local function afterCombat(host,rect,group)
  if not InCombatLockdown() then return end
  local id,profile=Manager:GroupID(host),Core.db.profile
  Manager:DeferGroupPlacement(host,function()
    if profile~=Core.db.profile or host.tabGroup~=group or group and group.active~=host or
      not eligible(host) or Manager:GroupID(host)~=id then return end
    if group then Manager:RestoreGroupGeometry(group,rect)
    else present(host,rect) end
  end)
end

-- Unlink first, then promote the adjacent tab without destroying either
-- window. The last tab becomes a regular window at the group's position.
local function unlink(host)
  local group=host.tabGroup
  if not group then return end
  if group.active==host then Manager:HideGroupTabs(host) end
  local index=remove(group.members,host)
  host.tabGroup=nil
  park(host,false)
  if #group.members<2 then
    local last=group.members[1]
    local bound=group.layout and Manager.boundLayouts and Manager.boundLayouts[group.layout]
    if last and bound then
      -- One visible survivor may still have late peers. Keep that set
      -- pending, excluding the departed seat even if it has already docked
      -- and can no longer report its native ID. Practice unbinds beforehand.
      Manager.boundLayouts[group.layout]=nil
      local keep=Manager:GroupID(last)
      for id in pairs(bound) do
        if id~=keep then Manager:RetirePendingSeat(id) end
      end
    end
    dissolve(group)
    if last and eligible(last) then
      expand(last)
      if not present(last,group.rect) then afterCombat(last,group.rect,nil) end
      refreshToasts(group)
    end
  elseif group.active==host then
    local nextTab=group.members[index] or group.members[index-1]
    if not showMember(group,nextTab) then
      -- Prefer a room that can occupy the same position immediately.
      for _,peer in ipairs(group.members) do
        if not peer.nativeHeader and eligible(peer) then showMember(group,peer);return group.rect end
      end
      if eligible(nextTab) then
        local rect=group.rect
        showMember(group,nextTab,true)
        group.rect=rect
        afterCombat(nextTab,rect,group)
      else dissolve(group) end
    end
  end
  return group.rect
end

function Manager:RemoveGroupMember(host)
  if self.changingGroups or not host or not host.tabGroup then return end
  self.changingGroups=true
  unlink(host)
  finish(nil,true)
end

function Manager:SuspendGroupMember(host)
  if not host or not host.tabGroup or self.changingGroups then return end
  -- A sample borrows the shell, not its saved seat. Leave both IDs pending
  -- when suspending one member temporarily reduces a pair to a singleton.
  local group=host.tabGroup
  local saved=group.layout
  if saved and self.boundLayouts then self.boundLayouts[saved]=nil end
  self.changingGroups=true
  unlink(host)
  if saved and saved.active==self:GroupID(host) then group.pendingActive=saved.active end
  self.changingGroups=nil
  self:RefreshMinimizedTabs()
end

local function insertBefore(list,members,before)
  local index=#list+1
  if before then
    for i,host in ipairs(list) do if host==before then index=i;break end end
  end
  for i,host in ipairs(members) do table.insert(list,index+i-1,host) end
end

-- The first owner to load can be a destination before the saved group
-- binds. A whole-window drag moves the delayed members with it, whereas
-- dragging a tab moves only that owner. Never manufacture live hosts.
local function savedSeats(host)
  local layout=host.tabGroup and host.tabGroup.layout
  if layout then return layout.members end
  local char=Core.db.char
  local lists=char and char.chatWindowGroups
  local id=Manager:GroupID(host)
  for _,record in ipairs(lists and lists[profileKey()] or {}) do
    if type(record)=="table" and validRect(record.rect) and type(record.members)=="table" then
      for _,member in ipairs(record.members) do
        if member==id then return record.members end
      end
    end
  end
end

local function joinedSeats(source,target,before,whole)
  local dest=savedSeats(target)
  local incoming=whole and savedSeats(source)
  if not dest and not incoming then return end
  local id=Manager:GroupID(source)
  local order={}
  for _,seat in ipairs(dest or {Manager:GroupID(target)}) do
    if seat~=id then order[#order+1]=seat end
  end
  insertBefore(order,incoming and incoming~=dest and incoming or {id},before and Manager:GroupID(before))
  return order
end

function Manager:JoinWindows(source,target,before,whole)
  if not self:CanGroup(source,whole) or not self:CanGroup(target,true) or target.tabMinimized then return false end
  local origin,group=source.tabGroup,target.tabGroup
  if source==target and not group then return false end
  if before and (group and before.tabGroup~=group or not group and before~=target) then return false end
  local order=joinedSeats(source,target,before,whole)
  if group and group==origin then
    if whole or source==before then return false end
    remove(group.members,source)
    insertBefore(group.members,{source},before)
    self:SaveWindowGroups(group,order)
    self:GroupRefresh(source)
    return true
  end
  local rect=measure(group and group.active or target)
  if not rect then return false end
  self.changingGroups=true
  if source.nativeHeader and not self:PlaceGroupFrame(source,rect,true) then
    self.changingGroups=nil
    return false
  end
  if source.tabMinimized then self:SetTabMinimized(source,false,true) end
  local moving={source}
  if origin then
    if whole then moving=origin.members;dissolve(origin) else unlink(source) end
  end
  if not group then
    group={members={target},active=target}
    self.windowGroups[#self.windowGroups+1]=group
  end
  group.rect=rect
  insertBefore(group.members,moving,before)
  showMember(group,source,true)
  finish(source,false,order)
  return true
end

function Manager:SeparateTab(host,x,y)
  if not self:CanGroup(host) or not accessible(x) or not accessible(y) then return false end
  local rect=host.tabGroup and host.tabGroup.rect or measure(host)
  if host.tabMinimized then
    local cfg=host:HubSettings()
    local scale=host.hub:GetEffectiveScale()/UIParent:GetEffectiveScale()
    rect={width=cfg.hubWidth*scale,height=cfg.hubHeight*scale}
  end
  if not rect then return false end
  rect=copyRect(rect)
  rect.left=x-math.min(70,rect.width*.35)
  rect.top=y+self:HeaderRowHeight()/2
  self.changingGroups=true
  if host.nativeHeader and not self:PlaceGroupFrame(host,rect,true) then
    self.changingGroups=nil
    return false
  end
  if host.tabMinimized then self:SetTabMinimized(host,false,true) end
  if not host.tabGroup then self:RetirePendingSeat(self:GroupID(host)) end
  unlink(host)
  expand(host)
  if host.nativeHeader then
    present(host)
    if FCF_SavePositionAndDimensions then FCF_SavePositionAndDimensions(host.nativeSource()) end
  else present(host,rect) end
  finish(host)
  return true
end

local function home(host)
  local cfg,root=host:HubSettings(),host.hub
  if not root or not cfg or not cfg.hubPoint then return end
  root:ClearAllPoints()
  root:SetPoint(cfg.hubPoint,UIParent,cfg.hubPoint,cfg.hubX,cfg.hubY)
  root:SetSize(Manager:ClampWindowSize(cfg.hubWidth,cfg.hubHeight,host))
  present(host)
end

function Manager:ReturnToMain(host,whole,before,dragged)
  local ui=Core:GetModule("UIManager")
  if not ui.container or not ui.dock or not self:CanGroup(host,whole) or host.tabMinimized then return false end
  local group=host.tabGroup
  local members=whole and group and group.members or {host}
  local solo=not group and self:GroupID(host)
  local targets={}
  for i,member in ipairs(members) do
    if member.nativeHeader and not FCF_DockFrame then return false end
    targets[i]=member.nativeHeader and member.nativeSource() or member
  end
  self.changingGroups=true
  local moved={}
  -- Complete native transfers first. If a valid request is declined by the
  -- client, put back the detached tabs before moving any Sunder receivers.
  for _,member in ipairs(members) do
    if member.nativeHeader then
      local prior=self:CaptureGroupFrame(member)
      if not self:DockGroupFrame(member) then
        -- The original group still owns its headers. Rebind any receivers
        -- already accepted, then refresh selection without claiming input.
        for index=#moved,1,-1 do
          local item=moved[index]
          if self:RestoreGroupFrame(item) then
            park(item.host,self:IsParked(item.host))
          else
            -- If even rollback is refused, expose the actual native dock.
            unlink(item.host)
          end
        end
        finish(nil,true)
        return false
      end
      moved[#moved+1]=prior
    end
  end
  if solo then self:RetirePendingSeat(solo) end
  if whole and group then dissolve(group) else unlink(host) end
  for _,member in ipairs(members) do
    if not member.nativeHeader then
      if group then
        expand(member)
        home(member)
      end
      self:SetTabMinimized(member,true)
    end
  end
  if self.PlaceMainMembers and (group or before or dragged) then self:PlaceMainMembers(targets,before) end
  finish(nil,true)
  return true
end

function Manager:MinimizeGroup(host)
  return self:ReturnToMain(host,true)
end

local function restore(record,available)
  if type(record)~="table" or type(record.members)~="table" or not validRect(record.rect) then return end
  local selection,existing
  local seen,members={},{}
  for _,id in ipairs(record.members) do
    local host=available[id]
    if host and not seen[host] then
      if host.tabGroup and existing and existing~=host.tabGroup then return end
      if id==record.active then selection=host end
      existing=existing or host.tabGroup
      members[#members+1]=host
      seen[host]=true
    end
  end
  if #members<2 then return end
  if existing then
    for _,host in ipairs(existing.members) do if not seen[host] then return end end
    if #existing.members==#members then return end
  end
  local group=existing or {rect=copyRect(record.rect)}
  if not existing and validRect(record.restoreRect) then group.restoreRect=copyRect(record.restoreRect) end
  local previous=group.members
  group.members=members
  local active=selection or group.active or members[1]
  local folded=active.minimized
  local edge=folded and Manager:CollapseEdge(active)
  if not showMember(group,active) then
    group.members=previous
    return
  end
  if not existing then Manager.windowGroups[#Manager.windowGroups+1]=group end
  if not selection and type(record.active)=="string" then
    for _,id in ipairs(record.members) do
      if id==record.active then group.pendingActive=id;break end
    end
  end
  local ids={}
  for _,host in ipairs(members) do ids[Manager:GroupID(host)]=true end
  bindLayout(group,record,ids)
  if folded then
    if active.nativeHeader then active.nativeHeader:SetDetachedMinimized(true,edge,true)
    else active.collapsedEdge=edge;active:SetMinimized(true,true) end
  end
end

function Manager:RestoreWindowGroups()
  if self.changingGroups or self.restoringGroups then return end
  local char=Core.db.char
  local list=char.chatWindowGroups and char.chatWindowGroups[profileKey()]
  if type(list)~="table" or not next(list) then return end
  if InCombatLockdown() then
    self.groupRestoreDeferred=true
    if not self.groupResume then
      self.groupResume=CreateFrame("Frame")
      self.groupResume:SetScript("OnEvent",function(owner)
        owner:UnregisterEvent("PLAYER_REGEN_ENABLED")
        Manager.groupRestoreDeferred=nil
        Manager:ScheduleGroupRestore()
      end)
    end
    self.groupResume:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  self.groupRestoreDeferred=nil
  self.restoringGroups,self.changingGroups=true,true
  local available={}
  for _,host in ipairs(hosts(true)) do
    local id=self:GroupID(host)
    if id then available[id]=host end
  end
  for _,record in ipairs(list) do restore(record,available) end
  finish(nil,true)
  self.restoringGroups=nil
end

function Manager:ChangeGroupProfile(event,name)
  local db=Core.db
  if event=="OnProfileDeleted" or event=="OnProfileReset" or event=="OnProfileCopied" then
    local key=event=="OnProfileDeleted" and name or profileKey()
    local function forget(char)
      if char.chatWindowGroups then char.chatWindowGroups[key]=nil end
      if char.chatMainOrder then char.chatMainOrder[key]=nil end
    end
    forget(db.char)
    for _,char in pairs(db.sv and db.sv.char or {})do forget(char) end
  end
  if event=="OnProfileDeleted" then return end
  self.boundLayouts=nil
  self.changingGroups=true
  for i=#self.windowGroups,1,-1 do
    local group=self.windowGroups[i]
    dissolve(group)
    for _,host in ipairs(group.members) do
      if host.nativeHeader then present(host)
      elseif eligible(host) then home(host) end
    end
  end
  self.changingGroups=nil
  self:ScheduleGroupRestore()
end
