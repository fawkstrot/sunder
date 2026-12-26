local Core, Constants, Utils = unpack(select(2, ...))
local L = Core.Translate or string.format
local UIManager = Core:GetModule("UIManager")

local CreateChatDock = Core.Components.CreateChatDock
local CreateChatTab = Core.Components.CreateChatTab
local CreateCombatLogBar = Core.Components.CreateCombatLogBar
local CreateDetachedChatDock = Core.Components.CreateDetachedChatDock
local CreateEditBox = Core.Components.CreateEditBox
local CreateMainContainerFrame = Core.Components.CreateMainContainerFrame
local CreateMoverFrame = Core.Components.CreateMoverFrame
local CreateSlidingMessageFramePool = Core.Components.CreateSlidingMessageFramePool

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local BNToastFrame = BNToastFrame
local ChatAlertFrame = ChatAlertFrame
local ChatFrameChannelButton = ChatFrameChannelButton
local ChatFrameMenuButton = ChatFrameMenuButton
local C_Timer = C_Timer
local CreateFrame = CreateFrame
local GetCVar = C_CVar and C_CVar.GetCVar or GetCVar
local NUM_CHAT_WINDOWS = NUM_CHAT_WINDOWS
local QuickJoinToastButton = QuickJoinToastButton
local SetCVar = C_CVar and C_CVar.SetCVar or SetCVar
local UIParent = UIParent
-- luacheck: pop

----
-- UIManager Module
function UIManager:OnInitialize()
  self.state = {windows = {}}
  self.pendingFrames = {}
  self.renderScheduled = false
end

function UIManager:GetChatWindow(chatFrame)
  local window = chatFrame and self.state.windows[chatFrame:GetName()] or nil
  return window and window.active and window or nil
end

function UIManager:GetSlidingMessageFrame(chatFrame)
  local window = self:GetChatWindow(chatFrame)
  return window and window.slidingMessageFrame or nil
end

function UIManager:GetVisibleSlidingMessageFrame(preferredChatFrame)
  local preferred = self:GetSlidingMessageFrame(preferredChatFrame)
  if preferred and preferred.PreviewAnimations and preferred:IsShown() then
    return preferred
  end

  for _, window in pairs(self.state.windows) do
    if window.active and window.slidingMessageFrame.PreviewAnimations and window.slidingMessageFrame:IsShown() then
      return window.slidingMessageFrame
    end
  end
end

local function readable(value)
  return (not _G.issecretvalue or not issecretvalue(value))
    and (not _G.canaccessvalue or canaccessvalue(value))
end

local function inputValue(input,method,key)
  if input[method] then return input[method](input) end
  if input.GetAttribute then return input:GetAttribute(key) end
end

-- IM deactivation clears the draft and can reset a manual /w to the room.
-- Restore only a cleared field. Never put text into another editor.
function UIManager:PreserveEditorDraft(input)
  local text=input:GetText()
  if not readable(text) or not text or text=="" then return end
  local kind=inputValue(input,"GetChatType","chatType")
  if not readable(kind) then return end
  local private=kind=="WHISPER" or kind=="BN_WHISPER"
  local target=private and inputValue(input,"GetTellTarget","tellTarget")
  if not readable(target) then return end
  local cursor=input.GetCursorPosition and input:GetCursorPosition()
  return function()
    local now=input:GetText()
    if not readable(now) or now~="" then return end
    local current=inputValue(input,"GetChatType","chatType")
    if not readable(current) then return end
    if private and target then
      local actual=inputValue(input,"GetTellTarget","tellTarget")
      if not readable(actual) then return end
      if actual~=target then
        if input.SetTellTarget then input:SetTellTarget(target) else input:SetAttribute("tellTarget",target) end
      end
    end
    if kind and current~=kind then
      if input.SetChatType then input:SetChatType(kind) else input:SetAttribute("chatType",kind) end
    end
    input:SetText(text)
    if readable(cursor) and cursor and input.SetCursorPosition then
      input:SetCursorPosition(cursor)
    end
  end
end

-- Retire just the editor owned by the outgoing body before claiming another.
local function parkEditor(input)
  if not input or (InCombatLockdown() and input:IsProtected()) then return end
  local util=_G.ChatFrameUtil
  -- SAY is also Blizzard's initial placeholder. Remember an intentional
  -- /say across parking without storing the message or the recipient.
  local active=util and util.GetActiveWindow and util.GetActiveWindow()==input and util.DeactivateChat
  local focused=active or input:HasFocus()
  if focused then
    local kind=inputValue(input,"GetChatType","chatType")
    input.sunderParkedChannel=readable(kind) and kind or nil
  end
  if active then
    local restore=UIManager:PreserveEditorDraft(input)
    util.DeactivateChat(input)
    if restore then restore() end
  elseif focused then
    input:ClearFocus()
  end
  if input:IsShown() then input:Hide() end
end

function UIManager:ParkNativeGroupEditor(window)
  local input = self:GetLayoutEditBox(window)
  if input and input.sunderParent == window.detachedLayout.container then parkEditor(input) end
  if self.inputFrame == window.chatFrame then self.inputFrame = nil end
end

-- The focused editor may be a borrowed native reply box. Retire it while
-- its current owner is still visible, before IM's OnHide can erase text.
function UIManager:ParkWindowEditor(window)
  local input=window and self:GetLayoutEditBox(window)
  if input and (input:IsShown() or input:HasFocus()) then parkEditor(input) end
end

function UIManager:ParkGroupMessageInput(frame)
  self:ParkWindowEditor(self:GetChatWindow(frame))
  self:ReleaseMessageInput(frame)
end

-- Keep the native receiver and selected dock frame intact. Only the
-- presentation directly parented to main chat yields to a room.
function UIManager:RefreshRoomTabPresentation()
  local dock=_G.GENERAL_CHAT_DOCK
  if not dock or not self.container or self.refreshingRoomTab then return end
  self.refreshingRoomTab=true
  local active=Core.Components.WindowManager.activeRoomTab
  for _,frame in ipairs(dock.DOCKED_CHAT_FRAMES or {}) do
    local window=self:GetChatWindow(frame)
    local renderer=window and window.slidingMessageFrame
    if renderer and renderer:GetParent()==self.container then
      local selected=not active and dock.selected==frame
      if not selected then
        local input=self:GetLayoutEditBox(window)
        if input and input.sunderParent==self.container then parkEditor(input) end
      end
      if renderer.nativeCombatLog then
        renderer:ApplyCombatLogVisibility(selected)
      else
        renderer:SetShown(selected and not (frame==_G.ChatFrame2 and Core.db.profile.combatLogHidden))
      end
    end
  end
  if self.combatLogBar then self.combatLogBar:UpdateVisibility() end
  if self.dock and self.dock.UpdateTabVisualStates then self.dock:UpdateTabVisualStates() end
  self.refreshingRoomTab=nil
