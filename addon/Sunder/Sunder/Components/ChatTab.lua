local Core, Constants, Utils = unpack(select(2, ...))

local AceHook = Core.Libs.AceHook

local UnlockMover = Constants.ACTIONS.UnlockMover
local L = Core.Translate or string.format

local Colors = Constants.COLORS

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local CHAT_CHANNELS = CHAT_CHANNELS
local CHAT_CONFIGURATION = CHAT_CONFIGURATION
local CLOSE_CHAT_WINDOW = CLOSE_CHAT_WINDOW
local ChatConfigFrame = ChatConfigFrame
local DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
local DISPLAY = DISPLAY
local FCF_GetNumActiveChatFrames = FCF_GetNumActiveChatFrames
local FCF_MinimizeFrame = FCF_MinimizeFrame
local FCF_NewChatWindow = FCF_NewChatWindow
local FCF_PopInWindow = FCF_PopInWindow
local FCF_RenameChatWindow_Popup = FCF_RenameChatWindow_Popup
local FCF_StopAlertFlash = FCF_StopAlertFlash
local FILTERS = FILTERS
local GameTooltip = GameTooltip
local IsCombatLog = IsCombatLog
local IsShiftKeyDown = IsShiftKeyDown
local Menu = Menu
local MenuUtil = MenuUtil
local MINIMIZE = MINIMIZE or L("Minimize Window")
local Mixin = Mixin
local NEW_CHAT_WINDOW = NEW_CHAT_WINDOW
local NUM_CHAT_WINDOWS = NUM_CHAT_WINDOWS
local RENAME_CHAT_WINDOW = RENAME_CHAT_WINDOW
local ShowUIPanel = ShowUIPanel
local ToggleChannelFrame = ToggleChannelFrame
local UIDropDownMenu_AddButton = UIDropDownMenu_AddButton
local UIDropDownMenu_CreateInfo = UIDropDownMenu_CreateInfo
local UIDropDownMenu_Initialize = UIDropDownMenu_Initialize
local UNLOCK_WINDOW = UNLOCK_WINDOW
-- luacheck: pop

local tabTexs = {
  '',
  'Selected',
  'Highlight'
}

local retailTabTexs = {"Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight"}

---@class SunderChatTab: Button
---@field Text FontString
---@field glow Texture
---@field conversationIcon Texture?
---@field sunderHooks AceHook-3.0
local ChatTabMixin = {}

if Menu and Menu.ModifyMenu and MenuUtil and ToggleChannelFrame then
  Menu.ModifyMenu("MENU_FCF_TAB", function (owner, rootDescription)
    if owner and (owner.slidingMessageFrame or owner.groupFrame) then
      local function insertBefore(text, button)
        local insertionIndex
        for index, description in rootDescription:EnumerateElementDescriptions() do
          if MenuUtil.GetElementText(description) == text then
            insertionIndex = index
            break
          end
        end
        rootDescription:Insert(button, insertionIndex)
      end

      local chatFrame = owner.groupFrame or _G[(owner:GetName():gsub("Tab$", ""))]
      if chatFrame and not owner.groupFrame and not chatFrame.isDocked and FCF_MinimizeFrame then
        insertBefore(DISPLAY, MenuUtil.CreateButton(MINIMIZE, function ()
          FCF_MinimizeFrame(chatFrame, string.upper(chatFrame.buttonSide or "right"))
        end))
      end

      insertBefore(CHAT_CONFIGURATION, MenuUtil.CreateButton(CHAT_CHANNELS, function ()
        ToggleChannelFrame()
      end))

      if chatFrame and chatFrame ~= _G.ChatFrame2 then
        insertBefore(CHAT_CONFIGURATION, MenuUtil.CreateButton(L("Search messages"), function ()
          Core:GetModule("ChatCopy"):ShowSearch(chatFrame)
        end))
      end
      if chatFrame then Core.Components.WindowManager:AddApplyWindowSizeAction(rootDescription,chatFrame)end
      Core:GetModule("Fonts"):StyleMenu(rootDescription)
    end
  end)
