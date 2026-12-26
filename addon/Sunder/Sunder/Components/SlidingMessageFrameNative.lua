local Core, Constants, Utils = unpack(select(2, ...))

local CreateMessageLinePool = Core.Components.CreateMessageLinePool
local CreateScrollOverlayFrame = Core.Components.CreateScrollOverlayFrame
local SlidingMessageFrameMixin = Core.Components.SlidingMessageFrameMixin
local Helpers = Core.Components.SlidingMessageFrameHelpers

local getMessageTopInset = Helpers.getMessageTopInset
local getScrollbackLimit = Helpers.getScrollbackLimit
local getRenderedMessageLimit = Helpers.getRenderedMessageLimit
local getReceivedAt = Helpers.getReceivedAt
local isCombatLogHidden = Helpers.isCombatLogHidden
local keepCombatLogTracking = Helpers.keepCombatLogTracking
local getMessageFrameHeight = Helpers.getMessageFrameHeight

local EDIT_BOX_LAYOUT_CHANGED = Constants.EVENTS.EDIT_BOX_LAYOUT_CHANGED
local EDIT_BOX_VISIBILITY_CHANGED = Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED
local MOUSE_ENTER = Constants.EVENTS.MOUSE_ENTER
local MOUSE_LEAVE = Constants.EVENTS.MOUSE_LEAVE
local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local CreateFrame = CreateFrame
local IsShiftKeyDown = IsShiftKeyDown
local Mixin = Mixin
local DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
-- luacheck: pop

function SlidingMessageFrameMixin:SyncNativeChatVisibility()
  local shown = self.chatFrame:IsShown() and not (self.state.isCombatLog and isCombatLogHidden())
  local whispers = Core:GetModule("Whispers", true)
  if whispers and whispers.IsGrouped and whispers:IsGrouped(self.chatFrame) then
    local host=whispers:HubFor(self.chatFrame)
    shown = shown and host.selected == self.chatFrame and not host.previewActive
  end
  if shown then
    self:ApplyPendingDynamicEditBoxLayout()
  end
  self:SetSunderShown(shown)
end

function SlidingMessageFrameMixin:HookChatFrameVisibility(chatFrame)
  if Constants.ENV == "retail" then
    -- Retail's native OnShow applies protected combat filters; never wrap or invoke it from addon code.
    self:SecureHookScript(chatFrame, "OnShow", function () self:SyncNativeChatVisibility() end)
    self:SecureHookScript(chatFrame, "OnHide", function () self:SyncNativeChatVisibility() end)
    self:SyncNativeChatVisibility()
    return
  end

  -- Hide the default chat frame and show the sliding message frame instead.
  self:RawHook(chatFrame, "Show", function (frame)
    if self.state.isCombatLog then
      if isCombatLogHidden() then
        self.hooks[chatFrame].Hide(frame)
        keepCombatLogTracking()
        self:SetSunderShown(false)
        return
      end
      self.hooks[chatFrame].Show(frame)
    elseif not frame.isDocked then
      self.hooks[chatFrame].Show(frame)
    end
    self:ApplyPendingDynamicEditBoxLayout()
    self:SetSunderShown(true)
  end, true)

  -- FCF_CheckShowChatFrame uses SetShown when switching or creating tabs.
  self:RawHook(chatFrame, "SetShown", function (_, shown)
    if self.state.isCombatLog and isCombatLogHidden() then
      self.hooks[chatFrame].SetShown(chatFrame, false)
      keepCombatLogTracking()
      self:SetSunderShown(false)
      return
    end
    self.hooks[chatFrame].SetShown(
      chatFrame,
      (self.state.isCombatLog or not chatFrame.isDocked) and shown or false
    )
    if shown then
      self:ApplyPendingDynamicEditBoxLayout()
    end
    self:SetSunderShown(shown)
  end, true)

  self:RawHook(chatFrame, "Hide", function (frame)
    self.hooks[chatFrame].Hide(frame)
    if self.state.isCombatLog and isCombatLogHidden() then
      keepCombatLogTracking()
    end
    self:SetSunderShown(false)
  end, true)
end