end

function UIManager:CanSelectMessageInput()
  if Core.sunderMoverUnlocked or Core.sunderEllesmereEditing then return false end
  local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if not focus then return true end
  for _,window in pairs(self.state.windows) do
    if window.active and window.editBox==focus then return true end
  end
  return false
end

-- Surface clicks choose the next Enter destination without opening the editor.
function UIManager:SelectMessageInput(chatFrame,plainClick)
  if plainClick and ((IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown())) then return false end
  if not self:GetChatWindow(chatFrame) or not self:CanSelectMessageInput() then return false end
  local whispers=Core:GetModule("Whispers",true)
  if whispers and whispers.IsWhisper and whispers:IsWhisper(chatFrame)
    and whispers.records and whispers.records[chatFrame] and whispers:Settings().enabled then
    return not not whispers:SelectConversation(chatFrame,false)
  end
  return self:ClaimMessageInput(chatFrame)
end

local function nativeInputGuard(self,frame)
  local window=self:GetChatWindow(frame)
  if not window or not window.editBox or not frame.isDocked then return end
  local editor,kind=window.editBox,frame.chatType
  local whispers=Core:GetModule("Whispers",true)
  local guard,recipient
  if whispers and whispers:IsWhisper(frame) then
    if whispers.records and whispers.records[frame] then
      guard=whispers:ConversationGuard(frame)
    else
      recipient=select(2,whispers:GetInputDestination(frame))
      if not recipient then return end
    end
  end
  return function()
    return frame.isDocked and self:GetChatWindow(frame)==window and window.editBox==editor
      and frame.chatType==kind and (not guard or guard())
      and (not recipient or recipient==select(2,whispers:GetInputDestination(frame)))
  end,editor
end

-- Bracket the native tab click without changing Blizzard's click or input
-- handlers. In IM mode the click can also show a box under the active room.
function UIManager:PreserveNativeDraft(frame)
  local current,editor=nativeInputGuard(self,frame)
  if not current then return end
  local restore=self:PreserveEditorDraft(editor)
  local wm=Core.Components.WindowManager
  local function finish()
    if not current() then return end
    if wm.activeRoomTab and editor.sunderParent==self.container then parkEditor(editor) end
    if restore then restore() end
  end
  return function()
    if InCombatLockdown() and editor:IsProtected() then
      if restore then wm:DeferNativeDraft(editor,finish) end
    else
      finish()
    end
  end
end

-- Blizzard selects the native receiver immediately, even when combat
-- delays the body swap. Respect slot reuse and newer input selections.
function UIManager:DeferredNativeInput(frame)
  local valid=nativeInputGuard(self,frame)
  if not valid then return end
  local previous=self.inputFrame
  return function()
    if GENERAL_CHAT_DOCK.selected~=frame or not valid() or not self:IsMessageInputAvailable(frame) then return end
    -- Without input bindings, releasing the room claims General as a
    -- fallback. Preserve an actual newer choice in another window.
    local current=self.inputFrame
    local fallback=not self.chatInputBindingsInstalled and current==_G.ChatFrame1
    if current and current~=previous and current~=frame and not fallback then return end
    self:SelectMessageInput(frame)
  end
end

-- An account label can be shared by several people. Only the current
-- account ID establishes a match, even for two identical labels.
local function matches(kind,target,actual)
  if not readable(target) or not readable(actual) then return false end
  if kind=="BN_WHISPER" then
    if type(actual)=="string" and actual:find("|K",1,true)
      or type(target)=="string" and target:find("|K",1,true) then return false end
    local id=Utils.battleNetAccountID(target)
    return id~=nil and id==Utils.battleNetAccountID(actual)
  end
  return type(target)=="string" and target~="" and not target:find("|K",1,true)
    and Utils.sameWhisperTarget(kind,target,actual)
end

function UIManager:InputMatchesDestination(input,kind,target)
  local current=inputValue(input,"GetChatType","chatType")
  if not readable(current) or not readable(kind) or not kind or current~=kind then return false end
  if kind~="WHISPER" and kind~="BN_WHISPER" then return true end
  return matches(kind,target,inputValue(input,"GetTellTarget","tellTarget"))
end

-- A native box may keep another recipient after a temporary reply layout
-- is released. Preserve that address along with the draft. An unfocused
-- empty field can safely resume its room default.
function UIManager:InputChannelPolicy(input,kind,target,activating)
  if not readable(kind) or not kind or not readable(target) then return end
  local text=input:GetText()
  if not readable(text) then return end
  if not input.GetChatType and not input.GetAttribute then return "default" end
  local current=inputValue(input,"GetChatType","chatType")
  if not readable(current) then return end
  local private=current=="WHISPER" or current=="BN_WHISPER"
  local actual
  if private then
    actual=inputValue(input,"GetTellTarget","tellTarget")
    if not readable(actual) then return end
  end
  local focused=not activating and input:HasFocus()
  if not text or text=="" then
    input.sunderParkedChannel=nil
    if not focused then return "default" end
  elseif input.sunderParkedChannel~=current then
    input.sunderParkedChannel=nil
  end
  if private then
    if not actual or actual=="" then return end
    if kind~=current or not matches(kind,target,actual) then return "preserve" end
  elseif current and current~=kind and (focused or current~="SAY" or input.sunderParkedChannel) then
    return "preserve"
  end
  return "default"
end

function UIManager:ApplyMessageInputDestination(frame,input,phase)
  local room=Core.Components.WindowManager:GetChatRoom(frame)
  if room then
    if room.CanSend and not room:CanSend() then return false end
    local policy=room:ApplyInputChannel(input,phase=="activated")
    if policy=="preserve" or policy==false then return policy=="preserve",policy end
  else
    local whispers=Core:GetModule("Whispers",true)
    if not whispers or not whispers.GetInputDestination or not whispers:IsWhisper(frame) then return true end
    local kind,target=whispers:GetInputDestination(frame)
    if not readable(kind) or not kind or not readable(target) or not target or target=="" then return false end
    if phase or input.sunderChatFrame then
      local policy=self:InputChannelPolicy(input,kind,target,phase=="activated")
      if policy~="default" then return policy=="preserve",policy end
    end
    if input.SetChatType then input:SetChatType(kind) else input:SetAttribute("chatType",kind) end
    if input.SetStickyType then input:SetStickyType(kind) else input:SetAttribute("stickyType",kind) end
    if input.SetTellTarget then input:SetTellTarget(target) else input:SetAttribute("tellTarget",target) end
  end
  if input.UpdateHeader then input:UpdateHeader() end
  return true
