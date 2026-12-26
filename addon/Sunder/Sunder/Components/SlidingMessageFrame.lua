local Core, Constants, Utils = unpack(select(2, ...))
local TP = Core:GetModule("TextProcessing")
local UIManager = Core:GetModule("UIManager")

local AceHook = Core.Libs.AceHook

local LibEasing = Core.ChatEasing or Core.Libs.LibEasing

local EDIT_BOX_LAYOUT_CHANGED = Constants.EVENTS.EDIT_BOX_LAYOUT_CHANGED
local EDIT_BOX_VISIBILITY_CHANGED = Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED
local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local C_Timer = C_Timer
local CreateFrame = CreateFrame
local CreateObjectPool = CreateObjectPool
local GetServerTime = GetServerTime
local GetTime = GetTime
local Mixin = Mixin
-- luacheck: pop

----
-- SlidingMessageFrameMixin
--
-- Custom frame for displaying pretty sliding messages
local SlidingMessageFrameMixin = {}
Core.Components.SlidingMessageFrameMixin = SlidingMessageFrameMixin

local RENDERED_MESSAGE_LIMIT = 128
local MESSAGE_UPDATE_BATCH_SIZE = 16
local DEFAULT_UNREAD_ROW_HEIGHT = 24

local function getMessageTopInset(isCombatLog)
  local inset = Constants.DOCK_HEIGHT
  if isCombatLog and Core.db.profile.combatLogBarPosition == "BELOW" then
    inset = inset + Constants.COMBAT_LOG_BAR_HEIGHT
  end
  return inset
end

local function getScrollbackLimit()
  local limit = tonumber(Core.db.profile.scrollbackLines) or Core.defaults.profile.scrollbackLines
  return math.max(1, math.floor(limit))
end

local function getRenderedMessageLimit()
  return math.min(getScrollbackLimit(), RENDERED_MESSAGE_LIMIT)
end

local function getSlideEasing()
  local easing = LibEasing[Core.db.profile.chatSlideInEasing]
  return type(easing) == "function" and easing or LibEasing.OutCubic
end

local function getEditBoxEasing()
  local easing = LibEasing[Core.db.profile.editBoxEasing]
  return type(easing) == "function" and easing or LibEasing.OutCubic
end

local getReceivedAt = Utils.getMessageReceipt

local function isCombatLogHidden()
  return Core.db.profile.combatLogHidden
end

-- Blizzard disables filtered combat events when ChatFrame2 hides. Keep only its native event stream active so history remains available without Sunder rendering it.
local function keepCombatLogTracking()
  if Constants.ENV ~= "retail" and _G.C_CombatLog and type(_G.C_CombatLog.SetFilteredEventsEnabled) == "function" then
    _G.C_CombatLog.SetFilteredEventsEnabled(true)
  end
end

---@class SunderChatEditBox: FloatingChatFrameTemplate_EditBox
---@field GetReusableMessageHeight? fun(self: SunderChatEditBox): number
---@field sunderEntryVisible? boolean

local function getMessageFrameHeight(isCombatLog, frameHeight, editBox)
  frameHeight = tonumber(frameHeight) or tonumber(Core.db.profile.frameHeight) or Core.defaults.profile.frameHeight
  if editBox == nil then
    editBox = _G.ChatFrame1EditBox
  elseif editBox == false then
    editBox = nil
  end
  ---@cast editBox SunderChatEditBox?
  local reusableHeight = 0
  if Core.db.profile.editBoxAnchor.position == "BELOW" and editBox then
    if type(editBox.GetReusableMessageHeight) == "function" then
      reusableHeight = editBox:GetReusableMessageHeight()
    else
      local editBoxShown = editBox:IsShown()
      if not editBoxShown then
        local yOffset = tonumber(Core.db.profile.editBoxAnchor.yOfs) or 0
        reusableHeight = math.max(0, editBox:GetHeight() - yOffset)
      end
    end
  end
  return math.max(1, frameHeight - getMessageTopInset(isCombatLog) + reusableHeight)
end


Core.Components.SlidingMessageFrameHelpers = {
  getMessageTopInset = getMessageTopInset,
  getScrollbackLimit = getScrollbackLimit,
  getRenderedMessageLimit = getRenderedMessageLimit,
  getSlideEasing = getSlideEasing,
  getEditBoxEasing = getEditBoxEasing,
  getReceivedAt = getReceivedAt,
  isCombatLogHidden = isCombatLogHidden,
  keepCombatLogTracking = keepCombatLogTracking,
  getMessageFrameHeight = getMessageFrameHeight,
}

