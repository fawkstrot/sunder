local Core, _, Utils = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local function accessible(v)
  return (not _G.issecretvalue or not issecretvalue(v)) and (not _G.canaccessvalue or canaccessvalue(v))
end
local function read(box,method,attribute)
  if box[method] then return box[method](box) end
  return box.GetAttribute and box:GetAttribute(attribute)
end
-- A filter or a scrolled people list can remove the only visible name
-- without closing the transcript. Keep the address in that case.
local function coordinate(n)
  return accessible(n) and type(n)=="number" and math.abs(n)<math.huge
end
local function within(offset,size,position,extent)
  if not (coordinate(offset) and coordinate(size) and coordinate(position) and coordinate(extent)) then return false end
  return size>0 and offset>=position and offset+size<=position+extent
end

-- The scroll child can report unscrolled screen bounds. Read the same
-- child-relative offsets used to position the row, in either layout.
local function inView(host,frame)
  local tab,scroll=host.hubTabs and host.hubTabs[frame],host.tabScroll
  if not tab or not tab:IsVisible() or not scroll or not scroll:IsVisible() then return false end
  local point,child,relative,x,y=tab:GetPoint(1)
  if point~="TOPLEFT" or child~=host.tabChild or relative~="TOPLEFT" then return false end
  -- Detail text, badges or actions may be the only part left in view.
  -- Require the name itself, whether top-aligned, centered or in a tab.
  local name=tab:GetFontString()
  if not name or not name:IsVisible() then return false end
  local anchor,parent,edge,dx,dy=name:GetPoint(1)
  if parent~=tab or anchor~=edge then return false end
  if host:IsConversationList() then
    local height=name:GetHeight()
    if not (coordinate(y) and coordinate(dy) and coordinate(height)) then return false end
    local top=-y-dy
    if anchor=="LEFT" then
      local rowHeight=tab:GetHeight()
      if not coordinate(rowHeight) then return false end
      top=top+(rowHeight-height)/2
    elseif anchor~="TOPLEFT" then return false end
    return within(top,height,scroll:GetVerticalScroll(),scroll:GetHeight())
  end
  return anchor=="LEFT" and coordinate(x) and coordinate(dx)
    and within(x+dx,name:GetWidth(),scroll:GetHorizontalScroll(),scroll:GetWidth())
end

function W:VisibleReplyDestination(frame)
  local record=self.records and self.records[frame]
  if not self.ready or not self:Settings().enabled or not record or not record.placement
    or not self:IsConversationDisplayed(frame,true) then return end
  if self:IsGrouped(frame) and not inView(self:HubFor(frame),frame) then return end
  return self:GetInputDestination(frame)
end

local navigation=W.RefreshConversationNavigation
function W:RefreshConversationNavigation(preview)
  navigation(self,preview)
  if preview or not self.selected then return end
  local ui=Core:GetModule("UIManager")
  local window=ui:GetChatWindow(self.selected)
  local box=window and ui:GetLayoutEditBox(window)
  if box and box.RefreshInputPrompt and box:HasFocus() then box:RefreshInputPrompt(true) end
end

-- Native reply shortcuts can activate the main editor. Move that editor's
-- presentation, keeping its draft, recipient, and secure send path untouched.
function W:ReplyWindow(box)
  if not self.ready or not self:Settings().enabled then return end
  local kind=read(box,"GetChatType","chatType")
  local target=read(box,"GetTellTarget","tellTarget")
  if not accessible(kind) or not accessible(target) or target==nil or (kind~="WHISPER" and kind~="BN_WHISPER") then return end
  for frame,record in pairs(self.records or {}) do
    local peer=frame.chatTarget
    if frame.inUse and record.placement~="main" and frame.chatType==kind and accessible(peer) then
      local match=Utils.sameWhisperTarget(kind,peer,target)
      if match and kind=="BN_WHISPER" then match=self:GetInputDestination(frame)~=nil end
      if match then return Core:GetModule("UIManager"):GetChatWindow(frame),frame end
    end
  end