end

function UIManager:NeedsRoomEditor(frame)
  return frame and frame==_G.ChatFrame3 and Core.Components.WindowManager:GetChatRoom(frame)
    and (_G.IsVoiceTranscription and IsVoiceTranscription(frame) or frame.editBox and frame.editBox.disableActivate)
end

function UIManager:ClaimMessageInput(frame)
  local window=self:GetChatWindow(frame)
  local input=window and self:GetLayoutEditBox(window)
  if not input or not self:CanSelectMessageInput()
    or (InCombatLockdown() and input:IsProtected()) then return false end
  if self:NeedsRoomEditor(frame) then
    if not self:IsMessageInputAvailable(frame) then return false end
    -- An explicit click selects the next Enter. Lease only on activation.
    self.inputFrame=frame
    return true
  end
  if input.disableActivate then return false end
  local applied,policy=self:ApplyMessageInputDestination(frame,input,"claim")
  if not applied then
    if frame.chatType=="BN_WHISPER" then self.inputFrame=frame end
    return false
  end
  self.inputFrame=frame
  _G.SELECTED_CHAT_FRAME=frame
  if not self.chatInputBindingsInstalled and policy~="preserve" then
    local util=_G.ChatFrameUtil
    local setLast=util and util.SetLastActiveWindow or _G.ChatEdit_SetLastActiveWindow
    if setLast then
      local restore=self:PreserveEditorDraft(input)
      setLast(input)
      if restore then restore() end
      if self:GetLayoutEditBox(window)==input then self:ApplyMessageInputDestination(frame,input,"claim") end
    end
  end
  return true
end

function UIManager:IsMessageInputAvailable(frame)
  local window=self:GetChatWindow(frame)
  if not window or not window.editBox or window.editBox.disableActivate and not self:NeedsRoomEditor(frame) then return false end
  if frame==_G.ChatFrame1 then return true end
  local room=Core.Components.WindowManager:GetChatRoom(frame)
  if room then
    local host=room.room
    return host and host.hub:IsShown() and not host.minimized
      and not (host.tabGroup and Core.Components.WindowManager:IsParked(host))
      and (not host.tabMinimized or host==Core.Components.WindowManager.activeRoomTab)
      and (not room.CanSend or room:CanSend())
  end
  local whispers=Core:GetModule("Whispers",true)
  if whispers and whispers.IsMessageInputAvailable and whispers:IsWhisper(frame) then
    return whispers:IsMessageInputAvailable(frame)
  end
  return window.slidingMessageFrame and window.slidingMessageFrame:IsVisible()
end

function UIManager:OpenMessageInput(frame,command)
  local window=self:GetChatWindow(frame)
  local input=window and window.editBox
  local voice=self:NeedsRoomEditor(frame)
  if not input or input.disableActivate and not voice or (InCombatLockdown() and input:IsProtected()) then return false end
  -- ActivateChat deactivates the previous editor, which clears IM drafts.
  local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if focus and focus~=self:GetLayoutEditBox(window) then return false end
  local whispers=Core:GetModule("Whispers",true)
  if voice then
    if not self:IsMessageInputAvailable(frame) or not whispers or InCombatLockdown() then return false end
    input=window.replyEditBox or whispers:BorrowRoomEditor(window)
    if not input or input.disableActivate then return false end
  end
  if not self:GetLayoutEditBox(window) then
    -- A just-sent General reply can be waiting for the focus-loss fade.
    -- Release only the idle, empty loan before reclaiming slash entry.
    local text=input:GetText()
    if input:HasFocus() or not readable(text) or text~="" then return false end
    whispers:ReleaseReplyEditor(input,true)
    if self:GetLayoutEditBox(window)~=input then return false end
    if frame==_G.ChatFrame1 and input.ResetChatTypeToSticky then input:ResetChatTypeToSticky() end
  end
  local wm=Core.Components.WindowManager
  if frame==_G.ChatFrame1 and wm.activeRoomTab then
    wm:LeaveRoomTab()
    if wm.activeRoomTab then return false end
  end
  if window.replyEditBox and not voice then
    if window.replyEditBox:HasFocus() then return true end
    whispers:ReleaseReplyEditor(window.replyEditBox,true)
  end
  if self:GetLayoutEditBox(window)~=input then return false end
  local util=_G.ChatFrameUtil
  local activate=util and util.ActivateChat or _G.ChatEdit_ActivateChat
  local open=util and util.OpenChat or _G.ChatEdit_OpenChat
  if not activate and not open then return false end
  if command then
    -- A pending slash replaces the entire field on Blizzard's next
    -- update. Resume a parked General draft instead of overwriting it.
    local text=input:GetText()
    if not readable(text) then return false end
    command=text==""
  end
  local applied,policy=self:ApplyMessageInputDestination(frame,input,"claim")
  if not applied then return false end
  if not activate then
    open(command and "/" or nil,frame)
    return true
  end
  _G.SELECTED_CHAT_FRAME=voice and input.sunderChatFrame or frame
  activate(input)
  if policy~="preserve" and self:GetLayoutEditBox(window)==input then
    self:ApplyMessageInputDestination(frame,input,"activated")
  end
  if command then
    -- Use the same pending text path as Blizzard's slash binding.
    input.text="/"
    input.setText=1
    input.desiredCursorPosition=nil
  end
  return true
end