end

local function leftPadding(tab)
  return Core.Components.WindowManager:HeaderTextPadding() + (tab.sunderInsetLeft or 0)
end

local function rightPadding(tab)
  return Core.Components.WindowManager.TAB_COMPACT_PADDING + (tab.sunderInsetRight or 0)
end

local TITLE_ICONS = {inbox=true, windows=true, read=true, reply=true, favorite=true, pin=true, ["combat-log"]=true}

function ChatTabMixin:GetUnreadWidth()
  local label = self.unreadText
  return label and label:IsShown() and (label:GetStringWidth() + Core.Components.WindowManager.HEADER_TITLE_GAP) or 0
end

-- The room picker owns its own mouse buttons, but travels in General's slot.
local function pickerWidth(tab)
  return tab.chatFrame.isDocked and tab.sunderRoomLead or 0
end

-- Whisper tabs carry Blizzard's conversation icon; it takes room before the name.
function ChatTabMixin:GetIconWidth()
  local icon = self.conversationIcon
  if not (icon and icon:IsShown()) then icon = self.titleIcon end
  local gap = Core.Components.WindowManager:HeaderIconGap(self.unreadText and self.unreadText:IsShown())
  return icon and icon:IsShown() and icon:GetWidth() + gap or 0
end

-- Decoration belongs to the native tab: it inherits docking, clipping and fade.
-- No additional window or per-frame animation is needed.
function ChatTabMixin:UpdateTitleDecoration()
  local profile = Core.db.profile
  local native = self.conversationIcon and self.conversationIcon:IsShown()
  local override = (profile.chatTabIconOverrides or {})[self.chatFrame:GetName()]
  local key = override
  if not key or key == "auto" then
    key = self.chatFrame == _G.ChatFrame2 and "combat-log" or self.chatFrame.isTemporary and "reply" or "inbox"
  end
  if not TITLE_ICONS[key] then key = "inbox" end
  local enabled = profile.chatTitleIcons ~= false and override ~= "none" and not native
    and not (key == "inbox" and Core.Components.WindowManager:HasRoomShortcut(self))
  if enabled and not self.titleIcon then self.titleIcon = self:CreateTexture(nil, "ARTWORK") end
  local selected, hovered = self:IsSelected(), self.sunderHovered
  local accent = Core:GetThemeColor("tabHighlightTextColor") or Colors.apache
  if self.titleIcon then
    local icon, manager = self.titleIcon, Core.Components.WindowManager
    if icon.sunderTitleKey ~= key then
      icon:SetTexture(key == "inbox" and manager.CHAT_TITLE_TEXTURE or "Interface\\AddOns\\Sunder\\Media\\Icons\\"..key..".tga")
      icon.sunderTitleKey = key
    end
    local size = manager:TitleIconSize()
    icon:SetSize(size, size); icon:ClearAllPoints(); icon:SetPoint("LEFT", leftPadding(self)+pickerWidth(self), 0)
    manager:StyleTitleIcon(icon,hovered)
    icon:SetShown(enabled)
  end
  local multiple = self.chatFrame.isDocked and not (self.sunderDock and self.sunderDock.singleTitle)
  Core.Components.WindowManager:StyleTitleLine(self, selected and multiple, leftPadding(self),
    rightPadding(self), accent.r, accent.g, accent.b)
  Core.Components.WindowManager:StyleTabFeedback(self, hovered, self.sunderPressed, accent)
end

function ChatTabMixin:GetLayoutWidth()
  local manager = Core.Components.WindowManager
  local countWidth = self:GetUnreadWidth()
  local inset = pickerWidth(self) + countWidth + self:GetIconWidth() + leftPadding(self) + rightPadding(self)
  local title = self.Text.GetUnboundedStringWidth and self.Text:GetUnboundedStringWidth() or self:GetTextWidth()
  if _G.canaccessvalue and not canaccessvalue(title) then title = 96 end
  -- A one-letter label without a mark still needs a full mouse target.
  local minimum = manager:HeaderButtonSize() - manager:HeaderTextPadding() - manager.TAB_COMPACT_PADDING
  local natural = inset + math.max(minimum, math.ceil(title))
  local width = natural
  local header=self:GetParent()
  if self.chatFrame and not self.chatFrame.isDocked and header and header.windowActionWidth then
    width=math.min(width,math.max(40,header:GetWidth()-header.windowActionWidth-(header.windowTitleInset or 0)))
  end
  return width, math.max(1, width - inset), natural, countWidth