-- Secret text has no readable height, so scrolling pins one message to the bottom of the view and chains the
-- rest off it instead of tracking pixel offsets. scrollIndex counts from the newest message.
function SlidingMessageFrameMixin:LayoutMessages()
  local messages = self.state.messages
  if #messages == 0 then return end
  local anchorIndex = #messages - self.state.scrollIndex + 1
  local function getLink(index)
    if index == anchorIndex then return nil, nil, "BOTTOMLEFT" end
    if index < anchorIndex then return messages[index + 1], "TOPLEFT", "BOTTOMLEFT" end
    return messages[index - 1], "BOTTOMLEFT", "TOPLEFT"
  end
  -- Break changed links first so re-linking never closes a cycle, while untouched rows keep their layout.
  for index, message in ipairs(messages) do
    if not message:IsChainedTo(getLink(index)) then message:ClearChainAnchor() end
  end
  for index, message in ipairs(messages) do
    message:SetDateBoundary(message.receivedAt, index > 1 and messages[index - 1].receivedAt or nil, index == 1)
  end
  -- Link outwards from the pinned row so every target is already placed.
  local function link(index)
    if not messages[index]:IsChainedTo(getLink(index)) then messages[index]:SetChainAnchor(getLink(index)) end
  end
  link(anchorIndex)
  for index = anchorIndex - 1, 1, -1 do link(index) end
  for index = anchorIndex + 1, #messages do link(index) end
end

function SlidingMessageFrameMixin:UpdatePinnedDate()
  local messages=self.state.messages
  local index=#messages-self.state.scrollIndex+1
  local dates=Core.Components.TranscriptDates
  local readback=not self.state.scrollAtBottom and #messages>0
  local height=self.slider:GetHeight()
  local inset=readback and dates:PinHeight(height) or 0
  -- The bottom-anchored message moves down with a positive message offset.
  local remaining=height-inset+(self.state.messageOffset or 0)-(self.state.slideOffset or 0)
  local visible=inset>0
  while visible and index>0 do
    local height=messages[index].sunderHeight
    if not height then visible=false;break end
    remaining=remaining-height
    if remaining<=0 or index==1 then break end
    index=index-1
  end
  local message=messages[index]
  visible=visible and message and dates:NeedsPin(messages,index,remaining+inset)
  self.messageClip:SetInsets(visible and inset or 0,readback and height>1 and Core.Components.WindowManager:BodyPadding() or 0)
  dates:Pinned(self,self.viewport,message and message.receivedAt,visible,self:GetLayoutWidth())
end

function SlidingMessageFrameMixin:SetSlideOffset(offset)
  self.state.slideOffset = offset
  self.slider:SetPoint("TOPLEFT", self.viewport, "TOPLEFT", 0, offset - (self.state.messageOffset or 0))
  self:UpdatePinnedDate()
end

-- Distance from the pinned message to the newest one, or nil when a secret row hides it.
function SlidingMessageFrameMixin:GetDistanceToBottom()
  local messages = self.state.messages
  local distance = (self.state.messageOffset or 0) - (self.state.slideOffset or 0)
  for index = #messages - self.state.scrollIndex + 2, #messages do
    local height = messages[index].sunderHeight
    if height == nil then return nil end
    distance = distance + height
  end
  return distance
end

function SlidingMessageFrameMixin:StopScrollAnimation()
  if self.state.prevEasingHandle then
    LibEasing:StopEasing(self.state.prevEasingHandle)
    self.state.prevEasingHandle = nil
  end
  self.state.slideEndsAt = nil
  self.state.jumpingToBottom = false
end

function SlidingMessageFrameMixin:FinishSlide()
  self:StopScrollAnimation()
  self:SetSlideOffset(0)
  self:UpdateViewportHeight()
end

function SlidingMessageFrameMixin:AnimateSlide(start, duration, easing, jumping)
  self:SetSlideOffset(start)
  self.state.jumpingToBottom = jumping or false
  self.state.slideEndsAt = GetTime() + duration
  self:UpdateViewportHeight()
  self.state.prevEasingHandle = LibEasing:Ease(
    function (offset) self:SetSlideOffset(offset) end,
    start,
    0,
    duration,
    easing,
    function () self:FinishSlide() end
  )
end

local function clearReadback(state)
  if state.guildFirstButton then state.guildFirstButton:Hide() end
  state.unreadMessages = false
  state.readback = nil
  state.queuedFirst = nil
  state.guildQueuedLast, state.guildQueue = nil, nil
  state.pendingFirst = nil
  if state.markedRow then
    state.markedRow:SetNewBoundary(nil)
    state.markedRow = nil
  end
end

-- The covered Guild transcript keeps following latest. Only the caption
-- exposes its readback until the reader scrolls away from the bottom.
function SlidingMessageFrameMixin:SetGuildReadingCovered(covered, key, button)
  local state = self.state
  if state.guildReadingKey and state.guildReadingKey ~= key then
    clearReadback(state)
    self.overlay:HideNewMessageAlert()
  end
  if state.guildFirstButton and state.guildFirstButton ~= button then state.guildFirstButton:Hide() end
  state.guildReadingKey = key
  state.guildFirstButton = key and button or nil
  state.guildCovered = key and covered or nil
  if covered then state.pendingFirst = nil end
  if button then
    button:SetShown(key and not covered and state.scrollAtBottom and state.readback ~= nil or false)
  end