function UIManager:HandleChatInputBinding(command)
  local util=_G.ChatFrameUtil
  local override=util and util.GetChatFocusOverride and util.GetChatFocusOverride() or _G.CHAT_FOCUS_OVERRIDE
  if override and (not command or override.supportsSlashCommands) then
    local open=util and util.OpenChat or _G.ChatEdit_OpenChat
    if open then open(command and "/" or nil) end
    return
  end
  if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
  local frame=not command and self.inputFrame or nil
  local controller=frame and frame.sunderInputController
  if controller then
    if controller:IsRoomConversationVisible() then controller:OpenRoomInput();return end
    self.inputFrame,frame=nil,nil
  end
  if frame and frame.inUse and frame.chatType=="BN_WHISPER" then
    local whispers=Core:GetModule("Whispers",true)
    if whispers and whispers:IsConversationDisplayed(frame,true) and not whispers:GetInputDestination(frame) then
      Core:GetModule("Config"):Print(L("Battle.net recipient unavailable. Reopen the conversation from Friends."))
      return
    end
  end
  if frame and not self:IsMessageInputAvailable(frame) then
    self:ReleaseMessageInput(frame)
    frame=nil
  end
  self:OpenMessageInput(frame or _G.ChatFrame1,command)
end

function _G.SunderOpenChatInput(command)
  UIManager:HandleChatInputBinding(command)
end

function UIManager:InstallChatInputBindings()
  -- The two stock actions share the last-active editor. Route their existing
  -- keys for this session and leave Blizzard's chat functions and saved keys intact.
  if not (GetBindingKey and SetOverrideBinding and ClearOverrideBindings)
    or not (_G.ChatFrameUtil and _G.ChatFrameUtil.ActivateChat) then return end
  if not self.chatInputBinding then
    local owner=CreateFrame("Frame")
    self.chatInputBinding=owner
    owner:RegisterEvent("UPDATE_BINDINGS")
    owner:SetScript("OnEvent",function()self:InstallChatInputBindings()end)
  end
  local owner=self.chatInputBinding
  if InCombatLockdown() then
    owner:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  owner:UnregisterEvent("PLAYER_REGEN_ENABLED")
  ClearOverrideBindings(owner)
  local function bind(action,...)
    for index=1,select("#",...) do
      local key=select(index,...)
      if key and key~="" then
        SetOverrideBinding(owner,false,key,action)
      end
    end
  end
  bind("SUNDER_OPEN_CHAT",GetBindingKey("OPENCHAT"))
  bind("SUNDER_OPEN_CHAT_SLASH",GetBindingKey("OPENCHATSLASH"))
  self.chatInputBindingsInstalled=true
end

-- Retire an unavailable room as the next Enter destination without moving drafts.
function UIManager:ReleaseMessageInput(frame)
  if not frame or (self.inputFrame~=frame and _G.SELECTED_CHAT_FRAME~=frame) then return end
  if self.inputFrame==frame then self.inputFrame=nil end
  local window=self:GetChatWindow(frame)
  local input=window and self:GetLayoutEditBox(window)
  if input and Core.Components.WindowManager.activeRoomTab and input:HasFocus() then
    parkEditor(input)
  elseif input and input:HasFocus() and not (InCombatLockdown() and input:IsProtected()) then
    input:ClearFocus()
  end
  if _G.SELECTED_CHAT_FRAME==frame then
    _G.SELECTED_CHAT_FRAME=_G.ChatFrame1
    if not self.chatInputBindingsInstalled and _G.ChatFrame1 and frame~=_G.ChatFrame1 then
      self:ClaimMessageInput(_G.ChatFrame1)
    end
  end
end

function UIManager:DockWindow(frame,passive)
  if not frame or frame.isDocked then return end
  if Core.Components.WindowManager:NativeCombatBlocked(frame)then
    Core:GetModule("Config"):Print(L("Return this window to General after combat."));return
  end
  if not FCF_DockFrame then Core:GetModule("Config"):Print(L("This client cannot dock this window."));return end
  FCF_DockFrame(frame)
  if not frame.isDocked then return end
  Core.Components.WindowManager:ForgetWindowSize(frame:GetName())
  if not passive and FCF_SelectDockFrame then FCF_SelectDockFrame(frame)end
  self:ScheduleChatFrameLayout(frame)
end

function UIManager:CreateChatWindow(chatFrame, temporary)
  local existing = self:GetChatWindow(chatFrame)
  if existing then
    return existing
  end

  local slidingMessageFrame
  if Core.Components.CanHostNativeCombatLog and Core.Components.CanHostNativeCombatLog(chatFrame) then
    slidingMessageFrame = Core.Components.CreateNativeCombatLog(self.container, chatFrame)
  else
    slidingMessageFrame = self.slidingMessageFramePool:Acquire()
    slidingMessageFrame:Init(chatFrame)
  end
  local window = self.state.windows[chatFrame:GetName()] or {}
  window.active = true
  window.chatFrame = chatFrame
  window.slidingMessageFrame = slidingMessageFrame
  window.tab = CreateChatTab(slidingMessageFrame, self.dock)
  window.editBox = nil
  window.temporary = not not temporary
  window.searchIdentity = temporary and {} or nil -- The window and its frame can both be reused.
  self.state.windows[chatFrame:GetName()] = window
  return window
end

function UIManager:CreateChatEditBox(window)
  if window == nil or window.editBox then
    return window and window.editBox or nil
  end
  local nativeEditBox = window.chatFrame.editBox or _G[window.chatFrame:GetName().."EditBox"]
  if not nativeEditBox then return nil end

  local editBox = CreateEditBox(self.container, nativeEditBox, false)
  window.editBox = editBox
  editBox.sunderChatFrame = window.chatFrame
  if self.moverFrame and window.chatFrame ~= _G.ChatFrame1 then
    self.moverFrame:AddBoundsRegion(editBox, function ()
      return window.active and window.chatFrame.isDocked and editBox.sunderEntryVisible
    end)
  end
  self.container:AddHoverRegion(editBox)
  self.container:AddHoverRegion(editBox.dynamicMessageArea)
  return editBox
end

function UIManager:ReleaseChatWindow(chatFrame)
  local window = self:GetChatWindow(chatFrame)
  if window == nil or not window.temporary then
    return false
  end

  local slidingMessageFrame = window.slidingMessageFrame
  self.pendingFrames[slidingMessageFrame] = nil
  local layout=window.detachedLayout
  if layout and layout.container.mainBodyClipped then layout.dock:ResetDetachedCollapse() end
  if slidingMessageFrame.transcriptHeader then slidingMessageFrame.transcriptHeader:Release() end
  self.slidingMessageFramePool:Release(slidingMessageFrame)
  if layout then
    layout.container:Hide()
    Core.Components.WindowManager:RegisterChatOpacity(layout.container)
  end
  window.active = false
  Core.Components.WindowManager:ForgetWindowSize(chatFrame:GetName())
  window.slidingMessageFrame = nil
  window.tab = nil
  window.editBox = nil
  return true