end

local function showTabTooltip(tab, refresh)
  local frame, manager = tab.chatFrame, Core.Components.WindowManager
  local title = tab.Text:GetText()
  if canaccessvalue and not canaccessvalue(title) then title = nil end
  title = title or frame:GetName()
  local controls = Core.db.char.windowControls
  local settings = controls and controls[frame.isDocked and "main" or frame:GetName()]
  local drag
  local blocked = not frame.isDocked and manager:NativeCombatBlocked(frame)
  if not blocked and (not settings or manager:CanMove(settings)) then
    drag = (frame == _G.ChatFrame1 or not frame.isDocked) and L("Drag to move this window") or L("Drag to reorder")
  end
  if refresh and tab.sunderHintTitle == title and tab.sunderHintDrag == drag then return end
  tab.sunderHintTitle, tab.sunderHintDrag = title, drag
  GameTooltip:SetOwner(tab, "ANCHOR_TOPLEFT")
  GameTooltip:SetText(title, 1, 1, 1)
  GameTooltip:AddLine(L("Click to select"), 0.8, 0.8, 0.8)
  if drag then GameTooltip:AddLine(drag, 0.8, 0.8, 0.8) end
  GameTooltip:AddLine(L("Shift-click to copy"), 0.8, 0.8, 0.8)
  GameTooltip:AddLine(L("Right-click for chat options"), 0.8, 0.8, 0.8)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function refreshTabTooltip(tab)
  showTabTooltip(tab, true)
end

function ChatTabMixin:RefreshTabTooltip()
  if Core.db.profile.chatTabTooltips then
    Core.Components.WindowManager:RefreshOwnedTooltip(self, refreshTabTooltip)
  end
end

-- The native label can retain the width of its original font. Refresh it on
-- font changes, renames and available space changes in detached headers.
local function fitTab(self)
  local width, available, natural, countWidth = self:GetLayoutWidth()
  -- A dock resize can change both insets between arrivals. Compare the next
  -- count against this fit, before the selected tab's viewport limit.
  self.sunderLayoutWidth, self.sunderUnreadWidth = width, countWidth
  local limit = self.chatFrame.isDocked and self.sunderDockLimit
  local compact = false
  self.sunderFullDockWidth = nil
  if limit and width > limit then
    available = math.max(1, available+limit-width)
    self.sunderFullDockWidth, width = width, limit
  end
  self.Text:SetWidth(available)
  if width < natural then
    local text = self.Text:GetText()
    if (not canaccessvalue or canaccessvalue(text)) and type(text) == "string" and not text:find("|", 1, true) then
      -- Keep the native label intact for Blizzard, measurements and tooltips.
      local manager = Core.Components.WindowManager
      local label = self.sunderShortTitle
      if not label then
        label = self:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
        self.sunderShortTitle = label
        label:SetPoint("LEFT", self.Text, "LEFT")
        label:SetJustifyH("LEFT")
        manager:CenterHeaderLabel(label)
      end
      manager:ApplyWindowTitle(label)
      label:SetWidth(available)
      manager:FitPlainLabel(label, text, available)
      compact = true
    end
  end
  if self.sunderShortTitle then
    self.sunderShortTitle:SetShown(compact)
    self.Text:SetShown(not compact)
    self:StyleTabText()
  end
  local hooks = self.sunderHooks.hooks[self]
  local setWidth = hooks and hooks.SetWidth or self.SetWidth
  setWidth(self, width)
  if self.sunderHovered then self:RefreshTabTooltip() end
