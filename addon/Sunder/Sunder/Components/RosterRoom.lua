local Core,Constants,Utils=unpack(select(2,...))
local L=Core.Translate or string.format
-- Fit the single visible line. The hover target always reads the original descriptor.
local function fitCaption(label,message,width,size)
  local face,height,flags=label:GetFont()
  local cache=label.roomCaption
  if cache and cache.message==message and cache.width==width and cache.size==size
    and cache.face==face and cache.height==height and cache.flags==flags then return end
  label.roomCaption={message=message,width=width,size=size,face=face,height=height,flags=flags}
  message=message:gsub("[\r\n]+"," ")
  local function fits(value)
    value=value:gsub("|","||")
    label:SetText(value)
    return Core.Components.WindowManager:TextWidth(label,value,size)<=width
  end
  if fits(message) then return end
  -- Search character boundaries before escaping literal pipes.
  local low,high,best=0,#message-1,""
  while low<=high do
    local mid=math.floor((low+high)/2)
    local stop=mid
    while stop>0 and message:byte(stop+1)>=128 and message:byte(stop+1)<192 do stop=stop-1 end
    local candidate=message:sub(1,stop):gsub("%s+$","").."…"
    if fits(candidate)then best=candidate;low=mid+1 else high=stop-1 end
  end
  label:SetText((best:gsub("|","||")))
end