function SlidingMessageFrameMixin:ResetForChatFrame(chatFrame)
  if self.transcriptHeader then self.transcriptHeader:Release() end
  self.transcriptHeader,self.transcriptInset=nil,nil
  if self.roomGapUpdate and self.gapBackground then self.gapBackground:SetScript("OnUpdate",self.roomGapUpdate)end
  self.roomGapUpdate=nil;self.sharedFullSurface=nil;self.keepRoomMessages=nil
  local isCombatLog = chatFrame == _G.ChatFrame2
  self.config = {
    height = getMessageFrameHeight(isCombatLog),
    width = tonumber(Core.db.profile.frameWidth) or Core.defaults.profile.frameWidth,
    overflowHeight = 60,
  }
  self.state = {
    mouseOver = false,
    typing = false,
    editBoxVisible = false,
    showingTooltip = false,
    prevEasingHandle = nil,
    editBoxEasingHandle = nil,
    editBoxTargetHeight = nil,
    pendingEditBoxHeight = nil,
    incomingScrollbackMessages = {},
    incomingMessages = {},
    messages = {},
    isCombatLog = isCombatLog,
    scrollAtBottom = true,
    jumpingToBottom = false,
    scrollIndex = 1,
    messageOffset = 0,
    slideOffset = 0,
    unreadMessages = false,
  }
  self.chatFrame = chatFrame
  self.historyBuffer = chatFrame.historyBuffer
  self.layoutWidth = nil
  self.layoutHeight = nil
  self.layoutEditBox = nil
  self.detachedContainer = nil
end

function SlidingMessageFrameMixin:ConfigureScrollback(chatFrame)
  Utils.hookPresentation(self, chatFrame, "SetMaxLines", function (frame)
    self.hooks[chatFrame].SetMaxLines(frame, getScrollbackLimit())
  end, true)
  chatFrame:SetMaxLines(getScrollbackLimit())

  -- This subscription follows pooled frames because it reads self.chatFrame when the event is dispatched.
  if self.scrollbackSubscription == nil then
    self.scrollbackSubscription = Core:Subscribe(UPDATE_CONFIG, function (key)
      if key ~= "scrollbackLines" or self.chatFrame == nil then
        return
      end

      self.chatFrame:SetMaxLines(getScrollbackLimit())

      if self:ReleaseOverflowMessages() > 0 then
        self:SetScrollPosition(self.state.scrollIndex, self.state.messageOffset)
      end
    end)
  end
end

-- Alpha-zero native children still receive clicks. The replacement owns
-- paging and blank-area selection; native event receipt and filters stay alive.
function SlidingMessageFrameMixin:RetireReplacedNativeChatInput(chatFrame)
  local function disable(control)
    if not control then return end
    if control.SetMouseClickEnabled then control:SetMouseClickEnabled(false)end
    if control.SetMouseMotionEnabled then control:SetMouseMotionEnabled(false)end
    if control.EnableMouse then control:EnableMouse(false)end
    if control.EnableMouseWheel then control:EnableMouseWheel(false)end
  end
  local bar=chatFrame.ScrollBar or chatFrame.scrollBar
  if bar then
    disable(bar);disable(bar.Track);disable(bar.Thumb);disable(bar.Back);disable(bar.Forward)
    if bar.Track then disable(bar.Track.Thumb)end
  end
  disable(chatFrame.ScrollToBottomButton)
  disable(chatFrame.clickAnywhereButton)
end
function SlidingMessageFrameMixin:BridgeNativePaging(chatFrame)
  for method,direction in pairs({PageUp=-1,PageDown=1})do
    if type(chatFrame[method])=="function" then
      self:SecureHook(chatFrame,method,function()
        if self.chatFrame~=chatFrame or not self:IsShown() then return end
        Core.Components.WindowManager:PageActiveTranscript(direction,self)
      end)
    end
  end
end
function SlidingMessageFrameMixin:ConfigureNativeLayout(chatFrame)
  self:RetireReplacedNativeChatInput(chatFrame)
  self:BridgeNativePaging(chatFrame)
  _G[chatFrame:GetName().."ButtonFrame"]:Hide()

  chatFrame:SetClampRectInsets(0,0,0,0)
  chatFrame:SetClampedToScreen(false)

  if self.state.isCombatLog then
    if chatFrame.isDocked then
      chatFrame:ClearAllPoints()
    end

    local function applyCombatLogLayout()
      if not chatFrame.isDocked then
        return
      end
      local layoutParent = self:GetNativeLayoutParent()
      if Constants.ENV == "retail" then chatFrame:ClearAllPoints() end
      self.hooks[chatFrame].SetPoint(
        chatFrame,
        "TOPLEFT",
        layoutParent,
        "TOPLEFT",
        0,
        -getMessageTopInset(true)
      )
      self.hooks[chatFrame].SetPoint(
        chatFrame,
        "BOTTOMLEFT",
        layoutParent,
        "BOTTOMLEFT",
        0,
        0
      )
      self.hooks[chatFrame].SetWidth(chatFrame, self:GetNativeLayoutWidth())
    end

    Utils.hookPresentation(self, chatFrame, "SetWidth", function (_, width)
      if self:KeepDetachedNativeLayout("SetWidth", width) then
        return
      end
      self.hooks[chatFrame].SetWidth(chatFrame, self:GetNativeLayoutWidth())
    end, true)
    Utils.hookPresentation(self, chatFrame, "SetSize", function (_, width, height)
      if self:KeepDetachedNativeLayout("SetSize", width, height) then
        return
      end
      self.hooks[chatFrame].SetSize(chatFrame, self:GetNativeLayoutWidth(), height)
    end, true)
    Utils.hookPresentation(self, chatFrame, "SetPoint", function (_, ...)
      if self:KeepDetachedNativeLayout("SetPoint", ...) then
        return
      end
      applyCombatLogLayout()
    end, true)

    applyCombatLogLayout()

    if self.combatLogLayoutSubscription == nil then
      self.combatLogLayoutSubscription = Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "frameWidth" or key == "combatLogBarLayout" then
          applyCombatLogLayout()
        end
      end)
    end
  end
