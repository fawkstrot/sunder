local Core, Constants, Utils = unpack(select(2, ...))

local AceHook = Core.Libs.AceHook

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local Mixin = Mixin
-- luacheck: pop

local BUTTON_RIGHT_PADDING = 15
local TEXT_ALIGNMENT_OFFSET = 1

local CombatLogBarMixin = {}

local function getPosition()
  local position = Core.db.profile.combatLogBarPosition
  if position == "ABOVE" or position == "HIDDEN" then
    return position
  end
  return "BELOW"
end

local function getLeftTextPadding()
  return math.max(0, tonumber(Core.db.profile.textLeftPadding) or Core.defaults.profile.textLeftPadding)
end

local function isSelectedFilterButton(button)
  local filters = _G.Blizzard_CombatLog_Filters
  local settings = _G.Blizzard_CombatLog_CurrentSettings
  return filters and settings and filters.currentFilter == button:GetID() and not settings.isTemp
end

function CombatLogBarMixin:UpdateButtonHighlightFont(button)
  local selected = button:IsShown() and isSelectedFilterButton(button)
  local font = "SunderCombatLogHighlightFont"
  if selected and not button.sunderHovered then
    font = "SunderCombatLogActiveFont"
  end
  button:SetHighlightFontObject(font)
  local color = Core:GetThemeColor("tabTextColor")
  if selected or button.sunderHovered then
    color = Core:GetThemeColor("tabHighlightTextColor")
  end
  -- Native LockHighlight/UnlockHighlight transfers the rule with the filter.
  local line = button.sunderFilterLine
  if not line then
    line = button:CreateTexture(nil, "HIGHLIGHT")
    button:SetHighlightTexture(line)
    line:ClearAllPoints()
    line:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT")
    line:SetHeight(1)
    button.sunderFilterLine = line
  end
  local settings = _G.Blizzard_CombatLog_CurrentSettings
  if color and settings and not settings.isTemp and Core.db.profile.chatSelectionIndicator ~= false then
    local accent = Core:GetThemeColor("tabHighlightTextColor")
    line:SetColorTexture(accent.r, accent.g, accent.b, button.sunderHovered and not selected and .25 or .8)
  else
    line:SetColorTexture(0, 0, 0, 0)
  end
  local text = button:GetFontString()
  if text and color then
    text:SetAlpha(color.a or 1)
    if button.sunderShortTitle then
      button.sunderShortTitle:SetTextColor(color.r, color.g, color.b, color.a or 1)
    end
  end
end

function CombatLogBarMixin:IsCombatLogVisible()
  local dock = _G.GENERAL_CHAT_DOCK
  if dock and _G.ChatFrame2.isDocked then
    return not Core.Components.WindowManager.activeRoomTab and dock.selected == _G.ChatFrame2
  end
  return self.slidingMessageFrame:IsShown() or _G.SELECTED_CHAT_FRAME == _G.ChatFrame2
end

function CombatLogBarMixin:UpdateVisibility()
  if (self.sunderParent and self.sunderParent.mainBodyClipped) or Core.db.profile.combatLogHidden or getPosition() == "HIDDEN" or not self:IsCombatLogVisible() then
    self:Hide()
  else
    self:Show()
  end
end

function CombatLogBarMixin:UpdateLayout()
  local position = getPosition()
  local xOffset = Core.db.profile.combatLogBarXOffset
  local yOffset = Core.db.profile.combatLogBarYOffset
  local width = Core.db.profile.frameWidth
  if self.useParentWidth then
    width = self.sunderParent:GetWidth()
  end

  self:SetWidth(width)
  self:SetHeight(Constants.COMBAT_LOG_BAR_HEIGHT)
  self:ClearAllPoints()

  if position == "ABOVE" then
    self:SetPoint("BOTTOMLEFT", self.sunderParent, "TOPLEFT", xOffset, yOffset)
  else
    self:SetPoint("TOPLEFT", self.sunderParent, "TOPLEFT", xOffset, -Constants.DOCK_HEIGHT + yOffset)
  end

  self:UpdateBackground()
  self:UpdateVisibility()
end

function CombatLogBarMixin:SetSunderParent(parent, useParentWidth, fadeParent)
  self.sunderParent = parent
  self.useParentWidth = useParentWidth
  self:SetParent(fadeParent or parent)
  self:UpdateLayout()
end

function CombatLogBarMixin:UpdateBackground()
  local color = Core.db.profile.headerBackgroundColor
  self:SetGradientBackground(color, color.a)
end

local function showFilterTooltip(button)
  GameTooltip:SetOwner(button, "ANCHOR_TOP")
  GameTooltip:SetText(button:GetFontString():GetText())
  GameTooltip:Show()
end

