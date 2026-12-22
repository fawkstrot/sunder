local Core, Constants = unpack(select(2,...))
local Manager=Core.Components.WindowManager
local L=Core.Translate or string.format

-- Minimized rooms remain live receivers. The dock owns presentation only;
-- each host retains its existing geometry, history, editor and unread policy.
Manager.MINIMIZED_TAB_MIN_WIDTH=44
Manager.MINIMIZED_TAB_GAP=1
Manager.MINIMIZED_TAB_PADDING=8
function Manager:RemoveMinimizedTab(host)
  if self.pendingTabStates then self.pendingTabStates[host]=nil end
  if not host.tabMinimized and not (self.minimizedHosts and self.minimizedHosts[host]) then return end
  host.tabMinimized=nil
  if self.minimizedHosts then self.minimizedHosts[host]=nil end
  if host.minimizedTab then host.minimizedTab:Hide() end
  self:RefreshMinimizedTabs()
end
function Manager:SetTabMinimized(host,value)
  if not host or not host.hub or value and (host.previewActive or host.isolatedRoom) then return end
  if InCombatLockdown() then
    self.pendingTabStates=self.pendingTabStates or {};self.pendingTabStates[host]=not not value
    if not self.tabStateEvents then
      self.tabStateEvents=CreateFrame("Frame")
      self.tabStateEvents:SetScript("OnEvent",function(frame)
        frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
        local pending=self.pendingTabStates;self.pendingTabStates={}
        for owner,wanted in pairs(pending)do self:SetTabMinimized(owner,wanted)end
      end)
    end
    self.tabStateEvents:RegisterEvent("PLAYER_REGEN_ENABLED");return
  end
  if value then
    local ui=Core:GetModule("UIManager")
    if not ui.container then return end
    if host.finishCollapse then host.finishCollapse()end
    host:SetMinimized(true,true)
    host.tabMinimized=true;host.windowManuallyClosed=false
    self.minimizedHosts=self.minimizedHosts or {};self.minimizedHosts[host]=true
    local frame=host.roomController and host.roomController.frame or host.selected
    if frame then ui:ReleaseMessageInput(frame)end
    host.hub:Hide()
  else
    self:RemoveMinimizedTab(host)
    host:SetMinimized(false,true);host.hub:Show();self:SetChatWindowBaseAlpha(host.hub, 1);host:LayoutHub()
    if host.roomController then host.roomController:SelectInput()
    elseif host.selected then Core:GetModule("Whispers"):SelectConversation(host.selected,false)end
  end
  host:SaveMessageWindowState();self:RefreshMinimizedTabs()
  if host.UpdateMinimizedWhispers and not host.roomController then host:UpdateMinimizedWhispers()end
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
  local guild,party=controllers.guild,controllers.party
  if guild and guild:CanOpenRoom() then add("guild",guild.room,guild) end
  local showWhispers=whispers:Settings().enabled
  if showWhispers then add("whispers",whispers) end
  if party and party:IsRoomEnabled() then add("party",party.room,party) end
  if showWhispers then
    for _,group in ipairs(whispers:WorkspaceGroups()) do
      local host=whispers.workspaces and whispers.workspaces[group.id]
      add(group.id,host,nil,group)
    end
  end
  return list
end

local function unreadRoom(room,selecting)
  local controller=room.controller
  if controller then
    local count=controller.unread or 0
    if selecting and count>0 then
      local frame=controller.frame
      if not (frame and Core:GetModule("UIManager"):GetChatWindow(frame))
        and not (controller.CanRecallUnread and controller:CanRecallUnread()) then return 0 end
    end
    return count
  end
  local host=room.host
  if not host then return 0 end
  local total,first,afterSelected=0
  local passed=false
  for _,frame in ipairs(host.hubOrder or {}) do
    local record=host.records[frame]
    if record and record.placement=="hub" and (record.unread or 0)>0
      and (not selecting or host:ConversationGuard(frame)() and host:HubFor(frame)==host) then
      total=total+record.unread
      first=first or frame
      if passed then afterSelected=afterSelected or frame end
    end
    if frame==host.selected then passed=true end
  end
  return total,afterSelected or first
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
    local unread,frame=unreadRoom(room,true)
    if unread>0 then
      local controller=room.controller
      if controller then
        if controller.historyMode then controller:ToggleHistory(false) end
        if controller:Open() then self.lastUnreadRoom=room.id;return true end
      elseif frame and Core:GetModule("UIManager"):GetChatWindow(frame) then
        room.host:SelectConversation(frame,false)
        self.lastUnreadRoom=room.id
        return true
      end
    end
  end
  self.lastUnreadRoom=nil
  return false
end

local function tabLabel(room)
  if room.group then return room.group.name,room.group.name end
  if room.id=="guild" then return L("Guild"),L("Open Guild Chat") end
  if room.id=="party" then
    if room.controller.raid then return L("Raid"),L("Open Party Chat for your raid") end
    return L("Party"),L("Open Party Chat")
  end
  return room.host:WorkspaceName(),L("Open Whispers")
end

