local Core, Constants = unpack(select(2, ...))
local TP = Core:GetModule("TextProcessing")
local UIManager = Core:GetModule("UIManager")

local LibEasing = Core.ChatEasing or Core.Libs.LibEasing
local SlidingMessageFrameMixin = Core.Components.SlidingMessageFrameMixin
local Helpers = Core.Components.SlidingMessageFrameHelpers

local getMessageTopInset = Helpers.getMessageTopInset
local getEditBoxEasing = Helpers.getEditBoxEasing
local getMessageFrameHeight = Helpers.getMessageFrameHeight
local DEFAULT_UNREAD_ROW_HEIGHT = 24

function SlidingMessageFrameMixin:UpdateGapBackground()
  local editBox = self.layoutEditBox
  if editBox and editBox.ClipBackgroundToMessages then
    editBox:ClipBackgroundToMessages(self)
  end
  local background = self.gapBackground
  if self.windowSurface or self.whisperFullSurface or self.sharedFullSurface then
    for _, message in ipairs(self.state.messages) do message:SetBackgroundCoverage(1) end
    background:SetAlpha(0)
    return
  end
  local color = Core.db.profile.chatBackgroundColor
  local window = self.chatFrame and UIManager:GetChatWindow(self.chatFrame)
  local dock = self.whisperDock or (self.detachedContainer and window and window.detachedLayout and window.detachedLayout.dock)
    or (not self.detachedContainer and UIManager.dock)
  local filled = dock and dock:IsVisible() and dock:GetAlpha() > 0 and color.a > 0 or false
  local coverage = filled and dock:GetAlpha() or 0
  -- One continuous surface prevents holes as individual messages fade out.
  for _, message in ipairs(self.state.messages) do
    message:SetBackgroundCoverage(coverage)
  end
  background:SetAlpha(filled and dock:GetAlpha() or 0)
  if not filled then return end
  local height = math.min(self.config.height, self:GetHeight())
  if not background.sunderAnchored then
    -- The viewport already includes the configured spacing below the tabs.
    background:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
    background:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 0)
    background.sunderAnchored = true
  end
  if background.sunderHeight ~= height then
    background:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, -math.max(1, height))
    background.sunderHeight = height
  end
  if background.sunderColor ~= color or background.sunderWidth ~= self:GetWidth()
    or background.sunderLeftFade ~= Core.db.profile.backgroundFadeLeftPercent
    or background.sunderRightFade ~= Core.db.profile.backgroundFadeRightPercent then
    background:SetGradientBackground(color, color.a)
    background.sunderColor = color
    background.sunderWidth = self:GetWidth()
    background.sunderLeftFade = Core.db.profile.backgroundFadeLeftPercent
    background.sunderRightFade = Core.db.profile.backgroundFadeRightPercent
  end
end

function SlidingMessageFrameMixin:GetLayoutWidth()
  return math.max(
    1,
    tonumber(self.layoutWidth) or tonumber(Core.db.profile.frameWidth) or Core.defaults.profile.frameWidth
  )
end

function SlidingMessageFrameMixin:GetNativeLayoutParent()
  if self.chatFrame and self.chatFrame.isDocked and UIManager.container then
    return UIManager.container
  end
  return self:GetParent()
end

function SlidingMessageFrameMixin:GetNativeLayoutWidth()
  if self.chatFrame and self.chatFrame.isDocked then
    return tonumber(Core.db.profile.frameWidth) or Core.defaults.profile.frameWidth
  end
  return self:GetLayoutWidth()
end

function SlidingMessageFrameMixin:KeepDetachedNativeLayout(method, ...)
  local chatFrame = self.chatFrame
  if chatFrame == nil or chatFrame.isDocked then
    return false
  end
  if Constants.ENV ~= "retail" then
    self.hooks[chatFrame][method](chatFrame, ...)
  end
  return true
end

function SlidingMessageFrameMixin:GetLayoutHeight()
  return math.max(
    1,
    tonumber(self.layoutHeight) or tonumber(Core.db.profile.frameHeight) or Core.defaults.profile.frameHeight
  )
end