end

function UIManager:RefreshDetachedLayoutSize(window, width, height)
  local renderer=window and window.slidingMessageFrame
  local layout=window and window.detachedLayout
  local native=window and window.chatFrame
  if not renderer or not layout or native.isDocked or renderer.chatFrame~=native
    or renderer.detachedContainer~=layout.container or renderer:GetParent()~=layout.container then return end
  -- Anchors already reflect the drag. A deferred OnSizeChanged would leave
  -- the previous title across the actions until the next frame.
  local dock=layout.dock
  local controls=dock and dock.windowControls
  if controls and controls.fitMainActions and not (dock.collapseHost and dock.collapseHost.tabGroup) then
    controls.fitMainActions()
  end
  renderer:SetLayoutSize(width,height)
  if self.combatLogBar and self.combatLogBar.slidingMessageFrame==renderer then self.combatLogBar:UpdateLayout()end
end

function UIManager:CreateDetachedLayout(window)
  local chatFrame = window.chatFrame
  local container = CreateFrame("Frame", nil, UIParent)
  container:SetPoint("TOPLEFT", chatFrame, "TOPLEFT", 0, Constants.DOCK_HEIGHT)
  container:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT")
  container:SetFrameStrata(chatFrame:GetFrameStrata())
  container:SetFrameLevel(chatFrame:GetFrameLevel() + 1)
  local wm = Core.Components.WindowManager
  wm:RegisterChatOpacity(container, wm:NativeChatOpacityID(chatFrame))

  local layout = {
    chatFrame = chatFrame,
    container = container,
    dock = CreateDetachedChatDock(container, window.tab),
  }
  window.detachedLayout = layout
  self.container:AddHoverRegion(container)

  container:SetScript("OnSizeChanged", function ()
    if container.mainBodyClipped then return end
    self:RefreshDetachedLayoutSize(window, container:GetWidth(), container:GetHeight())
  end)
  -- The native frame is the size owner. Anchored shell notifications can arrive
  -- later; do not leave the content at its last explicit layout dimensions.
  chatFrame:HookScript("OnSizeChanged", function(frame)
    self:RefreshDetachedLayoutSize(window, frame:GetWidth(), frame:GetHeight() + Constants.DOCK_HEIGHT)
  end)
  wm:RegisterNativeSurface(container,layout.dock)
  return layout
end

function UIManager:RefreshChatFrameLayout(chatFrame)
  local window = self:GetChatWindow(chatFrame)
  if window == nil then
    return
  end

  if window.slidingMessageFrame.RetireReplacedNativeChatInput then window.slidingMessageFrame:RetireReplacedNativeChatInput(chatFrame)end
  local wm = Core.Components.WindowManager
  local room=wm:GetChatRoom(chatFrame)
  local layout = window.detachedLayout
  local host = layout and layout.dock.collapseHost
  if host and host.tabGroup and (chatFrame.isDocked or room or not wm:NativeGroupValid(host)) then
    wm:RemoveGroupMember(host)
  end
  if layout and chatFrame.isDocked and layout.container.mainBodyClipped then layout.dock:ResetDetachedCollapse() end
  if room and room.LayoutWindow and room:LayoutWindow(window) then
    if layout then wm:RegisterChatOpacity(layout.container) end
    return
  end
  local whispers = Core:GetModule("Whispers", true)
  if whispers and whispers.LayoutWindow and whispers:LayoutWindow(window) then
    if layout then wm:RegisterChatOpacity(layout.container) end
    return
  end
  local slidingMessageFrame = window.slidingMessageFrame
  local editBox = self:GetLayoutEditBox(window)
  if chatFrame.isDocked then
    if window.tab then
      local hidden = window.tab.sunderSoloHidden
      window.tab.sunderGroupHost,window.tab.sunderSoloHidden = nil,nil
      if hidden then window.tab:Show() end
    end
    if layout and wm.ForgetWindowSize then wm:ForgetWindowSize(chatFrame:GetName()) end
    if layout then wm:RegisterChatOpacity(layout.container) end
    if editBox then
      editBox:SetSunderParent(self.container, false)
    end
    slidingMessageFrame:SetLayout(self.container, nil, nil, editBox, nil)
    if self.combatLogBar and self.combatLogBar.slidingMessageFrame == slidingMessageFrame then
      self.combatLogBar:SetSunderParent(self.container, false, self.dock)
    end
    self.dock:UpdateTabOrder()
    return
  end

  if not InCombatLockdown() then
    Core.Components.WindowManager:ApplyNativeWindowMinimums(chatFrame)
    local width,height=Core.Components.WindowManager:ClampNativeWindowSize(chatFrame:GetWidth(),chatFrame:GetHeight())
    if width~=chatFrame:GetWidth() or height~=chatFrame:GetHeight() then chatFrame:SetSize(width,height) end
  end
  if layout == nil then
    layout = self:CreateDetachedLayout(window)
  else
    wm:RegisterChatOpacity(layout.container, wm:NativeChatOpacityID(chatFrame))
    layout.dock:SetTab(window.tab)
  end

  if chatFrame.buttonFrame and chatFrame.buttonFrame.minimizeButton then
    chatFrame.buttonFrame.minimizeButton:Hide()
  end

  if editBox then
    editBox:SetSunderParent(layout.container, true)
  end

  slidingMessageFrame:SetLayout(
    layout.container,
    layout.container:GetWidth(),
    layout.container.mainBodyClipped and chatFrame:GetHeight()+Constants.DOCK_HEIGHT or layout.container:GetHeight(),
    editBox or false,
    layout.container
  )
  if self.combatLogBar and self.combatLogBar.slidingMessageFrame == slidingMessageFrame then
    self.combatLogBar:SetSunderParent(layout.container, true, layout.dock)
  end
  local detached = layout.dock.collapseHost
  if detached and detached.tabGroup then
    wm:GroupRefresh(detached)
  elseif detached and wm.ScheduleGroupRestore and wm:NativeGroupValid(detached) then
    wm:ScheduleGroupRestore()
  end
  self.dock:UpdateTabOrder()
end

function UIManager:ScheduleChatFrameLayout(chatFrame)
  if chatFrame == nil or self.layoutUpdates[chatFrame] then
    return
  end

  self.layoutUpdates[chatFrame] = true
  C_Timer.After(0, function ()
    self.layoutUpdates[chatFrame] = nil
    self:RefreshChatFrameLayout(chatFrame)
  end)