-- Only short, addon-owned guidance uses this path.
local function layoutGuidance(label,message,width,size)
  local lines,line={},""
  for word in message:gmatch("%S+")do
    local candidate=line=="" and word or line.." "..word
    label:SetText(candidate)
    if line~="" and Core.Components.WindowManager:TextWidth(label,candidate,size)>width then
      lines[#lines+1]=line;line=word
    else line=candidate end
  end
  lines[#lines+1]=line
  label:SetText(table.concat(lines,"\n"))
  return #lines
end

-- The shell owns floating and mounted geometry for both native rooms and
-- slot-free boards. Only roster adapters install input, recall and receipts.
function Core.Components.InstallRoomShell(G,options)
  local function theme()return Core:GetModule("Whispers")end
  local function state()return options.state(G)end
  local function profile()return options.profile(G)end
  G.roomId=options.id;G.roomSettings=options.settings;G.roomLabel=options.title(G);G.editKey=options.editKey
  if not options.isolated then Core.Components.WindowManager:RegisterChatRoom(options.id,G) end
local function chatCovered()
  return G.GuildInfoFullWidth and G:GuildInfoFullWidth() or G.LayoutGuildInfo and G.column and not G.column:IsShown()
end
function G:IsRoomConversationVisible()
  local manager=Core.Components.WindowManager
  if manager.changingGroups or manager:IsParked(self.room) then return false end
  local h=self.room
  if not h or h.minimized or h.collapseAnimation or h.dockTransition or self.historyMode or chatCovered() or not h.hub:IsVisible() then return false end
  if not h.inMain then return true end
  local root=Core:GetModule("UIManager").container
  return Core.Components.WindowManager.activeRoomTab==h and root and not root.mainBodyClipped
end
function G:SaveRoomState()
  if not self.room or self.room.dockTransition then return end
  state().open=self.room.hub:IsShown() or not not self.room.tabMinimized
  state().tabMinimized=not not self.room.tabMinimized
  state().minimized=not not self.room.minimized
  state().maximized=not not self.room.maximized
end
function G:CancelRoomOpen()
  self.openInMain,self.pendingOpenInMain=nil,nil
  self.pendingOpen,self.pendingAutomatic,self.pendingPassive,self.pendingHistoryOpen=nil,nil,nil,nil
end
function G:CloseRoom()
  self:CancelRoomOpen()
  if not self.room then return end
  if self.room.tabGroup then Core.Components.WindowManager:RemoveGroupMember(self.room) end
  Core.Components.WindowManager:RemoveMinimizedTab(self.room)
  if self.SaveHistory then self:SaveHistory(true)end
  self.room.windowManuallyClosed=true;self.room:StopHubMove()
  if self.room.finishCollapse then self.room.finishCollapse()end
  self.room.hub:Hide();self:SaveRoomState()
  if self.frame then Core:GetModule("UIManager"):ReleaseMessageInput(self.frame)end
end
-- The cold descriptor uses exactly the same people-list minimum as its
-- eventual room. A settings change must never allocate a native slot.
function G:HasExpandedPeopleList()
  return profile().rosterShown and (not options.hasRoster or options.hasRoster(G))
end
function G:InterfaceTextSize()return theme():InterfaceTextSize()end

function G:ToggleMaximized()
  if self.room then Core.Components.WindowManager:ToggleMaximized(self.room,state())end
end
function G:IsRoomEnabled() return profile().enabled end
function G:RoomGeometry()
  local saved=state()
  saved.roomGeometry=saved.roomGeometry or {hubPoint="CENTER",hubX=80,hubY=70,hubWidth=760,hubHeight=400,minimizeEdge="TOP"}
  return saved.roomGeometry,saved
end
function G:RoomOpenOption(order,label,open)
  return {
    type="execute",name=label or "Open "..options.nativeTitle,order=order,arg="openWindow",
    disabled=function()return not profile().enabled end,
    func=open or function()return G:Open()end,
  }
end

function G:CollapseOption(order)
  return {
    type="select", name="Collapse toward", order=order,
    values=Core.Components.WindowManager:CollapseEdgeValues(),
    get=function()
      local geometry=state().roomGeometry
      return geometry and geometry.minimizeEdge or "TOP"
    end,
    set=function(_,edge)
      Core.Components.WindowManager:SetWindowCollapseEdge(options.id,edge,G:RoomGeometry())
    end,
  }
end

function G:EnsureRoom()
  if self.room then return self.room end
  local W=theme()
  local c=self:RoomGeometry()
  local h=setmetatable({roomController=self,hostId=options.id,hubTabs={},hubOrder={},hubBorders={},minimized=false},{__index=function(_,key)local value=W[key];if type(value)=="function"then return value end end})
  self.room=h;h.isolatedRoom=options.isolated
  if options.search then
    function h:SearchRoom()
      if self.minimized then self:SetMinimized(false,true)end
      options.search(G)
    end
  end
  function h:WorkspaceName()return options.title(G)end
  function h:HasExpandedPeopleList()return G:HasExpandedPeopleList()end
  function h:HubSettings()return (G:RoomGeometry())end
  function h:SingleRowHeader()return true end
  function h:IsConversationList()return false end
  function h:RoomSidebarWidth()return G.panel and G.panel:IsShown() and G.panel:GetWidth() or 0 end
  function h:RoomSurfaceLayout()
    if G.RoomSurfaceLayout then return G:RoomSurfaceLayout() end
    return self:RoomSidebarWidth(),0
  end
  function h:SaveMessageWindowState()
    self:ApplyHubAppearance();G:SaveRoomState()
  end
  function h:SetMinimized(value,instant)
    if self.minimized==not not value and not self.collapseAnimation then return end
    if G.LayoutGuildInfo then self.restoringGuildChat=not value and not self.dockTransition and not self.inMain and not self.tabMinimized end
    Core.Components.SetRoomMinimized(self,value,instant)
    -- Restoring a read-only archive leaves the live conversation unseen.
    if G.AcknowledgeMessages and not G.LayoutGuildInfo and not value and not self.tabMinimized and not G.historyMode
      and not Core.Components.WindowManager.changingGroups and not Core.Components.WindowManager:IsParked(self) then
      G:AcknowledgeMessages()
    end
  end
  function h:PresentCollapsedHeader()
    Core.Components.WindowManager:RefreshRoomActions(self)
    Core.Components.WindowManager:UpdateRoomTitle(self)
    -- Expanding a caught-up room changes the action even at zero unread.
    local badge=self.unreadBadge
    if badge then Core.Components.WindowManager:RefreshOwnedTooltip(badge,badge.ShowPresenceTooltip) end
  end
  function h:UpdateTransitionBounds()self:RefreshWorkspaceClipRects()end
  function h:EnsureHubTabVisible()end
  function h:LayoutHubTabs()end
  function h:LayoutConversationStrip()end
  function h:LayoutHub()
    if self.minimized or self.collapseAnimation then return end
    if options.layout then
      if self.hub:IsShown() then options.layout(G) end
    elseif G.frame then
      local window=Core:GetModule("UIManager"):GetChatWindow(G.frame)
      if window then G:LayoutWindow(window)end
    end
  end
  function h:SyncWorkspacePresentation()self:LayoutHub();self:ApplyHubAppearance()end
  function h:RefreshWorkspaceClipRects()
    for _,scroll in pairs({G.scroll,G.infoDrawer and G.infoDrawer.scroll})do if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect()end end
  end
  function h:WorkspaceMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu)then return end
    Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
      menu:CreateTitle(options.title(G))
      local wm=Core.Components.WindowManager
      local sessionCurrent=wm:RoomMenuGuard(self)
      local frame,session=G.frame,options.session and options.session()
      local function current()
        return sessionCurrent() and G.room==self and G.frame==frame and (not options.session or session and session==options.session())
      end
      wm:AddRoomMenuActions(menu,self,nil,current)
      local id=options.infoActionID or "Info"
      local button=self.hubActionButtons[id]
      if button and wm:CanUseAction(button) then
        local minimized=self.minimized
        local selected=not minimized and not not options.infoSelected(G)
        local label=selected and L("Hide guild information") or L("Show guild information")
        if id=="Archive" then label=selected and L("Hide previous groups") or L("Show previous groups") end
        menu:CreateButton(label,function()
          if not current() or not wm:CanUseAction(button) or minimized~=self.minimized
            or selected~=(not self.minimized and not not options.infoSelected(G)) then return end
          button.windowCommand(button,"LeftButton")
        end)
      end
      if options.settings then
        menu:CreateButton(L("%s settings",options.title(G)),function()if current() then Core:GetModule("Config"):OpenSettings(options.settings)end end)
      end
      if wm:CanCloseWindow(self) then
        menu:CreateButton(L("Close window"),function()if current() and wm:CanCloseWindow(self) then G:CloseRoom()end end)
      end
    end)
  end
  local hub=CreateFrame("Frame",options.frameName,UIParent);h.hub=hub;hub:Hide()
  hub.sunderWindowHost=h
  hub:SetSize(Core.Components.WindowManager:ClampWindowSize(c.hubWidth,c.hubHeight,h));hub:SetPoint(c.hubPoint,UIParent,c.hubPoint,c.hubX,c.hubY)
  hub:SetFrameStrata("MEDIUM");hub:SetToplevel(true);hub:SetClampedToScreen(true);hub:SetMovable(true);hub:EnableMouse(true)
  Core.Components.CreateRoomChrome(h,hub)
  local body=CreateFrame("Frame",nil,hub);body:SetAllPoints(hub);h.hubContent=body
  h.parking=CreateFrame("Frame",nil,UIParent);h.parking:Hide()
  h.hubActionButtons={}
  local actions={
    {"Close","close","Close window",function()self:CloseRoom()end},
    {"Settings","settings",options.title(G).." settings",function()Core:GetModule("Config"):OpenSettings(options.settings)end},
    {"Windows","window-menu","Window actions",function(owner)h:WorkspaceMenu(owner)end},
    {"Maximize","maximize","Maximize / restore window size",function()self:ToggleMaximized()end},
    {options.infoActionID or "Info","info","Guild information",function()options.infoAction(G)end},
    {"Roster","roster","Show / hide members",function()self:ToggleRoster()end},
  }
  for _,action in ipairs(actions)do
    local id=action[1]
    if (id~="Roster" or options.roster) and (id~=(options.infoActionID or "Info") or options.info) and (id~="Settings" or options.settings) then
      h.hubActionButtons[id]=Core.Components.WindowManager:CreateWindowAction(h.hubChrome,id,h,action[4],function(b)h:StyleWindowIcon(b)end)
    end
  end
  if not options.isolated then
    local search=Core.Components.WindowManager:CreateWindowAction(h.hubChrome,"Search",h,function()
      if h.SearchRoom then return h:SearchRoom() end
      if self.frame then Core:GetModule("ChatCopy"):ShowSearch(self.frame) end
    end,function(b)h:StyleWindowIcon(b)end)
    search.windowEnabled=function()return options.search~=nil or self.frame~=nil end
    h.hubActionButtons.Search=search
  end
  Core.Components.WindowManager:CreateCollapseActions(h.hubChrome,h,function(edge)G:CollapseToward(edge)end,function(b)h:StyleWindowIcon(b)end)
  function h:LayoutHeaderStrip()G:LayoutRoomChrome()end
  local info=h.hubActionButtons[options.infoActionID or "Info"]
  if info and options.infoTooltip then info.windowTooltipOverride=options.infoTooltip end
  if info then info.windowSelected=function()return options.infoSelected(G) and not h.minimized end end
  h.minimizeButton=h.hubActionButtons.CollapseTop -- compatibility alias; no duplicate hidden control
  if options.roster then
    h.hubActionButtons.Roster.windowCount=function()return tostring(self.onlineCount or 0).."/"..tostring(self.totalCount or 0)end
    h.hubActionButtons.Roster.windowEnabled=function()return not options.hasRoster or options.hasRoster(G)end
    h.hubActionButtons.Roster.windowSelected=function()return (not options.hasRoster or options.hasRoster(G)) and profile().rosterShown and not h.minimized and not self.autoCompact and not (G.GuildInfoFullWidth and G:GuildInfoFullWidth()) end
  end
  if options.roster or options.unread then
    local badge=Core.Components.WindowManager:CreateUnreadIndicator(h.hubChrome);h.unreadBadge=badge
    badge:SetScript("OnClick",function()
      if options.unreadAction then options.unreadAction(G)
      elseif chatCovered() then
        G:CloseGuildInfo()
        if h.minimized then h:SetMinimized(false)end
      elseif h.minimized then h:SetMinimized(false)
      else G:AcknowledgeMessages() end
    end)
    function badge:ShowPresenceTooltip()
      local count=G.unread or 0
      local hint
      if options.unreadHint then hint=options.unreadHint(G)
      elseif h.minimized then hint=L("Click to expand this window")
      elseif chatCovered() then hint=L("Back to chat")
      elseif count>0 then hint=L("Click to mark as read") end
      GameTooltip:SetOwner(badge,"ANCHOR_TOP");GameTooltip:AddLine(Core.Components.WindowManager:UnreadMessageText(count,options.id),1,.8,.4)
      if options.roster then GameTooltip:AddLine(G:PresenceCountText(),.7,.75,.8) end
      if hint then GameTooltip:AddLine(hint,.7,.75,.8) end
      Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
    end
    Core.Components.WindowManager:BindHeaderTooltip(badge,h,badge.ShowPresenceTooltip)
    self:UpdateUnread()
  end
  W.CreateHubOverlay(h)
  hub:SetScript("OnSizeChanged",function()if self.roomReady and not h.collapseAnimation and not h.dockTransition then self:LayoutRoomChrome();h:LayoutHub()end end)
  hub:SetScript("OnShow",function()
    if h.tabMinimized and not h.inMain and not h.dockTransition then hub:Hide();return end
    self:SaveRoomState()
    if not options.isolated and not h.tabGroup and not h.inMain then Core.Components.WindowManager:ScheduleGroupRestore() end
    if options.roster then self:ScheduleRoster(true)end
    if not options.isolated then Core.Components.WindowManager:RefreshMinimizedTabs()end
  end)
  hub:SetScript("OnHide",function()
    h.menuGeneration=(h.menuGeneration or 0)+1
    h:StopHubMove();h.hubResize:FinishResize()
    if h.finishCollapse then h.finishCollapse()end
    if options.roster then self.rosterGeneration=(self.rosterGeneration or 0)+1 end
    self:SaveRoomState()
    if not options.isolated then Core.Components.WindowManager:RefreshMinimizedTabs()end
    local window=self.frame and Core:GetModule("UIManager"):GetChatWindow(self.frame)
    local input=window and Core:GetModule("UIManager"):GetLayoutEditBox(window)
    if input and input.HasFocus and input:HasFocus()then input:ClearFocus()end
  end)
  if not options.isolated then Core.Components.WindowManager:RegisterChatOpacity(hub, options.id) end
  h.maximized=not not state().maximized
  self.roomReady=true
  self:LayoutRoomChrome();h:ApplyHubAppearance()
  return h
end
function G:LayoutRoomChrome()
  local h=self.room;if not h or Core.Components.WindowManager:UsesMainGeometry(h) then return end
  local height,pad,icon=h:HeaderHeight(),h:HeaderPadding(),h:ToolbarIconSize()
  local manager=Core.Components.WindowManager
  h.hubChrome:SetHeight(height)
  if h.unreadBadge then
    manager:ApplyWindowTitle(h.unreadBadge:GetFontString())
    self:UpdateUnread(true)
  end
  h.hubMark:SetSize(icon,icon)
  h.hubMark:SetShown(Core.db.profile.chatTitleIcons~=false)
  local titleInset=manager:LayoutTitleLead(h.hubChrome,h.unreadBadge,h.hubMark)
  local reserved=manager:RoomHeaderMinimumWidth(h,titleInset)
  local right,minimumRight=manager:LayoutHeaderActions(h,h.hubChrome,pad,reserved)
  manager:LayoutRoomTitle(h,titleInset,right+pad)
  h.minimumWorkspaceWidth=minimumRight+reserved
  h.hubRule:ClearAllPoints();h.hubRule:SetPoint("BOTTOMLEFT",h.hubChrome,"BOTTOMLEFT");h.hubRule:SetPoint("BOTTOMRIGHT",h.hubChrome,"BOTTOMRIGHT")
  h:PresentCollapsedHeader();h:ApplyHubAppearance();h.hubBackground:Show();h.hubHeaderFill:Show()