-- Resolve the owner again at click time. A profile, workspace or room may
-- have disappeared while a menu was open or a mouse button was down.
local function openRoom(id,host,controller,saved)
  for _,room in ipairs(rooms(Manager,true)) do
    if room.id==id and room.host==host and room.controller==controller
      and (room.group and room.group.saved)==saved then
      if host and host.tabMinimized then
        Manager:SetTabMinimized(host,false)
      elseif controller then
        controller:Open()
      else
        local workspace=host or Core:GetModule("Whispers"):GetWorkspace(id)
        workspace:OpenMessages()
      end
      return
    end
  end
end

function Manager:ShowRoomMenu(owner)
  local profile=Core.db.profile
  Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
    if menu.CreateTitle then menu:CreateTitle(L("Chat rooms")) end
    local list=rooms(self,true)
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
      local state=live and L("Minimized") or isOpen(host) and L("Open") or L("Closed")
      local count=live and unreadRoom(room) or 0
      local suffix=count>0 and ("  ·  "..L("%d unread messages",count)) or ""
      menu:CreateButton(tabLabel(room).."  ·  "..state..suffix,function()
        if current() then openRoom(id,host,controller,saved) end
      end)
    end
  end)
end

function Manager:HasRoomShortcut(tab)
  return self.roomShortcut and tab and tab.chatFrame and tab.chatFrame==_G.ChatFrame1 and tab.chatFrame.isDocked
end
function Manager:ShowRoomShortcutHint(tab)
  if self:HasRoomShortcut(tab) then GameTooltip:AddLine(L("Click General’s icon for the next unread room."),.75,.8,.85) end
end