end

function SlidingMessageFrameMixin:InitializeScrollFrame()
  if self.gapBackground == nil then
    -- ScrollFrame children overlay the scroll child, even when their textures use BACKGROUND.
    self.gapBackground = CreateFrame("Frame", nil, self:GetParent())
    Mixin(self.gapBackground, Core.Components.GradientBackgroundMixin)
    self.gapBackground:SetAlpha(0)
    self.gapBackground:SetScript("OnUpdate", function () self:UpdateGapBackground() end)
    self:HookScript(self, "OnShow", function () self.gapBackground:Show() end)
    self:HookScript(self, "OnHide", function ()
      self.gapBackground:Hide()
      if self.state.prevEasingHandle then self:FinishSlide() end
      if self.state.guildReadingKey then self.state.pendingFirst = nil end
    end)
  end
  self.gapBackground:SetParent(self:GetParent())
  self.gapBackground:SetFrameStrata(self:GetFrameStrata())
  self.gapBackground:SetFrameLevel(math.max(0, self:GetFrameLevel() - 1))
  self.gapBackground:SetShown(self:IsShown())
  self:SetWidth(self.config.width)
  self:ClearAllPoints()
  self:SetPoint("TOPLEFT", 0, -getMessageTopInset(self.state.isCombatLog))

  -- Messages clip to the viewport; the return-to-latest overlay stays outside it.
  if self.viewport == nil then
    self.viewport = CreateFrame("Frame", nil, self)
    self.viewport:SetAllPoints()
    self.viewport:SetClipsChildren(true)
    self.viewport:EnableMouse(true)
    self.viewport:SetScript("OnMouseDown",function(_,button)
      if button=="LeftButton" then Core:GetModule("UIManager"):SelectMessageInput(self.chatFrame,true) end
    end)
  end
  if self.slider == nil then
    self.messageClip = Core.Components.TranscriptDates:CreateClip(self.viewport)
    self.slider = CreateFrame("Frame", nil, self.messageClip)
  end
  self.slider:SetWidth(self.config.width)

  -- Overlay
  if self.overlay == nil then
    self.overlay = CreateScrollOverlayFrame(self)
    self.overlay:QuickHide()
    self.overlay:SetScript("OnClickSnapFrame", function () self:SnapToBottom() end)
  end

  self:SetSlideOffset(0)
  self:UpdateViewportHeight()

  -- The wheel steps one message at a time; Shift pans within a message taller than the view.
  self:SetScript("OnMouseWheel", function (_, delta)
    Core.Components.WindowManager:AcknowledgeChatOpacity(self)
    self:CancelDynamicEditBoxLayout(true)
    if not self:ScrollTranscriptWheel(delta) then
      if IsShiftKeyDown() then
        self:SetScrollPosition(self.state.scrollIndex, self.state.messageOffset + delta * 20)
      else
        local step = delta > 0 and math.ceil(delta) or math.floor(delta)
        self:SetScrollPosition(self.state.scrollIndex + step, 0)
      end
      self:RevealScrollHistory()
    end
  end)

  Core.Components.WindowManager:RegisterTranscriptKeys(self,function(direction)self:PageTranscript(direction)end)

  -- Mouse clickthrough
  self:EnableMouse(false)

  -- Pool for the message frames
  if self.messageFramePool == nil then
    self.messageFramePool = CreateMessageLinePool(self.slider,self)
  end
end

