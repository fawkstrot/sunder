local Core, Constants = unpack(select(2, ...))
local ChatDockMixin = Core.Components.ChatDockMixin

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local C_Timer = C_Timer
local FCFDock_GetSelectedWindow = FCFDock_GetSelectedWindow
local FCFDock_HideInsertHighlight = FCFDock_HideInsertHighlight
local FCFDockOverflowListButton_SetValue = FCFDockOverflowListButton_SetValue
local FCF_SelectDockFrame = FCF_SelectDockFrame
local CHAT_WINDOWS_COUNT = CHAT_WINDOWS_COUNT
local GENERAL_CHAT_DOCK = GENERAL_CHAT_DOCK
local GetCursorPosition = GetCursorPosition
local IsMouseButtonDown = IsMouseButtonDown
local UIParent = UIParent
-- luacheck: pop

local TAB_DRAG_SCROLL_EDGE = 32
local TAB_DRAG_SCROLL_SPEED = 300

local function setTextColor(text, highlighted)
  local color = Core:GetThemeColor(highlighted and "tabHighlightTextColor" or "tabTextColor") or Constants.COLORS.apache
  text:SetTextColor(color.r, color.g, color.b, 1)
  text:SetAlpha(color.a or 1)
end

local function isSelected(chatFrame)
  return not Core.Components.WindowManager.activeRoomTab and chatFrame and chatFrame.isDocked and GENERAL_CHAT_DOCK.selected == chatFrame
end


function ChatDockMixin:FilterOverflowList(list)
  if not Core.db.profile.combatLogHidden or list == nil or list.buttons == nil then
    return
  end

  local orderedFrames = self:GetOrderedDockFrames()
  if list.numTabs then
    list.numTabs:SetFormattedText(CHAT_WINDOWS_COUNT, #orderedFrames)
  end

  for index, chatFrame in ipairs(orderedFrames) do
    local button = list.buttons[index]
    if button then
      FCFDockOverflowListButton_SetValue(button, chatFrame)
    end
  end

  for index = #orderedFrames + 1, #list.buttons do
    list.buttons[index]:Hide()
  end
end

function ChatDockMixin:StyleOverflowList()
  local list = self.overflowButton.list
  if list.SetBackdropColor then
    list:SetBackdropColor(0, 0, 0, 0.9)
  end
  if list.SetBackdropBorderColor then
    local color = Constants.COLORS.apache
    list:SetBackdropBorderColor(color.r, color.g, color.b, 0.5)
  end
  -- Forever measures before we apply the title font. Keep its 19-unit
  -- minimum inset and linked row anchors, allowing taller text to wrap.
  local inset = 19
  if list.numTabs then
    list.numTabs:SetFontObject("SunderWindowTitleFont")
    list.numTabs:SetTextColor(0.65, 0.65, 0.65)
    inset = math.max(inset, 5 + list.numTabs:GetStringHeight() + 3)
  end

  local totalHeight = inset + 6
  for index, button in ipairs(list.buttons or {}) do
    Core.Components.WindowManager:BindTitleButtonFont(button)
    if index == 1 then button:SetPoint("TOPLEFT", list, "TOPLEFT", 5, -inset) end
    if button:IsShown() then
      button:SetHeight(button:GetTextHeight())
      totalHeight = totalHeight + button:GetHeight() + 3
    end
    local fontString = button:GetFontString()
    if fontString then
      local tab = button.chatFrame and _G[button.chatFrame:GetName().."Tab"]
      if button.chatFrame and button.chatFrame.isTemporary and tab and tab.Text then
        fontString:SetTextColor(tab.Text:GetTextColor())
      else
        setTextColor(fontString, button.sunderHovered or isSelected(button.chatFrame))
        if not button.sunderHoverHooked then
          button.sunderHoverHooked = true
          button:HookScript("OnEnter", function ()
            button.sunderHovered = true
            setTextColor(button:GetFontString(), true)
          end)
          button:HookScript("OnLeave", function ()
            button.sunderHovered = false
            self:StyleOverflowList()
          end)
        end
      end
    end
    if button.highlight then
      button.highlight:SetTexture(nil)
    end
  end
  list:SetHeight(totalHeight)
end

function ChatDockMixin:UpdateOverflowButtonHighlight()
  local highlightTexture = self.overflowButton:GetHighlightTexture()
  if highlightTexture then
    highlightTexture:SetTexture(nil)
  end
  if self.overflowButton.sunderText then
    setTextColor(self.overflowButton.sunderText, self.overflowButton.sunderHovered)
  end
end

function ChatDockMixin:StyleOverflowButton()
  local button = self.overflowButton
  button:SetSize(Constants.DOCK_ROW_HEIGHT, Constants.DOCK_ROW_HEIGHT)
  button.width = Constants.DOCK_ROW_HEIGHT
  button:SetAlpha(1)

  local normalTexture = button:GetNormalTexture()
  if normalTexture then
    normalTexture:SetTexture(nil)
  end
  local highlightTexture = button:GetHighlightTexture()
  if highlightTexture then
    highlightTexture:SetTexture("Interface\\Buttons\\WHITE8X8")
    highlightTexture:ClearAllPoints()
    highlightTexture:SetAllPoints(button)
    self:UpdateOverflowButtonHighlight()
  end

  if button.sunderText == nil then
    button.sunderText = button:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
    button.sunderText:SetPoint("CENTER", 0, 0)
    Core.Components.WindowManager:CenterHeaderLabel(button.sunderText)
    button.sunderText:SetText("...")
  end
  setTextColor(button.sunderText, button.sunderHovered)

  button:HookScript("OnEnter", function ()
    button.sunderHovered = true
    setTextColor(button.sunderText, true)
  end)
  button:HookScript("OnLeave", function ()
    button.sunderHovered = false
    setTextColor(button.sunderText, false)
  end)
  self.sunderHooks:HookScript(button.list, "OnShow", function ()
    self:FilterOverflowList(button.list)
    self:StyleOverflowList()
  end)
end

function ChatDockMixin:UpdateCombatLogVisibility()
  if Core.db.profile.combatLogHidden and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK) == _G.ChatFrame2 then
    self:SelectVisibleFallback()
  end
  self:UpdateTabOrder()
  if self.overflowButton.list:IsShown() then
    _G.FCFDockOverflowList_Update(self.overflowButton.list, GENERAL_CHAT_DOCK)
  end