local function tooltip(button)
  local hints=Core.db.profile.chatTabTooltips~=false
  if button~=Manager.roomShortcut and button.launcher and not hints then return end
  local top=button:GetTop()
  local below=top and UIParent:GetTop()-top*button:GetEffectiveScale()/UIParent:GetEffectiveScale()<96
  GameTooltip:SetOwner(button,below and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
  if button==Manager.roomShortcut then
    GameTooltip:AddLine(L("Chat rooms"),1,1,1)
    GameTooltip:AddLine(L("Click for the next unread room or the room list."),.85,.82,.76)
    GameTooltip:AddLine(L("Right-click for the room list."),.75,.8,.85)
  elseif button.launcher then
    GameTooltip:AddLine(button.openLabel,1,1,1)
  else
    GameTooltip:AddLine(button.host:WorkspaceName(),1,1,1)
    if button.roomID=="guild" then GameTooltip:AddLine(L("%d members online",button.controller.onlineCount or 0),.75,.8,.85) end
    if button.unreadCount>0 then GameTooltip:AddLine(L("%d unread messages",button.unreadCount),1,.8,.4) end
    if hints then
      GameTooltip:AddLine(L("Restore window"),.75,.8,.85)
      if button.unreadCount>0 then Manager:ShowRoomShortcutHint(_G.ChatFrame1Tab) end
    end
  end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function styleTab(button)
  local label=button:GetFontString()
  local hover=button.hovered
  local accent=Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  if hover then
    label:SetTextColor(1,.95,.82)
  elseif button.launcher then
    label:SetTextColor(.74,.70,.62)
  elseif accent then
    label:SetTextColor(accent.r,accent.g,accent.b)
  else
    label:SetTextColor(1,.88,.67)
  end
  label:SetAlpha(button.pressed and .72 or button.launcher and not hover and .9 or 1)
  button.hoverWash:SetShown(Core.db.profile.chatHoverWash and hover or false)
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

local function prepareTab(manager,room,parent,size)
  local host=room.host
  local launcher=not (host and host.tabMinimized)
  local button
  if launcher then
    button=manager.roomLaunchers[room.id] or newTab(parent,true)
    manager.roomLaunchers[room.id]=button
  else
    button=host.minimizedTab or newTab(parent,false)
    host.minimizedTab=button
  end
  local unread=launcher and 0 or unreadRoom(room)
  local label,openLabel=tabLabel(room)
  local revision=manager.roomTabFontRevision
  if button.roomLabel~=label or button.fontRevision~=revision or button.titleSize~=size then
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
  local pad=manager.MINIMIZED_TAB_PADDING
  button.reserve=unread>0 and button.badge:GetWidth()+pad or 0
  button.tabWidth=math.max(manager.MINIMIZED_TAB_MIN_WIDTH,button.textWidth+pad*2+button.reserve)
  return button
end

local function placeTab(manager,button,x,parent)
  local width,height=button.tabWidth,manager:HeaderRowHeight()
  local pad,reserve=manager.MINIMIZED_TAB_PADDING,button.reserve
  local level=parent:GetFrameLevel()+1
  if button:GetFrameLevel()~=level then button:SetFrameLevel(level) end
  if button.tabX~=x or button.layoutWidth~=width or button.layoutReserve~=reserve then
    button.tabX,button.layoutWidth,button.layoutReserve=x,width,reserve
    button:ClearAllPoints();button:SetPoint("LEFT",parent,"LEFT",x,0)
    button:SetSize(width,height)
    local font=button:GetFontString()
    font:ClearAllPoints();font:SetPoint("LEFT",pad,0);font:SetPoint("RIGHT",-pad-reserve,0)
    -- Reanchoring can leave the label's own width at the previous font size.
    font:SetWidth(width-pad*2-reserve)
    font:SetJustifyH(reserve>0 and "LEFT" or "CENTER")
  end
  styleTab(button)
  if not button:IsShown() then button:Show() end
  return x+width
end

local function createShortcut(manager,dock)
  -- The bubbles are a control, independent of the scrolling native labels.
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

local function shortcutSize(manager,dock,button,size)
  local start=(dock.windowTitleInset or manager:HeaderTitleInset())+manager:HeaderTextPadding()
  local icon,hit=manager:TitleIconSize(),manager:HeaderButtonSize()
  local left=math.max(0,start-(hit-icon)/2)
  local lead=math.max(icon+manager:HeaderIconGap(false),left+hit-start)
  if button.markStart~=start or button.iconSize~=icon then
    button.markStart,button.iconSize=start,icon
    button:ClearAllPoints();button:SetPoint("LEFT",dock,"LEFT",left,0)
    button.icon:ClearAllPoints();button.icon:SetPoint("LEFT",button,"LEFT",start-left,0)
    button.icon:SetSize(icon,icon)
  end
  if button.titleSize~=size or button.fontRevision~=manager.roomTabFontRevision then
    button.titleSize,button.fontRevision=size,manager.roomTabFontRevision
    manager:ApplyWindowTitle(button.badge)
    button.unreadCount=nil
  end
  manager:StyleTitleIcon(button.icon,button.hovered)
  return lead,start-left
end

-- Prefer unread rooms, other minimized rooms and then quiet shortcuts.
-- If the overflow badge needs space, retire the last admitted button first.
local function fitTabs(manager,list,available,size)
  local shortcut,gap=manager.roomShortcut,manager.MINIMIZED_TAB_GAP
  local admitted,visible={},{}
  local total,hidden=0,0
  for priority=1,3 do
    for _,button in ipairs(list) do
      if button.priority==priority then
        if total+gap+button.tabWidth<=available then
          admitted[#admitted+1]=button
          visible[button]=true
          total=total+gap+button.tabWidth
        else
          hidden=hidden+button.unreadCount
        end
      end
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
  return visible,badgeWidth
end

-- Only borrow space left after the native slots, including a held drag gap.
function Manager:LayoutRoomTabs(dock,nativeWidth,available)
  local shortcut=self.roomShortcut
  if not shortcut or shortcut:GetParent()~=dock then return 0 end
  self.roomNativeWidth,self.roomAvailable=nativeWidth,available
  local parent=dock.scrollFrame.child
  local size,gap=self:WindowTitleSize(),self.MINIMIZED_TAB_GAP
  local lead,inset=shortcutSize(self,dock,shortcut,size)
  local list={}
  for _,room in ipairs(rooms(self,false)) do
    local button=prepareTab(self,room,parent,size)
    list[#list+1]=button
    button.priority=button.launcher and 3 or button.unreadCount>0 and 1 or 2
  end
  local visible,badgeWidth=fitTabs(self,list,available-nativeWidth-lead,size)
  lead=lead+badgeWidth
  if shortcut.hitWidth~=inset+lead then
    shortcut.hitWidth=inset+lead
    shortcut:SetSize(shortcut.hitWidth,self:HeaderButtonSize())
  end
  -- Keep the visual order stable as counts arrive. Visible live rooms
  -- precede quiet launchers regardless of which happened to be unread.
  local x=nativeWidth
  for pass=1,2 do
    for _,button in ipairs(list) do
      if visible[button] and button.launcher==(pass==2) then
        x=placeTab(self,button,x+gap,parent)
      end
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
    -- A different set of rooms can have the same total. Retire the old
    -- pulse on transfer, and leave new animation to the arrival handler.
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
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if key=="framePosition" then self:RefreshRoomToasts()
    elseif not key or key=="font" or key=="messageFontSize" then
      self.roomTabFontRevision=(self.roomTabFontRevision or 0)+1
      self:RefreshMinimizedTabs()
    elseif key=="chatHeaderStyle" or key=="tabHighlightTextColor" or key=="windowFrameStyle" then
      self:RefreshMinimizedTabs()
    end
  end)
  root:HookScript("OnHide",function()self:RefreshRoomToasts()end)
  root:HookScript("OnShow",function()self:RefreshMinimizedTabs();self:RefreshRoomToasts()end)
end

function Manager:RefreshMinimizedTabs()
  if not self.roomShortcut or not self.roomNativeWidth then return end
  local dock=self.roomShortcut:GetParent()
  local previous=self.roomLead
  local lead=self:LayoutRoomTabs(dock,self.roomNativeWidth,self.roomAvailable)
  if previous~=lead and dock.LayoutTabViewport then dock:LayoutTabViewport(lead,not dock.tabDrag) end
end

function Manager:MinimizedToastAnchor(host)
  if host.tabMinimized then return Core:GetModule("UIManager").container end
  return host.hub
end