end
function W:ReleaseReplyEditor(box,immediate)
  local route=self.replyEditors and self.replyEditors[box]
  if not route then return end
  route.generation=(route.generation or 0)+1
  local generation=route.generation
  local function release()
    if self.replyEditors[box]~=route or route.generation~=generation or not immediate and box:HasFocus() then return end
    self.replyEditors[box]=nil
    if route.target.replyEditBox==box then route.target.replyEditBox=nil end
    local ui=Core:GetModule("UIManager")
    if route.source and route.source.active~=false then ui:RefreshChatFrameLayout(route.source.chatFrame) end
    if route.target.active~=false and route.target.slidingMessageFrame then ui:RefreshChatFrameLayout(route.target.chatFrame) end
  end
  local delay=tonumber(Core.db.profile.editBoxFadeOutDuration) or .2
  if Core.ChatDuration then delay=Core:ChatDuration(delay,true) end
  -- Even instant fades must let native focus cleanup finish before restoring the layout.
  if immediate then release() else C_Timer.After(delay+.05,release) end
end
function W:RouteReplyEditor(box)
  if not box or not box:HasFocus() then return end
  local target,frame=self:ReplyWindow(box)
  local old=self.replyEditors and self.replyEditors[box]
  if old and old.target==target then old.generation=(old.generation or 0)+1;return end
  if old then self:ReleaseReplyEditor(box,true) end
  if not target or target.editBox==box then return end
  local host=self:IsGrouped(frame) and self:HubFor(frame)
  -- The tab cannot change parents in combat. Keep a live reply in the
  -- native editor and never queue a switch that could outlive its focus.
  if host and host.tabMinimized and InCombatLockdown() then return end
  local ui=Core:GetModule("UIManager")
  local source
  for _,window in pairs(ui.state.windows) do if window.editBox==box then source=window;break end end
  if not source then return end
  if host and not host:SelectWorkspaceRecipient(frame) then return end
  self.replyEditors=self.replyEditors or {}
  self.replyEditors[box]={target=target,source=source,generation=1}
  target.replyEditBox=box
  local height=target.slidingMessageFrame.config and target.slidingMessageFrame.config.height
  if host then
    host.windowManuallyClosed=false;host.hubOpenedAt=GetTime()
    if host.tabMinimized then
      if not Core.Components.WindowManager:SelectRoomTab(host,true) then
        self:ReleaseReplyEditor(box,true)
        return
      end
    else
      host:SetMinimized(false);host.hub:Show();Core.Components.WindowManager:SetChatWindowBaseAlpha(host.hub, 1)
    end
    host:RefreshHubSelection()
  else self:Reveal(frame) end
  source.slidingMessageFrame:SetTyping(false)
  ui:RefreshChatFrameLayout(source.chatFrame);ui:RefreshChatFrameLayout(frame)
  local smf=target.slidingMessageFrame
  if height and smf.ApplyDynamicEditBoxHeight then smf:ApplyDynamicEditBoxHeight(height);smf:UpdateDynamicEditBoxLayout() end
end
function W:LayoutEditBox(window)
  if window.replyEditBox then return window.replyEditBox end
  if self.replyEditors and self.replyEditors[window.editBox] then return false end
  return window.editBox
end

local apply=W.ApplySettings
function W:ApplySettings(...)
  if not self:Settings().enabled then
    local boxes={};for box in pairs(self.replyEditors or {}) do boxes[#boxes+1]=box end
    for _,box in ipairs(boxes) do self:ReleaseReplyEditor(box,true) end
  end
  return apply(self,...)
end
local closed=W.OnWindowClosed
function W:OnWindowClosed(frame)
  local boxes={}
  for box,route in pairs(self.replyEditors or {}) do if route.target.chatFrame==frame or route.source.chatFrame==frame then boxes[#boxes+1]=box end end
  for _,box in ipairs(boxes) do self:ReleaseReplyEditor(box,true) end
  return closed(self,frame)
end