end

function ChatTabMixin:SetDockTitleLimit(limit)
  if limit == self.sunderDockLimit then return end
  self.sunderDockLimit = limit
  fitTab(self)
end

-- Blizzard anchors the icon to its own tab art and label offsets, which leaves it low beside Sunder's label.
function ChatTabMixin:AnchorConversationIcon()
  local icon = self.conversationIcon
  if not icon then return end
  local hooks = self.sunderHooks.hooks[icon]
  local setPoint = hooks and hooks.SetPoint or icon.SetPoint
  icon:ClearAllPoints()
  setPoint(icon, "LEFT", self, "LEFT", leftPadding(self)+pickerWidth(self), 0)
end

function ChatTabMixin:UpdateTextLayout()
  if not self.chatFrame.isDocked then
    self.sunderInsetLeft, self.sunderInsetRight, self.sunderRoomLead = nil, nil, nil
  end
  local left = leftPadding(self)
  self:AnchorConversationIcon()
  self:UpdateTitleDecoration()
  self.Text:ClearAllPoints()
  -- General's bubbles can carry their own total. Keep the title between
  -- the counts, even when the dock fits a shorter label or reorders tabs.
  local trailing = Core.Components.WindowManager:HasRoomShortcut(self)
  local inset = left + pickerWidth(self) + self:GetIconWidth()
  self.Text:SetPoint("LEFT", trailing and inset or inset + self:GetUnreadWidth(), 0)
  self.Text:SetWordWrap(false)
  if self.unreadText then
    self.unreadText:ClearAllPoints()
    if trailing then
      self.unreadText:SetPoint("RIGHT", self, "RIGHT", -rightPadding(self), 0)
    else
      self.unreadText:SetPoint("LEFT", self, "LEFT", inset, 0)
    end
  end
  -- Blizzard insets the alert glow for its own tab art; span Sunder's icon, name, and count instead.
  if self.glow then
    self.glow:ClearAllPoints()
    self.glow:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", left, -2)
    self.glow:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -rightPadding(self), -2)
  end
  fitTab(self)
end

-- A parked native tab still receives through its existing renderer.
function ChatTabMixin:AddUnreadMessage()
  if self.sunderWhisperManaged then return end
  if not (Core.db.profile.tabUnreadCount or self.sunderWhisperBadge)
    or not (self.chatFrame.isDocked or self.sunderGroupHost) or self:IsSelected() then return end
  self:SetUnreadCount((self.sunderUnreadCount or 0) + 1)
  if not self.sunderGroupHost and self.unreadText and self.unreadText:IsShown() then
    Core.Components.WindowManager:PulseUnreadText(self.unreadText)
  end
end

function ChatTabMixin:SetUnreadCount(count)
  self.sunderUnreadCount = count
  local badgesEnabled = self.sunderWhisperManaged and self.sunderWhisperBadge
    or not self.sunderWhisperManaged and Core.db.profile.tabUnreadCount
  local shown = count > 0 and badgesEnabled
  if not shown and not self.unreadText then return end
  if not self.unreadText then
    self.unreadText = self:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
    Core.Components.WindowManager:CenterHeaderLabel(self.unreadText)
  end
  Core.Components.WindowManager:StyleUnreadText(self.unreadText, shown and count or 0)
  self.unreadText:SetShown(shown)
  if self.sunderGroupHost then
    Core.Components.WindowManager:GroupRefresh(self.sunderGroupHost)
    return
  end
  self:StyleTabText()

  -- Equal-width changes do not schedule a dock refit. Refresh an open
  -- picker without moving or reparenting Blizzard's native tabs.
  local dock = self.sunderDock
  local picker = dock and dock.overflowButton and dock.overflowButton.list
  if picker and picker.sunderRows and picker:IsShown() then dock:StyleOverflowList() end

  -- In a narrow detached bar the tab may hold its width while its count changes.
  local width, _, _, countWidth = self:GetLayoutWidth()
  local widthChanged = width ~= self.sunderLayoutWidth
  if widthChanged or countWidth ~= self.sunderUnreadWidth then
    self:UpdateTextLayout()
    if widthChanged and self.sunderDock then self.sunderDock:ScheduleTabOrder() end
  end