end

-- Receipt tables survive reflow but never pool reuse. Only live arrivals in
-- this readback qualify, even if a history replay has identical text and IDs.
function SlidingMessageFrameMixin:FirstNewReceipt()
  local state = self.state
  if not state.readback then return end
  for index, row in ipairs(state.messages) do
    local token = row.whisperSourceToken
    if token and token.readback == state.readback then return token, index end
  end
  return state.queuedFirst
end

-- The final row of a partial batch is not the end of the transcript.
-- Wait only until there is enough rendered text to keep our pin off bottom.
local function needsMoreRows(state, index, height)
  if state.readback.queued == 0 then return false end
  for i = index, #state.messages do
    local size = state.messages[i].sunderHeight
    if not size then return index == #state.messages end
    height = height - size
    if height < 0 then return false end
  end
  return true
end

function SlidingMessageFrameMixin:JumpToFirstNew(pressed)
  local token, index = self:FirstNewReceipt()
  local state = self.state
  if state.guildCovered or not pressed or pressed ~= token then
    if state.pendingFirst == pressed then state.pendingFirst = nil end
    return
  end
  if not index or needsMoreRows(state, index, self.config.height) then
    -- The alert is available before the next render batch.
    state.pendingFirst = token
    return
  end

  clearReadback(state)
  local rows = state.messages
  local row = rows[index]
  row:SetNewBoundary(true)
  self:RevealScrollHistory()
  self.overlay:HideNewMessageAlert()
  -- Leave a line of context when possible and read forward from the marker.
  -- Never derive coordinates from restricted rows.
  local page = self.slider:GetHeight()
  local space = math.max(1, page - Core.Components.TranscriptDates:PinHeight(page))
  local height = row.sunderHeight
  if height then
    space = math.max(math.min(height, space), space - (Core.db.profile.messageFontSize or 13))
    while height < space and rows[index+1] and rows[index+1].sunderHeight do
      index = index + 1
      height = height + rows[index].sunderHeight
    end
  end
  self:SetScrollPosition(#rows-index+1, math.max(0,(height or 0)-space))
  state.markedRow = row
end

function SlidingMessageFrameMixin:SetScrollPosition(index, offset)
  -- A layout refresh reapplies the same pin while a click awaits its row.
  if self.state.scrollIndex ~= index or self.state.messageOffset ~= offset then
    self.state.pendingFirst = nil
  end
  self:StopScrollAnimation()
  local wasAtBottom = self.state.scrollAtBottom
  local count = #self.state.messages
  self.state.scrollIndex = math.max(1, math.min(count, index))
  self.state.messageOffset = count > 0 and math.max(0, offset) or 0
  self.state.scrollAtBottom = self.state.scrollIndex == 1 and self.state.messageOffset == 0
  if self.state.scrollAtBottom and not wasAtBottom then clearReadback(self.state) end
  if wasAtBottom and not self.state.scrollAtBottom and self.state.guildFirstButton and self.state.readback then
    self.state.guildFirstButton:Hide()
    self.overlay.newMessageAlertFrame:SetUnread(self.state.unreadMessages)
  end
  self:LayoutMessages()
  self:SetSlideOffset(0)
  self:UpdateViewportHeight()
  if self.state.scrollAtBottom then
    self.overlay:Hide()
    self.overlay:HideNewMessageAlert()
  else
    self.overlay:Show()
  end
end

function SlidingMessageFrameMixin:SnapToBottom()
  local distance = self:GetDistanceToBottom()
  self:StopScrollAnimation()
  self.state.scrollIndex = 1
  self.state.messageOffset = 0
  self.state.scrollAtBottom = true
  clearReadback(self.state)
  self:LayoutMessages()
  if distance and distance > 0 and (not Core.ChatDuration or Core:ChatDuration(.3) > 0) then
    -- Unknown distances snap immediately; readable history keeps the animated jump.
    self:AnimateSlide(-math.min(distance, self.config.height * 2), 0.3, LibEasing.OutCubic, true)
  else
    self:SetSlideOffset(0)
    self:UpdateViewportHeight()
  end
  self.overlay:Hide()
  self.overlay:HideNewMessageAlert()
end

function SlidingMessageFrameMixin:CancelMessageHideTimer(clearDeadlines)
  if self.messageHideTimer then
    self.messageHideTimer:Cancel()
    self.messageHideTimer = nil
  end

  if clearDeadlines and self.state then
    for _, message in ipairs(self.state.messages) do
      message.sunderHideAt = nil
    end
  end
end

function SlidingMessageFrameMixin:ScheduleMessageHideCheck()
  self:CancelMessageHideTimer(false)

  local nextHideAt
  for _, message in ipairs(self.state.messages) do
    if message.sunderHideAt and (nextHideAt == nil or message.sunderHideAt < nextHideAt) then
      nextHideAt = message.sunderHideAt
    end
  end

  if nextHideAt == nil then
    return
  end

  self.messageHideTimer = C_Timer.NewTimer(math.max(0, nextHideAt - GetTime()), function ()
    self.messageHideTimer = nil
    local now = GetTime()
    for _, message in ipairs(self.state.messages) do
      if message.sunderHideAt and message.sunderHideAt <= now then
        message.sunderHideAt = nil
        message:Hide()
      end
    end
    self:ScheduleMessageHideCheck()
  end)
end

local function previewDurations()
  local profile = Core.db.profile
  local fadeIn = tonumber(profile.chatFadeInDuration) or 0
  local slide = tonumber(profile.chatSlideInDuration) or 0
  local fadeOut = tonumber(profile.chatFadeOutDuration) or 0
  if Core.ChatDuration then
    fadeIn = Core:ChatDuration(fadeIn, true)
    slide = Core:ChatDuration(slide)
    fadeOut = Core:ChatDuration(fadeOut, true)
  end
  return math.max(fadeIn, slide) + .75, math.max(0, fadeOut)
end

function SlidingMessageFrameMixin:ScheduleMessageHides(messages)
  local now = GetTime()
  local whispers = Core:GetModule("Whispers", true)
  local hold = whispers and whispers.MessageHoldTime and whispers:MessageHoldTime(self.chatFrame)
  local keep = not self.state.isCombatLog and Core.Components.WindowManager:IsChatIdleDimEnabled(self)
    or whispers and whispers.KeepMessagesVisible and whispers:KeepMessagesVisible(self.chatFrame)
  local regularHideAt = now + math.max(0, tonumber(hold) or tonumber(Core.db.profile.chatHoldTime) or 0)
  for _, message in ipairs(messages) do
    if message:IsVisible() then
      if message.sunderPreview then
        message.sunderHideAt = now + previewDurations()
      elseif Core.db.profile.chatAlwaysVisible or keep or self.keepRoomMessages then
        message.sunderHideAt = nil
      else
        message.sunderHideAt = regularHideAt
      end
    end
  end
  self:ScheduleMessageHideCheck()
end

function SlidingMessageFrameMixin:ScheduleVisibleMessageHides()
  self:CancelMessageHideTimer(true)
  self:ScheduleMessageHides(self.state.messages)
end

function SlidingMessageFrameMixin:UpdateAlwaysVisible()
  local whispers = Core:GetModule("Whispers", true)
  local keep = not self.state.isCombatLog and Core.Components.WindowManager:IsChatIdleDimEnabled(self)
    or whispers and whispers.KeepMessagesVisible and whispers:KeepMessagesVisible(self.chatFrame)
  if Core.db.profile.chatAlwaysVisible or keep or self.keepRoomMessages then
    self:CancelMessageHideTimer(true)
    for _, message in ipairs(self.state.messages) do
      message:Show()
    end
  elseif not self.state.mouseOver and not self.state.typing then
    self:ScheduleVisibleMessageHides()
  end
end

function SlidingMessageFrameMixin:SetTyping(visible)
  local editBoxVisible = not not visible
  local typing = editBoxVisible and Core.db.profile.chatShowWhileTyping or false
  if self.state.typing == typing and self.state.editBoxVisible == editBoxVisible then
    return
  end

  self.state.editBoxVisible = editBoxVisible
  self.state.typing = typing
  if editBoxVisible and not self.state.scrollAtBottom then
    self.overlay:Show()
  elseif not editBoxVisible and not self.state.mouseOver and not self.state.scrollAtBottom then
    self.overlay:HideDelay(Core.db.profile.chatHoldTime)
  end

  if typing then
    self:CancelMessageHideTimer(true)
    for _, message in ipairs(self.state.messages) do
      message:Show()
    end
  elseif not self.state.mouseOver then
    self:ScheduleVisibleMessageHides()
  end
end

function SlidingMessageFrameMixin:CreateMessageFrame(messageArgs)
  local frame, text, red, green, blue = unpack(messageArgs)
  red = red or 1
  green = green or 1
  blue = blue or 1

  local message = self.messageFramePool:Acquire()
  -- Stage the row without starting a fade. Only show it after it is linked.
  message:QuickHide()
  message.text:ClearText()
  message.text:SetFontObject("SunderMessageFont")
  local lineID = messageArgs[8]
  local processedText, sourceText = TP:ProcessText(text, frame, messageArgs.receivedAt, messageArgs[6],lineID,nil,true,messageArgs)
  message.sender,message.classFile=messageArgs.sender,messageArgs.classFile
  message.battleNetCharacter=messageArgs.battleNetCharacter
  if not message.sender and TP.SenderDetails then message.sender,message.classFile=TP:SenderDetails(text) end
  message.sourceColor={red,green,blue}
  message.sourceTypeID=messageArgs[6]
  message.sourceLineID=lineID
  message.sunderOwnMessage=TP.IsOwnChatLine and TP:IsOwnChatLine(text,messageArgs[6],lineID)
  local replyRed,replyGreen,replyBlue=TP:WhisperReplyStyle(frame,messageArgs[6],message.sunderOwnMessage,text,lineID)
  if replyRed then red,green,blue=replyRed,replyGreen,replyBlue end
  message.sourceText = sourceText
  message.sourceFrame = frame
  message.whisperSourceToken = messageArgs
  message.receivedAt = messageArgs.receivedAt
  message.sunderPreview = messageArgs.sunderPreview
  message.text:SetTextColor(red, green, blue, 1)
  message:SetDisplayText(processedText)

  -- Adjust height to contain text
  message:UpdateFrame()
  if self.sharedFullSurface then message:SetBackgroundCoverage(1)end

  return message
end

function SlidingMessageFrameMixin:AddMessage(...)
  return self:AddLiveMessageAt(GetServerTime(), ...)
end

-- Count at acceptance. Queued history and live batches may render after the
-- reader has jumped to the bottom or started another readback.
function SlidingMessageFrameMixin:AddLiveMessageAt(receivedAt, ...)
  if not self:AddMessageAt(receivedAt, ...) then return end
  local state = self.state
  local token = state.incomingMessages[#state.incomingMessages]
  token[8] = Utils.chatLineID(token[8],token[9],token[10])
  if (state.guildCovered or not state.scrollAtBottom) and not state.isCombatLog then
    if state.guildCovered then
      local guild = ChatTypeInfo and ChatTypeInfo.GUILD
      if (canaccessvalue and not canaccessvalue(token[6])) or (guild and token[6] ~= guild.id)
        or (TP.IsOwnChatLine and TP:IsOwnChatLine(token[2],token[6],token[8])) then return true end
    end
    state.readback = state.readback or {queued=0}
    state.readback.queued = state.readback.queued + 1
    -- Own lines can evict an entire Guild batch before the next eligible
    -- receipt renders. Link only queued receipts and unlink as they drain.
    if state.guildReadingKey then
      state.guildQueue = state.guildQueue or {}
      if state.guildQueuedLast then state.guildQueue[state.guildQueuedLast] = token end
      state.guildQueuedLast = token
    end
    state.queuedFirst = state.queuedFirst or token
    token.readback = state.readback
    state.unreadMessages = math.min(100, (state.unreadMessages or 0) + 1)
    if not state.scrollAtBottom then self.overlay:ShowNewMessageAlert(state.unreadMessages) end
  end
  return true
end

function SlidingMessageFrameMixin:RemovePreviewMessages()
  local retained = {}
  for _, message in ipairs(self.state.messages) do
    if message.sunderPreview then
      self.messageFramePool:Release(message)
    else
      retained[#retained + 1] = message
    end
  end
  if #retained == #self.state.messages then
    return
  end

  self.state.messages = retained
  self:SetScrollPosition(self.state.scrollIndex, self.state.messageOffset)
end

function SlidingMessageFrameMixin:PreviewAnimations()
  self:CancelDynamicEditBoxLayout(true)
  if self.previewCleanupTimer then
    self.previewCleanupTimer:Cancel()
    self.previewCleanupTimer = nil
  end
  self:RemovePreviewMessages()
  self:SetScrollPosition(1, 0)

  local args = {
    self.chatFrame,
    "|cffffd100Sunder animation preview|r",
    1,
    1,
    1,
  }
  args.receivedAt = GetServerTime()
  args.sunderPreview = true
  table.insert(self.state.incomingMessages, args)
  UIManager:QueueFrameForUpdate(self)

  local visible, fadeOut = previewDurations()
  self.previewCleanupTimer = C_Timer.NewTimer(visible + fadeOut + 0.1, function ()
    self.previewCleanupTimer = nil
    if self.chatFrame then
      self:RemovePreviewMessages()
    end
  end)
end

-- Demo mode replaces the rendered chat; ReloadMessagesFromChatFrame restores real history afterwards.
function SlidingMessageFrameMixin:SetDemoMode(active)
  self.state.demo = active or nil
  if active then
    self:ClearMessages()
  else
    self:ReloadMessagesFromChatFrame()
  end
end

function SlidingMessageFrameMixin:AddDemoMessage(text, red, green, blue)
  local args = {self.chatFrame, text, red, green, blue}
  args.receivedAt = GetServerTime()
  table.insert(self.state.incomingMessages, args)
  UIManager:QueueFrameForUpdate(self)
end

local function shouldSkipMessage(renderer,frame,value)
  -- Forever can deliver empty system messages. Skip blank payloads before
  -- Sunder decorates them with a timestamp or counts them as unread.
  if not renderer.state.isCombatLog and (not canaccessvalue or canaccessvalue(value)) and type(value)=="string" then
    local visible=value
    if value:find("|[cr]") then
      visible=value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    end
    if not visible:find("%S") then return true end
  end
  local guild=Core:GetModule("GuildChat",true)
  return (guild and guild.IsStartupNotice and guild:IsRoom(frame) and guild:IsStartupNotice(value))
    or TP:IsMessageBlacklisted(value)
end
function SlidingMessageFrameMixin:AddMessageAt(receivedAt, ...)
  if self.state.demo or (self.state.isCombatLog and isCombatLogHidden()) then
    return
  end
  if shouldSkipMessage(self, ...) then return end

  -- Enqueue messages to be displayed
  local args = {...}
  args.receivedAt = receivedAt
  table.insert(self.state.incomingMessages, args)
  UIManager:QueueFrameForUpdate(self)
  return true
end

function SlidingMessageFrameMixin:BackFillMessage(...)
  self:BackFillMessageAt(GetServerTime(), ...)
end

function SlidingMessageFrameMixin:BackFillMessageAt(receivedAt, ...)
  if self.state.demo or (self.state.isCombatLog and isCombatLogHidden()) then
    return
  end
  if shouldSkipMessage(self, ...) then return end

  local args = {...}
  args.receivedAt = receivedAt
  table.insert(self.state.incomingScrollbackMessages, args)
  UIManager:QueueFrameForUpdate(self)
end

function SlidingMessageFrameMixin:ReloadMessagesFromChatFrame()
  self:ClearMessages()

  local messageCount = self.chatFrame:GetNumMessages()
  local firstMessage = math.max(1, messageCount - getRenderedMessageLimit() + 1)
  for index = firstMessage, messageCount do
    local text, r, g, b, typeID, accessID, lineID, event, payload = self.chatFrame:GetMessageInfo(index)
    if text then
      local queued=self:AddMessageAt(
        Utils.frameReceipt(self.chatFrame,index,messageCount,text),
        self.chatFrame,
        text,
        r,
        g,
        b, typeID, accessID, Utils.chatLineID(lineID,event,payload)
      )
      local person=queued and Utils.framePerson(self.chatFrame,index,messageCount,text)
      if person then
        local args=self.state.incomingMessages[#self.state.incomingMessages]
        args.sender,args.classFile,args.battleNetCharacter=person.sender,person.classFile,person.battleNetCharacter
      end
    end
  end
end

function SlidingMessageFrameMixin:ApplyCombatLogVisibility()
  if not self.state.isCombatLog then
    return
  end

  if Constants.ENV == "retail" then
    if isCombatLogHidden() then
      self:ClearMessages()
    else
      self:ReloadMessagesFromChatFrame()
    end
    self:SyncNativeChatVisibility()
    return
  end

  if isCombatLogHidden() then
    self.hooks[self.chatFrame].Hide(self.chatFrame)
    keepCombatLogTracking()
    self:ClearMessages()
    self:SetSunderShown(false)
    return
  end

  self:ReloadMessagesFromChatFrame()
  local dock = _G.GENERAL_CHAT_DOCK
  local isSelected = dock and self.chatFrame.isDocked and dock.selected == self.chatFrame
  if isSelected or (not self.chatFrame.isDocked and _G.SELECTED_CHAT_FRAME == self.chatFrame) then
    self.hooks[self.chatFrame].Show(self.chatFrame)
    self:ApplyPendingDynamicEditBoxLayout()
    self:SetSunderShown(true)
  else
    self.hooks[self.chatFrame].Hide(self.chatFrame)
    self:SetSunderShown(false)
  end
end

function SlidingMessageFrameMixin:ClearMessages()
  self:StopScrollAnimation()
  self:CancelMessageHideTimer(true)
  if self.previewCleanupTimer then
    self.previewCleanupTimer:Cancel()
    self.previewCleanupTimer = nil
  end

  clearReadback(self.state)
  self.messageFramePool:ReleaseAll()
  self.state.incomingScrollbackMessages = {}
  self.state.incomingMessages = {}
  self.state.messages = {}
  self:SetScrollPosition(1, 0)
end

function SlidingMessageFrameMixin:ReleaseOldestMessages(removeCount)
  removeCount = math.min(math.max(0, removeCount), #self.state.messages)
  if removeCount == 0 then
    return 0
  end

  local messages = self.state.messages
  local messageCount = #messages
  for index = 1, removeCount do
    if self.state.markedRow == messages[index] then self.state.markedRow = nil end
    self.messageFramePool:Release(messages[index])
  end

  local remainingCount = messageCount - removeCount
  for index = 1, remainingCount do
    messages[index] = messages[index + removeCount]
  end
  for index = remainingCount + 1, messageCount do
    messages[index] = nil
  end

  return removeCount
end

function SlidingMessageFrameMixin:ReleaseOverflowMessages()
  local removed = self:ReleaseOldestMessages(#self.state.messages - getRenderedMessageLimit())
  if removed > 0 and self.state.guildReadingKey and self.state.readback and not self:FirstNewReceipt() then
    clearReadback(self.state)
    self.overlay:HideNewMessageAlert()
  end
  return removed
end

function SlidingMessageFrameMixin:ScheduleLayoutRefresh(reprocessText)
  self.state.layoutRefreshReprocessText = self.state.layoutRefreshReprocessText or reprocessText
  if self.state.layoutRefreshPending then
    return
  end

  self.state.layoutRefreshPending = true
  UIManager:QueueFrameForUpdate(self)
end

function SlidingMessageFrameMixin:OnFrame()
  if self.state.layoutRefreshPending then
    local reprocessText = self.state.layoutRefreshReprocessText
    self.state.layoutRefreshPending = nil
    self.state.layoutRefreshReprocessText = nil
    self:RefreshLayout(reprocessText)
  elseif #self.state.incomingMessages > 0 then
    local incoming = {}
    for _ = 1, math.min(MESSAGE_UPDATE_BATCH_SIZE, #self.state.incomingMessages) do
      incoming[#incoming + 1] = table.remove(self.state.incomingMessages, 1)
    end
    self:Update(incoming, false)
  elseif #self.state.incomingScrollbackMessages > 0 then
    local incoming = {}
    for _ = 1, math.min(MESSAGE_UPDATE_BATCH_SIZE, #self.state.incomingScrollbackMessages) do
      incoming[#incoming + 1] = table.remove(self.state.incomingScrollbackMessages, 1)
    end
    self:Update(incoming, true)
  end

  -- Spread history restoration across game frames so text layout cannot exhaust the script budget.
  if self.state.layoutRefreshPending or #self.state.incomingMessages > 0 or #self.state.incomingScrollbackMessages > 0 then
    UIManager:QueueFrameForUpdate(self)
  end
end

function SlidingMessageFrameMixin:Update(incoming, reverse)
  self:CancelDynamicEditBoxLayout(true)
  local firstIncoming = 1
  local lastIncoming = #incoming
  local renderedLimit = getRenderedMessageLimit()
  if reverse then
    lastIncoming = math.min(lastIncoming, math.max(0, renderedLimit - #self.state.messages))
  else
    firstIncoming = math.max(1, lastIncoming - renderedLimit + 1)
  end

  if firstIncoming > lastIncoming then
    return
  end

  local readback = self.state.readback
  if readback then
    local queue = self.state.guildQueue
    for _,token in ipairs(incoming) do
      if token.readback == readback then readback.queued = readback.queued - 1 end
      if token == self.state.queuedFirst then
        self.state.queuedFirst = queue and queue[token]
        if queue then
          queue[token] = nil
          if not self.state.queuedFirst then self.state.guildQueuedLast, self.state.guildQueue = nil, nil end
        end
      end
    end
  end
  local incomingCount = lastIncoming - firstIncoming + 1
  local wasAtBottom = self.state.scrollAtBottom
  local previousSlide = self.state.slideOffset
  local wasJumping = self.state.jumpingToBottom
  local duration = wasJumping and 0.3 or Core.db.profile.chatSlideInDuration
  if Core.ChatDuration then duration = Core:ChatDuration(duration) end
  if self.state.slideEndsAt then
    -- Retarget an active slide without starting its full duration over.
    duration = math.min(duration, self.state.slideEndsAt - GetTime())
  end
  local removeCount = reverse and 0 or math.max(0, #self.state.messages + incomingCount - renderedLimit)
  -- A released row may be reused immediately for a different message.
  local retainedSelected = #self.state.messages - self.state.scrollIndex + 1 > removeCount
  self:ReleaseOldestMessages(removeCount)

  -- Create new message frame for each message
  local newMessages = {}

  for incomingIndex = firstIncoming, lastIncoming do
    local messageFrame = self:CreateMessageFrame(incoming[incomingIndex])
    table.insert(newMessages, messageFrame)
  end

  if reverse then
    local existingCount = #self.state.messages
    local newCount = #newMessages
    for index = existingCount, 1, -1 do
      self.state.messages[index + newCount] = self.state.messages[index]
    end
    for index = 1, newCount do
      self.state.messages[index] = newMessages[newCount - index + 1]
    end
  else
    for _, message in ipairs(newMessages) do
      table.insert(self.state.messages, message)
    end
  end

  -- History can displace every live receipt. Do not offer an action
  -- that could only point at a replay or a recycled row.
  if readback and removeCount > 0 and readback.queued == 0 and not self:FirstNewReceipt() then
    clearReadback(self.state)
    self.overlay:HideNewMessageAlert()
  end

  -- Keep the message being read pinned while newer lines arrive below it.
  if not wasAtBottom and not reverse then
    self.state.scrollIndex = self.state.scrollIndex + incomingCount
  end
  self.state.scrollIndex = math.max(1, math.min(#self.state.messages, self.state.scrollIndex))
  if not retainedSelected then self.state.messageOffset = 0 end
  self.state.scrollAtBottom = self.state.scrollIndex == 1 and self.state.messageOffset == 0
  self:LayoutMessages()

  if reverse then
    -- Older history lands above the view and never moves the pinned row.
    if not self.state.scrollAtBottom then
      self:StopScrollAnimation()
      self:SetSlideOffset(0)
    end
    self:UpdateViewportHeight()
  elseif self.state.scrollAtBottom then
    self:StopScrollAnimation()
    local start = previousSlide
    if wasAtBottom and duration > 0 then
      for _, message in ipairs(newMessages) do
        if not message.sunderHeight then
          start = nil
          break
        end
        start = start - message.sunderHeight
      end
    end
    -- A burst must fit within the live slide's space. Larger batches and
    -- restricted rows appear at their final positions immediately.
    if wasAtBottom and duration > 0 and start and start < 0 and start >= -self.config.overflowHeight then
      self:AnimateSlide(start, duration, wasJumping and LibEasing.OutCubic or getSlideEasing(), wasJumping)
    else
      self:SetSlideOffset(0)
      self:UpdateViewportHeight()
    end
  else
    self:UpdateViewportHeight()
    self.overlay:Show()
    if not self.state.mouseOver and not self.state.editBoxVisible then
      self.overlay:HideDelay(Core.db.profile.chatHoldTime)
    end
  end

  for _, message in ipairs(newMessages) do
    message:Show()
  end
  if self.state.pendingFirst then self:JumpToFirstNew(self.state.pendingFirst) end
  if not self.state.mouseOver and not self.state.typing then
    self:ScheduleMessageHides(newMessages)
  else
    local previews = {}
    for _, message in ipairs(newMessages) do
      if message.sunderPreview then
        previews[#previews + 1] = message
      end
    end
    if #previews > 0 then
      self:ScheduleMessageHides(previews)
    end
  end
end

local function CreateSlidingMessageFrame(name, parent, chatFrame)
  local frame = CreateFrame("Frame", name, parent)
  local object = Mixin(frame, SlidingMessageFrameMixin)
  AceHook:Embed(object)

  if chatFrame then
    object:Init(chatFrame)
  else
    object:Hide()
  end
  return object
end

local function CreateSlidingMessageFramePool(parent)
  return CreateObjectPool(
    function () return CreateSlidingMessageFrame(nil, parent) end,
    function (_, smf)
      smf:Hide()
      if smf.detachedContainer then
        smf.detachedContainer:Hide()
      end

      if smf.state and smf.state.prevEasingHandle then
        LibEasing:StopEasing(smf.state.prevEasingHandle)
        smf.state.prevEasingHandle = nil
      end
      if smf.state and smf.state.editBoxEasingHandle then
        LibEasing:StopEasing(smf.state.editBoxEasingHandle)
        smf.state.editBoxEasingHandle = nil
        smf.state.editBoxTargetHeight = nil
      end
      if smf.state then
        smf.state.pendingEditBoxHeight = nil
      end
      smf:CancelMessageHideTimer(true)
      if smf.previewCleanupTimer then
        smf.previewCleanupTimer:Cancel()
        smf.previewCleanupTimer = nil
      end

      if smf.overlay then
        smf.overlay:QuickHide()
        if smf.overlay.newMessageAlertFrame then
          smf.overlay.newMessageAlertFrame:SetUnread(false)
        end
      end

      if smf.historyBuffer then
        smf:Unhook(smf.historyBuffer, "PushBack")
        smf:Unhook(smf.historyBuffer, "PushFront")
      end

      if smf.chatFrame then
        smf:Unhook(smf.chatFrame, "PageUp")
        smf:Unhook(smf.chatFrame, "PageDown")
        smf:Unhook(smf.chatFrame, "SetPoint")
        smf:Unhook(smf.chatFrame, "SetMaxLines")
        smf:Unhook(smf.chatFrame, "SetSize")
        smf:Unhook(smf.chatFrame, "SetWidth")
        Utils.clearFrameReceipts(smf.chatFrame)
        smf:Unhook(smf.chatFrame, "AddMessage")
        smf:Unhook(smf.chatFrame, "BackFillMessage")
        smf:Unhook(smf.chatFrame, "Clear")
        smf:Unhook(smf.chatFrame, "Show")
        smf:Unhook(smf.chatFrame, "SetShown")
        smf:Unhook(smf.chatFrame, "Hide")
        smf:Unhook(smf.chatFrame, "SetAlpha")
        smf:Unhook(smf.chatFrame, "OnShow")
        smf:Unhook(smf.chatFrame, "OnHide")
      end

      smf.chatFrame = nil
      smf.historyBuffer = nil
      smf.layoutWidth = nil
      smf.layoutHeight = nil
      smf.layoutEditBox = nil
      smf.detachedContainer = nil

      if smf.state ~= nil then
        clearReadback(smf.state)
        smf.state.messages = {}
        smf.state.incomingMessages = {}
        smf.state.incomingScrollbackMessages = {}
      end

      if smf.messageFramePool ~= nil then
        smf.messageFramePool:ReleaseAll()
      end
    end
  )
end

Core.Components.CreateSlidingMessageFrame = CreateSlidingMessageFrame
Core.Components.CreateSlidingMessageFramePool = CreateSlidingMessageFramePool