end

function UIManager:QueueFrameForUpdate(slidingMessageFrame)
  if slidingMessageFrame == nil or self.renderFrame == nil then
    return
  end

  self.pendingFrames[slidingMessageFrame] = true
  if not self.renderScheduled then
    self.renderScheduled = true
    self.renderFrame:SetScript("OnUpdate", self.renderOnUpdate)
  end
end

function UIManager:ProcessPendingFrames()
  self.renderScheduled = false
  self.renderFrame:SetScript("OnUpdate", nil)

  local pendingFrames = self.pendingFrames
  self.pendingFrames = {}
  for slidingMessageFrame in pairs(pendingFrames) do
    if slidingMessageFrame.chatFrame then
      slidingMessageFrame:OnFrame()
    end
  end

  if next(self.pendingFrames) and not self.renderScheduled then
    self.renderScheduled = true
    self.renderFrame:SetScript("OnUpdate", self.renderOnUpdate)
  end
end

-- The native dock owns selection and filters. Only its presentation changes.
function UIManager:RefreshMainResizeGrips()
  local movable = Core.Components.WindowManager:CanMove(self.mainControls:HubSettings())
  local visible = movable and not self.container.mainBodyClipped
  self.mainResize:SetShown(visible)
  self.moverFrame.resizeHandle:SetShown(visible)
end

function UIManager:SetMainMinimized(minimized, instant, edge)
  local root, dock, host = self.container, self.dock, self.mainControls
  local wm = Core.Components.WindowManager
  local expandedHeight = Core.db.profile.frameHeight
  local target = minimized and dock:GetHeight() or expandedHeight
  local from = root:GetHeight()
  local previous = host.collapsedEdge
  self.mainResize:FinishResize()
  self.moverFrame.resizeHandle:FinishResize()
  self.moverFrame:StopDragging()
  local settings=host:HubSettings()
  if minimized and edge then settings.minimizeEdge=edge end
  if minimized then host.collapsedEdge=settings.minimizeEdge or "TOP" end
  local shift = wm:RetargetHeight(root,previous,host.collapsedEdge,from,expandedHeight,instant)
  root.mainBottomAnchored=(minimized or root.mainBodyClipped) and host.collapsedEdge=="BOTTOM"
  wm:AnchorMainContainer(root,self.moverFrame)
  if host.minimized~=minimized then dock:ScheduleTabOrder() end
  host.minimized = minimized
  host:HubSettings().minimized = minimized
  if minimized then
    local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.sunderParent == root and focus.ClearFocus then focus:ClearFocus() end
  end
  dock.mainMinimized = minimized
  dock:QuickShow()
  root.mainBodyHidden = false
  root.mainBodyClipped = true
  root:SetClipsChildren(true)
  if not minimized and wm.activeRoomTab then wm:RefreshRoomTabBody() end
  self:RefreshMainResizeGrips()
  if self.combatLogBar then self.combatLogBar:UpdateVisibility() end
  wm:ApplyNativeSurface(root, dock)
  wm:RefreshRoomActions(host)
  local function finish()
    root.mainBodyClipped = minimized
    root.mainBodyHidden = minimized
    root:SetHeight(minimized and dock:GetHeight() or Core.db.profile.frameHeight)
    if not minimized then host.collapsedEdge=nil end
    if not minimized and root.mainBottomAnchored then
      root.mainBottomAnchored=false
      wm:AnchorMainContainer(root,self.moverFrame)
    end
    root:SetClipsChildren(minimized)
    if wm.activeRoomTab then wm:RefreshRoomTabBody() end
    self:RefreshMainResizeGrips()
    if self.combatLogBar then self.combatLogBar:UpdateVisibility() end
    wm:ApplyNativeSurface(root, dock)
    if not minimized then dock:UpdateAutomaticVisibility() end
    wm:WindowControlsChanged()
  end
  if instant then finish(); return end
  wm:AnimateHeight(root, from, target, function(height)
    if shift~=0 then wm:AnchorMainContainer(root,self.moverFrame) end
    root:SetHeight(height)
  end, finish)
end

function UIManager:ToggleMainMaximized()
  local wm, profile = Core.Components.WindowManager, Core.db.profile
  local host = self.mainControls
  if InCombatLockdown() or not wm:CanMove(host:HubSettings()) then return end
  self:SetMainMinimized(false, true)
  local restore = profile.mainChatRestore
  if restore then
    profile.frameWidth, profile.frameHeight = restore.width, restore.height
    profile.positionAnchor = restore.anchor
    profile.mainChatRestore = nil
  else
    local width, height = wm:MaximizedSize(100)
    local anchor = profile.positionAnchor
    profile.mainChatRestore = {width=profile.frameWidth, height=profile.frameHeight,
      anchor={point=anchor.point,xOfs=anchor.xOfs,yOfs=anchor.yOfs},
      maximizedWidth=width, maximizedHeight=height}
    profile.frameWidth, profile.frameHeight = width, height
    profile.positionAnchor = {point="CENTER", xOfs=0, yOfs=0}
  end
  for _,key in ipairs({"frameWidth","frameHeight","framePosition"}) do
    Core:Dispatch(Constants.ACTIONS.UpdateConfig(key))
  end
  self.moverFrame:UpdateLayoutBounds()
  self.dock:UpdateTabOrder()
  host.maximized = profile.mainChatRestore ~= nil
  wm:RefreshRoomActions(host)
  wm:WindowControlsChanged()
end

function UIManager:CreateRootFrames()
  self.renderFrame = CreateFrame("Frame", "SunderUpdaterFrame", UIParent)
  self.renderOnUpdate = function ()
    self:ProcessPendingFrames()
  end

  self.moverFrame = CreateMoverFrame("SunderMoverFrame", UIParent)
  self.container = CreateMainContainerFrame("SunderFrame", UIParent)
  self.container:SetPoint("TOPLEFT", self.moverFrame)
  self.moverFrame:AddBoundsRegion(self.container)
  self.dock = CreateChatDock(self.container)
  local wm=Core.Components.WindowManager
  wm:RegisterNativeSurface(self.container,self.dock)
  wm:RegisterChatOpacity(self.container, "main", function()
    local dock = _G.GENERAL_CHAT_DOCK
    local selected = dock and (FCFDock_GetSelectedWindow and FCFDock_GetSelectedWindow(dock) or dock.selected)
    return selected ~= nil and selected == _G.ChatFrame2
  end)
  self.container:AddHoverRegion(self.dock.overflowButton.list)
  self.slidingMessageFramePool = CreateSlidingMessageFramePool(self.container)