end
function G:RoomLayoutSize()
  local h=self.room
  local width,height=h.hub:GetWidth(),h.hub:GetHeight()
  local wm=Core.Components.WindowManager
  if wm:UsesMainGeometry(h) then return width,height end
  local clampedWidth,clampedHeight=wm:ClampWindowSize(width,height,h)
  if width~=clampedWidth or height~=clampedHeight then
    h.hub:SetSize(clampedWidth,clampedHeight)
    if h.tabGroup and not h.tabGroup.restoreRect then wm:GroupGeometryChanged(h) end
  end
  return clampedWidth,clampedHeight
end
end

function Core.Components.InstallRosterRoom(G,options)
  options.roster=true
  Core.Components.InstallRoomShell(G,options)
  local function theme()return Core:GetModule("Whispers")end
  local function state()return options.state(G)end
  local function profile()return options.profile(G)end
  local function accessible(v)return not _G.canaccessvalue or _G.canaccessvalue(v)end
  local function text(v)return accessible(v) and type(v)=="string" and not v:find("|K",1,true) and v or ""end
  local function number(v,fallback)return accessible(v) and type(v)=="number" and v or fallback end
  -- A profile switch skips the individual option setters. Apply the same
  -- transition once, before the remaining layout notifications arrive.
  function G:SyncRoomEnabled()
    local enabled=profile().enabled
    if enabled==self.roomEnabled then return end
    self.roomEnabled=enabled
    self.pendingRoomHide=nil
    if not enabled then
      self:CancelRoomOpen()
      if self.room then self:CloseRoom() end
      if self.frame then
        if InCombatLockdown() and self.frame:IsProtected() then self.pendingRoomHide=self.frame
        else self.frame:Hide() end
      end
    end
    if self.OnRoomEnabledChanged then self:OnRoomEnabledChanged(enabled) end
    Core.Components.WindowManager:WindowAvailabilityChanged()
  end
  function G:FinishRoomHide()
    local frame=self.pendingRoomHide
    self.pendingRoomHide=nil
    if frame and frame==self.frame and not profile().enabled then frame:Hide() end
  end
  local function notice(v)return G.IsStartupNotice and G:IsStartupNotice(v) or false end
  local function acceptType(id)
    for _,kind in ipairs(options.historyTypes)do if ChatTypeInfo and ChatTypeInfo[kind] and ChatTypeInfo[kind].id==id then return true end end
    return false
  end
  local ROOM_FIELDS={"panel","rows","column","surface","toggle","guildLabel","countLabel","countHelp","countLight","search","searchIcon","scroll","child","empty","conversationLabel","motdLabel","captionHelp"}
  function G:GetInputChannel()
    return options.inputChannel and options.inputChannel(self)
  end
  function G:ApplyInputChannel(input,activating)
    local channel=self:GetInputChannel()
    if not input or not channel or input.disableActivate
      or self.frame==_G.ChatFrame3 and self.frame and input==self.frame.editBox
        and _G.IsVoiceTranscription and IsVoiceTranscription(self.frame) then return false end
    local ui=Core:GetModule("UIManager")
    local window=self.frame and ui:GetChatWindow(self.frame)
    if window and ui:GetLayoutEditBox(window)~=input then return false end
    local policy=ui:InputChannelPolicy(input,channel,nil,activating)
    if policy~="default" then
      if policy=="preserve" and input.RefreshInputPrompt then input:RefreshInputPrompt() end
      return policy or false
    end
    if input.SetChatType then input:SetChatType(channel)else input:SetAttribute("chatType",channel)end
    if input.SetStickyType then input:SetStickyType(channel)else input:SetAttribute("stickyType",channel)end
  end
function G:PresenceCountText()
  local online=self.onlineCount or 0
  return L("%d Online · %d Offline",online,math.max(0,(self.totalCount or 0)-online))
end

function G:LayoutPresenceCount(available,size)
  local wm=Core.Components.WindowManager
  local title,count=self.guildLabel,self.countLabel
  title:SetText(L("Members"));count:SetText(tostring(self.onlineCount or 0))
  local titleWidth=wm:TextWidth(title,title:GetText(),size)
  local countWidth=wm:TextWidth(count,count:GetText(),size)
  title:SetWidth(titleWidth);title:SetShown(titleWidth+4+14+countWidth<=available)
  count:SetWidth(countWidth);count:SetJustifyH("RIGHT");count:Show()
  self.countHelp:SetSize(countWidth+14,size+4);self.countHelp:Show()
end