-- Keep short captions whole before fitting longer ones. Sort a copy so
-- the native filter order (including custom filters) never changes.
local function captionLimit(visible, available)
  local widths = {}
  for i, button in ipairs(visible) do widths[i] = button.sunderWidth end
  table.sort(widths)
  for i, width in ipairs(widths) do
    local share = math.max(24, math.floor(available / (#widths - i + 1)))
    if width > share then return share end
    available = available - width
  end
end

function CombatLogBarMixin:FitFilterCaption(button, width)
  local label = button:GetFontString()
  label:SetWidth(width)
  local caption = label:GetText()
  local compact = button.sunderClipped and (not _G.canaccessvalue or _G.canaccessvalue(caption))
    and (not _G.issecretvalue or not _G.issecretvalue(caption))
    and type(caption) == "string" and not caption:find("|", 1, true)
  -- Keep the native text for tooltips and the next Blizzard layout pass.
  local short = button.sunderShortTitle
  if compact then
    if not short then
      short = button:CreateFontString(nil, "OVERLAY", "SunderCombatLogNormalFont")
      button.sunderShortTitle = short
      short:SetPoint("LEFT", button, "LEFT")
      short:SetJustifyH("LEFT")
      self:UpdateButtonHighlightFont(button)
    end
    Core.Components.WindowManager:ApplyWindowTitle(short)
    short:SetWidth(width)
    Core.Components.WindowManager:FitPlainLabel(short, caption, width)
  end
  if short then
    short:SetShown(compact)
    label:SetShown(not compact)
  end
end

local function filterMenuColor(menu, hovered)
  local color = Core:GetThemeColor(hovered and "tabHighlightTextColor" or "tabTextColor") or Constants.COLORS.apache
  for _, dot in ipairs(menu.sunderDots) do dot:SetVertexColor(color.r, color.g, color.b, 1) end
end

local function filterMenuTip(menu)
  GameTooltip:SetText(_G.ADDITIONAL_FILTERS)
  if menu.sunderCaption then GameTooltip:AddLine(menu.sunderCaption, 1, 1, 1) end
  GameTooltip:Show()
end

-- Native overflow can move the selected filter into Additional filters on
-- the same click that selects it. Keep the name on that existing menu.
local function fitFilterMenu(menu, space)
  if not menu.sunderDots then return end
  local manager = Core.Components.WindowManager
  local label = menu.sunderText
  local selected = _G.Blizzard_CombatLog_CurrentSettings
  local name = selected and not selected.isTemp and selected.onQuickBar == false and selected.name
  if (_G.canaccessvalue and not _G.canaccessvalue(name)) or (_G.issecretvalue and _G.issecretvalue(name))
    or type(name) ~= "string" or name == "" then name = nil end
  if name ~= menu.sunderCaption then
    menu.sunderCaption = name
    manager:RefreshOwnedTooltip(menu, filterMenuTip)
  end
  local width = 0
  if name and space >= 36 then
    manager:ApplyWindowTitle(label)
    label:SetWidth(space - 12)
    manager:FitPlainLabel(label, name, space - 12)
    width = math.min(space - 12, manager:TextWidth(label, label:GetText(), manager:WindowTitleSize()))
  end
  local size = math.max(Constants.COMBAT_LOG_BAR_HEIGHT, width + 12)
  menu:SetWidth(size)
  label:SetShown(width > 0)
  if width > 0 then label:SetWidth(width) end
  local color = Core:GetThemeColor("tabHighlightTextColor") or Constants.COLORS.apache
  label:SetTextColor(color.r, color.g, color.b, color.a or 1)
  manager:RefreshTextFeedback(menu)
  filterMenuColor(menu, menu.actionHoverLabel)
  menu.sunderFilterLine:SetColorTexture(color.r, color.g, color.b, .8)
  menu.sunderFilterLine:SetWidth(width > 0 and width or size)
  menu.sunderFilterLine:SetShown(name ~= nil and Core.db.profile.chatSelectionIndicator ~= false)
end

function CombatLogBarMixin:StyleButtons(restoreSelection)
  local visible, desired = {}, 0
  local manager = Core.Components.WindowManager
  local titleSize = manager:WindowTitleSize()
  local buttonIndex = 1

  while true do
    local button = _G["CombatLogQuickButtonFrameButton"..buttonIndex]
    if button == nil then
      break
    end

    button:SetNormalFontObject("SunderCombatLogNormalFont")
    self:UpdateButtonHighlightFont(button)

    if not button.sunderHoverHooked then
      button.sunderHoverHooked = true
      button:HookScript("OnEnter", function (target)
        target.sunderHovered = true
        self:UpdateButtonHighlightFont(target)
        if target.sunderClipped then showFilterTooltip(target) end
      end)
      local function clearHover(target)
        target.sunderHovered = false
        self:UpdateButtonHighlightFont(target)
        manager:HideOwnedTooltip(target)
      end
      button:HookScript("OnLeave", clearHover)
      button:HookScript("OnHide", clearHover)
      if type(_G.Blizzard_CombatLog_QuickButton_OnClick) ~= "function" then
        button:HookScript("OnClick", function () self:StyleButtons() end)
      end
    end

    local text = button:GetFontString()
    if text and button:IsShown() then
      -- Reset and Revert restore the filter without refreshing its highlight.
      if restoreSelection then
        if isSelectedFilterButton(button) then button:LockHighlight() else button:UnlockHighlight() end
      end
      text:ClearAllPoints()
      text:SetPoint("LEFT", button, "LEFT")
      text:SetJustifyH("LEFT")
      text:SetWordWrap(false)
      -- The native label keeps a stock width independent of its button.
      local measured = manager:TextWidth(text, text:GetText() or "", titleSize)
      button.sunderWidth = math.max(24, measured + 4 + BUTTON_RIGHT_PADDING)
      desired = desired + button.sunderWidth
      visible[#visible + 1] = button
    end

    buttonIndex = buttonIndex + 1
  end

  local left = getLeftTextPadding() + TEXT_ALIGNMENT_OFFSET
  local menu = _G.CombatLogQuickButtonFrame_CustomAdditionalFilterButton
  local reserved = menu and not menu:IsShown() and 0 or Constants.COMBAT_LOG_BAR_HEIGHT
  local available = self:GetWidth() - left - reserved
  local limit = desired > available and captionLimit(visible, available)
  local used = left
  for i, button in ipairs(visible) do
    local width = math.min(button.sunderWidth, limit or button.sunderWidth)
    local natural = button.sunderWidth - BUTTON_RIGHT_PADDING
    local labelWidth = math.min(natural, width - 8)
    button.sunderClipped = labelWidth < natural - 4
    button:SetWidth(width)
    used = used + width
    self:FitFilterCaption(button, labelWidth)
    button.sunderFilterLine:SetWidth(labelWidth)
    button:ClearAllPoints()
    if i > 1 then
      button:SetPoint("LEFT", visible[i - 1], "RIGHT")
    else
      button:SetPoint("LEFT", self, "LEFT", left, 0)
    end
    if button.sunderHovered then
      if button.sunderClipped then
        manager:RefreshOwnedTooltip(button, showFilterTooltip)
      else
        manager:HideOwnedTooltip(button)
      end
    end
  end
  if menu and menu:IsShown() then fitFilterMenu(menu, self:GetWidth() - used) end
end

function CombatLogBarMixin:StyleControls()
  local texture = _G.CombatLogQuickButtonFrame_CustomTexture
  if texture then
    texture:SetTexture(nil)
    texture:Hide()
  end

  local progressBar = _G.CombatLogQuickButtonFrame_CustomProgressBar
  if progressBar then
    progressBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    progressBar:SetStatusBarColor(Constants.COLORS.apache.r, Constants.COLORS.apache.g, Constants.COLORS.apache.b)
    progressBar:ClearAllPoints()
    progressBar:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT")
    progressBar:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT")
    progressBar:SetHeight(2)
  end

  local filterButton = _G.CombatLogQuickButtonFrame_CustomAdditionalFilterButton
  if filterButton then
    filterButton:SetSize(Constants.COMBAT_LOG_BAR_HEIGHT, Constants.COMBAT_LOG_BAR_HEIGHT)
    filterButton:ClearAllPoints()
    filterButton:SetPoint("TOPRIGHT", self, "TOPRIGHT")
    filterButton:SetHitRectInsets(0, 0, 0, 0)

    for _, buttonTexture in ipairs({
      filterButton:GetNormalTexture(),
      filterButton:GetPushedTexture(),
      filterButton:GetDisabledTexture(),
      filterButton:GetHighlightTexture(),
    }) do
      if buttonTexture then
        buttonTexture:SetTexture(nil)
      end
    end

    if filterButton.sunderText == nil then
      filterButton.sunderText = filterButton:CreateFontString(nil, "OVERLAY", "SunderCombatLogHighlightFont")
      local manager = Core.Components.WindowManager
      filterButton.sunderDots = manager:CreateOverflowDots(filterButton, "RIGHT", -4)
      filterButton.sunderText:SetPoint("LEFT")
      filterButton.sunderText:SetJustifyH("LEFT")
      filterButton.sunderText:SetWordWrap(false)
      filterButton.sunderFilterLine = filterButton:CreateTexture(nil, "ARTWORK")
      filterButton.sunderFilterLine:SetPoint("BOTTOMLEFT")
      filterButton.sunderFilterLine:SetHeight(1)
      manager:BindTextFeedback(filterButton, filterButton.sunderText)
      filterButton:HookScript("OnEnter", function (menu)
        filterMenuColor(menu, true)
        manager:RefreshOwnedTooltip(menu, filterMenuTip)
      end)
      filterButton:HookScript("OnLeave", function (menu) filterMenuColor(menu, false) end)
    end
  end
end

function CombatLogBarMixin:RefreshButtons()
  if Constants.ENV ~= "retail" and type(_G.Blizzard_CombatLog_Update_QuickButtons) == "function" then
    _G.Blizzard_CombatLog_Update_QuickButtons()
  else
    self:StyleButtons()
  end
end

function CombatLogBarMixin:Init(parent, slidingMessageFrame)
  self.sunderParent = parent
  self.useParentWidth = false
  self.slidingMessageFrame = slidingMessageFrame
  self:SetParent(_G.GENERAL_CHAT_DOCK or _G.GeneralDockManager or parent)
  self:SetIgnoreParentAlpha(false)
  self:SetFrameStrata("MEDIUM")

  if not self.sunderHooks:IsHooked(self, "Show") then
    -- The native XML OnShow resets the filter anchors even when the parent
    -- fades back into view without a direct Show call on the bar.
    self:HookScript("OnShow", function (bar) bar:StyleButtons() end)
    Utils.hookPresentation(self.sunderHooks, self, "Show", function (frame)
      if (self.sunderParent and self.sunderParent.mainBodyClipped) or Core.db.profile.combatLogHidden or getPosition() == "HIDDEN" or not self:IsCombatLogVisible() then
        frame:Hide()
      else
        local wasVisible = frame:IsVisible()
        self.sunderHooks.hooks[frame].Show(frame)
        if wasVisible then frame:StyleButtons() end
      end
    end, true)
  end

  if not self.sunderHooks:IsHooked(slidingMessageFrame, "OnShow") then
    self.sunderHooks:HookScript(slidingMessageFrame, "OnShow", function ()
      self:UpdateVisibility()
    end)
  end

  if not self.sunderHooks:IsHooked(slidingMessageFrame, "OnHide") then
    self.sunderHooks:HookScript(slidingMessageFrame, "OnHide", function ()
      self:UpdateVisibility()
    end)
  end

  -- Quick buttons, Additional Filters and temporary unit filters can all
  -- call the local layout pass without reaching its exported counterpart.
  for _, name in ipairs({
    "Blizzard_CombatLog_Update_QuickButtons",
    "Blizzard_CombatLog_QuickButton_OnClick",
    "Blizzard_CombatLog_UnitMenuClick",
  }) do
    if type(_G[name]) == "function" and not self.sunderHooks:IsHooked(name) then
      local unitMenu = name == "Blizzard_CombatLog_UnitMenuClick"
      self.sunderHooks:SecureHook(name, function (action)
        self:StyleButtons(unitMenu and (action == "RESET" or action == "REVERT"))
      end)
    end
  end

  if type(_G.FCFDock_SelectWindow) == "function" and not self.sunderHooks:IsHooked("FCFDock_SelectWindow") then
    self.sunderHooks:SecureHook("FCFDock_SelectWindow", function (dock)
      if dock == _G.GENERAL_CHAT_DOCK then
        self:UpdateVisibility()
        if self:IsCombatLogVisible() then
          self:RefreshButtons()
        end
      end
    end)
  end

  self:StyleControls()
  self:UpdateLayout()
  self:RefreshButtons()

  if self.subscriptions == nil then
    self.subscriptions = {
      Core:Subscribe(UPDATE_CONFIG, function (key)
        if key == "combatLogVisibility" then
          self:UpdateVisibility()
        end

        if key == "combatLogBarLayout" or key == "frameWidth" then
          self:UpdateLayout()
          self:RefreshButtons()
        end

        if key == "font" or key == "messageFontSize" or key == "windowTitleFontSize" or key == "textLeftPadding" then
          self:RefreshButtons()
        end

        if key == "tabTextColor" or key == "tabHighlightTextColor" or key == "chatSelectionIndicator" then
          self:RefreshButtons()
        end

        if key == "headerBackgroundColor" or key == "backgroundFade" then
          self:UpdateBackground()
        end
      end)
    }
  end
end

local isCreated = false

Core.Components.CreateCombatLogBar = function (parent, slidingMessageFrame)
  local frame = _G.CombatLogQuickButtonFrame_Custom
  if frame == nil or isCreated then
    return nil
  end

  local GradientBackgroundMixin = Core.Components.GradientBackgroundMixin
  local object = Mixin(frame, GradientBackgroundMixin, CombatLogBarMixin)
  object.sunderHooks = object.sunderHooks or AceHook:Embed({})
  GradientBackgroundMixin.Init(object)
  CombatLogBarMixin.Init(object, parent, slidingMessageFrame)
  isCreated = true
  return object
end