end

function UIManager:InstallMainControls()
  local wm=Core.Components.WindowManager
  self.mainResize=self.moverFrame:CreateStandardResizer(self.container)
  local host = {maximized=Core.db.profile.mainChatRestore ~= nil}
  function host:HubSettings() return wm:Settings("main") end
  self.mainControls = host
  local function searchTarget()
    local room=wm.activeRoomTab
    if room then return room.roomController and room.roomController.frame or room.selected,room end
    local dock=_G.GENERAL_CHAT_DOCK
    return dock and dock.selected or _G.ChatFrame1
  end
  wm:CreateNativeHeader(self.dock,{
    host=host,
    collapse=function(edge)if not InCombatLockdown() then self:SetMainMinimized(not host.minimized,false,edge) end end,
    maximize=function()self:ToggleMainMaximized()end,
    onLockChanged=function()
      self.moverFrame:StopDragging()
      self.moverFrame.resizeHandle:FinishResize()
      self.mainResize:FinishResize()
      self:RefreshMainResizeGrips()
      wm:RefreshRoomActions(host)
    end,
    settings=function()return wm:Settings("main")end,
    settingsAction=function()Core:GetModule("Config"):InspectWindow("main")end,
    -- A held Search must still refer to the same conversation on release.
    -- Native whisper slots can be recycled without changing the frame.
    searchSource=function()
      local selected,room=searchTarget()
      local w=Core:GetModule("Whispers",true)
      local window=selected and selected.GetName and self:GetChatWindow(selected)
      return w and w.records and w.records[selected] or window and window.searchIdentity or selected or room or host
    end,
    searchAction=function()
      local selected,room=searchTarget()
      if room and room.SearchRoom then return room:SearchRoom() end
      local search=Core:GetModule("ChatCopy")
      if selected and selected~=_G.ChatFrame1 then search:ShowSearch(selected)
      else search:ShowAllSearch(_G.ChatFrame1)end
    end,
    start=function()if wm:CanMove(wm:Settings("main"))then self.moverFrame:StartDragging()end end,
    stop=function()self.moverFrame:StopDragging()end,
  })
  self:RefreshMainResizeGrips()
  host.hubActionButtons.Maximize.windowEnabled=function()return not InCombatLockdown() and wm:CanMove(host:HubSettings())end
  self.container:RegisterEvent("PLAYER_REGEN_DISABLED")
  self.container:RegisterEvent("PLAYER_REGEN_ENABLED")
  self.container:SetScript("OnEvent",function()
    wm:RefreshRoomActions(host)
    wm:WindowControlsChanged()
  end)
  wm:RefreshRoomActions(host)
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if key ~= "frameWidth" and key ~= "frameHeight" then return end
    local profile=Core.db.profile
    local restore=profile.mainChatRestore
    if restore and (restore.maximizedWidth~=profile.frameWidth or restore.maximizedHeight~=profile.frameHeight) then
      profile.mainChatRestore=nil
    end
    host.maximized=profile.mainChatRestore~=nil
    wm:RefreshRoomActions(host)
  end)
  Core:Subscribe(Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED,function(visible,box)
    if visible and box and box.sunderParent==self.container and box:HasFocus() and host.minimized then
      self:SetMainMinimized(false,true)
    end
    wm:SampleChatOpacity()
  end)
  self.dock:ScheduleTabOrder()
end

function UIManager:InitializeChatWindows()
  local initiallyShownChatFrame

  for i=1, NUM_CHAT_WINDOWS do
    local chatFrame = _G["ChatFrame"..i]
    if chatFrame:IsShown() and chatFrame.isDocked then
      initiallyShownChatFrame = chatFrame
    end

    self:CreateChatWindow(chatFrame, false)
  end

  for i=1, NUM_CHAT_WINDOWS do
    self:CreateChatEditBox(self:GetChatWindow(_G["ChatFrame"..i]))
  end

  for i=1, NUM_CHAT_WINDOWS do
    self:RefreshChatFrameLayout(_G["ChatFrame"..i])
  end

  self.dock:RestoreSelectedTab(initiallyShownChatFrame)
  -- Restoring Blizzard's selected chat window can show the dock again. Reapply the configured persistent state without waiting for the normal hide delay.
  if Core.db.profile.chatAlwaysVisible or Core.Components.WindowManager:IsChatIdleDimEnabled(self.container) then
    self.dock:QuickShow()
  else
    self.dock:QuickHide()
  end
end

function UIManager:TryInitializeCombatLogBar()
  if self.combatLogBar then
    return true
  end

  local slidingMessageFrame = self:GetSlidingMessageFrame(_G.ChatFrame2)
  self.combatLogBar = CreateCombatLogBar(self.container, slidingMessageFrame)
  if self.combatLogBar then
    self:RefreshChatFrameLayout(_G.ChatFrame2)
    self.container:AddHoverRegion(self.combatLogBar)
    self.moverFrame:AddBoundsRegion(self.combatLogBar, function ()
      return
        _G.ChatFrame2.isDocked and
        slidingMessageFrame:IsShown() and
        not Core.db.profile.combatLogHidden and
        Core.db.profile.combatLogBarPosition ~= "HIDDEN"
    end)
  end
  if self.combatLogBar and Core.db.profile.combatLogHidden then
    slidingMessageFrame:ApplyCombatLogVisibility()
  end
  return self.combatLogBar ~= nil
end

function UIManager:InitializeCombatLog()
  if not self:TryInitializeCombatLogBar() then
    self.combatLogLoader = CreateFrame("Frame", nil, UIParent)
    self.combatLogLoader:RegisterEvent("ADDON_LOADED")
    self.combatLogLoader:SetScript("OnEvent", function (_, _, addonName)
      if addonName == "Blizzard_CombatLog" and self:TryInitializeCombatLogBar() then
        self.combatLogLoader:UnregisterAllEvents()
      end
    end)
  end
end