function SlidingMessageFrameMixin:GetMessageFrameHeight()
  local dockInset = self.whisperDock and math.max(0, self.whisperDock:GetHeight() - Constants.DOCK_HEIGHT) or 0
  local top,bottom=Core.Components.WindowManager:ContainedEditorSpace(self:GetParent(),self.layoutEditBox)
  return math.max(1, getMessageFrameHeight(self.state.isCombatLog, self:GetLayoutHeight(), self.layoutEditBox) - dockInset-top-bottom-(self.transcriptInset or 0))
end

function SlidingMessageFrameMixin:SetSunderShown(shown)
  if shown and Core.Components.WindowManager.activeRoomTab and self:GetParent()==UIManager.container
    and self.chatFrame.isDocked then shown=false end
  self:SetShown(shown)
  if self.detachedContainer then
    self.detachedContainer:SetShown(shown)
  end
end

local function scrollRowHeight(row)
  -- Restricted rows have no measurable height. Use one font line for rail travel.
  return row.sunderHeight or Core.db.profile.messageFontSize or 13
end
function SlidingMessageFrameMixin:RevealScrollHistory()
  self:CancelMessageHideTimer(true)
  for _,message in ipairs(self.state.messages)do message:Show()end
end
local function setTranscriptOffset(renderer,offset)
  renderer:RevealScrollHistory()
  local remaining=renderer.scrollRail.maximum-offset
  local messages=renderer.state.messages
  local index=1
  while index<#messages do
    local height=scrollRowHeight(messages[#messages-index+1])
    if remaining<height then break end
    remaining=remaining-height
    index=index+1
  end
  renderer:SetScrollPosition(index,remaining)
end

function SlidingMessageFrameMixin:PageTranscript(direction)
  local rail=self.scrollRail
  if not rail then return end
  local readback=self.config.height-self.overlay:GetUnreadRowHeight()-Core.Components.WindowManager:BodyPadding()*2
  local page=math.max(1,readback-Core.Components.TranscriptDates:PinHeight(readback))
  setTranscriptOffset(self,math.max(0,math.min(rail.maximum,rail.offset+direction*page)))
end
function SlidingMessageFrameMixin:ScrollTranscriptWheel(delta)
  local rail=self.scrollRail
  if not rail or not rail:IsShown() then return false end
  if rail.maximum==0 then
    self:RevealScrollHistory()
    if delta<0 and not self.state.scrollAtBottom then self:SetScrollPosition(1,0) end
    return true
  end
  local offset=rail.offset
  if IsShiftKeyDown() then
    offset=offset-delta*20
  else
    local rows=self.state.messages
    local anchor=#rows-self.state.scrollIndex+1
    local target=math.max(1,math.min(#rows,anchor-(delta>0 and math.ceil(delta) or math.floor(delta))))
    offset=offset+(self.state.messageOffset or 0)
    for i=target+1,anchor do offset=offset-scrollRowHeight(rows[i]) end
    for i=anchor+1,target do offset=offset+scrollRowHeight(rows[i]) end
    if delta>0 and target==1 then offset=0 end
    if delta<0 and target==#rows then offset=rail.maximum end
  end
  setTranscriptOffset(self,math.max(0,math.min(rail.maximum,offset)))
  return true
end

-- The pinned message sits on the slider's bottom edge. While scrolled back that edge stays above the
-- return-to-latest row; at the bottom the pane extends below it so incoming lines can slide in.
function SlidingMessageFrameMixin:UpdateViewportHeight(unreadRowHeight)
  local reservedHeight = unreadRowHeight
  if reservedHeight == nil and self.overlay and self.overlay.GetUnreadRowHeight then
    reservedHeight = self.overlay:GetUnreadRowHeight()
  end
  reservedHeight = math.max(0, tonumber(reservedHeight) or DEFAULT_UNREAD_ROW_HEIGHT)
  local readbackHeight = math.max(1,self.config.height-reservedHeight)
  local viewHeight = self.state.scrollAtBottom and self.config.height or readbackHeight

  local overflow = self.state.scrollAtBottom and not self.state.jumpingToBottom and self.config.overflowHeight or 0
  self:SetHeight(viewHeight + overflow)
  -- Animation space below the transcript must pass the wheel to neighboring windows.
  if self.SetHitRectInsets then self:SetHitRectInsets(0,0,0,overflow) end
  if self.windowSurface and self:IsShown()then
    local dockInset=self.whisperDock and math.max(0,self.whisperDock:GetHeight()-Constants.DOCK_HEIGHT)or 0
    Core.Components.WindowManager:UpdateContentExtent(self:GetParent(),self.config.height,getMessageTopInset(self.state.isCombatLog)+dockInset+(self.transcriptInset or 0))
  end
  if self.slider then
    local padding=Core.Components.WindowManager:BodyPadding()
    self.viewport:ClearAllPoints()
    self.viewport:SetPoint("TOPLEFT",self,"TOPLEFT",0,-math.min(padding,viewHeight-1))
    self.viewport:SetPoint("BOTTOMRIGHT",self,"BOTTOMRIGHT",0,overflow)
    self.slider:SetHeight(math.max(1,viewHeight-padding*2))
  end
  local room=self.windowSurface or self.whisperFullSurface or self.sharedFullSurface
  if room or self.scrollRail then
    local messages=self.state.messages
    local total,newer=0,0
    local pinned=#messages-(self.state.scrollIndex or 1)+1
    for i,row in ipairs(messages) do
      local height=scrollRowHeight(row)
      total=total+height
      if i>pinned then newer=newer+height end
    end
    -- The message viewport reclaims the return-to-latest row at the bottom.
    -- The rail keeps its readback travel and page size through that transition.
    local padding=2*Core.Components.WindowManager:BodyPadding()
    local fullPage=math.max(1,self.config.height-padding)
    local page=total<=fullPage and fullPage or math.max(1,readbackHeight-padding)
    Core.Components.WindowManager:UpdateScrollRail(self,room,readbackHeight,total,page,total-page-newer-(self.state.messageOffset or 0),setTranscriptOffset)
  end
  self:UpdatePinnedDate()
end

function SlidingMessageFrameMixin:ApplyDynamicEditBoxHeight(nextHeight)
  if self.config.height ~= nextHeight then
    self.config.height = nextHeight
    self:UpdateViewportHeight()
  end
  self.overlay:UpdateFrame()
end

function SlidingMessageFrameMixin:ApplyPendingDynamicEditBoxLayout()
  local nextHeight = self.state.pendingEditBoxHeight
  if nextHeight == nil then
    return
  end

  self.state.pendingEditBoxHeight = nil
  self:ApplyDynamicEditBoxHeight(nextHeight)
end

function SlidingMessageFrameMixin:CancelDynamicEditBoxLayout(applyTarget)
  if self.state.editBoxEasingHandle then
    LibEasing:StopEasing(self.state.editBoxEasingHandle)
    self.state.editBoxEasingHandle = nil
  end

  local targetHeight = self.state.editBoxTargetHeight
  self.state.editBoxTargetHeight = nil
  if applyTarget and targetHeight then
    self:ApplyDynamicEditBoxHeight(targetHeight)
  end
end

function SlidingMessageFrameMixin:UpdateDynamicEditBoxLayout()
  if self:GetParent() and self:GetParent().containsChatEditor and Core.db.profile.editBoxAnchor.position=="ABOVE" and self:IsShown() then
    self:RefreshLayoutGeometry();return
  end
  local nextHeight = self:GetMessageFrameHeight()
  self:CancelDynamicEditBoxLayout(false)

  -- Only the selected chat frame needs to resize immediately. Updating every
  -- hidden tab here makes SendText synchronously recalculate all of their
  -- scroll children and anchors, which can exceed Classic's script time limit.
  if not self:IsShown() then
    self.state.pendingEditBoxHeight = self.config.height ~= nextHeight and nextHeight or nil
    return
  end

  self.state.pendingEditBoxHeight = nil
  if self.config.height == nextHeight then
    self.overlay:UpdateFrame()
    return
  end

  self:StopScrollAnimation()
  self:SetSlideOffset(0)

  self.state.editBoxTargetHeight = nextHeight
  self.state.editBoxEasingHandle = LibEasing:Ease(
    function (height)
      self:ApplyDynamicEditBoxHeight(height)
    end,
    self.config.height,
    nextHeight,
    math.max(0, math.min(5, tonumber(Core.db.profile[nextHeight < self.config.height and "editBoxFadeInDuration" or "editBoxFadeOutDuration"])
      or Constants.EDIT_BOX_TRANSITION_DURATION)),
    getEditBoxEasing(),
    function ()
      self.state.editBoxEasingHandle = nil
      self.state.editBoxTargetHeight = nil
    end
  )
end


-- Resize chrome in the same cursor tick; history reflow can remain coalesced.
function SlidingMessageFrameMixin:RefreshLayoutGeometry()
  if not self.state or not self.slider then return end
  self:CancelDynamicEditBoxLayout(false)
  self.config.width = self:GetLayoutWidth()
  -- A local reference occupies real space above the scroll rail, never a
  -- message in history. Recompute it on dock, editor and width changes.
  self.transcriptInset = self.transcriptHeader and self.transcriptHeader:Layout(self.config.width) or 0
  self.config.height = self:GetMessageFrameHeight()

  self:ClearAllPoints()
  local dockInset = self.whisperDock and math.max(0, self.whisperDock:GetHeight() - Constants.DOCK_HEIGHT) or 0
  local editorTop=Core.Components.WindowManager:ContainedEditorSpace(self:GetParent(),self.layoutEditBox)
  self:SetPoint("TOPLEFT", 0, -getMessageTopInset(self.state.isCombatLog) - dockInset-editorTop-self.transcriptInset)
  self:SetWidth(self.config.width)

  self.slider:SetWidth(self.config.width)
  self:UpdateViewportHeight()
  self.overlay:UpdateFrame()
end

function SlidingMessageFrameMixin:RefreshLayout(reprocessText)
  if self.state == nil or self.slider == nil then
    return
  end

  self:RefreshLayoutGeometry()

  for _, message in ipairs(self.state.messages) do
    if reprocessText and message.sourceText then
      local processedText = TP:ProcessText(message.sourceText, message.sourceFrame, message.receivedAt, message.sourceTypeID,message.sourceLineID,message.sunderOwnMessage,true,message)
      local r,g,b=TP:WhisperReplyStyle(message.sourceFrame,message.sourceTypeID,message.sunderOwnMessage,message.sourceText,message.sourceLineID)
      if not r and message.sourceColor then r,g,b=unpack(message.sourceColor) end
      if r then message.text:SetTextColor(r,g,b,1) end
      message:SetDisplayText(processedText)
    end
    message:UpdateFrame()
  end

  self.slider:SetWidth(self.config.width)
  self.overlay:UpdateFrame()
  self:SetScrollPosition(self.state.scrollIndex, self.state.messageOffset)
end

function SlidingMessageFrameMixin:SetLayoutSize(width, height, ownerChanged)
  local previousWidth = self.config.width
  self.layoutWidth, self.layoutHeight = width, height
  self:RefreshLayoutGeometry()
  if ownerChanged or previousWidth ~= self.config.width then
    self:ScheduleLayoutRefresh(false)
  end
end

function SlidingMessageFrameMixin:SetLayout(parent, width, height, editBox, detachedContainer)
  local previousParent = self:GetParent()
  local previousSurface = self.windowSurface
  self.windowSurface=parent and parent.windowSurfaceRegistered or nil
  local previousDetachedContainer = self.detachedContainer
  self.layoutEditBox = editBox
  self.detachedContainer = detachedContainer

  self:SetParent(parent)
  if self.gapBackground then
    self.gapBackground:SetParent(parent)
    self.gapBackground:SetFrameStrata(self:GetFrameStrata())
    self.gapBackground:SetFrameLevel(math.max(0, self:GetFrameLevel() - 1))
  end
  self:SetLayoutSize(width, height, previousParent ~= parent or previousSurface ~= self.windowSurface)

  if Constants.ENV ~= "retail" and not self.state.isCombatLog then
    if detachedContainer and self:IsShown() then
      self.hooks[self.chatFrame].Show(self.chatFrame)
    else
      self.hooks[self.chatFrame].Hide(self.chatFrame)
    end
  end

  if previousDetachedContainer and previousDetachedContainer ~= detachedContainer then
    previousDetachedContainer:Hide()
  end
  if detachedContainer then
    detachedContainer:SetShown(self:IsShown())
  end
end