end

function ChatTabMixin:IsSelected()
  local host = self.sunderGroupHost
  if host and host.tabGroup then return host.tabGroup.active == host and not host.minimized end
  local dock = _G.GENERAL_CHAT_DOCK
  if dock and self.chatFrame.isDocked then
    return not Core.Components.WindowManager.activeRoomTab and dock.selected == self.chatFrame
  end
  return _G.SELECTED_CHAT_FRAME == self.chatFrame
end

function ChatTabMixin:UpdateVisualState()
  self:UpdateTitleDecoration()
  -- Whisper tabs keep their own colors below, but their unread count still clears once they are read.
  if not self.sunderWhisperManaged and (self.sunderUnreadCount or 0) > 0 and self:IsSelected() then self:SetUnreadCount(0) end
  self:StyleTabText()
  if self.sunderHovered then self:RefreshTabTooltip() end
end

function ChatTabMixin:StyleTabText()
  local alpha = self.sunderPressed and Core.Components.WindowManager.TAB_PRESSED_ALPHA or 1
  local short = self.sunderShortTitle
  local title = short and short:IsShown() and short or self.Text
  local hooks=self.sunderHooks.hooks[self.Text]
  local paint=hooks and hooks.SetTextColor or self.Text.SetTextColor
  if self.chatFrame.isTemporary and self.unreadText and self.unreadText:IsShown() and not self.sunderTemporaryColor and self.Text.GetTextColor then
    self.sunderTemporaryColor={self.Text:GetTextColor()}
  end
  if Core.Components.WindowManager:StyleUnreadTab(self.unreadText,title,title==self.Text and paint or nil) then return end
  if title==short then
    local color = Core:GetThemeColor("tabHighlightTextColor") or Colors.apache
    short:SetTextColor(color.r, color.g, color.b, color.a or 1)
    short:SetAlpha(alpha)
  end
  if self.sunderTemporaryColor then
    paint(self.Text,unpack(self.sunderTemporaryColor))
    self.sunderTemporaryColor=nil
  end
  if self.chatFrame.isTemporary or not hooks then
    return
  end

  local color = Core:GetThemeColor("tabTextColor") or Colors.apache
  if self:IsSelected() then
    color = Core:GetThemeColor("tabHighlightTextColor") or Colors.apache
  end
  if self.sunderHovered then
    color = Core:GetThemeColor("tabHighlightTextColor") or Colors.apache
  end

  paint(
    self.Text,
    color.r,
    color.g,
    color.b,
    1
  )
  self.Text:SetAlpha((color.a or 1) * alpha)
end

function ChatTabMixin:ClearBackgroundTextures()
  for _, texName in ipairs(tabTexs) do
    for _, side in ipairs({"Left", "Middle", "Right"}) do
      local texture = _G[self:GetName()..texName..side]
      if texture then texture:SetTexture(nil) end
    end
  end
  for _, key in ipairs(retailTabTexs) do
    local texture = self[key]
    if texture then texture:SetTexture(nil) end
  end
end

-- Painting a press must not select a tab, mark it read or replace Blizzard's
-- scripts. These hooks survive reuse of the native button.
local function pressTab(tab, button)
  if button ~= "LeftButton" or (tab.IsEnabled and not tab:IsEnabled()) then return end
  tab.sunderPressed = true
  tab:UpdateTitleDecoration()
  tab:StyleTabText()
end

local function releaseTab(tab, button)
  if button ~= "LeftButton" or not tab.sunderPressed then return end
  tab.sunderPressed = nil
  tab:UpdateTitleDecoration()
  tab:StyleTabText()
end

local function clearTabFeedback(tab)
  if not tab.sunderHovered and not tab.sunderPressed then return end
  tab.sunderHovered, tab.sunderPressed = nil, nil
  tab:UpdateTitleDecoration()
  tab:StyleTabText()
  Core.Components.WindowManager:HideOwnedTooltip(tab)