function UIManager:ConfigureNativeChat()
  local mainWindow = self:GetChatWindow(_G.ChatFrame1)
  self.editBox = mainWindow and mainWindow.editBox or CreateEditBox(self.container)
  self.moverFrame:AddBoundsRegion(self.editBox)
  self.moverFrame:SetLayoutRegions(self.container, self.editBox)

  -- Fix Battle.net Toast frame position
  if ChatAlertFrame then
    ChatAlertFrame:ClearAllPoints()
    ChatAlertFrame:SetPoint("BOTTOMLEFT", self.container, "TOPLEFT", 15, 10)
    if BNToastFrame then
      BNToastFrame:ClearAllPoints()
      BNToastFrame:SetPoint("BOTTOMLEFT", ChatAlertFrame, "BOTTOMLEFT", 0, 0)
    end
  end

  -- Hide other chat elements
  if Constants.ENV == "retail" and QuickJoinToastButton then
    QuickJoinToastButton:Hide()
  end

  if ChatFrameChannelButton then ChatFrameChannelButton:Hide() end
  if ChatFrameMenuButton then ChatFrameMenuButton:Hide() end

  -- New version alert
  --@non-debug@
  if Core.db.global.version == nil or Utils.versionGreaterThan(Core.Version, Core.db.global.version) then
    Utils.notify(L("Sunder has been updated. %s",Core:GetModule("Hyperlinks"):NewsLink()))
    Core.db.global.version = Core.Version
  end
  --@end-non-debug@--

  -- Native per-window inputs require IM mode; Classic always chooses ChatFrame1.
  -- Keep Blizzard's secure input-selection functions intact.
  if GetCVar("chatStyle") ~= "im" then
    SetCVar("chatStyle", "im")
  end
end

function UIManager:HookChatWindowLifecycle()
  self:RawHook("FCF_OpenTemporaryWindow", function (...)
    local chatFrame = self.hooks["FCF_OpenTemporaryWindow"](...)
    if chatFrame == nil then
      return nil
    end

    local window = self:GetChatWindow(chatFrame)
    if window == nil then
      window = self:CreateChatWindow(chatFrame, true)
      self:CreateChatEditBox(window)
      self:RefreshChatFrameLayout(chatFrame)
    end

    -- Blizzard copies the conversation into the new window before Sunder renders it, and removes it from
    -- the source window, so both show their native history again.
    -- Demo mode keeps showing sample chat and reloads real history itself when it ends.
    local function reload(frame)
      if frame and frame.state and not frame.state.demo then frame:ReloadMessagesFromChatFrame() end
    end
    local sourceChatFrame = select(3, ...)
    if sourceChatFrame then
      reload(window.slidingMessageFrame)
      local sourceWindow = self:GetChatWindow(sourceChatFrame)
      reload(sourceWindow and sourceWindow.slidingMessageFrame)
    end

    local whispers = Core:GetModule("Whispers", true)
    if whispers and whispers.OnWindowOpened then whispers:OnWindowOpened(chatFrame) end
    return chatFrame
  end, true)

  -- Close window
  self:RawHook("FCF_Close", function (chatFrame)
    local history=Core:GetModule("WhisperTabs",true)
    if history and history.BeforeClose then
      local ok,err=pcall(history.BeforeClose,history,chatFrame)
      if not ok then
        Core.db.char.whisperHistoryError=tostring(err)
        Core:GetModule("Config"):Print(L("Unable to save this conversation. It has been kept open; try again after reloading."))
        return
      end
    end
    local room=Core.Components.WindowManager:GetChatRoom(chatFrame)
    if room and room.OnWindowClosed then
      local ok,err=pcall(room.OnWindowClosed,room,chatFrame)
      if not ok then
        Core.db.char.guildRoomHistoryError=tostring(err)
        Core:GetModule("Config"):Print(L("Unable to save this chat room. The window has been kept open; try again after reloading."))
        return
      end
    end
    local wm = Core.Components.WindowManager
    if wm.CloseNativeGroupFrame then wm:CloseNativeGroupFrame(chatFrame) end
    self:ReleaseMessageInput(chatFrame)
    self.hooks["FCF_Close"](chatFrame)
    Core.Components.WindowManager:ForgetWindowSize(chatFrame:GetName())
    self:ReleaseChatWindow(chatFrame)
    Core.Components.WindowManager:WindowControlsChanged()
  end, true)

  local function hookLayoutChange(functionName)
    if type(_G[functionName]) == "function" and not self:IsHooked(functionName) then
      self:SecureHook(functionName, function (chatFrame)
        if functionName=="FCF_DockFrame" and chatFrame then Core.Components.WindowManager:ForgetWindowSize(chatFrame:GetName()) end
        Core.Components.WindowManager:WindowControlsChanged()
        self:ScheduleChatFrameLayout(chatFrame)
      end)
    end
  end
  hookLayoutChange("FCF_DockFrame")
  hookLayoutChange("FCF_UnDockFrame")
  hookLayoutChange("FCF_StopDragging")
  if FCF_SetWindowName and not self:IsHooked("FCF_SetWindowName") then
    self:SecureHook("FCF_SetWindowName",function(frame)
      local window = self:GetChatWindow(frame)
      local host = window and window.tab and window.tab.sunderGroupHost
      if host and host.tabGroup then Core.Components.WindowManager:GroupRefresh(host) end
    end)
  end
end

function UIManager:OnEnable()
  self.layoutUpdates = {}
  self:CreateRootFrames()
  self:InitializeChatWindows()
  self:InitializeCombatLog()
  self:ConfigureNativeChat()
  self:InstallChatInputBindings()
  self:HookChatWindowLifecycle()

  -- Poll hover state at a low rate. Message queues use the work-driven render frame above.
  self.mouseoverTicker = C_Timer.NewTicker(0.05, function ()
    self.container:OnFrame()
    Core.Components.WindowManager:SampleChatOpacity()
    if Core.sunderMoverUnlocked then
      self.moverFrame:UpdateBounds()
      for _, window in pairs(self.state.windows) do
        if window.active and window.detachedLayout and not window.chatFrame.isDocked then
          window.detachedLayout.dock:UpdateMoverBounds()
        end
      end
    end
  end)
  self:InstallMainControls()
  if self.mainControls:HubSettings().minimized then self:SetMainMinimized(true,true) end
  Core.Components.WindowManager:EnableRoomTabs()
  self.dock:UpdateTabOrder()
  C_Timer.After(0, function() Core.Components.WindowManager:WindowGeometryChanged() end)
end

function UIManager:GetLayoutEditBox(window)
  local whispers=Core:GetModule("Whispers",true)
  if whispers and whispers.LayoutEditBox then return whispers:LayoutEditBox(window) end
  return window.editBox
end