function SlidingMessageFrameMixin:HookNativeMessages(chatFrame, chatFrameWasShown)
  local hookMessage = Constants.ENV == "retail" and self.SecureHook or self.Hook
  self:SecureHook(chatFrame, "AddMessage", function (...)
    local inserted=self.historyBuffer and self.historyBuffer:GetEntryAtIndex(1)
    local receipt=getReceivedAt(inserted) or GetServerTime()
    local person,characterKey,accountID
    local typeID=select(6,...)
    local bn=ChatTypeInfo and ChatTypeInfo.BN_WHISPER
    if bn and (not canaccessvalue or canaccessvalue(typeID)) and typeID==bn.id then
      local tp=Core:GetModule("TextProcessing")
      local character
      if tp.NativeBattleNetReceipt then
        character,characterKey,accountID=tp:NativeBattleNetReceipt(select(2,...),select(9,...))
      end
      if character then person={battleNetCharacter=character} end
    end
    if not self.state.isCombatLog then Utils.trackReceipt(chatFrame,select(2,...),receipt,nil,person) end
    local queued = self:AddLiveMessageAt(receipt, ...)
    local tab = queued and not self.state.isCombatLog and _G[chatFrame:GetName().."Tab"]
    if tab and tab.AddUnreadMessage then tab:AddUnreadMessage() end
    local wm = Core.Components.WindowManager
    local room=wm:GetChatRoom(chatFrame)
    if queued and room and room.OnNativeMessage then room:OnNativeMessage(chatFrame) end
    local whispers = Core:GetModule("Whispers", true)
    if queued and whispers and whispers.OnNativeMessage then
      local args=self.state.incomingMessages[#self.state.incomingMessages]
      if person then
        args.battleNetCharacter=person.battleNetCharacter
        args.battleNetCharacterKey,args.battleNetAccountID=characterKey,accountID
      end
      whispers:OnNativeMessage(chatFrame, select(6, ...), args)
    end
    if queued and not self.state.isCombatLog then wm:OnLiveChatMessage(chatFrame, select(6, ...)) end
  end)

  hookMessage(self, chatFrame, "Clear", function ()
    Utils.clearFrameReceipts(chatFrame)
    self:ClearMessages()
  end, true)

  if self.state.isCombatLog and type(chatFrame.BackFillMessage) == "function" then
    hookMessage(self, chatFrame, "BackFillMessage", function (...)
      local oldestEntry = self.historyBuffer and self.historyBuffer:GetEntryAtIndex(chatFrame:GetNumMessages())
      self:BackFillMessageAt(getReceivedAt(oldestEntry), ...)
    end, true)
  end

  -- PushFront receives a live entry. Keep its arrival time for buffers that
  -- supply neither a wall clock nor a client-clock timestamp.
  if self.historyBuffer and type(self.historyBuffer.PushFront)=="function" then
    hookMessage(self,self.historyBuffer,"PushFront",function(_,entry)
      if (not canaccessvalue or canaccessvalue(entry)) and type(entry)=="table" then
        if not canaccessvalue or canaccessvalue(entry.serverTime) and canaccessvalue(entry.timestamp) then
          entry.sunderUndated=nil
          if not getReceivedAt(entry) then entry.serverTime=GetServerTime() end
        end
      end
    end,true)
  end

  if self.historyBuffer and not self.state.isCombatLog then
    hookMessage(self, self.historyBuffer, "PushBack", function (_, message)
      local _,_,_,_,nativeType,nativeAccess,nativeLine,event,payload=self.chatFrame:GetMessageInfo(1)
      self:BackFillMessageAt(
        getReceivedAt(message),
        self.chatFrame,
        message.message,
        message.r,
        message.g,
        message.b,
        nativeType or message.messageType or message.typeID,
        nativeAccess or message.accessID,
        Utils.chatLineID(nativeLine or message.lineID,event,payload)
      )
    end, true)
  end

  self:HookChatFrameVisibility(chatFrame)

  chatFrame:EnableMouse(false)
  chatFrame:EnableMouseWheel(false)
  Utils.hookPresentation(self, chatFrame, "SetAlpha", function (frame)
    self.hooks[chatFrame].SetAlpha(frame, 0)
  end, true)
  chatFrame:SetAlpha(0)
  if self.state.isCombatLog or Constants.ENV == "retail" or not chatFrame.isDocked then
    if Constants.ENV ~= "retail" then
      chatFrame:SetShown(chatFrameWasShown)
    end
  else
    chatFrame:Hide()
    self:SetSunderShown(chatFrameWasShown)
  end
end

function SlidingMessageFrameMixin:LoadInitialMessages(chatFrame)
  if chatFrame == DEFAULT_CHAT_FRAME or not chatFrame.isDocked or (self.state.isCombatLog and not isCombatLogHidden()) then
    local messageCount = chatFrame:GetNumMessages()
    local firstMessage = math.max(1, messageCount - getRenderedMessageLimit() + 1)
    for i = firstMessage, messageCount do
      local text, r, g, b, typeID = chatFrame:GetMessageInfo(i)
      self:AddMessageAt(Utils.frameReceipt(chatFrame,i,messageCount,text), chatFrame, text, r, g, b, typeID)
    end
  end
end

function SlidingMessageFrameMixin:SubscribeToEvents()
  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(EDIT_BOX_LAYOUT_CHANGED, function ()
        self:UpdateDynamicEditBoxLayout()
      end),
      Core:Subscribe(MOUSE_ENTER, function ()
        -- Don't hide chats when mouse is over
        self.state.mouseOver = true
        self:CancelMessageHideTimer(true)

        if not self.state.scrollAtBottom then
          self.overlay:Show()
        end

        for _, message in ipairs(self.state.messages) do
          message:Show()
        end
      end),
      Core:Subscribe(MOUSE_LEAVE, function ()
        -- Hide chats when mouse leaves
        self.state.mouseOver = false

        if not self.state.editBoxVisible then
          self.overlay:HideDelay(Core.db.profile.chatHoldTime)
        end
        if not self.state.typing then
          self:ScheduleVisibleMessageHides()
        end
      end),
      Core:Subscribe(EDIT_BOX_VISIBILITY_CHANGED, function (visible, editBox)
        local ownEditBox = self.layoutEditBox
        if ownEditBox == nil then ownEditBox = _G.ChatFrame1EditBox end
        if not editBox or ownEditBox == editBox then self:SetTyping(visible) end
      end),
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "combatLogVisibility" and self.state.isCombatLog then
          self:ApplyCombatLogVisibility()
        end

        if key == "chatFadeInDuration" or key == "chatFadeOutDuration" or key == "chatFadeEasing" then
          for _, message in ipairs(self.state.messages) do
            message:UpdateFadeSettings()
          end
        end

        if key == "chatShowWhileTyping" then
          ---@type SunderChatEditBox?
          local editBox = self.layoutEditBox == false and nil or self.layoutEditBox or _G.ChatFrame1EditBox
          self:SetTyping(editBox and editBox.sunderEntryVisible)
        end

        if key == "chatAlwaysVisible" or key == "chatOpacity" then
          self:UpdateAlwaysVisible()
        end

        if key == "whispers" then self:ScheduleLayoutRefresh(true)end

        if key == "messageBlacklist" then
          self:ReloadMessagesFromChatFrame()
        end

        -- Main dimensions arrive through settings broadcasts, unlike detached
        -- SetLayout calls. Keep their visible viewport/rail equally immediate.
        local mainSizeChanged = (key == "frameWidth" and not self.layoutWidth) or (key == "frameHeight" and not self.layoutHeight)
        if mainSizeChanged and self:IsShown() then
          self:RefreshLayoutGeometry()
        end

        if key == "editBoxEasing" and self.state.editBoxEasingHandle then
          self:UpdateDynamicEditBoxLayout()
        end

        if (
          key == "font" or
          key == "messageFontSize" or
          (mainSizeChanged and (key == "frameWidth" or not self:IsShown())) or
          key == "textLeftPadding" or
          key == "bodyPadding" or
          key == "messageLeading" or
          key == "messageLinePadding" or
          key == "indentWordWrap" or
          key == "iconTextureYOffset" or
          key == "emojiDisplay" or
          key == "timestampDisplay" or
          (key == "combatLogBarLayout" and self.state.isCombatLog)
        ) then
          self:ScheduleLayoutRefresh(
            key == "iconTextureYOffset" or
            key == "messageFontSize" or
            key == "emojiDisplay" or
            key == "timestampDisplay"
          )
        end

        if key == "chatBackgroundColor" or key == "backgroundFade" then
          self.gapBackground.sunderColor = nil
          for _, message in ipairs(self.state.messages) do
            message:UpdateTextures()
          end
        end
      end)
    }
  end
end

function SlidingMessageFrameMixin:Init(chatFrame)
  local chatFrameWasShown = chatFrame:IsShown()
  self:ResetForChatFrame(chatFrame)
  self:ConfigureScrollback(chatFrame)
  self:ConfigureNativeLayout(chatFrame)
  self:InitializeScrollFrame()
  self:HookNativeMessages(chatFrame, chatFrameWasShown)
  self:LoadInitialMessages(chatFrame)
  self:SubscribeToEvents()
end