end

function ChatTabMixin:Init(slidingMessageFrame, dock)
  clearTabFeedback(self)
  self.sunderGroupHost,self.sunderSoloHidden = nil,nil
  self.sunderWhisperManaged, self.sunderWhisperBadge = false, nil
  if self.unreadText then self:SetUnreadCount(0) end
  self.slidingMessageFrame = slidingMessageFrame
  self.chatFrame = slidingMessageFrame.chatFrame
  self.sunderDock = dock
  local dropDown = _G[self.chatFrame:GetName().."TabDropDown"]

  self:ClearBackgroundTextures()

  self:SetHeight(Constants.DOCK_ROW_HEIGHT)
  Core.Components.WindowManager:BindTitleButtonFont(self)
  Core.Components.WindowManager:ApplyWindowTitle(self.Text)
  Core.Components.WindowManager:CenterHeaderLabel(self.Text)
  -- Blizzard re-anchors the icon whenever a whisper tab is reused or changes type.
  if self.conversationIcon and not self.sunderHooks:IsHooked(self.conversationIcon, "SetPoint") then
    Utils.hookPresentation(self.sunderHooks, self.conversationIcon, "SetPoint", function ()
      self:UpdateTextLayout()
    end, true)
  end
  self:UpdateTextLayout()

  if not self.sunderHooks:IsHooked(self, "SetAlpha") then
    Utils.hookPresentation(self.sunderHooks, self, "SetAlpha", function (alpha)
      self.sunderHooks.hooks[self].SetAlpha(self, 1)
    end, true)
  end
  self:SetAlpha(1)

  if self.chatFrame == _G.ChatFrame2 and not self.sunderHooks:IsHooked(self, "Show") then
    Utils.hookPresentation(self.sunderHooks, self, "Show", function (tab)
      if Core.db.profile.combatLogHidden then
        tab:Hide()
      else
        self.sunderHooks.hooks[self].Show(tab)
      end
    end, true)
  end

  -- Set width dynamically based on text width
  if not self.sunderHooks:IsHooked(self, "SetWidth") then
    Utils.hookPresentation(self.sunderHooks, self, "SetWidth", fitTab, true)
  end

  if not self.sunderHooks:IsHooked(self.Text, "SetTextColor") then
    Utils.hookPresentation(self.sunderHooks, self.Text, "SetTextColor", function (...)
      -- Temporary chat frames retain their color
      if self.chatFrame.isTemporary then
        if self.unreadText and self.unreadText:IsShown() then
          self.sunderTemporaryColor={select(2,...)}
        else
          self.sunderHooks.hooks[self.Text].SetTextColor(...)
        end
      else
        self:UpdateVisualState()
      end
    end, true)
  end
  self:UpdateVisualState()

  if not self.sunderOnEnterInstalled then
    self.sunderOnEnterInstalled = true
    self:HookScript("OnMouseDown", pressTab)
    self:HookScript("OnMouseUp", releaseTab)
    self:HookScript("OnDisable", clearTabFeedback)
    self:HookScript("OnHide", clearTabFeedback)
    self:SetScript("OnEnter", function ()
      if self.IsEnabled and not self:IsEnabled() then return end
      self.sunderHovered = true
      self:UpdateVisualState()
      if Core.db.profile.chatTabTooltips then
        if not self.chatFrame.isDocked then Core.Components.WindowManager:WatchCombatTooltip(self,refreshTabTooltip) end
        showTabTooltip(self)
      end
    end)
  end
  if not self.sunderHooks:IsHooked(self, "OnLeave") then
    self.sunderHooks:SecureHookScript(self, "OnLeave", clearTabFeedback)
  end

  -- Don't highlight when frame is already visible
  if not self.sunderHooks:IsHooked(self.glow, "Show") then
    Utils.hookPresentation(self.sunderHooks, self.glow, "Show", function ()
      if not self.slidingMessageFrame:IsVisible() then
        self.sunderHooks.hooks[self.glow].Show(self.glow)
      elseif Constants.ENV == "retail" then
        self.glow:Hide()
      end
    end, true)
  end

  -- Let Blizzard select the tab in secure code before running Sunder's click actions.
  if not self.sunderHooks:IsHooked(self, "OnClick") then
    dock:BindNativeDraft(self)
    self.sunderHooks:SecureHookScript(self, "OnClick", function (_, button)
      FCF_StopAlertFlash(self.chatFrame)

      if button == "LeftButton" then
        dock:SelectNativeTab(self.chatFrame)
      end

      if button == "LeftButton" and IsShiftKeyDown() then
        Core:GetModule("ChatCopy"):Show(self.chatFrame)
      end
    end)
  end

  -- Pooled temporary tabs can be initialized again; retain native handlers once.
  if not self.sunderDragHandlersSaved then
    self.sunderDragHandlersSaved = true
    self:HookScript("OnShow", function(tab)
      if tab.sunderSoloHidden and not tab.chatFrame.isDocked then tab:Hide() end
    end)
    -- Keep native double-click minimization on detached tabs.
    self:HookScript("OnDoubleClick", function(tab, button)
      if button ~= "LeftButton" or tab.chatFrame ~= _G.ChatFrame1 or not tab.chatFrame.isDocked
        or not tab:IsSelected() or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()
        or InCombatLockdown() then return end
      local wm = Core.Components.WindowManager
      local manager = Core:GetModule("UIManager")
      local window = manager:GetChatWindow(tab.chatFrame)
      if window and window.tab == tab and manager.mainControls and wm:CanMove(wm:Settings("main")) then
        manager:ToggleMainMaximized()
      end
    end)
    self.sunderOriginalDragStart = self:GetScript("OnDragStart")
    self.sunderOriginalDragStop = self:GetScript("OnDragStop")
  end
  local originalOnDragStart = self.sunderOriginalDragStart
  local originalOnDragStop = self.sunderOriginalDragStop
  self:RegisterForDrag("LeftButton")
  self:SetScript("OnDragStart", function (tab, button)
    if GameTooltip:IsOwned(tab) then
      GameTooltip:Hide()
    end
    local parent = tab:GetParent()
    if not tab.chatFrame.isDocked then
      -- Always consume detached drags: native handlers bypass Sunder's lock.
      tab.sunderWindowDragTarget = parent
      if parent.StartWindowDrag then parent:StartWindowDrag(true) end
      return
    end
    if not Core.Components.WindowManager:CanMove(Core.Components.WindowManager:Settings("main")) then
      tab.sunderBlockedDrag = true
      return
    end
    if tab.chatFrame == _G.ChatFrame1 and dock.windowControls then
      tab.sunderWindowDragTarget = dock
      dock:GetScript("OnDragStart")(dock, button)
      return
    end
    tab.sunderConsumedDrag = dock:StartTabDrag(tab, button)
    if not tab.sunderConsumedDrag and originalOnDragStart then
      originalOnDragStart(tab, button)
    end
  end)
  self:SetScript("OnDragStop", function (tab, button)
    if tab.sunderBlockedDrag then tab.sunderBlockedDrag=nil;return end
    local target = tab.sunderWindowDragTarget
    if target then
      tab.sunderWindowDragTarget = nil
      if target == dock then
        dock:GetScript("OnDragStop")(dock, button)
      elseif target.StopWindowDrag then
        target:StopWindowDrag(true)
      end
    elseif dock.tabDrag and dock.tabDrag.tab == tab then
      tab.sunderConsumedDrag = nil
      dock:StopTabDrag(tab)
    elseif tab.sunderConsumedDrag then
      -- The release driver may finish before Blizzard sends OnDragStop.
      tab.sunderConsumedDrag = nil
    elseif originalOnDragStop then
      originalOnDragStop(tab, button)
    end
  end)

  -- Override context menu
  -- UIDropDownMenu_Initialize(dropDown, function ()
  --   local info = UIDropDownMenu_CreateInfo()

  --   if self.chatFrame == DEFAULT_CHAT_FRAME then
  --     -- Unlock chat window
  --     info = UIDropDownMenu_CreateInfo()
  --     info.text = UNLOCK_WINDOW
  --     info.notCheckable = 1
  --     info.func = function()
  --       Core:Dispatch(UnlockMover())
  --     end
  --     UIDropDownMenu_AddButton(info)

  --     -- Create new chat window
  --     info = UIDropDownMenu_CreateInfo()
  --     info.text = NEW_CHAT_WINDOW
  --     info.func = FCF_NewChatWindow
  --     info.notCheckable = 1
  --     if FCF_GetNumActiveChatFrames() == NUM_CHAT_WINDOWS then
  --       info.disabled = 1
  --     end
  --     UIDropDownMenu_AddButton(info)
  --   end

  --   -- Rename window
  --   info.text = RENAME_CHAT_WINDOW
  --   info.func = FCF_RenameChatWindow_Popup
  --   info.notCheckable = 1
  --   UIDropDownMenu_AddButton(info)

  --   -- Close chat window
  --   if self.chatFrame ~= DEFAULT_CHAT_FRAME and not IsCombatLog(self.chatFrame) then
  --     info = UIDropDownMenu_CreateInfo()
  --     info.text = CLOSE_CHAT_WINDOW
  --     info.func = FCF_PopInWindow
  --     info.arg1 = self.chatFrame
  --     info.notCheckable = 1
  --     UIDropDownMenu_AddButton(info)
  --   end

  --   -- Filter header
  --   info = UIDropDownMenu_CreateInfo()
  --   info.text = FILTERS
  --   info.isTitle = 1
  --   info.notCheckable = 1
  --   UIDropDownMenu_AddButton(info)

  --   -- Configure settings
  --   info = UIDropDownMenu_CreateInfo()
  --   info.text = CHAT_CONFIGURATION
  --   info.func = function() ShowUIPanel(ChatConfigFrame) end
  --   info.notCheckable = 1
  --   UIDropDownMenu_AddButton(info)
  -- end, "MENU")

  -- Listeners
  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(UPDATE_CONFIG, function (key)
        -- A tab can retain its previously copied font after its family changes.
        -- Rebind before measuring both the counter and the visible title.
        if key == "font" or key == "messageFontSize" then
          Core.Components.WindowManager:ApplyWindowTitle(self.Text)
          if self.unreadText then Core.Components.WindowManager:ApplyWindowTitle(self.unreadText) end
        end
        -- A main-frame resize only changes the dock's available space.
        -- Let the dock fit the row once instead of rebuilding it per tab.
        if (
          key == "font" or
          key == "messageFontSize" or
          key == "tabFontSize" or
          key == "textLeftPadding" or key == "chatHeaderStyle"
        ) then
          self:UpdateTextLayout()
          dock:UpdateTabOrder()
          if self.sunderGroupHost then Core.Components.WindowManager:GroupRefresh(self.sunderGroupHost) end
        end

        if key == "tabTextColor" or key == "tabHighlightTextColor" or key == "windowFrameStyle" then
          self:UpdateVisualState()
        end

        if key == "tabUnreadCount" or key == "tabHighlightTextColor" then
          self:SetUnreadCount(Core.db.profile.tabUnreadCount and self.sunderUnreadCount or 0)
        end

        if key == "chatTabTooltips" and not Core.db.profile.chatTabTooltips and GameTooltip:IsOwned(self) then
          GameTooltip:Hide()
        end
      end)
    }
  end

  dock:UpdateTabOrder()
end

Core.Components.CreateChatTab = function (slidingMessageFrame, dock)
  local frame = _G[slidingMessageFrame.chatFrame:GetName().."Tab"]
  local object = Mixin(frame, ChatTabMixin)
  object.sunderHooks = object.sunderHooks or AceHook:Embed({})
  object:Init(slidingMessageFrame, dock)
  return object
end