-- Match LayoutPersonRow's narrow mode before computing the visible rows.
local function rowWidth()return math.max(1,G.scroll:GetWidth()-12)end
local badgeLayout=options.memberBadges and {TabWidth=rowWidth}
function G:RenderRoster(scrollOnly)
  if self.renderingRoster then return end
  local wm=Core.Components.WindowManager
  -- Scrolling can recycle a row (LayoutPersonRow retires its hint), but
  -- only a data or layout refresh changes the text for the same owner.
  if not scrollOnly then
    local badge=self.room and self.room.unreadBadge
    if badge then wm:RefreshOwnedTooltip(badge,badge.ShowPresenceTooltip)end
    if self.panel then
      wm:RefreshOwnedTooltip(self.captionHelp,self.captionHelp.ShowPresenceTooltip)
      wm:RefreshOwnedTooltip(self.panel,self.panel.ShowPresenceTooltip)
      wm:RefreshOwnedTooltip(self.toggle,self.toggle.ShowActionTooltip)
      wm:RefreshOwnedTooltip(self.countHelp,self.countHelp.ShowPresenceTooltip)
    end
  end
  if not self.panel or not self.panel:IsVisible() then return end
  self.renderingRoster=true
  local pad=theme():BodyPadding()
  local size=Core.Components.WindowManager:MemberListSize()
  if self.compact then
    if self.countHelp then self.countHelp:Hide()end
    self.scroll:Hide();self.search:Hide();self.guildLabel:Hide();self.countLabel:Hide();self.empty:Hide()
    Core.Components.WindowManager:UpdateListScrollIndicator(self.scroll,self.child,false)
    for _,row in ipairs(self.rows)do row:Hide()end
    self.renderingRoster=nil;return
  end
  self.scroll:Show();self.search:SetShown(not options.showSearch or options.showSearch(G))
  local available=math.max(1,self.panel:GetWidth()-2*pad)
  self:LayoutPresenceCount(available,size)
  local badges=badgeLayout and options.memberBadges()
  local list=self.filtered or {};local rowHeight=wm:PersonRowHeight(badges and badgeLayout)
  self.rowHeight=rowHeight
  local height=math.max(1,self.scroll:GetHeight());local maximum=math.max(0,#list*rowHeight-height)
  local offset=math.max(0,math.min(maximum,self.scroll:GetVerticalScroll()))
  self.child:SetHeight(math.max(1,#list*rowHeight));self.child:SetWidth(math.max(1,self.scroll:GetWidth()))
  local first=math.floor(offset/rowHeight)+1
  local visible=math.min(256,math.ceil(height/rowHeight)+1)
  -- Keep overscan rows ready without showing slivers of names or classes.
  -- A viewport one row tall must still show a member halfway through a scroll.
  local minimum=math.min(height,rowHeight)/2
  local r,g,b=theme():InterfaceAccent()
  for i=1,math.max(visible,#self.rows) do
    local row=self.rows[i];local member=i<=visible and list[first+i-1]
    if member then
      if not row then
        row=CreateFrame("Button",nil,self.child);self.rows[i]=row
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        row.accent=row:CreateTexture(nil,"OVERLAY");row.accent:SetWidth(1);row.accent:SetPoint("TOPLEFT",-3,-3);row.accent:SetPoint("BOTTOMLEFT",-3,3);row.accent:SetColorTexture(r,g,b,.45);row.accent:Hide()
        row.separator=row:CreateTexture(nil,"BORDER");row.separator:SetPoint("BOTTOMLEFT",2,0);row.separator:SetPoint("BOTTOMRIGHT",-2,0);row.separator:SetHeight(1);row.separator:SetColorTexture(.7,.75,.8,.065)
        row.name=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.details=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.rank=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.note=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.selectedFill=row:CreateTexture(nil,"BACKGROUND");row.selectedFill:SetAllPoints();row.selectedFill:SetColorTexture(r,g,b,.075)
        row:SetScript("OnMouseDown",function(button)
          button.pressedMember=button.personRowOptions and button.personRowOptions.identity or false
          -- A second press may land on a new occupant of this pooled button.
          button.cancelDoubleClick=button.clickedMember~=nil and button.clickedMember~=button.pressedMember
        end)
        row:SetScript("OnClick",function(button,mouse)
          if not button.member or button.pressedMember~=nil and button.pressedMember~=button.personRowOptions.identity
            or self.IsCurrentMember and not self:IsCurrentMember(button.member) then
            button.pressedMember=nil;button.clickedMember=false;return
          end
          if button.pressedMember==nil then button.cancelDoubleClick=nil end
          button.pressedMember=nil
          button.clickedMember=mouse=="LeftButton" and button.personRowOptions.identity or nil
          if mouse=="RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            local person=button.member
            Core:GetModule("Fonts"):CreateContextMenu(button,function(_,menu)
              menu:CreateTitle(person.name)
              if not options.isolated then
                Core.Components.WindowManager:AddInspectAction(menu,person.name,self.IsCurrentMember and function()
                  return person.online and self:IsCurrentMember(person)
                end,person.guid)
              end
              if options.memberAction or (person.online and not InCombatLockdown()) then
                menu:CreateButton(options.memberAction or L("Open whisper"),function()self:OpenWhisper(person)end)
              end
              menu:CreateButton(L("Copy player name"),function()
                if not self.IsCurrentMember or self:IsCurrentMember(person) then Core:GetModule("ChatCopy"):ShowText(L("Player name"),person.name) end
              end)
            end)
          else
            self.selectedMember=button.member.key;self.selectedGuild=button.member.guildKey
            self:ShowMemberCard(button.member);self:RenderRoster()
          end
        end)
        row:SetScript("OnDoubleClick",function(button,mouse)
          local clicked=button.clickedMember
          button.clickedMember=nil
          if mouse=="LeftButton" and not button.cancelDoubleClick and button.member
            and clicked==button.personRowOptions.identity then self:OpenWhisper(button.member)end
        end)
        function row.ShowMemberTooltip(button)
          local person=button.member
          if not person or self.IsCurrentMember and not self:IsCurrentMember(person) then wm:HideOwnedTooltip(button);return end
          GameTooltip:SetOwner(button,"ANCHOR_LEFT");GameTooltip:AddLine(wm:FormatPersonName(person.name,person),1,1,1)
          GameTooltip:AddLine(person.rank,.65,.68,.73)
          if profile().publicNotes and person.note~="" then GameTooltip:AddLine(person.note:gsub("|","||"),.65,.68,.73,true)end
          Core.Components.WindowManager:AddPersonTooltipDetail(person)
          if person.zone~="" then GameTooltip:AddLine(person.zone,.65,.68,.73)end
          local status=person.status
          GameTooltip:AddLine(not person.online and L("Offline") or (status==1 or status=="AFK") and L("Away") or (status==2 or status=="DND") and L("Do not disturb") or L("Online"),.7,.75,.8)
          local hint=options.memberHint
          if not options.isolated then wm:WatchCombatTooltip(button,button.ShowMemberTooltip)end
          local canWhisper=person.online and not InCombatLockdown()
          if type(hint)=="function"then hint=hint(person,canWhisper)end
          hint=hint or (canWhisper and L("Click for details. Use the right-side star/pin to organize. Double-click to whisper.")
            or person.online and L("Click for details.") or L("Click for details and alerts."))
          GameTooltip:AddLine(hint,.7,.75,.8,true)
          Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
          return true
        end
        row:SetScript("OnEnter",function(button)
          if button:ShowMemberTooltip()then wm:SetPersonHover(button,true);button.accent:Show()end
        end)
        row:SetScript("OnLeave",function(button)wm:SetPersonHover(button,false);button.accent:SetShown(button.selected);wm:HideOwnedTooltip(button)end)
        row:SetScript("OnHide",function(button)
          if button.pressedMember then button.pressedMember=false end
          if button.clickedMember then button.clickedMember=false end
          wm:SetPersonHover(button,false);button.accent:Hide();wm:HideOwnedTooltip(button)
        end)
      end
      row.member=member;row:SetSize(rowWidth(),rowHeight)
      local rowTop=(first+i-2)*rowHeight
      row:ClearAllPoints();row:SetPoint("TOPLEFT",self.child,"TOPLEFT",0,-rowTop)
      local selected=self.selectedMember==member.key and self.selectedGuild==member.guildKey
      local unread=badges and member.unread or nil
      if unread and not row.unread then row.unread=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")end
      row.selected=selected;row.selectedFill:SetShown(selected or (unread or 0)>0);row.accent:SetShown(selected)
      -- A held click belongs to this session's actual character. Never add
      -- GUIDs to the saved keys used by pins, favorites or visit snapshots.
      local identity=member.guildKey..":"..member.key..":"..(member.guid or "")
      wm:LayoutPersonRow(theme(),row,{identity=identity,label=row.name,displayName=member.name,person=member,selected=selected,separator=first+i-1<#list,
        unreadCount=unread,unread=unread and unread>0,favorite=self:IsMemberFavorite(member),pinned=self:IsMemberPinned(member),
        onFavorite=function()self:ToggleMemberFavorite(row.member)end,onPin=function()self:ToggleMemberPin(row.member)end})
      local color=Core.Components.WindowManager:PersonColor(member.name,member)
      wm:StylePersonName(row.name,color and color.r or .85,color and color.g or .85,color and color.b or .85,member.online)
      local detail=member.rank
      if profile().publicNotes and member.note~="" then detail=detail=="" and member.note or detail.." · "..member.note end
      row.rank:SetText(detail:gsub("|","||"));row.rank:SetTextColor(.58,.62,.68,member.online and 1 or .5)
      row.rank:Hide()
      row.note:SetText(member.note:gsub("|","||"));row.note:SetTextColor(.46,.51,.57,member.online and 1 or .5);row.note:Hide()
      row:SetShown(rowTop+rowHeight-offset>=minimum and offset+height-rowTop>=minimum)
      if row.personHovered then
        row.accent:Show()
        if not scrollOnly then wm:RefreshOwnedTooltip(row,row.ShowMemberTooltip)end
      end
    elseif row then row:Hide();row.member=nil end
  end
  if self.rosterFilters then self.rosterFilters:SetShown(not self.compact)end
  if #list==0 then
    local status=self.rosterStatus or (self.query and self.query~="" and L("No matching members."))
      or (self.rosterFilter=="favorites" and L("No favorites yet."))
      or (self.rosterFilter=="zone" and L("No members in your zone.")) or L("No members are online.")
    layoutGuidance(self.empty,status,self.empty:GetWidth(),size)
  end
  self.empty:SetShown(#list==0)
  Core.Components.WindowManager:UpdateListScrollIndicator(self.scroll,self.child,true)
  self.renderingRoster=nil
end
function G:SelectInput()
  if self.frame and (not self.CanSend or self:CanSend()) then Core:GetModule("UIManager"):SelectMessageInput(self.frame)end
end
-- Resolve content-driven geometry once at the end of the user action.
-- Layout callbacks can run repeatedly while resizing or animating.
function G:RoomContentChanged()
  local h=self.room
  local wm=Core.Components.WindowManager
  if h then
    h:LayoutHub()
    wm:RefreshRoomActions(h)
  end
  -- While mounted the pop-out constraints still feed links and the inspector.
  if not options.isolated then wm:WindowGeometryChanged(options.id) end
end
function G:SetRosterShown(show,restore)
  local h=self.room
  profile().rosterShown=not not show
  local cfg=self:RoomGeometry()
  local wm=Core.Components.WindowManager
  if show and not wm:UsesMainGeometry(h) then
    local _,minimum=wm:MinimumWindowSize(h or self)
    cfg.hubHeight=math.max(cfg.hubHeight or 400,minimum)
    if h and not h.minimized and not h.collapseAnimation and h.hub:GetHeight()<minimum then
      h.hub:SetHeight(minimum)
      h:SaveHubGeometry()
    end
  end
  if restore and h then
    h:SetMinimized(false)
    if self.infoMode and self.CloseGuildInfo then self:CloseGuildInfo();return end
  end
  self:RoomContentChanged()
end
function G:ToggleRoster()
  if not self.room or options.hasRoster and not options.hasRoster(G)then return end
  local restore=self.room.minimized or self.GuildInfoFullWidth and self:GuildInfoFullWidth()
  self:SetRosterShown(restore or self.compact or not profile().rosterShown,restore)
end
function G:OpenNativeRoom()
  if not FCF_OpenNewWindow then self:Report(L("Native chat window creation is unavailable."));return end
  -- Blizzard clears the selected slot and its filters inside FCF_OpenNewWindow.
  -- Check first, even when the client reports no reserved chat slots.
  if FCF_GetNextOpenChatWindowIndex then
    local slot=FCF_GetNextOpenChatWindowIndex()
    if slot and slot<=2 then
      self:Report(L("The next chat slot belongs to General or Combat Log. Restore that tab before opening %s.",L(options.nativeTitle)))
      return
    end
  end
  local frame=FCF_OpenNewWindow(options.nativeTitle,true)
  if not frame then self:Report(L("All native chat slots are in use. Close an unused chat tab and try again."));return end
  if frame==_G.ChatFrame1 or frame==_G.ChatFrame2 then
    self:Report(L("The client returned a reserved chat window. %s could not open.",L(options.nativeTitle)))
    return
  end
  return frame
end

function G:CreatePanel(window)
  self.rooms=self.rooms or {}
  local cached=self.rooms[options.id]
  if cached then for _,key in ipairs(ROOM_FIELDS)do self[key]=cached[key]end;self.roomFrame=window.chatFrame;return end
  local layout={container=self:EnsureRoom().hubContent}
  local panel=CreateFrame("Frame",nil,layout.container);self.panel=panel;self.rows={}
  local column=CreateFrame("Frame",nil,layout.container);self.column=column
  self.conversationLabel=layout.container:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  self.conversationLabel:SetJustifyH("LEFT");self.conversationLabel:SetWordWrap(false);self.conversationLabel:SetTextColor(.65,.69,.75)
  self.motdLabel=layout.container:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  self.motdLabel:SetJustifyH("LEFT");self.motdLabel:SetWordWrap(false);self.motdLabel:SetTextColor(.58,.63,.69)
  self.captionHelp=CreateFrame("Button",nil,layout.container)
  function self.captionHelp.ShowPresenceTooltip(owner)
    GameTooltip:SetOwner(owner,"ANCHOR_TOP");GameTooltip:AddLine(options.caption(G),1,1,1)
    local motd=options.subtitle(G)
    if motd~=""then GameTooltip:AddLine(motd:gsub("|","||"),.65,.7,.76,true)end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  self.captionHelp:SetScript("OnEnter",self.captionHelp.ShowPresenceTooltip)
  self.captionHelp:SetScript("OnLeave",function(owner)Core.Components.WindowManager:HideOwnedTooltip(owner)end)
  self.captionHelp:SetScript("OnClick",function()self:SelectInput()end)
  self.surface=self.room.hubBackground
  self.toggle=theme():IconButton(panel,"roster",L("Show / hide members"),function()
    self:ToggleRoster()
  end)
  local showAction=self.toggle.ShowActionTooltip
  function self.toggle.ShowActionTooltip(button)
    showAction(button)
    GameTooltip:AddLine(self:PresenceCountText(),.7,.75,.8)
    if self.autoCompact then GameTooltip:AddLine(L("Enlarge the window to expand the roster."),.7,.75,.8,true)end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  self.guildLabel=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  self.countLabel=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  local help=CreateFrame("Button",nil,self.panel)
  self.countHelp=help
  help:SetPoint("RIGHT",self.countLabel,"RIGHT")
  function help:ShowPresenceTooltip()
    GameTooltip:SetOwner(help,"ANCHOR_TOP");GameTooltip:AddLine(G:PresenceCountText(),1,1,1)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  help:SetScript("OnEnter",help.ShowPresenceTooltip)
  help:SetScript("OnLeave",function()Core.Components.WindowManager:HideOwnedTooltip(help)end)
  help:SetScript("OnHide",function()Core.Components.WindowManager:HideOwnedTooltip(help)end)
  local light=help:CreateTexture(nil,"ARTWORK")
  self.countLight=light
  light:SetTexture("Interface\\FriendsFrame\\StatusIcon-Online")
  light:SetSize(12,12);light:SetPoint("LEFT")

  if self.CreateGuildCaption then self:CreateGuildCaption()end
  self.search=CreateFrame("EditBox",nil,panel);self.search:SetAutoFocus(false);self.search:SetMaxLetters(64)
  self.search:SetFontObject("SunderChatDockFont");self.search:SetTextInsets(6,20,0,0)
  Core.Components.WindowManager:StyleInputFill(self.search)
  self.searchPlaceholder=self.search:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  self.searchPlaceholder:SetPoint("LEFT",6,0);self.searchPlaceholder:SetText(L("Find a member…"));self.searchPlaceholder:SetTextColor(.54,.58,.64)
  self.search:SetScript("OnTextChanged",function(box)self.query=box:GetText();self.searchPlaceholder:SetShown(self.query=="");self:FilterRoster()end)
  self.search:SetScript("OnEnterPressed",function(box)box:ClearFocus()end)
  self.search:SetScript("OnEscapePressed",function(box)box:SetText("");box:ClearFocus()end)
  self.search:SetScript("OnHide",function(box)box:ClearFocus()end)
  self.search:SetScript("OnEnter",function(box)
    GameTooltip:SetOwner(box,"ANCHOR_LEFT");GameTooltip:AddLine(L("Find a member"),1,1,1)
    GameTooltip:AddLine(L("Search member details. Escape clears the search."),.7,.75,.8,true);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  self.search:SetScript("OnLeave",function(box)Core.Components.WindowManager:HideOwnedTooltip(box)end)
  self.searchIcon=self.search:CreateTexture(nil,"ARTWORK");self.searchIcon:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\search.tga");self.searchIcon:SetSize(11,11);self.searchIcon:SetPoint("RIGHT",-5,0);self.searchIcon:SetVertexColor(.6,.65,.7)
  local scroll=CreateFrame("ScrollFrame",nil,panel);self.scroll=scroll;scroll:SetClipsChildren(true)
  local child=CreateFrame("Frame",nil,scroll);self.child=child;child:SetSize(1,1);scroll:SetScrollChild(child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel",function(_,delta)
    local maximum=math.max(0,#(self.filtered or {})*(self.rowHeight or 50)-scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0,math.min(maximum,scroll:GetVerticalScroll()-delta*(self.rowHeight or 50)*2)))
    self:RenderRoster(true)
  end)
  scroll:SetScript("OnVerticalScroll",function()self:RenderRoster(true)end)
  self.empty=scroll:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  self.empty:SetPoint("TOPLEFT",0,0);self.empty:SetJustifyH("LEFT");self.empty:SetJustifyV("TOP");self.empty:SetWordWrap(true);self.empty:SetTextColor(.55,.6,.66)
  panel:EnableMouse(true)
  function panel.ShowPresenceTooltip()
    GameTooltip:SetOwner(panel,"ANCHOR_LEFT");GameTooltip:AddLine(options.caption(G),1,1,1)
    GameTooltip:AddLine(self:PresenceCountText(),.7,.75,.8)
    local motd=options.subtitle(G)
    if motd~="" then GameTooltip:AddLine(motd:gsub("|","||"),.65,.68,.73,true)end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  panel:SetScript("OnEnter",panel.ShowPresenceTooltip)
  panel:SetScript("OnLeave",function()Core.Components.WindowManager:HideOwnedTooltip(panel)end)
  panel:SetScript("OnShow",function()self:ScheduleRoster(true)end)
  panel:SetScript("OnHide",function()
    -- The full-width directory still consumes the active roster scan.
    if self.GuildInfoFullWidth and self:GuildInfoFullWidth() then return end
    self.rosterGeneration=(self.rosterGeneration or 0)+1
  end)
  local cached={};for _,key in ipairs(ROOM_FIELDS)do cached[key]=self[key]end
  self.rooms[options.id]=cached;self.roomFrame=window.chatFrame
end
function G:ClearRoomLayout(window)
  local smf=window.slidingMessageFrame
  if self.LayoutGuildCaption and smf.SetGuildReadingCovered then smf:SetGuildReadingCovered(false,nil)end
  smf.sharedFullSurface=nil;smf.keepRoomMessages=nil;smf.roomLabelOwner=nil;smf.roomLabelRaid=nil
  if smf.roomGapUpdate and smf.gapBackground then smf.gapBackground:SetScript("OnUpdate",smf.roomGapUpdate)end
  smf.roomGapUpdate=nil
  if window.detachedLayout then window.detachedLayout.dock.keepRoomVisible=nil end
end
local function rosterSearchTop(pad,member)return pad+member+8 end
local function rosterSearchHeight(member)return member+10 end
local function rosterListTop(self,searchTop,member,showSearch)
  if not showSearch then return searchTop end
  return searchTop+rosterSearchHeight(member)+(self.LayoutRosterFilters and 3 or 6)
end

-- The descriptor can be queried before the native receiver or editor exists.
-- Reserve the same controls as the visible layout, independent of saved width.
function G:RosterContentHeight()
  local wm,p=Core.Components.WindowManager,Core.db.profile
  local member,pad=wm:MemberListSize(),wm:BodyPadding()
  local header=wm:HeaderHeight()+(self.GuildNavigationHeight and self:GuildNavigationHeight() or 0)
  -- Keep a matched Party window stable when conversion reveals Raid search.
  local list=rosterListTop(self,rosterSearchTop(pad,member),member,true)
  if self.RosterFilterHeight then list=list+self:RosterFilterHeight()+4 end
  list=list+wm:PersonRowHeight()+wm:PeopleListBottomInset()
  local message=tonumber(p.messageFontSize) or 13
  local caption=self.GuildCaptionLimit and self:GuildCaptionLimit(message,pad)
    or pad+wm:WindowTitleSize()+3+3+message+3
  -- Match the direction of the live editor extent. A custom placement
  -- beyond the slider's ten-unit gap must never force a screen-sized room.
  local anchor=p.editBoxAnchor or {}
  local gap=(tonumber(anchor.yOfs) or 0)*(anchor.position=="ABOVE" and 1 or -1)
  local editor=(tonumber(p.editBoxFontSize) or 13)*(1+2*(tonumber(p.editBoxVerticalPadding) or .45))
    +math.max(0,math.min(10,gap))
  -- Leave a wrapped message below the longest caption and above a single-line draft.
  local line=math.ceil(message*1.24)
  local lines=wm:MinimumTextWidth(message)>wm.PEOPLE_TRANSCRIPT_RESERVE and 3 or 2
  local text=lines*line+2*line*(tonumber(p.messageLinePadding) or .25)+(lines-1)*(tonumber(p.messageLeading) or 0)
  return header+math.max(list,math.ceil(caption+editor+2*pad+text))
end

local function layoutRosterPanel(self,h,width,height,header,pad)
  -- Preserve search, filter geometry and scroll while the directory owns the body.
  if self.GuildInfoFullWidth and self:GuildInfoFullWidth() then
    self.panel:Hide()
    return 0
  end
  local hasRoster=not options.hasRoster or options.hasRoster(G)
  local wm=Core.Components.WindowManager
  local size=wm:MemberListSize()
  local panelWidth=hasRoster and (self.compact and 26 or Core.Components.WindowManager:PeopleSidebarWidth(width,h)) or 0
  self.panel:ClearAllPoints();self.panel:SetPoint("TOPLEFT",h.hubContent,"TOPLEFT",0,-header);self.panel:SetPoint("BOTTOMLEFT",h.hubContent,"BOTTOMLEFT");self.panel:SetWidth(math.max(1,panelWidth));self.panel:SetShown(hasRoster)
  self.toggle:ClearAllPoints();self.toggle:SetPoint("TOPLEFT",2,-pad);self.toggle:SetSize(20,20);self.toggle:SetShown(self.compact)
  self.guildLabel:ClearAllPoints();self.guildLabel:SetPoint("TOPLEFT",pad,-pad)
  self.countLabel:ClearAllPoints();self.countLabel:SetPoint("TOPRIGHT",-pad,-pad)
  for _,label in ipairs({self.guildLabel,self.countLabel})do
    label:SetHeight(size+4);label:SetWordWrap(false);label:SetJustifyH("LEFT");wm:ApplyMemberFont(label,size)
  end
  self.countLabel:SetJustifyH("RIGHT");self.guildLabel:SetTextColor(.58,.62,.68);self.countLabel:SetTextColor(theme():InterfaceAccent())
  local searchTop=rosterSearchTop(pad,size)
  local showSearch=not options.showSearch or options.showSearch(G)
  self.search:SetShown(showSearch)
  if not showSearch then
    self.search:ClearFocus()
    if self.query and self.query~=""then self.query="";self.search:SetText("")end
  end
  local listTop=rosterListTop(self,searchTop,size,showSearch)
  if showSearch then
    self.search:ClearAllPoints();self.search:SetPoint("TOPLEFT",pad,-searchTop);self.search:SetPoint("TOPRIGHT",-pad,-searchTop);self.search:SetHeight(rosterSearchHeight(size))
    local hint,hintWidth=self.searchPlaceholder,math.max(1,panelWidth-pad*2-26)
    wm:ApplyMemberFont(hint,size);wm:ApplyMemberFont(self.search,size)
    hint:SetWidth(hintWidth);hint:SetWordWrap(false);hint:SetJustifyH("LEFT")
    hint:SetText(L("Find a member…"))
    if Core.Components.WindowManager:TextWidth(hint,hint:GetText(),size)>hintWidth then hint:SetText(L("Find")) end
  end
  if self.LayoutRosterFilters then listTop=self:LayoutRosterFilters(listTop,panelWidth)end
  local bottom=Core.Components.WindowManager:PeopleListBottomInset()
  self.scroll:ClearAllPoints();self.scroll:SetPoint("TOPLEFT",pad,-listTop);self.scroll:SetPoint("BOTTOMRIGHT",0,bottom)
  wm:ApplyMemberFont(self.empty,size)
  self.empty:SetSize(math.max(1,panelWidth-pad-Core.Components.WindowManager:ScrollRightInset(pad)),math.max(1,height-header-listTop-bottom))
  return panelWidth
end

function G:LayoutWindow(window)
  if not self:IsRoom(window.chatFrame)then
    if self.frame==window.chatFrame then self:ClearRoomLayout(window)end
    return false
  end
  if InCombatLockdown() and window.chatFrame:IsProtected()then self.pendingLayout=true;return true end
  if self.layingOut then return true end
  if window.chatFrame.isDocked then FCF_UnDockFrame(window.chatFrame)end
  local h=self:EnsureRoom()
  if h.minimized or h.collapseAnimation then return true end
  self.layingOut=true
  if not self.panel or self.roomFrame~=window.chatFrame then self:CreatePanel(window)end
  local width,height=self:RoomLayoutSize()
  local pad=theme():BodyPadding()
  local header=h:HeaderHeight()
  if self.LayoutGuildNavigation then header=header+self:LayoutGuildNavigation(width,header) end
  self.autoCompact=height<Core.Components.WindowManager:RosterExpandedHeight(h)
  self.compact=self.autoCompact or not profile().rosterShown
  local panelWidth=layoutRosterPanel(self,h,width,height,header,pad)
  local showCaption=not options.showCaption or options.showCaption(G)
  local drawerWidth,replaceChat=0,false
  if self.LayoutGuildInfo then drawerWidth,replaceChat=self:LayoutGuildInfo(panelWidth,header,height)end
  local revealing=self.LayoutGuildInfo and (not self.column:IsShown() or h.restoringGuildChat)
  self.column:SetShown(not replaceChat)
  local input=Core:GetModule("UIManager"):GetLayoutEditBox(window)
  if self.CanSend and not self:CanSend()then input=nil end
  local anchor=Core.db.profile.editBoxAnchor
  local extent=input and math.max(0,input:GetHeight()+(anchor.position=="ABOVE" and anchor.yOfs or -anchor.yOfs))or 0
  local captionHeight
  if self.LayoutGuildCaption then
    local caption=options.caption(G)
    captionHeight=self:LayoutGuildCaption(window.slidingMessageFrame,replaceChat,panelWidth,header,
      width-panelWidth-drawerWidth,pad,caption~="" and caption or options.title(G),fitCaption)
  else
    local motd=options.subtitle(G)
    local wm=Core.Components.WindowManager
    local titleSize=wm:WindowTitleSize()
    local subtitle=self.motdLabel
    local size=wm:ApplyMessageFont(subtitle)
    subtitle:SetJustifyH("LEFT")
    local lines=1
    local guidance=options.id=="party" and not self.grouped
    if guidance then
      subtitle.roomCaption=nil
      lines=layoutGuidance(subtitle,motd,width-panelWidth-pad*2,size)
    end
    local subtitleHeight=(size+3)*lines
    subtitle:SetHeight(subtitleHeight)
    -- The transcript viewport supplies the gap below the last caption line.
    local titleHeight,subtitleGap=titleSize+3,3
    local subtitleTop=header+pad+titleHeight+subtitleGap
    captionHeight=showCaption and (pad+titleHeight+(motd~="" and subtitleGap+subtitleHeight or 0)) or 0
    self.conversationLabel:ClearAllPoints();self.conversationLabel:SetPoint("TOPLEFT",h.hubContent,"TOPLEFT",panelWidth+pad,-header-pad)
    self.conversationLabel:SetPoint("TOPRIGHT",h.hubContent,"TOPRIGHT",-pad,-header-pad);self.conversationLabel:SetHeight(titleHeight)
    wm:ApplyWindowTitle(self.conversationLabel)
    self.conversationLabel:SetJustifyH("LEFT")
    self.conversationLabel:SetTextColor(.78,.82,.88)
    self.motdLabel:ClearAllPoints();self.motdLabel:SetPoint("TOPLEFT",self.conversationLabel,"BOTTOMLEFT",0,-subtitleGap);self.motdLabel:SetPoint("TOPRIGHT",h.hubContent,"TOPRIGHT",-pad,-subtitleTop)
    self.captionHelp:ClearAllPoints();self.captionHelp:SetPoint("TOPLEFT",h.hubContent,"TOPLEFT",panelWidth,-header);self.captionHelp:SetSize(math.max(1,width-panelWidth),captionHeight)
    self.conversationLabel:SetShown(showCaption);subtitle:SetShown(showCaption and motd~="");self.captionHelp:SetShown(showCaption)
    local available=width-panelWidth-pad*2
    local caption=options.caption(G)
    fitCaption(self.conversationLabel,caption~="" and caption or options.title(G),available,titleSize)
    if not guidance then fitCaption(subtitle,motd,available,size) end
  end
  local top=math.max(0,header-Constants.DOCK_HEIGHT)+captionHeight+(anchor.position=="ABOVE" and extent or 0)
  self.column:ClearAllPoints();self.column:SetPoint("TOPLEFT",h.hubContent,"TOPLEFT",panelWidth,-top)
  self.column:SetPoint("BOTTOMRIGHT",h.hubContent,"BOTTOMRIGHT",-drawerWidth,anchor.position=="BELOW" and extent or 0)
  window.tab:SetParent(h.parking)
  if input then input:SetSunderParent(self.column,true,Constants.DOCK_HEIGHT)end
  local smf=window.slidingMessageFrame
  if smf then smf.sharedFullSurface=true;smf.keepRoomMessages=true end
  if window.readOnlyTranscript then
    local transcript=window.readOnlyTranscript
    transcript:SetParent(self.column)
    transcript:ClearAllPoints()
    transcript:SetPoint("TOPLEFT",self.column,"TOPLEFT",0,-Constants.DOCK_HEIGHT)
    transcript:SetPoint("BOTTOMRIGHT",self.column,"BOTTOMRIGHT")
  else
    smf:SetLayout(self.column,math.max(1,width-panelWidth-drawerWidth),math.max(1,height-top-extent*(anchor.position=="BELOW" and 1 or 0)),input or false,nil)
    -- Native slots may have rendered retained history before room registration.
    -- Converting a group also changes which channel labels are redundant.
    if smf.roomLabelOwner~=self or smf.roomLabelRaid~=self.raid then
      smf.roomLabelOwner,smf.roomLabelRaid=self,self.raid
      smf:RefreshLayout(true)
    end
    smf:UpdateAlwaysVisible()
    if smf.gapBackground then
      smf:UpdateGapBackground()
      if not smf.roomGapUpdate then smf.roomGapUpdate=smf.gapBackground:GetScript("OnUpdate")end
      smf.gapBackground:SetScript("OnUpdate",nil)
    end
  end
  -- An undock restores geometry while still hidden, then lays out again on show.
  if h.hub:IsVisible() then h.restoringGuildChat=nil end
  -- A resize can reveal the transcript beside a member card. The end of
  -- an animated restore also reaches this point after the body is visible.
  if revealing and (self.unread or 0)>0 and self:IsRoomConversationVisible() then
    self:AcknowledgeMessages()
  end
  if window.detachedLayout then window.detachedLayout.container:Hide()end
  h:ApplyHubAppearance()
  if not Core.Components.WindowManager:UsesMainGeometry(h) then h.hubBackground:Show()end
  self.layingOut=nil;self:RenderRoster()
  if self.rosterDirty or not self.members then self:ScheduleRoster(true)end
  return true
end
-- A repaired receiver can already contain a new arrival. Refill behind it
-- only when none of the previous slice survives. Unknown lines fail closed.
local function missingRecall(frame,saved,firstNew)
  local count=frame:GetNumMessages()
  if count==0 then return true end
  if count>=200 then return false end
  if firstNew==1 then return true end
  local old={}
  for _,line in ipairs(saved.lines)do
    local key=text(line[1])
    old[key]=math.max(old[key] or 0,tonumber(line.receivedAt) or math.huge)
  end
  for i=1,firstNew and firstNew-1 or count do
    local value,_,_,_,kind=frame:GetMessageInfo(i)
    value=text(value)
    if not notice(value) then
      if value=="" or not accessible(kind) or not acceptType(kind) then return false end
      if old[value] then
        -- A genuinely new arrival may repeat the very same words.
        local receipt=Utils.frameReceipt(frame,i,count,value)
        if not receipt or receipt<=old[value] then return false end
      end
    end
  end
  return true
end
local function refreshReceiver(frame,onlyEmpty)
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  local renderer=window and window.slidingMessageFrame
  if not renderer or not renderer.ReloadMessagesFromChatFrame then return end
  if onlyEmpty then
    local state=renderer.state
    if not state or not state.messages or #state.messages>0 or #state.incomingMessages>0
      or #state.incomingScrollbackMessages>0 or frame:GetNumMessages()==0 then return end
  end
  renderer:ReloadMessagesFromChatFrame()
end
local function historyLine(self,frame,i,count)
  local value,r,g,b,typeID,_,lineID,event,payload=frame:GetMessageInfo(i)
  value=text(value)
  if value=="" or notice(value) or not accessible(typeID) or type(typeID)~="number"
    or not acceptType(typeID) or #value>512*1024 then return end
  local tp=Core:GetModule("TextProcessing",true)
  lineID=Utils.chatLineID(lineID,event,payload)
  local line={value,number(r,1),number(g,1),number(b,1),typeID=typeID,own=tp and tp.IsOwnChatLine and tp:IsOwnChatLine(value,typeID,lineID) or false}
  line.receivedAt=Utils.frameReceipt(frame,i,count,value)
  if tp and tp.SenderDetails then line.sender,line.classFile=tp:SenderDetails(value) end
  local person=Utils.framePerson(frame,i,count,value)
  if person then line.sender=person.sender or line.sender;line.classFile=person.classFile or line.classFile end
  if self.TrackActivitySender then self:TrackActivitySender(line,person,event,payload) end
  return line
end
local function trimHistory(lines)
  local bytes=0
  for i=#lines,1,-1 do
    bytes=bytes+#lines[i][1]
    if #lines-i+1>200 or bytes>512*1024 then
      for j=i,1,-1 do table.remove(lines,j) end
      break
    end
  end
end
-- Keep the actual native arrivals until the coalesced save. A loading
-- screen can clear them before the next tick, even on the very first post.
local function pendingArrivals(self,frame)
  local pending=self.historyArrivals
  if pending and pending.frame==frame and pending.key==self.currentGuild and pending.generation==self.historyGeneration then
    return pending
  end
end
local function queueArrival(self,frame)
  if not options.captureArrivals or self.historyShutdown or not profile().remember or not self.currentGuild
    or self.currentGuild~=options.scope(G) or not self:CanContinueHistory(frame) then return end
  local count=frame:GetNumMessages()
  local line=count>0 and historyLine(self,frame,count,count)
  if not line then return end
  local pending=pendingArrivals(self,frame)
  if not pending then
    pending={frame=frame,key=self.currentGuild,generation=self.historyGeneration,bytes=0}
    self.historyArrivals=pending
  end
  pending[#pending+1]=line
  pending.bytes=pending.bytes+#line[1]
  while #pending>200 or pending.bytes>512*1024 do
    pending.bytes=pending.bytes-#table.remove(pending,1)[1]
  end
end
local function arrivalBoundary(frame,pending)
  if not pending then return end
  -- Only rows following a verified AddMessage are fresh. They can repeat
  -- the exact body and timestamp of a line in the previous replay chunk.
  local lost,count=#pending,frame:GetNumMessages()
  local firstNew=count+1
  for i=count,math.max(1,count-199),-1 do
    local value,_,_,_,kind=frame:GetMessageInfo(i)
    value=text(value)
    if accessible(kind) and acceptType(kind) and not notice(value) then
      if value~=pending[lost][1] or Utils.frameReceipt(frame,i,count,value)~=pending[lost].receivedAt then break end
      firstNew=i
      lost=lost-1
      if lost==0 then break end
    end
  end
  return firstNew,lost
end
local function saveArrivals(self,pending,lost)
  if not pending or lost==0 then return end
  local saved=Core.db.char[options.historyKey]
  if not saved or saved.key~=pending.key then
    saved={key=pending.key,lines={}}
    Core.db.char[options.historyKey]=saved
  end
  for i=1,lost do saved.lines[#saved.lines+1]=pending[i] end
  trimHistory(saved.lines)
  for i=lost,1,-1 do pending.bytes=pending.bytes-#table.remove(pending,i)[1] end
  if #pending==0 then self.historyArrivals=nil end
end
local function recoverArrivals(self,frame)
  local pending=pendingArrivals(self,frame)
  local firstNew,lost=arrivalBoundary(frame,pending)
  -- Backfill only the lost prefix behind any surviving new messages.
  saveArrivals(self,pending,lost)
  return firstNew
end
function G:SaveHistory(allowPartial)
  if self.historyShutdown or not Core.db or not Core.db.profile or not Core.db.char then return end
  local settings=profile()
  if not settings or not self.currentGuild then return end
  if self.restoringHistory and not allowPartial or not settings.remember or not self.frame or self.currentGuild~=options.scope(G) then return end
  local frame=self.frame;local lines={};local bytes=0
  if not frame.GetNumMessages or not frame.GetMessageInfo then return end
  local count=frame:GetNumMessages()
  if count>0 and self.CanContinueHistory and not self:CanContinueHistory(frame) then
    -- Never read from a reassigned or unverified slot. At close or logout
    -- only the lines verified before the subscription changed are eligible.
    if allowPartial and self.configuredFrame==frame then
      local pending=pendingArrivals(self,frame)
      if pending then saveArrivals(self,pending,#pending) end
    end
    return
  end
  local firstNew=recoverArrivals(self,frame)
  -- An empty native slot during startup/reconfiguration is not a history reset.
  -- Intentional new-session/reset paths retire the store explicitly.
  local previous=Core.db.char[options.historyKey]
  local repairing=(firstNew or self.receiverRepairScheduled or self.pendingReceiverRepair or self.historyWaitingForGuild)
    and previous and previous.key==self.currentGuild
    and #(previous.lines or {})>0 and missingRecall(frame,previous,firstNew)
  if repairing and not allowPartial then
    -- A live arrival can precede the native world/settings event.
    self:ScheduleReceiverRepair()
    return
  end
  for i=count,math.max(1,count-199),-1 do
    local line=historyLine(self,frame,i,count)
    if line then
      if bytes+#line[1]>512*1024 then break end
      bytes=bytes+#line[1]
      table.insert(lines,1,line)
    end
  end
  -- A slot containing only the login notice, filtered types or inaccessible
  -- payloads is just as empty as one with a raw message count of zero.
  if #lines==0 and previous and previous.key==self.currentGuild and #(previous.lines or {})>0 then return end
  if allowPartial and (self.restoringHistory or repairing) then
    if previous and previous.key==self.currentGuild then
      local merged={}
      for _,line in ipairs(previous.lines or {})do if not notice(text(line[1]))then merged[#merged+1]=line end end
      -- A verified boundary after a notice is just as fresh as row one.
      -- Only a surviving replay chunk needs overlap detection.
      if repairing and firstNew then
        for _,line in ipairs(lines)do merged[#merged+1]=line end
      else Utils.appendHistoryTail(merged,lines) end
      lines=merged
      trimHistory(lines)
    end
  end
  Core.db.char[options.historyKey]={key=self.currentGuild,lines=lines}
  self.historyArrivals=nil
  -- A different sender can push a displayed excerpt out of bounded recall.
  -- Guild coalesces notifications and skips them when no card is visible.
  if self.MemberActivityChanged then self:MemberActivityChanged() end
end
local function scheduleSave(self)
  if self.historyScheduled then return end
  self.historyScheduled=true
  C_Timer.After(.2,function()self.historyScheduled=nil;self:SaveHistory()end)
end
function G:OnNativeMessage(frame)
  if not self:IsRoom(frame) then return end
  queueArrival(self,frame)
  if self.restoringHistory then self.restoringHistory.dirty=true;return end
  scheduleSave(self)
end
-- A disabled profile or a temporary identity gap can interrupt a chunk.
-- Keep the exact cursor and partial-save guard until that same room returns.
function G:ResumeRoomHistory()
  local replay=self.restoringHistory
  if not replay or not replay.resume then return end
  local resume=replay.resume
  replay.resume=nil
  resume()
end
function G:RestoreHistory(recheck)
  if not profile().remember or not self.frame or not self.currentGuild then return end
  if self.restoringHistory then
    if self.restoringHistory.frame==self.frame then return self:ResumeRoomHistory() end
    self.restoringHistory=nil
  end
  local firstNew=recheck and self.currentGuild==options.scope(G) and recoverArrivals(self,self.frame)
  local saved=Core.db.char[options.historyKey]
  if self.restoredFrame==self.frame then
    -- Native chat can empty the same receiver across a loading screen. Only
    -- retry after the adapter has verified the slot and its live owner.
    if not recheck or self.currentGuild~=options.scope(G) then return end
    if not saved or saved.key~=self.currentGuild or #(saved.lines or {})==0 or not missingRecall(self.frame,saved,firstNew) then
      -- A presentation reset can leave all native messages intact.
      refreshReceiver(self.frame,true)
      return
    end
    refreshReceiver(self.frame)
  end
  self.restoredFrame=self.frame
  if not saved or saved.key~=self.currentGuild or not saved.lines or not self.frame.BackFillMessage then return end
  local retained={};for _,line in ipairs(saved.lines)do if not notice(text(line[1]))then retained[#retained+1]=line end end
  saved.lines=retained
  local frame,index,replay=self.frame,#saved.lines,{frame=self.frame}
  replay.dirty=recheck and frame:GetNumMessages()>0
  self.restoringHistory=replay
  local generation=self.historyGeneration or 0
  local function chunk()
    if self.restoringHistory~=replay then return end
    if generation~=(self.historyGeneration or 0) or self.frame~=frame or self.currentGuild~=saved.key then
      self.restoringHistory=nil
      return
    end
    if not profile().enabled or not profile().remember or self.currentGuild~=options.scope(G)
      or replay.count and self.CanContinueHistory and not self:CanContinueHistory(frame) then
      replay.resume=chunk
      return
    end
    if replay.count then
      local pending=pendingArrivals(self,frame)
      local boundary,lost=arrivalBoundary(frame,pending)
      if (boundary or frame:GetNumMessages()<replay.count or text(frame:GetMessageInfo(1))~=saved.lines[index+1][1])
        and missingRecall(frame,saved,boundary) then
        saveArrivals(self,pending,lost)
        refreshReceiver(frame)
        index=#saved.lines
      end
    end
    local last=math.max(1,index-11)
    for i=index,last,-1 do
      local person=Utils.restoreChatLine(frame,saved.lines[i])
      if self.BindRestoredActivity then self:BindRestoredActivity(saved.lines[i],person) end
    end
    index=last-1
    if index>0 then
      replay.count=frame:GetNumMessages()
      C_Timer.After(0,chunk)
    else
      self.restoringHistory=nil
      if replay.dirty then scheduleSave(self) end
    end
  end
  if index>0 then chunk()else self.restoringHistory=nil end
end
local function openSlot(frame)
  if frame:IsShown() or frame.isDocked then return true end
  -- Sunder parks the native frame behind its replacement renderer.
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  local renderer=window and window.slidingMessageFrame
  return renderer and renderer:IsVisible()
end
function G:SavedFrame(candidates)
  local info=FCF_GetChatWindowInfo or GetChatWindowInfo
  if not info then return end
  local id=tonumber(state().frameID)
  local function namedFrame(slot)
    local frame=_G["ChatFrame"..slot]
    if not frame or self.closedSlots and self.closedSlots[frame]then return end
    local ok,name=pcall(info,slot)
    local title=ok and text(name) or ""
    if title~="" and title~=options.nativeTitle then return end
    -- A late cache refresh can identify a slot already present at login.
    -- Do not leave recovery armed for windows a player creates later.
    if candidates and (slot==id or openSlot(frame)) then candidates[frame]=true end
    if title==options.nativeTitle and (not options.canReuseSavedFrame or options.canReuseSavedFrame(frame)) then
      return frame
    end
  end
  if id and id>=3 and id<=(NUM_CHAT_WINDOWS or 10)then
    local frame=namedFrame(id)
    if frame then return frame end
  end
  -- Native chat-cache survives character renames/profile loss. Recover only a
  -- unique, open, dedicated room slot; initialized/closed/unrelated slots stay alone.
  if not GetChatWindowMessages then return end
  local candidate
  for slot=3,(NUM_CHAT_WINDOWS or 10)do
    local frame=namedFrame(slot)
    if frame and openSlot(frame) then
      local groups={pcall(GetChatWindowMessages,slot)}
      local dedicated=groups[1] and #groups>1
      for i=2,#groups do if not options.nativeGroups[groups[i]]then dedicated=false end end
      if dedicated then
        if candidate then return end -- Ambiguous: do not take over either window.
        candidate=frame
      end
    end
  end
  if candidate then return candidate,true end
end
function G:RestoreWindow(requestedOpen,frame,recovered)
  if not profile().enabled then return end
  if self.room and self.room.inMain then return end
  local wasOpen,wasMinimized,wasTabbed=state().open,state().minimized,state().tabMinimized
  if not frame then frame,recovered=self:SavedFrame() end
  if requestedOpen~=nil then wasOpen=requestedOpen elseif recovered then wasOpen=true end
  if not frame then return end
  if InCombatLockdown() and frame:IsProtected() then self.pendingRestore=true;return end
  if not self:ConfigureFrame(frame,false)then return end
  frame:SetShown(not not wasOpen)
  local h=self:EnsureRoom();h.hub:SetShown(not not wasOpen)
  if requestedOpen==true then h:SetMinimized(not not wasMinimized,true)
  elseif requestedOpen==nil and wasMinimized then h:SetMinimized(true,true)end
  if wasOpen and wasTabbed then Core.Components.WindowManager:SetTabMinimized(h,true)end
end

end