end

function ChatDockMixin:LayoutDockedTabs(orderedFrames, keepSelectedVisible, gap, reason)
  if self.windowControls and self.windowControls.fitMainActions then self.windowControls.fitMainActions() end
  local child = self.scrollFrame.child
  local totalWidth = 0
  local offsets = {}
  local hasPreviousSlot = false

  -- Blizzard initially anchors the viewport to a native tab. Break that
  -- dependency before moving any of those tabs into the scroll child.
  self.scrollFrame:SetScript("OnUpdate", nil)
  self.scrollFrame:ClearAllPoints()
  for index, chatFrame in ipairs(orderedFrames) do
    local tab = _G[chatFrame:GetName().."Tab"]
    if tab then
      if gap and gap.index == index then
        if hasPreviousSlot then
          totalWidth = totalWidth + 1
        end
        totalWidth = totalWidth + gap.width
        hasPreviousSlot = true
      end

      if hasPreviousSlot then
        totalWidth = totalWidth + 1
      end

      tab:SetParent(child)
      tab:SetFrameStrata(self:GetFrameStrata())
      tab:SetFrameLevel(child:GetFrameLevel()+1)
      tab:ClearAllPoints()
      tab:SetPoint("LEFT", child, "LEFT", totalWidth, 0)

      offsets[chatFrame] = totalWidth
      totalWidth = totalWidth + tab:GetWidth()
      hasPreviousSlot = true
    end
  end

  if gap and gap.index == #orderedFrames + 1 then
    if hasPreviousSlot then
      totalWidth = totalWidth + 1
    end
    totalWidth = totalWidth + gap.width
  end

  self.nativeTabWidth, self.nativeTabOffsets = totalWidth, offsets
  local wm = Core.Components.WindowManager
  local available = self:GetWidth() - (self.windowActionWidth or 0) - (self.windowTitleInset or wm:HeaderTitleInset())
  local lead = wm:LayoutRoomTabs(self, totalWidth, available, reason)
  self:LayoutTabViewport(lead, keepSelectedVisible)
end

