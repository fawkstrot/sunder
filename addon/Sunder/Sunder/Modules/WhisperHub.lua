local Core, Constants = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local WM = Core.Components.WindowManager
local L = Core.Translate or string.format
local EMPTY_CONVERSATION = L("No conversation selected.\n\nSelect a conversation to view its messages.")

-- Rooms and notification stacks honor the same chat or room-specific override.
function W:HubSurfaceOptions()
  local cfg=self:Settings();local unified=self:UsesChatAppearance()
  -- Practice can overlap a live room on smaller screens.
  local opaque=self.isolatedRoom
  return {
    color=not unified and cfg.hubBackgroundColor or nil,
    opacity=opaque and 1 or not unified and cfg.hubBackgroundOpacity or nil,
    headerColor=not unified and cfg.hubBackgroundColor or nil,
    headerOpacity=opaque and 1 or not unified and cfg.hubHeaderOpacity or nil,
    borderOpacity=not unified and cfg.hubBorderOpacity or nil,
    fade=not opaque and (unified or cfg.hubUseChatFade),
  }
end

-- Room structure stays legible even where the shared chat edge fade reaches zero.
-- These are passive textures: native links, scrolling and editor ownership stay intact.
function W:ApplyRoomStructure(sidebarWidth,toolbarHeight)
  if not self.hub then return end
  local listTop=self:HeaderHeight()+(toolbarHeight or (self.PeopleFilterHeight and self:PeopleFilterHeight() or 0))
  if self.inMain then
    -- General owns the backing, header and size. Keep the live people
    -- divider aligned with the same filter row as the floating presenter.
    local ui=Core:GetModule("UIManager")
    self.hubOverlay:Hide()
    self.roomResize:Hide()
    self.inMainSidebar=sidebarWidth
    self.inMainListTop=listTop
    WM:ApplyNativeSurface(ui.container,ui.dock)
    WM:LayoutPeopleDivider(self,sidebarWidth,listTop)
    return
  end
  if self.dockTransition then return end
  if not self.minimized and not self.collapseAnimation then
    local width,height=Core.Components.WindowManager:ClampWindowSize(self.hub:GetWidth(),self.hub:GetHeight(),self)
    if width~=self.hub:GetWidth() or height~=self.hub:GetHeight() then self.hub:SetSize(width,height) end
  end
  local options=W.HubSurfaceOptions(self)
  options.sidebarWidth,options.listTop=sidebarWidth,listTop
  options.bodyVisible=not not (not self.minimized or self.collapseAnimation or self.transitionBody)
  self.roomStructure=WM:ApplySurface(self.hub,options)
  self.whisperSurface=self.roomStructure.bodyFrame
  Core.Components.WindowManager:LayoutPeopleDivider(self,sidebarWidth,listTop)
  if self.roomResize then self.roomResize:SetShown(not self.minimized and not self.collapseAnimation and not Core.sunderMoverUnlocked)end
end

function W:UpdatePeopleScrollIndicator(scroll,child)
  if not scroll.afterRailScroll then
    scroll.afterRailScroll=function()self:RefreshConversationNavigation(scroll==self.previewTabScroll)end
  end
  Core.Components.WindowManager:UpdateListScrollIndicator(scroll,child,not self.minimized or self.collapseAnimation)
end

-- Both samples and live tabs leave the resting fill to the row selection.
function W:CreateConversationTab(parent, action)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(self:TabWidth(), self:ConversationTabHeight())
  b:SetNormalFontObject("SunderChatDockFont")
  b:SetText(" ")
  b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.06)
  b:SetScript("OnClick", action)
  return b
end

-- Shared room chrome: Guild and Whispers use the same header primitives.
Core.Components.CreateRoomChrome=function(self,hub)
  local bg = hub:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0.035, 0.04, 0.05, 0.96)
  self.hubBackground = bg
  local chrome = CreateFrame("Frame", nil, hub)
  chrome:SetPoint("TOPLEFT"); chrome:SetPoint("TOPRIGHT"); chrome:SetHeight(self:HeaderHeight())
  chrome:SetFrameLevel(hub:GetFrameLevel() + 3)
  local headerFill = chrome:CreateTexture(nil, "BACKGROUND")
  headerFill:SetAllPoints(); headerFill:SetColorTexture(0.025, 0.03, 0.04, 0.96)
  local title = chrome:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
  title:SetPoint("LEFT", chrome, "LEFT", 64, 0); title:SetText(self:WorkspaceName())
  title:SetPoint("RIGHT", chrome, "RIGHT", -272, 0); title:SetJustifyH("LEFT")
  Core.Components.WindowManager:CenterHeaderLabel(title)
  title:SetWordWrap(false)
  local mark = chrome:CreateTexture(nil, "ARTWORK")
  local iconSize = self:ToolbarIconSize()
  mark:SetSize(iconSize, iconSize); mark:SetPoint("LEFT", chrome, "LEFT", 34, 0)
  Core.Components.WindowManager:ApplyRoomIcon(mark,self)
  mark:SetVertexColor(0.84, 0.66, 0.38)
  self.hubChrome, self.hubMark = chrome, mark
  local rule = chrome:CreateTexture(nil, "BORDER")
  rule:SetPoint("TOPLEFT", 0, -self:HeaderHeight() + 1); rule:SetPoint("TOPRIGHT", 0, -self:HeaderHeight() + 1); rule:SetHeight(1)
  rule:SetColorTexture(0.84, 0.66, 0.38, 0.35)
  self.hubHeaderFill, self.hubRule = headerFill, rule
  self.hubTitle = title
  Core.Components.WindowManager:BindDrag(chrome,function()self:BeginHubMove(true)end,function()self:StopHubMove(true)end)
  self:CreateWindowControls(chrome)
