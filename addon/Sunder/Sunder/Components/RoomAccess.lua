local Core, Constants = unpack(select(2,...))
local Manager=Core.Components.WindowManager
local L=Core.Translate or string.format

-- Minimized rooms remain live receivers. This strip owns presentation only;
-- each host retains its existing geometry, history, editor and unread policy.
Manager.MINIMIZED_TAB_HEIGHT=26
Manager.MINIMIZED_TAB_MIN_WIDTH=48
Manager.MINIMIZED_TAB_GAP=2
Manager.MINIMIZED_TAB_PADDING=7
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

-- A closed room has no reason to allocate a native slot or even a shell.
-- Resolve current owners on each pass, including after a profile switch.
local function rooms(manager,includeOpen)
  local list={}
  local whispers=Core:GetModule("Whispers")
  local controllers=manager.chatRooms or {}
  local function add(id,host,controller)
    if host and (host.previewActive or host.transientSettings or host.isolatedRoom) then return end
    if not includeOpen and host and host.hub and host.hub:IsShown() and not host.tabMinimized then return end
    list[#list+1]={id=id,host=host,controller=controller}
  end
  local guild,party=controllers.guild,controllers.party
  if guild and guild:CanOpenRoom() then add("guild",guild.room,guild) end
  if whispers:Settings().enabled then add("whispers",whispers) end
  if party and party:IsRoomEnabled() then add("party",party.room,party) end
  if whispers:Settings().enabled then
    for _,group in ipairs(whispers:WorkspaceGroups()) do
      local host=whispers.workspaces and whispers.workspaces[group.id]
      if host and (includeOpen or host.tabMinimized) then add(group.id,host) end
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

local function activate(button)
  if not button:IsVisible() then return end
  local host=button.host
  if button.launcher then
    if button.controller then
      button.controller:Open()
    else
      host:OpenMessages()
    end
  elseif host.tabMinimized and host.minimizedTab==button then
    Manager:SetTabMinimized(host,false)
  end
end

local function styleTab(button)
  local hover=button.hovered
  local r,g,b=Core:GetModule("Whispers"):InterfaceAccent()
  Manager:StyleFilterButton(button,not button.launcher,hover,r,g,b)
  if hover then
    button.plate:SetColorTexture(.15,.12,.075,.96)
    button.indicator:SetColorTexture(r,g,b,.9)
  elseif button.launcher then
    button.plate:SetColorTexture(.035,.03,.025,.69)
    button:GetFontString():SetTextColor(.74,.70,.62)
  else
    button.plate:SetColorTexture(.065,.05,.035,.94)
    button.indicator:SetColorTexture(r,g,b,button.unreadCount>0 and .95 or .55)
  end
end

function Manager:HasRoomShortcut(tab)
  return tab and tab.chatFrame and tab.chatFrame==_G.ChatFrame1 and tab.chatFrame.isDocked
    and tab.titleIcon and tab.titleIcon:IsShown()
end
function Manager:ShowRoomShortcutHint(tab)
  if self:HasRoomShortcut(tab) then GameTooltip:AddLine(L("Click General’s icon for the next unread room."),.75,.8,.85) end
end

local function tooltip(button)
  local host,controller=button.host,button.controller
  GameTooltip:SetOwner(button,Manager.minimizedStrip.below and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
  if button.launcher then
    GameTooltip:AddLine(button.openLabel,1,1,1)
  else
    GameTooltip:AddLine(host:WorkspaceName(),1,1,1)
    if host.hostId=="guild" then GameTooltip:AddLine(L("%d members online",controller.onlineCount or 0),.75,.8,.85) end
    if button.unreadCount>0 then GameTooltip:AddLine(L("%d unread messages",button.unreadCount),1,.8,.4) end
    GameTooltip:AddLine(L("Restore window"),.75,.8,.85)
    if button.unreadCount>0 then Manager:ShowRoomShortcutHint(_G.ChatFrame1Tab) end
  end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function newTab(strip,launcher)
  local button=CreateFrame("Button",nil,strip)
  button.launcher=launcher
  button:SetNormalFontObject("SunderChatDockFont")
  button.plate=button:CreateTexture(nil,"BACKGROUND");button.plate:SetAllPoints()
  button.indicator=button:CreateTexture(nil,"OVERLAY")
  button.indicator:SetPoint("BOTTOMLEFT");button.indicator:SetPoint("BOTTOMRIGHT");button.indicator:SetHeight(1)
  button.badge=button:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  button.badge:SetPoint("RIGHT",-Manager.MINIMIZED_TAB_PADDING,0)
  button:SetScript("OnClick",activate)
  Manager:BindFilterButton(button,styleTab,tooltip)
  return button
end

local function tabLabel(room,launcher)
  if room.id=="guild" then
    if launcher then return L("Guild"),L("Open Guild Chat") end
    return L("Guild").." · "..tostring(room.controller.onlineCount or 0)
  elseif room.id=="party" then
    if room.controller.raid then return L("Raid"),L("Open Party Chat for your raid") end
    return L("Party"),L("Open Party Chat")
  end
  return room.host:WorkspaceName(),L("Open Whispers")
end

local function prepareTab(manager,room,available,size)
  local host=room.host
  local launcher=not (host and host.tabMinimized)
  local button
  if launcher then
    button=manager.roomLaunchers[room.id] or newTab(manager.minimizedStrip,true)
    manager.roomLaunchers[room.id]=button
  else
    button=host.minimizedTab or newTab(manager.minimizedStrip,false)
    host.minimizedTab=button
  end
  -- Closed rooms are quiet shortcuts. Only live tabs own unread badges.
  local unread=launcher and 0 or unreadRoom(room)
  local label,openLabel=tabLabel(room,launcher)
  local revision=manager.roomTabFontRevision
  if button.roomLabel~=label or button.fontRevision~=revision or button.titleSize~=size then
    button.roomLabel,button.fontRevision,button.titleSize=label,revision,size
    button:SetText(label)
    local font=button:GetFontString()
    manager:ApplyWindowTitle(font)
    button.textWidth=math.ceil(font.GetUnboundedStringWidth and font:GetUnboundedStringWidth() or font:GetStringWidth())
    manager:ApplyWindowTitle(button.badge)
    button.unreadCount=nil
  end
  if button.unreadCount~=unread or button.host~=host then
    manager:UpdateUnreadBadge(button.badge,unread,size,true,host)
    button.unreadCount=unread
  end
  button.host,button.controller,button.openLabel=host,room.controller,openLabel
  local pad=manager.MINIMIZED_TAB_PADDING
  local reserve=unread>0 and button.badge:GetWidth()+pad or 0
  local width=math.min(available,math.max(manager.MINIMIZED_TAB_MIN_WIDTH,button.textWidth+pad*2+reserve))
  return button,width,reserve
end

local function updateToasts(manager)
  for host in pairs(manager.minimizedHosts or {}) do
    if not host.roomController and host.minimizedWhisperTray then host:UpdateMinimizedWhispers() end
  end
end

-- Keep the strip outside General's animated clip. The bottom edge becomes
-- the attachment point when a wrapped row would land above the screen.
function Manager:PositionRoomTabs()
  local strip=self.minimizedStrip
  if not strip or not strip.layoutHeight then return end
  local root=Core:GetModule("UIManager").container
  local top=root:GetTop()
  if not top then return end
  local scale=root:GetEffectiveScale()/UIParent:GetEffectiveScale()
  local below=UIParent:GetTop()-top*scale < strip.layoutHeight+self.MINIMIZED_TAB_GAP
  if strip.root==root and strip.below==below then return end
  strip.root,strip.below=root,below
  local edge,opposite,offset="BOTTOM","TOP",self.MINIMIZED_TAB_GAP
  if below then edge,opposite,offset="TOP","BOTTOM",-offset end
  strip:ClearAllPoints()
  strip:SetPoint(edge.."LEFT",root,opposite.."LEFT",0,offset)
  strip:SetPoint(edge.."RIGHT",root,opposite.."RIGHT",0,offset)
  updateToasts(self)
end

function Manager:EnableRoomTabs()
  local root=Core:GetModule("UIManager").container
  if not root then return end
  if not self.minimizedStrip then
    local strip=CreateFrame("Frame",nil,UIParent)
    strip:Hide();strip:SetClampedToScreen(true)
    self.minimizedStrip,self.roomLaunchers=strip,{}
    Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
      if key=="framePosition" then self:PositionRoomTabs()
      elseif not key or key=="font" or key=="messageFontSize" then
        self.roomTabFontRevision=(self.roomTabFontRevision or 0)+1
        self:RefreshMinimizedTabs()
      end
    end)
  end
  local strip=self.minimizedStrip
  if not root.roomTabsAttached then
    root.roomTabsAttached=true
    strip:SetFrameStrata(root:GetFrameStrata())
    strip:SetFrameLevel(root:GetFrameLevel()+20)
    if root.AddHoverRegion then root:AddHoverRegion(strip) end
    root:HookScript("OnSizeChanged",function()self:RefreshMinimizedTabs()end)
    root:HookScript("OnHide",function()strip:Hide();updateToasts(self)end)
    root:HookScript("OnShow",function()self:RefreshMinimizedTabs();updateToasts(self)end)
  end
end

function Manager:RefreshMinimizedTabs()
  local root=Core:GetModule("UIManager").container
  if not root then return end
  if not root.roomTabsAttached then
    if not self.minimizedStrip and not next(self.minimizedHosts or {}) then return end
    self:EnableRoomTabs()
  end
  local strip=self.minimizedStrip
  local available=math.max(1,root:GetWidth())
  local size,pad=self:WindowTitleSize(),self.MINIMIZED_TAB_PADDING
  local height=math.max(self.MINIMIZED_TAB_HEIGHT,size+12)
  local x,y=0,0
  local visible={}
  for _,room in ipairs(rooms(self,false)) do
    local button,width,reserve=prepareTab(self,room,available,size)
    if x>0 and x+width>available then x=0;y=y+height end
    local stamp=table.concat({x,y,width,height,reserve},":")
    if button.layoutStamp~=stamp then
      button.layoutStamp=stamp;button:ClearAllPoints();button:SetPoint("TOPLEFT",x,-y);button:SetSize(width,height-2)
      local font=button:GetFontString()
      font:ClearAllPoints();font:SetPoint("LEFT",pad,0);font:SetPoint("RIGHT",-pad-reserve,0)
      font:SetJustifyH(reserve>0 and "LEFT" or "CENTER")
    end
    styleTab(button)
    visible[button]=true
    if not button:IsShown() then button:Show() end
    x=x+width+self.MINIMIZED_TAB_GAP
  end
  for _,button in pairs(self.roomLaunchers) do if not visible[button] then button:Hide() end end
  for host in pairs(self.minimizedHosts or {}) do
    if host.minimizedTab and not visible[host.minimizedTab] then host.minimizedTab:Hide() end
  end
  if x==0 then strip:Hide();return end
  local stripHeight=y+height
  if strip.layoutHeight~=stripHeight then strip.layoutHeight=stripHeight;strip:SetHeight(stripHeight) end
  self:PositionRoomTabs()
  strip:SetShown(root:IsShown())
end

function Manager:MinimizedToastAnchor(host)
  if host.tabMinimized and self.minimizedStrip then return self.minimizedStrip end
  return host.hub
end