-- An unread total beside the fixed bubbles can change the viewport without
-- reparenting Blizzard tabs in the middle of a native update.
function ChatDockMixin:LayoutTabViewport(lead, keepSelectedVisible)
  local child = self.scrollFrame.child
  local totalWidth, offsets = self.nativeTabWidth, self.nativeTabOffsets
  local room = self.roomOverflow
  if room then totalWidth = room.tabX + room.tabWidth end
  local titleInset = (self.windowTitleInset or Core.Components.WindowManager:HeaderTitleInset()) + lead
  self.scrollFrame:SetPoint("LEFT", self, "LEFT", titleInset, 0)
  local dockWidth = math.max(1,self:GetWidth()-(self.windowActionWidth or 0)-titleInset)
  local overflowWidth = self.overflowButton.width or self.overflowButton:GetWidth() or 16
  local hasOverflow = room ~= nil or totalWidth > dockWidth
  local availableWidth = dockWidth

  if hasOverflow then
    self.overflowButton:ClearAllPoints();self.overflowButton:SetPoint("RIGHT",self,"RIGHT",-(self.windowActionWidth or 0),0)
    self.overflowButton:Show()
    availableWidth = math.max(1, dockWidth - overflowWidth - 5)
  else
    self.overflowButton:Hide()
    self.overflowButton.list:Hide()
    self.scrollFrame:SetPoint("RIGHT", self, "RIGHT", -(self.windowActionWidth or 0), 0)
  end

  child:SetWidth(math.max(1, totalWidth, availableWidth))

  local scrollOffset = self.scrollFrame:GetHorizontalScroll()
  local trim = 0
  if keepSelectedVisible ~= false then
    local selectedFrame = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local selectedOffset = room and room.tabX or offsets[selectedFrame]
    local selectedTab = room or selectedFrame and _G[selectedFrame:GetName().."Tab"]
    if selectedOffset and selectedTab then
      local selectedWidth = selectedTab:GetWidth()
      if selectedWidth >= availableWidth or selectedOffset < scrollOffset then
        scrollOffset = selectedOffset
      elseif selectedOffset + selectedWidth > scrollOffset + availableWidth then
        scrollOffset = selectedOffset + selectedWidth - availableWidth
      end
      -- Do not expose a fragment of the neighboring title next to the
      -- overflow control. Keep the full viewport for dragging or a single
      -- oversized selected tab. Native buttons retain their actual widths.
      if hasOverflow and selectedWidth < availableWidth then
        local first, last = selectedOffset, selectedOffset + selectedWidth
        for frame, start in pairs(offsets) do
          local finish = start + _G[frame:GetName().."Tab"]:GetWidth()
          if start >= scrollOffset and finish <= scrollOffset + availableWidth then
            first, last = math.min(first, start), math.max(last, finish)
          end
        end
        scrollOffset = first
        trim = availableWidth - (last - first)
      end
    end
  end

  if hasOverflow then
    self.scrollFrame:SetPoint("RIGHT", self.overflowButton, "LEFT", -5 - trim, 0)
  end
  local maximumScroll = math.max(0, totalWidth - availableWidth + trim)
  self.scrollFrame:SetHorizontalScroll(math.max(0, math.min(scrollOffset, maximumScroll)))
end

-- Tab widths also change while Blizzard's FCFDock_UpdateTabs is mid-loop (its tab colour update reaches Sunder),
-- and re-parenting tabs there makes its own anchors loop and abort the update, so changes lay out next frame.
function ChatDockMixin:ScheduleTabOrder(reason)
  -- Coalesce the work, but never let a width change mask a full update.
  if self.tabOrderPending then
    if reason ~= "frameWidth" then self.tabOrderPending = "full" end
    return
  end
  self.tabOrderPending = reason == "frameWidth" and reason or "full"
  C_Timer.After(0, function ()
    local pending = self.tabOrderPending
    self.tabOrderPending = nil
    self:UpdateTabOrder(pending)
  end)
end

function ChatDockMixin:UpdateTabOrder(reason)
  if self.tabDrag then
    return
  end

  local combatLogTab = _G.ChatFrame2Tab
  if combatLogTab then
    combatLogTab:SetShown(not Core.db.profile.combatLogHidden)
  end
  self:LayoutDockedTabs(self:GetOrderedDockFrames(), true, nil, reason)
  self:UpdateTabVisualStates()
end

function ChatDockMixin:GetDropIndex(cursorX, orderedFrames)
  for index, chatFrame in ipairs(orderedFrames) do
    local tab = _G[chatFrame:GetName().."Tab"]
    local center = tab and tab:GetCenter()
    if center and cursorX < center then
      return index
    end
  end
  return #orderedFrames + 1
end

function ChatDockMixin:AutoScrollTabDrag(cursorX, elapsed)
  local scrollLeft = self.scrollFrame:GetLeft()
  local scrollRight = self.scrollFrame:GetRight()
  if scrollLeft == nil or scrollRight == nil then
    return
  end

  local maximumScroll = math.max(0, self.scrollFrame.child:GetWidth() - self.scrollFrame:GetWidth())
  if maximumScroll == 0 then
    return
  end

  local direction = 0
  if cursorX < scrollLeft + TAB_DRAG_SCROLL_EDGE then
    direction = -1
  elseif cursorX > scrollRight - TAB_DRAG_SCROLL_EDGE then
    direction = 1
  end
  if direction ~= 0 then
    local scroll = self.scrollFrame:GetHorizontalScroll() +
      direction * TAB_DRAG_SCROLL_SPEED * math.min(0.05, elapsed or 0)
    self.scrollFrame:SetHorizontalScroll(math.max(0, math.min(maximumScroll, scroll)))
  end