end

function W:EnsureHub()
  if self.hub then return end
  W:EnsureWorkspaces()
  local cfg = self:HubSettings()
  local hub = CreateFrame("Frame", "SunderMessagesFrame_"..self.hostId, UIParent)
  self.hub, self.hubTabs, self.hubOrder = hub, {}, {}
  hub.sunderWindowHost=self
  hub:SetSize(Core.Components.WindowManager:ClampWindowSize(cfg.hubWidth,cfg.hubHeight,self))
  hub:SetPoint(cfg.hubPoint, UIParent, cfg.hubPoint, cfg.hubX, cfg.hubY)
  hub:SetFrameStrata("MEDIUM")
  hub:SetToplevel(true)
  hub:SetClampedToScreen(true)
  hub:SetMovable(true)
  hub:EnableMouse(true)
  Core.Components.CreateRoomChrome(self,hub)
  local chrome=self.hubChrome
  local actions = {
    {"Close", "close", "Close this window", function () self:CloseMessages() end},
    {"Settings", "settings", "Whispers settings", function () Core:GetModule("Config"):OpenSettings("whispers") end},
    {"Windows", "window-menu", "Windows and conversation destinations", function (owner) self:WorkspaceMenu(owner, not self.previewActive and self.selected or nil) end},
    {"Detach", "detach", "Detach selected conversation", function () if self.previewActive then self:PreviewAction("Detach") elseif self.selected then W:Place(self.selected, "detached", true) end end},
    {"Favorite", "favorite", "Favorite / unfavorite this person", function () if self.previewActive then self:PreviewAction("Favorite") else W:ToggleFavorite(self.selected) end end},
    {"Pin", "pin", "Keep this conversation visible", function ()
      if self.previewActive then self:PreviewAction("Pin"); return end
      local r = self.selected and W.records[self.selected]
      if r then W:ToggleConversationPin(self.selected) end
    end},
    {"Search", "search", "Search messages", function ()
      if self.previewActive then return end
      local search=Core:GetModule("ChatCopy")
      local frame=self.selected
      if frame and frame.inUse and W.records and W.records[frame] then search:ShowSearch(frame)
      else search:ShowAllSearch(_G.ChatFrame1) end
    end},
    {"Reply", "reply", "Reply to this person", function () if not self.previewActive and self.selected then W:SelectConversation(self.selected, true) end end},
  }
  self.hubActionButtons = {}
  self.maximized=not not cfg.maximized
  for _, info in ipairs(actions) do
    local wm=Core.Components.WindowManager
    local b = wm.windowActions[info[1]] and wm:CreateWindowAction(chrome,info[1],self,info[4],function(button)self:StyleWindowIcon(button)end) or self:IconButton(chrome, info[2], info[3], info[4])
    self.hubActionButtons[info[1]] = b
    if info[1] == "Pin" then self.pinButton = b end
  end
  local wm=Core.Components.WindowManager
  wm:CreateCollapseActions(chrome,self,function(edge)wm:CollapseToward(self,edge)end,function(b)self:StyleWindowIcon(b)end)
  self.hubActionButtons.Maximize=wm:CreateWindowAction(chrome,"Maximize",self,function()wm:ToggleMaximized(self)end,function(b)self:StyleWindowIcon(b)end)
  self.minimizeButton=self.hubActionButtons.CollapseTop -- compatibility alias; no duplicate hidden control
  local scroll = CreateFrame("ScrollFrame", nil, hub)
  self.tabScroll = scroll
  scroll:SetFrameLevel(chrome:GetFrameLevel() + 1)
  scroll:SetHeight(self:ConversationTabHeight())
  scroll:SetPoint("TOPLEFT", hub, "TOPLEFT", 0, -self:HeaderHeight())
  scroll:SetPoint("TOPRIGHT", hub, "TOPRIGHT", 0, -self:HeaderHeight())
  scroll:EnableMouseWheel(true)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(1, self:ConversationTabHeight())
  scroll:SetScrollChild(child)
  self.tabChild = child
  self:CreateConversationNavigation(scroll, child, false)
  scroll:SetScript("OnMouseWheel", function (_, delta)
    wm:AcknowledgeChatOpacity(hub)
    scroll:SetHorizontalScroll(math.max(0, math.min(math.max(0, child:GetWidth() - scroll:GetWidth()),
      scroll:GetHorizontalScroll() - delta * self:TabStep())))
    self:RefreshConversationNavigation(false)
  end)
  local content = CreateFrame("Frame", nil, hub)
  self.hubContent = content
  content:SetPoint("TOPLEFT", hub, "TOPLEFT", 0, -self:HeaderHeight())
  content:SetPoint("BOTTOMRIGHT", hub, "BOTTOMRIGHT")
  self.parking = CreateFrame("Frame", nil, UIParent)
  self.parking:Hide()
  local empty,emptyIcon=Core.Components.WindowManager:CreateEmptyConversation(content,EMPTY_CONVERSATION)
  self.hubEmptyIcon=emptyIcon
  self.hubEmpty = empty
  self:CreateHubOverlay()
  hub:SetScript("OnSizeChanged", function (_,width)
    if self.dockTransition then return end
    if self.hubReady then
      width=width or hub:GetWidth()
      if width~=self.lastHeaderWidth and not self.collapseAnimation then
        self.lastHeaderWidth=width
        self:LayoutHeaderStrip()
      end
      self:ApplyHubAppearance()
    end
    self:ScheduleHubLayout()
  end)
  hub:SetScript("OnShow", function ()
    if self.dockTransition then return end
    if self.tabMinimized and not self.inMain then hub:Hide();return end
    if not W.restoringWindowState then self.windowManuallyClosed = false end
    self:SaveMessageWindowState()
    wm:RefreshMinimizedTabs()
  end)
  hub:SetScript("OnHide", function ()
    if self.dockTransition then return end
    self:StopHubMove(); self.hubResize:FinishResize()
    if self.finishCollapse then self.finishCollapse() end
    if self.previewActive and (not W.previewSimulation or self.windowManuallyClosed) then self:StopPreview() end
    self:SaveMessageWindowState()
    if self.hubReady then wm:RefreshMinimizedTabs() end
  end)
  hub:Hide()
  -- Own the surfaces so opacity controls affect only backgrounds, never text.
  -- Ellesmere still supplies fonts, accent colors and tab styling.
  self.hubBorders = {}
  for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
    local line = chrome:CreateTexture(nil, "OVERLAY")
    if edge == "TOP" or edge == "BOTTOM" then
      line:SetPoint(edge.."LEFT", hub, edge.."LEFT"); line:SetPoint(edge.."RIGHT", hub, edge.."RIGHT"); line:SetHeight(1)
    else
      line:SetPoint("TOP"..edge, hub, "TOP"..edge); line:SetPoint("BOTTOM"..edge, hub, "BOTTOM"..edge); line:SetWidth(1)
    end
    self.hubBorders[#self.hubBorders + 1] = line
  end
  self:RefreshHubStyle()
  self.hubReady = true
  local id = self.hostId == "messages" and "messages" or "workspace:" .. self.hostId
  wm:RegisterChatOpacity(hub, id, function()return self.previewActive end)
end

function W:CreateHubOverlay()
  local overlay = CreateFrame("Frame", nil, self.hub)
  self.hubOverlay = overlay
  overlay:SetAllPoints(self.hub)
  overlay:SetFrameLevel(self.hub:GetFrameLevel() + 40)
  overlay:EnableMouse(true)
  overlay:RegisterForDrag("LeftButton")
  local fill = overlay:CreateTexture(nil, "BACKGROUND")
  fill:SetAllPoints(); fill:SetColorTexture(0.22, 0.62, 0.78, 0.35)
  for _, edge in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
    local line = overlay:CreateTexture(nil, "BORDER")
    if edge == "TOP" or edge == "BOTTOM" then
      line:SetPoint(edge.."LEFT"); line:SetPoint(edge.."RIGHT"); line:SetHeight(2)
    else line:SetPoint("TOP"..edge); line:SetPoint("BOTTOM"..edge); line:SetWidth(2) end
    line:SetColorTexture(0.22, 0.62, 0.78, 1)
  end
  overlay:SetScript("OnMouseDown", function (_, mouse) if mouse == "LeftButton" then self:BeginHubMove() end end)
  overlay:SetScript("OnDragStart", function () self:BeginHubMove() end)
  overlay:SetScript("OnMouseUp", function () self:UpdateHubMove(); self:StopHubMove() end)
  overlay:SetScript("OnDragStop", function () self:UpdateHubMove(); self:StopHubMove() end)
  overlay:SetScript("OnHide", function () self:StopHubMove() end)
  local function canResize()
    return not self.tabMinimized and not self.dockTransition and not self.minimized
      and not self.collapseAnimation and self.hub:IsShown()
      and (not self.tabGroup or self.tabGroup.active==self and WM:CanGroup(self,true))
  end
  local function beginResize()
    self:StopHubMove()
    return self.hub, self.hub:GetWidth(), self.hub:GetHeight()
  end
  local function applyResize(width, height)
    if not canResize() then return end
    local wm = Core.Components.WindowManager
    if self.maximized and not self.tabGroup then wm:ClearMaximized(self) end
    self.hub:SetSize(wm:ClampWindowSize(width, height, self))
    self:LayoutHub()
  end
  self.hubResize = Core.Components.CreateResizeHandle(overlay, {
    settings=function()return self:HubSettings()end,
    allowed = function () return Core.sunderMoverUnlocked and canResize() end,
    begin = beginResize,
    apply = applyResize,
    finish = function () self:SaveHubGeometry() end,
  })
  self.roomResize=Core.Components.WindowManager:CreateWindowResizer(self.hub,{
    settings=function()return self:HubSettings()end,
    allowed=canResize,
    begin = beginResize,
    apply = applyResize,
    finish=function()if canResize() then self:SaveHubGeometry();self:SaveMessageWindowState()end end,
  })
  overlay:SetShown(not not Core.sunderMoverUnlocked)
end

function W:BeginHubMove(always)
  if self.tabMinimized or WM:UsesMainGeometry(self) then return end
  if not Core.Components.WindowManager:CanMove(self:HubSettings()) or (not always and not Core.sunderMoverUnlocked) or self.hubMoving then return end
  if self.finishCollapse then self.finishCollapse() end
  local gesture=WM:BeginGroupMove(self,always)
  if not gesture then return end
  self.hub:SetClipsChildren(false)
  Core.Components.WindowManager:SetChatWindowBaseAlpha(self.hub, 1)
  self.hubOpenedAt=GetTime();self.lastUserInteraction=GetTime()
  local x, y = GetCursorPosition()
  local scale = self.hub:GetEffectiveScale()
  self.hubMoving = {x = x, y = y, left = self.hub:GetLeft(), top = self.hub:GetTop(), scale = scale,
    always = always, gesture=gesture, anchor={self.hub:GetPoint(1)}}
  -- Let the engine move the whole frame tree and invalidate its clipping regions.
  -- Reanchoring the root every tick leaves stale child scissors on this client.
  if self.hub.StartMoving and self.hub.StopMovingOrSizing then
    self.hubMoving.native=true
    Core.Components.WindowManager:StartNativeMove(self,self.hub,function()self:UpdateHubMove()end,function(released)self:StopHubMove(released)end)
    self.hubMoveDriver=self.windowMoveDriver
    return
  end
  local driver=Core.Components.WindowManager:MoveDriver(self)
  self.hubMoveDriver=driver
  driver:SetScript("OnUpdate",function()
    self:UpdateHubMove()
    if not IsMouseButtonDown("LeftButton")then self:StopHubMove(true)end
  end)
end

function W:UpdateHubMove()
  local state = self.hubMoving
  if not state then return end
  if WM:UsesMainGeometry(self) or not state.always and not Core.sunderMoverUnlocked then self:StopHubMove(); return end
  local manager=Core.Components.WindowManager
  if not self.hub:IsVisible() or not manager:GroupMoveCurrent(state.gesture)
    or not manager:CanMove(self:HubSettings()) then self:StopHubMove();return end
  if state.gesture.offer and IsMouseButtonDown("LeftButton") then
    state.gesture.drop=manager:UpdateGroupDrop(self,true)
  end
  if state.native then
    self:RefreshWorkspaceClipRects()
    return
  end
  local x, y = GetCursorPosition()
  if state.lastX == x and state.lastY == y then return end
  state.lastX, state.lastY = x, y
  local parentScale = UIParent:GetEffectiveScale() / state.scale
  self.hub:ClearAllPoints()
  self.hub:SetPoint("TOPLEFT", UIParent, "TOPLEFT",
    state.left + (x - state.x) / state.scale - UIParent:GetLeft() * parentScale,
    state.top + (y - state.y) / state.scale - UIParent:GetTop() * parentScale)
end

function W:StopHubMove(released)
  local state=self.hubMoving
  if not state then return end
  self.hubMoving = nil
  local manager=Core.Components.WindowManager
  local current,same=manager:GroupMoveCurrent(state.gesture)
  if state.always then manager:ClearGroupDrop(self) end
  if state.native then manager:StopNativeMove(self,self.hub) end
  if self.hubMoveDriver then self.hubMoveDriver:SetScript("OnUpdate", nil);self.hubMoveDriver:Hide(); self.hubMoveDriver = nil end
  self.hubOpenedAt=GetTime();self.lastUserInteraction=GetTime()
  if not same or WM:UsesMainGeometry(self) then return end
  local drop=released and state.gesture.drop
  if not current or not manager:CanMove(self:HubSettings()) or drop then
    -- The strip is a command target. Keep the floating anchor for restore.
    self.hub:ClearAllPoints()
    self.hub:SetPoint(unpack(state.anchor))
    if current and drop then manager:CommitGroupDrop(self,drop,true) end
    return
  end
  self:SaveHubGeometry()
  self:SyncWorkspacePresentation()
  Core.Components.WindowManager:WindowPositionChanged()
end

function W:RefreshWorkspaceClipRects()
  -- ScrollFrames cache screen-space rectangles independently of their anchors.
  for _,scroll in pairs({self.tabScroll,self.previewTabScroll}) do
    if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
  end
end

function W:SyncWorkspacePresentation()
  if not self.hub or self.collapseAnimation then return end
  self.hub:SetClipsChildren(false)
  self:PresentWindowBody(not self.minimized,1)
  self:PresentCollapsedHeader()
  self:LayoutHub()
  self:EnsureHubTabVisible(self.selected)
  self:ApplyHubAppearance()
  self:RefreshWorkspaceClipRects()
end

function W:SaveHubGeometry()
  if WM:UsesMainGeometry(self) then return end
  if self.tabGroup then WM:GroupGeometryChanged(self);return end
  if not self.hub or (self.previewWindowState or W.startingSimulation) and not self.previewActive then return end
  local cfg = self:HubSettings()
  local point, _, _, x, y = self.hub:GetPoint(1)
  cfg.hubPoint, cfg.hubX, cfg.hubY = point, x, y
  if not self.minimized and not self.collapseAnimation then
    cfg.hubWidth = self.hub:GetWidth()
    local _,minimum=Core.Components.WindowManager:MinimumWindowSize(self)
    if self.hub:GetHeight() >= minimum then cfg.hubHeight = self.hub:GetHeight() end
  end
end

function W:SetHubEditMode(enabled)
  if enabled and not self:Settings().enabled then return end
  if enabled then
    for frame, r in pairs(self.records or {}) do
      if r.placement == "detached" then self:Reveal(frame) end
    end
  end
  if not self.hub and enabled and self:Settings().enabled and self:Settings().mode == "hub" then self:EnsureHub() end
  if self == W then
    for _, host in pairs(self.workspaces or {}) do if host ~= self then host:SetHubEditMode(enabled) end end
  end
  if not self.hub then return end
  if not enabled then self:StopHubMove(); self.hubResize:FinishResize() end
  if self.tabMinimized or WM:UsesMainGeometry(self) then self.hubOverlay:Hide();return end
  self.hubOverlay:SetShown(enabled)
  if enabled then self:SetMinimized(false, true); self.hub:Show(); Core.Components.WindowManager:SetChatWindowBaseAlpha(self.hub, 1) end
end

function W:RefreshHubStyle()
  if self == W then for _, host in pairs(self.workspaces or {}) do if host ~= self then host:RefreshHubStyle() end end end
  if not self.hub then return end
  self:ApplyHubAppearance()
  self:ApplyWorkspaceMetrics()
  if self.minimizedWhisperTray and self.minimizedWhisperTray:IsShown() then
    self.minimizedWhisperTray.stamp=nil
    self:UpdateMinimizedWhispers()
  end
end

local function clearConversationHint(tab)
  tab.conversationHint = nil
  Core.Components.WindowManager:HideOwnedTooltip(tab)
end

function W:AddHubTab(frame)
  self:EnsureHub()
  if self.hubTabs[frame] then return end
  local tab = self.retiredHubTabs and self.retiredHubTabs[frame]
    or self:CreateConversationTab(self.tabChild, function () self:SelectConversation(frame, false) end)
  if self.retiredHubTabs then self.retiredHubTabs[frame] = nil end
  tab:Show()
  tab:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
  self:EnableTabTransfer(tab, frame) -- replaces OnHide on every bind
  tab:HookScript("OnHide",clearConversationHint)
  tab:SetHeight(self:ConversationTabHeight())
  -- A native slot can change recipients even without a row rebind. Keep the
  -- guard from mouse-down across hide/show, including a reused tab's new click.
  local bound = W:ConversationGuard(frame)
  local function accept(button,allowLocal)
    local current = button.pressedConversationGuard or bound
    button.pressedConversationGuard = nil
    if self.hubTabs[frame] ~= tab or not tab:IsShown() then return false end
    return current(allowLocal)
  end
  tab.favoriteAction = function () if accept(tab.favoriteButton) then W:ToggleFavorite(frame) end end
  tab.pinAction = function () if accept(tab.pinControl) then W:ToggleConversationPin(frame) end end
  self:SetTabAppearance(tab, self.selected == frame, false)
  local label = tab:GetFontString()
  label:ClearAllPoints(); label:SetPoint("LEFT", 27, 0); label:SetWidth(88); label:SetJustifyH("LEFT")
  if not tab.favoriteButton then
    tab.favoriteButton = self:IconButton(tab, "favorite", "Favorite / unfavorite this person", tab.favoriteAction)
    tab.favoriteButton:SetSize(20, 22); tab.favoriteButton.icon:SetSize(15, 15); tab.favoriteButton:SetPoint("LEFT", 3, 0)
  end
  tab.favoriteButton:SetScript("OnClick",tab.favoriteAction)
  self:ConfigureTabPin(tab, W.records[frame], tab.pinAction)
  if not tab.conversationPressHook then
    tab.conversationPressHook = true
    local function bindPress(button)
      button:HookScript("OnMouseDown", function () button.pressedConversationGuard = W:ConversationGuard(frame) end)
    end
    bindPress(tab); bindPress(tab.favoriteButton); bindPress(tab.pinControl)
  end
  local nativeTab = _G[frame:GetName().."Tab"]
  tab.stripNameFit=nil
  tab.lastLabel=W:ConversationLabel(frame)
  label:SetText(tab.lastLabel)
  local unread = tab.unread or tab:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  unread:SetPoint("RIGHT", -5, 0); unread:SetTextColor(1, 0.82, 0)
  tab.unread, tab.label = unread, label
  tab:SetScript("OnClick", function (_, mouse)
    if tab.suppressClick then tab.suppressClick = nil; return end
    local pin = mouse == "LeftButton" and IsShiftKeyDown()
    local accepted,skipInput = accept(tab, mouse == "MiddleButton" or mouse == "LeftButton" and not pin)
    if not accepted then return end
    if mouse == "MiddleButton" then FCF_Close(frame)
    elseif mouse == "RightButton" then self:ConversationMenu(frame, tab)
    elseif pin then W:ToggleConversationPin(frame)
    else self:SelectConversation(frame, false, skipInput) end
  end)
  local manager = Core.Components.WindowManager
  local function showConversationTooltip()
    local record = W.records[frame]
    if not record then return end
    local label = W:ConversationLabel(frame)
    local person = frame.chatType=="WHISPER" and W:PersonDetails(record.target or record.key)
    local name = manager:FormatPersonName(label,person)
    local detail = person and manager:FormatPersonDetail(person) or ""
    local tag = frame.chatType=="BN_WHISPER" and (W:AccountTag(frame) or L("Battle.net recipient unavailable"))
    local pinned = not not record.pinned
    -- Compare displayed values. Friend updates can replace a table or mutate
    -- a roster entry without changing the conversation label.
    local previous = tab.conversationHint
    if previous and previous.name==name and previous.detail==detail and previous.tag==tag and previous.pinned==pinned then return end
    tab.conversationHint = {name=name,detail=detail,tag=tag,pinned=pinned}
    manager:BeginPersonTooltip(tab,"ANCHOR_TOPLEFT",label,person)
    if tag then GameTooltip:AddLine(tag) end
    GameTooltip:AddLine(L("Click: read  •  Right-click: conversation actions"), 0.75, 0.75, 0.75)
    GameTooltip:AddLine(pinned and L("Shift-click: unpin  •  Middle-click: close") or L("Shift-click: pin  •  Middle-click: close"), 0.75, 0.75, 0.75)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end
  tab.showConversationTooltip = showConversationTooltip
  tab:SetScript("OnEnter", function ()
    self:SetConversationHover(tab,true)
    tab.conversationHint = nil
    showConversationTooltip()
  end)
  tab:SetScript("OnLeave",function()self:SetConversationHover(tab,false);clearConversationHint(tab)end)
  self.hubTabs[frame] = tab
  self.hubOrder[#self.hubOrder + 1] = frame
  self:RestoreConversationOrder()
  self:LayoutHubTabs()
end

function W:RemoveHubTab(frame)
  local host = W:HubFor(frame)
  if host ~= self then return host:RemoveHubTab(frame) end
  if not self.hubTabs or not self.hubTabs[frame] then return end
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  if window then window.slidingMessageFrame:Hide() end
  self.retiredHubTabs = self.retiredHubTabs or {}
  self.retiredHubTabs[frame] = self.hubTabs[frame]
  local tab=self.hubTabs[frame]
  tab:Hide()
  if tab.unread then
    Core.Components.WindowManager:StyleUnreadText(tab.unread,0)
    Core.Components.WindowManager:StyleUnreadTab(tab.unread,tab.label)
  end
  self.hubTabs[frame] = nil
  for i = #self.hubOrder, 1, -1 do if self.hubOrder[i] == frame then table.remove(self.hubOrder, i) end end
  if self.selected == frame then self.selected = self.hubOrder[1] end
  self:LayoutHubTabs()
  self:RefreshHubSelection()
end

function W:ConversationMenu(frame, owner)
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  self:CreateWorkspaceMenu(owner, function (menu)
    local add=W:ConversationMenuButton(menu,frame)
    local record=W.records and W.records[frame]
    if record then Core.Components.WindowManager:AddInspectAction(menu,record.target or record.key)end
    add(W:IsFavorite(frame) and "Remove from Favorites" or "Add to Favorites", function () W:ToggleFavorite(frame) end)
    add("Move to another whisper group", function () self:WorkspaceMenu(owner, frame) end)
    add("New group for this conversation", function () local host = W:CreateWorkspace(); if host then W:MoveToWorkspace(frame, host.hostId) end end)
    add("Reply", function () self:SelectConversation(frame, true) end)
    add("Pin / unpin", function () W:ToggleConversationPin(frame) end)
    add("Detach conversation", function () self:Place(frame, "detached", true) end)
    add("Move to main chat tabs", function () self:Place(frame, "main", true) end)
    add("Search / copy messages", function () Core:GetModule("ChatCopy"):ShowSearch(frame) end)
    add("Mark as read", function () self:MarkRead(frame); self:UpdateBadges() end)
    add("Close conversation", function () FCF_Close(frame) end)
    local history=Core:GetModule("WhisperTabs",true)
    if history and history.ArchiveKey then
      add("Browse / search saved history",function()
        history:Save();local key=history:ArchiveKey(frame);if key then history:ShowArchive(key) end
      end)
      add("Delete saved history…",function()
        history:Save();local key=history:ArchiveKey(frame);if key then history:RequestDelete(key) end
      end)
    end
    self:AddConversationSortMenu(menu)
  end)
end
function W:RefreshConversationEmptyState()
  if not self.hubEmpty then return end
  local frame=self.selected
  local empty=not frame or not W:HasConversationHistory(frame)
  local visible=empty and not self.previewActive
  local mark=false
  if visible then
    local list=self.IsConversationList and self:IsConversationList()
    local sidebar=list and self:ConversationBodyLeft() or 0
    local padding=self:BodyPadding()
    local label=self.hubEmpty
    label:SetWidth(math.max(1,self.hub:GetWidth()-sidebar-2*padding))
    label:SetWordWrap(true)
    local prompt,above,below
    if frame and W.TradePrompt then prompt,above,below=W:TradePrompt(frame) end
    label:SetText(prompt or frame and L("No messages yet.\n\nPress Enter to start a conversation.") or EMPTY_CONVERSATION)
    -- Keep the icon and its gap clear of the filter rule. A compact viewport
    -- needs the full message area for the prompt, especially after wrapping.
    -- The list renderer extends behind the title bar. Center the prompt
    -- only in the space below its filters, even before anchors settle.
    local covered=(list or self:SingleRowHeader()) and self:HeaderHeight() or 0
    covered=covered+(above or 0)
    local height=math.min(self.hubContent:GetHeight(),self.hub:GetHeight()-self:ContentTop())-covered-(below or 0)
    local textHeight=label.GetStringHeight and label:GetStringHeight() or label:GetHeight()
    mark=height>=math.max(148,textHeight+32+2*math.max(6,padding))
    if prompt and textHeight>height-2 then
      visible,mark=false,false
    elseif not prompt and height>0 and textHeight>height-2*padding then
      label:SetText(frame and L("Press Enter to start a conversation.") or L("Select a conversation to view its messages."))
    end
    label:ClearAllPoints()
    label:SetPoint("CENTER",0,((below or 0)-covered)/2-(mark and 16 or 0))
  end
  self.hubEmpty:SetShown(visible)
  self.hubEmptyIcon:SetShown(mark)
end
function W:LayoutHubTabs()
  if not self.hub then return end
  self:KeepPinnedFirst(false)
  local x = 0
  for _, frame in ipairs(self.hubOrder) do
    local tab = self.hubTabs[frame]
    tab:ClearAllPoints(); tab:SetPoint("TOPLEFT", self.tabChild, "TOPLEFT", x, 0)
    local record = W.records and W.records[frame]
    self:SetTabAppearance(tab, self.selected == frame, record and record.unread > 0)
    if not self.IsConversationList or not self:IsConversationList() then
      tab:Show() -- A people filter may have hidden this open conversation.
      self:StyleConversationTab(tab)
    end
    x = x + self:TabStep()
  end
  self.tabChild:SetWidth(math.max(1, x))
  self.tabScroll:SetHorizontalScroll(math.max(0, math.min(self.tabScroll:GetHorizontalScroll(), x - self.tabScroll:GetWidth())))
  self:RefreshConversationEmptyState()
  self:RefreshConversationNavigation(false)
end

function W:ScheduleHubLayout()
  if self.hubLayoutPending then return end
  self.hubLayoutPending = true
  C_Timer.After(0, function () self.hubLayoutPending = nil; self:LayoutHub() end)
end

function W:LayoutHubContent()
  if not self.hub or self.minimized or self.collapseAnimation then return end
  local ui = Core:GetModule("UIManager")
  local height = 0
  local selected = self.selected and ui:GetChatWindow(self.selected)
  local selectedBox=selected and ui:GetLayoutEditBox(selected)
  if selectedBox then height = selectedBox:GetHeight() end
  local anchor = Core.db.profile.editBoxAnchor
  local extent = math.max(0, height + (anchor.position == "ABOVE" and anchor.yOfs or -anchor.yOfs))
  self.hubContent:ClearAllPoints()
  local contentLeft = self.IsConversationList and self:IsConversationList() and self:ConversationBodyLeft() or 0
  self.hubContent:SetPoint("TOPLEFT", self.hub, "TOPLEFT", contentLeft, -self:ContentTop() - (anchor.position == "ABOVE" and extent or 0))
  self.hubContent:SetPoint("BOTTOMRIGHT", self.hub, "BOTTOMRIGHT", 0, anchor.position == "BELOW" and extent or 0)
  self:LayoutConversationStrip(false)
  for _, frame in ipairs(self.hubOrder) do
    local window = ui:GetChatWindow(frame)
    if window then self:LayoutWindow(window) end
  end
  return true
end

function W:LayoutHub()
  if self:LayoutHubContent() then self:LayoutHubTabs() end
end

function W:LayoutWindow(window)
  local frame = window.chatFrame
  if not self:IsGrouped(frame) then return false end
  local host = W:HubFor(frame)
  host:EnsureHub()
  local smf, editBox = window.slidingMessageFrame, Core:GetModule("UIManager"):GetLayoutEditBox(window)
  window.tab:SetParent(host.parking)
  smf.whisperFullSurface = true
  smf.whisperDock = host.IsConversationList and host:IsConversationList() and host.hubChrome or host.tabScroll
  if editBox then
    local inset=math.max(Constants.DOCK_HEIGHT,smf.whisperDock:GetHeight())
    editBox:SetSunderParent(host.hubContent,true,inset)
  end
  local width, height = host.hubContent:GetWidth(), host.hubContent:GetHeight()
  if smf:GetParent() ~= host.hubContent or smf.layoutWidth ~= width or smf.layoutHeight ~= height
    or smf.layoutEditBox ~= (editBox or false) then
    smf:SetLayout(host.hubContent, width, height, editBox or false, nil)

  end
  if window.detachedLayout then window.detachedLayout.container:Hide() end
  smf:SetShown(host.selected == frame)
  return true
end

function W:RefreshHubSelection()
  if not self.hub then return end
  local ui=Core:GetModule("UIManager")
  for _, frame in ipairs(self.hubOrder) do
    local window = ui:GetChatWindow(frame)
    if window then
      local selected = self.selected == frame
      if not selected then ui:ParkWindowEditor(window) end
      frame:SetShown(selected)
      window.slidingMessageFrame:SetShown(selected)
      self:SetTabAppearance(self.hubTabs[frame], selected, W.records[frame].unread > 0)
    end
  end
  self:LayoutHub()
  self:EnsureHubTabVisible(self.selected)
  self:ApplyHubAppearance()
end

function W:EnsureHubTabVisible(frame)
  if not self.tabScroll then return end
  for index, entry in ipairs(self.hubOrder) do
    if entry == frame then
      local left, current, width = (index - 1) * self:TabStep(), self.tabScroll:GetHorizontalScroll(), self.tabScroll:GetWidth()
      if left < current then self.tabScroll:SetHorizontalScroll(left)
      elseif left + self:TabWidth() > current + width then self.tabScroll:SetHorizontalScroll(math.max(0, left + self:TabWidth() - width)) end
      self:RefreshConversationNavigation(false)
      return
    end
  end
end

function W:UpdateBadges()
  Core.Components.WindowManager:RefreshMinimizedTabs()
  local total = 0
  for frame, r in pairs(self.records or {}) do
    if r.placement == "hub" then total = total + r.unread end
    local window = Core:GetModule("UIManager"):GetChatWindow(frame)
    if window and window.tab.SetUnreadCount then
      window.tab.sunderWhisperManaged = self:Settings().enabled
      window.tab.sunderWhisperBadge = self:Settings().enabled and self:Settings().unreadBadges
      window.tab:SetUnreadCount(r.unread)
    end
    local host = W:HubFor(frame)
    local tab = r.placement == "hub" and host.hubTabs and host.hubTabs[frame]
    if tab then
      local text = W:ConversationLabel(frame)
      if tab.lastLabel ~= text then
        tab.label:SetText(text)
        tab.lastLabel = text
      end
      if tab.conversationHint then
        Core.Components.WindowManager:RefreshOwnedTooltip(tab, tab.showConversationTooltip)
      end
      Core.Components.WindowManager:SetActionSelected(tab.favoriteButton,W:IsFavorite(frame),"favorite")
      host:SetTabAppearance(tab, host.selected == frame, r.unread > 0)
      if not host.IsConversationList or not host:IsConversationList() then host:StyleConversationTab(tab) end
    end
  end
  for _, host in pairs(W.workspaces or {}) do
    if host.hubTitle then
      if host.previewActive then host:UpdatePreviewBadges()
      else
        local title = host:WorkspaceName()
        if host.lastTitle ~= title then
          Core.Components.WindowManager:UpdateRoomTitle(host,title)
          host.lastTitle=title
        end
      end
      local r = host.selected and W.records[host.selected]
      for _, key in ipairs({"Reply", "Pin", "Detach", "Favorite"}) do
        local b = host.hubActionButtons[key]
        b:SetEnabled(not host.previewActive and r ~= nil)
      end
      host.hubActionButtons.Favorite.icon:SetVertexColor(W:IsFavorite(host.selected) and 1 or 0.74,
        W:IsFavorite(host.selected) and 0.76 or 0.8, W:IsFavorite(host.selected) and 0.28 or 0.88)
      host.pinButton.plate:SetColorTexture(0.84, 0.66, 0.38, r and r.pinned and 0.25 or (host:UsesChatAppearance() and 0 or 0.035))
      if host.previewActive then host:UpdatePreviewActions() else host:RefreshConversationNavigation(false) end
      local picker=host.conversationPicker
      if picker and picker:IsVisible() and not picker.preview then host:RefreshConversationPicker() end
    end
  end
end

function W:OpenMessages()
  if not W:Settings().enabled then return false end
  self:EnsureHub()
  if self.tabGroup and not WM:SelectGroupTab(self,true) then return false end
  if self.tabMinimized then return Core.Components.WindowManager:SelectRoomTab(self) end
  self:SetMinimized(false, true)
  self.windowManuallyClosed = false
  self.hubOpenedAt = GetTime()
  self:LayoutHub()
  self.hub:Show(); Core.Components.WindowManager:SetChatWindowBaseAlpha(self.hub, 1)
  if self.selected and not self.previewActive then self:SelectConversation(self.selected, false) end
  self:SaveMessageWindowState(true)
  return self.hub:IsShown()
end