end

function ChatDockMixin:UpdateTabDrag(elapsed)
  local drag = self.tabDrag
  if drag == nil then
    return
  end

  local cursorX = GetCursorPosition() / UIParent:GetScale()
  self:AutoScrollTabDrag(cursorX, elapsed)
  local dropIndex = self:GetDropIndex(cursorX, drag.remainingFrames)
  if dropIndex ~= drag.dropIndex then
    drag.dropIndex = dropIndex
    self:LayoutDockedTabs(drag.remainingFrames, false, {
      index = dropIndex,
      width = drag.tab:GetWidth(),
    })
  end

  local insertHighlight = self.insertHighlight
  insertHighlight:ClearAllPoints()
  local targetFrame = drag.remainingFrames[drag.dropIndex]
  if targetFrame then
    insertHighlight:SetPoint("CENTER", _G[targetFrame:GetName().."Tab"], "LEFT", 0, 0)
  elseif #drag.remainingFrames > 0 then
    local lastFrame = drag.remainingFrames[#drag.remainingFrames]
    insertHighlight:SetPoint("CENTER", _G[lastFrame:GetName().."Tab"], "RIGHT", 0, 0)
  else
    insertHighlight:SetPoint("CENTER", self, "LEFT", 0, 0)
  end
  insertHighlight:Show()
end

function ChatDockMixin:StartTabDrag(tab, button)
  if self.tabDrag then
    return false
  end

  local orderedFrames = self:GetOrderedDockFrames()
  local draggedFrame
  local remainingFrames = {}
  local draggedIndex
  for index, chatFrame in ipairs(orderedFrames) do
    if _G[chatFrame:GetName().."Tab"] == tab then
      draggedFrame = chatFrame
      draggedIndex = index
    else
      table.insert(remainingFrames, chatFrame)
    end
  end

  local left = tab:GetLeft()
  local bottom = tab:GetBottom()
  if draggedFrame == nil or left == nil or bottom == nil then
    return false
  end

  if Constants.ENV ~= "retail" then
    _G.SELECTED_CHAT_FRAME = draggedFrame
    FCF_SelectDockFrame(draggedFrame)
  end
  self.tabDrag = {
    button = button or "LeftButton",
    dropIndex = draggedIndex,
    draggedFrame = draggedFrame,
    remainingFrames = remainingFrames,
    tab = tab,
  }

  self:LayoutDockedTabs(remainingFrames, false, {
    index = draggedIndex,
    width = tab:GetWidth(),
  })

  tab:SetMovable(true)
  tab:SetParent(UIParent)
  tab:SetFrameStrata("DIALOG")
  tab:ClearAllPoints()
  tab:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
  tab:StartMoving()
  tab:LockHighlight()

  tab:SetScript("OnUpdate", function (_, elapsed)
    local drag = self.tabDrag
    if drag == nil then
      tab:SetScript("OnUpdate", nil)
      return
    end

    if not IsMouseButtonDown(drag.button) then
      self:StopTabDrag(tab)
      return
    end
    self:UpdateTabDrag(elapsed)
  end)
  self:UpdateTabDrag()
  return true
end

function ChatDockMixin:StopTabDrag(tab)
  local drag = self.tabDrag
  if drag == nil or drag.tab ~= tab then
    return
  end

  local cursorX = GetCursorPosition() / UIParent:GetScale()
  drag.dropIndex = self:GetDropIndex(cursorX, drag.remainingFrames)
  local orderedFrames = {}
  for index = 1, #drag.remainingFrames + 1 do
    if index == drag.dropIndex then
      table.insert(orderedFrames, drag.draggedFrame)
    end
    if drag.remainingFrames[index] then
      table.insert(orderedFrames, drag.remainingFrames[index])
    end
  end

  tab:StopMovingOrSizing()
  tab:SetScript("OnUpdate", nil)
  tab:SetMovable(false)
  tab:SetFrameStrata("LOW")
  tab:UnlockHighlight()
  FCFDock_HideInsertHighlight(GENERAL_CHAT_DOCK)

  tab:SetParent(self.scrollFrame.child)
  tab:ClearAllPoints()
  tab:SetPoint("LEFT", self.scrollFrame.child, "LEFT", 0, 0)

  self.tabDrag = nil
  self:SaveTabOrder(orderedFrames)
  self:LayoutDockedTabs(orderedFrames, true)
  self:UpdateTabVisualStates()
end
