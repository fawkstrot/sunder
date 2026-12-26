local Core, Constants = unpack(select(2, ...))
local ChatDockMixin = Core.Components.ChatDockMixin

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local C_Timer = C_Timer
local FCFDock_GetSelectedWindow = FCFDock_GetSelectedWindow
local FCFDock_HideInsertHighlight = FCFDock_HideInsertHighlight
local FCF_SelectDockFrame = FCF_SelectDockFrame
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


local L = Core.Translate or string.format

local function naturalWidth(tab)
  return tab.sunderFullDockWidth or tab:GetWidth()
end

local function flexibleWidth(tab)
  return (tab.sunderInsetLeft or 0) + (tab.sunderInsetRight or 0) + (tab.sunderRoomLead or 0)
end

-- Admission must be independent of the space restored on the previous
-- layout. Keep the actual slot widths and any held drag gap in the dock.
function ChatDockMixin:MeasureNativeInsets(width)
  local edges, last = 0
  for _, frame in ipairs(self.nativeTabFrames) do
    local tab = _G[frame:GetName().."Tab"]
    if tab.UpdateTextLayout then
      width = width - flexibleWidth(tab)
      edges = edges + (self:IsLeadingTab(tab) and 1 or 2)
    end
    last = tab
  end
  return width, edges, last and naturalWidth(last)-flexibleWidth(last) or 0
end

function ChatDockMixin:IsLeadingTab(tab)
  if self.nativeTabOffsets[tab.chatFrame] ~= 0 then return false end
  -- Compare eligible members. Saved ranks can refer to unavailable rooms.
  local firstRoom = self.preparedRoomTabs and self.preparedRoomTabs[1]
  local ranks = self.mainTabRanks
  if not ranks or not firstRoom or not ranks[firstRoom.roomID] then return true end
  local rank = ranks[Core.Components.WindowManager:GroupFrameID(tab.chatFrame)]
  return rank and rank < ranks[firstRoom.roomID]
end

-- Budget digits in the current title font, independent of the number of
-- eligible tabs. The first pass only needs space for one omission.
function ChatDockMixin:OverflowSpace(count)
  local button = self.overflowButton
  local manager = Core.Components.WindowManager
  if button.sunderMeasure then
    local sample = string.rep("8", #tostring(count))
    local size = manager:WindowTitleSize()
    if button.sample ~= sample or button.fontRevision ~= manager.roomTabFontRevision or button.titleSize ~= size then
      button.sample, button.fontRevision, button.titleSize = sample, manager.roomTabFontRevision, size
      local measure = button.sunderMeasure
      manager:ApplyWindowTitle(measure)
      manager:ApplyWindowTitle(button.sunderText)
      measure:SetText(sample)
      button.width = math.max(manager:HeaderButtonSize(), manager:TextWidth(measure, sample, size) + 15)
      button:SetSize(button.width, manager:HeaderButtonSize())
    end
  end
  return (button.width or button:GetWidth() or 16) + 5
end

-- As with room headers, move optional actions into the window menu
-- before crowding the selected title. Budget the actual selection, even
-- after a rename or reorder. Leave the layout independent of unread state.
function ChatDockMixin:FitTabActions(available, needed, lead, selection, more)
  local controls = self.windowControls
  if not controls or not controls.fitMainActions then return available end
  if not selection then
    local frame = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    local tab = frame and self.nativeTabOffsets[frame] and _G[frame:GetName().."Tab"]
    selection = tab and naturalWidth(tab)-flexibleWidth(tab) or 0
  end
  local manager = Core.Components.WindowManager
  local inset = self.windowTitleInset or manager:HeaderTitleInset()
  local badge = manager:WindowTitleSize()*2 + manager.HEADER_TITLE_GAP
  local previous = self.windowActionWidth or 0
  self.tabSelectionReserve = inset+6+math.min(needed, lead+badge+selection+more)
  controls.fitMainActions()
  return available+previous-self.windowActionWidth
end

local function choiceIcon(button)
  if not button.sunderIcon then
    button.sunderIcon = button:CreateTexture(nil, "ARTWORK")
    button.sunderIcon:SetPoint("LEFT", 4, 0)
  end
  local size = Core.Components.WindowManager:TitleIconSize()
  button.sunderIcon:SetSize(size, size)
  return button.sunderIcon
end

local function nativeChoiceIcon(button, frame)
  local tab = _G[frame:GetName().."Tab"]
  local mark = tab.titleIcon
  local texture
  if mark and mark:IsShown() then
    texture = mark:GetTexture()
  elseif frame == _G.ChatFrame1 and Core.db.profile.chatTitleIcons ~= false
      and (Core.db.profile.chatTabIconOverrides or {}).ChatFrame1 ~= "none" then
    texture = Core.Components.WindowManager.CHAT_TITLE_TEXTURE
  end
  if texture and not (button.conversationIcon and button.conversationIcon:IsShown()) then
    local icon = choiceIcon(button)
    icon:SetTexture(texture)
    icon:Show()
  elseif button.sunderIcon then button.sunderIcon:Hide() end
end

local function roomChoice(list, index, source)
  local button = list.roomButtons[index]
  local manager = Core.Components.WindowManager
  if not button then
    button = _G.CreateFrame("Button", nil, list)
    manager:BindTitleButtonFont(button)
    button.roomIndex = index
    button:SetScript("OnClick", function(row) manager:OpenOverflowRoom(row) end)
    list.roomButtons[index] = button
  end
  button.source, button.roomID, button.savedGroup = source, source.roomID, source.savedGroup
  button.host, button.controller = source.host, source.controller
  button.profile, button.character = Core.db.profile, Core.db.char
  button:SetText(source.roomLabel)
  local icon = choiceIcon(button)
  manager:ApplyRoomIcon(icon, source.host, source.roomID, source.controller)
  icon:SetShown(Core.db.profile.chatTitleIcons ~= false)
  button:Show()
  return button
end

-- Blizzard owns the native rows and their draft/selection handlers. Reuse
-- them by frame identity and keep room choices in a separate bounded pool.
function ChatDockMixin:FilterOverflowList(list)
  if not list or not list.buttons then return end
  local byFrame, rows = {}, {}
  for _, button in ipairs(list.buttons) do
    if button.chatFrame and (button:IsShown() or not byFrame[button.chatFrame]) then
      byFrame[button.chatFrame] = button
    end
  end
  for _, frame in ipairs(self.hiddenNativeTabs or {}) do
    local button = byFrame[frame]
    if button then
      rows[#rows+1] = button
      nativeChoiceIcon(button, frame)
      byFrame[frame] = nil
    end
  end
  for _, button in pairs(byFrame) do button:Hide() end
  list.roomButtons = list.roomButtons or {}
  local rooms = self.hiddenRoomTabs or {}
  for index, source in ipairs(rooms) do
    rows[#rows+1] = roomChoice(list, index, source)
  end
  for index = #rooms+1, #list.roomButtons do list.roomButtons[index]:Hide() end
  if self.OrderMainOverflow then self:OrderMainOverflow(rows) end
  list.sunderRows = rows
  if list.numTabs then list.numTabs:SetText(L("Chat windows")) end
end

-- A resize or a room change must not replace the target under a held click.
-- Keep the menu open for count-only updates.
local function sameOverflow(dock, list)
  local rows = list.sunderRows
  if not rows or #rows ~= #dock.hiddenNativeTabs + #dock.hiddenRoomTabs then return false end
  if dock.MainOverflowCurrent then
    local current=dock:MainOverflowCurrent(rows)
    if current~=nil then return current end
  end
  for index, frame in ipairs(dock.hiddenNativeTabs) do
    if rows[index].chatFrame ~= frame then return false end
  end
  for index, source in ipairs(dock.hiddenRoomTabs) do
    local row = rows[#dock.hiddenNativeTabs+index]
    if row.source ~= source or row.host ~= source.host or row.controller ~= source.controller
        or row.profile ~= Core.db.profile or row.character ~= Core.db.char or row.savedGroup ~= source.savedGroup
        or row:GetText() ~= source.roomLabel then return false end
  end
  return true
end

local function countSpace(button, manager, size)
  local source = button.source
  local tab = button.chatFrame and _G[button.chatFrame:GetName().."Tab"]
  local count = source and source.unreadCount or tab and tab.unreadText and tab.unreadText:IsShown() and tab.sunderUnreadCount or 0
  local badge = button.sunderBadge
  if count > 0 then
    if not badge then
      badge = button:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
      button.sunderBadge = badge
      badge:SetPoint("RIGHT", -8, 0)
      manager:CenterHeaderLabel(badge)
    end
    manager:UpdateUnreadBadge(badge, count, size, true, source or tab)
    return badge:GetWidth()+8
  end
  if badge then badge:Hide() end
  return 0
end

local function colorOverflowRow(button)
  local frame, label = button.chatFrame, button:GetFontString()
  if button.sunderIcon then Core.Components.WindowManager:StyleTitleIcon(button.sunderIcon, button.sunderHovered) end
  if button.sunderWash then button.sunderWash:SetShown(button.sunderHovered or false) end
  local tab = frame and frame.isTemporary and _G[frame:GetName().."Tab"]
  if tab and tab.Text then
    label:SetTextColor(tab.Text:GetTextColor())
  else
    setTextColor(label, button.sunderHovered or isSelected(frame))
  end
end

local function readableOffset(value)
  if (not _G.canaccessvalue or _G.canaccessvalue(value)) and type(value) == "number" then return value end
end

-- Native overflow buttons depend on their exact parent chain for click
-- selection. Page by whole rows and use the shared rail without reparenting.
local function scrollChoices(list, offset)
  local rows, page = list.sunderRows, list.sunderPage
  if not rows or not page then return end
  offset = math.max(0, math.min(math.floor(offset+.5), #rows-page))
  if list.sunderOffset == offset then return end
  list.sunderOffset = offset
  local inset, pitch = list.sunderInset, list.sunderPitch
  for index, row in ipairs(rows) do
    local onPage = index > offset and index <= offset+page
    if onPage then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", list, "TOPLEFT", 5, -inset-(index-offset-1)*pitch)
      colorOverflowRow(row)
    end
    row:SetShown(onPage)
  end
  Core.Components.WindowManager:UpdateScrollRail(list, #rows>page, pitch*page, #rows, page, offset, scrollChoices, inset, -3)
end

function ChatDockMixin:StyleOverflowList()
  local list = self.overflowButton.list
  -- TooltipBackdropTemplate tints a translucent atlas. Make only this
  -- list's center solid so text stays legible over a fading transcript.
  if list.SetIgnoreParentAlpha then list:SetIgnoreParentAlpha(true) end
  local center = list.NineSlice and list.NineSlice.Center
  if center then center:SetColorTexture(0, 0, 0, 1) end
  if list.SetBackdropColor then
    list:SetBackdropColor(0, 0, 0, 1)
  end
  if list.SetBackdropBorderColor then
    local color = Constants.COLORS.apache
    list:SetBackdropBorderColor(color.r, color.g, color.b, 0.5)
  end
  -- GeneralDockManager measures the old font once on load. Repeat with
  -- the live title face and Forever's 24-unit heading margins.
  local manager = Core.Components.WindowManager
  local size = manager:WindowTitleSize()
  local width = 160
  local inset = 19
  if list.numTabs then
    list.numTabs:SetFontObject("SunderWindowTitleFont")
    list.numTabs:SetTextColor(0.65, 0.65, 0.65)
    width = math.max(width, manager:TextWidth(list.numTabs, "", size) + 48)
  end
  local rows = list.sunderRows or {}
  if not list.sunderRows then
    for _, button in ipairs(list.buttons or {}) do
      if button:IsShown() then rows[#rows+1] = button end
    end
  end
  for _, button in ipairs(rows) do
    if button:GetFontString() then
      manager:BindTitleButtonFont(button)
      local label = button:GetFontString()
      local extra = countSpace(button, manager, size)
      width = math.max(width, manager:TextWidth(label, "", size) + 50 + extra)
      label:ClearAllPoints()
      label:SetPoint("LEFT", button, "LEFT", 24, 0)
      label:SetPoint("RIGHT", button, "RIGHT", -16-extra, 0)
      label:SetJustifyH("LEFT")
    end
  end
  local scale = UIParent:GetEffectiveScale() / list:GetEffectiveScale()
  width = math.min(width, UIParent:GetWidth() * scale)
  list:SetWidth(width)
  if list.numTabs then
    list.numTabs:SetWidth(width - 48)
    inset = math.max(inset, 5 + list.numTabs:GetStringHeight() + 3)
  end

  local height = manager:HeaderButtonSize()
  for _, button in ipairs(rows) do
    button:SetWidth(width - 10)
    height = math.max(height, button:GetTextHeight())
    local fontString = button:GetFontString()
    if fontString then
      colorOverflowRow(button)
      if not button.sunderHoverHooked then
        button.sunderHoverHooked = true
        button.sunderWash = button:CreateTexture(nil, "BACKGROUND")
        button.sunderWash:SetAllPoints()
        button.sunderWash:SetColorTexture(1, .79, .4, .13)
        button.sunderWash:Hide()
        button:HookScript("OnEnter", function ()
          button.sunderHovered = true
          colorOverflowRow(button)
        end)
        button:HookScript("OnLeave", function ()
          button.sunderHovered = false
          colorOverflowRow(button)
        end)
        button:HookScript("OnHide", function ()
          button.sunderHovered = false
          button.sunderWash:Hide()
        end)
      end
    end
    if button.highlight then
      button.highlight:SetTexture(nil)
    end
  end
  -- Keep the clamped list clear of its opener, above or below the dock.
  local below = readableOffset(self:GetBottom())
  local top = readableOffset(self:GetTop())
  local screen, pitch = UIParent:GetHeight()*scale, height+3
  local space = below and top and math.max(below, screen-top) or screen
  local page = math.min(#rows, math.max(1, math.floor((space-inset-6)/pitch)))
  local totalHeight = inset+6+page*pitch
  list:SetHeight(totalHeight)
  for _, button in ipairs(rows) do button:SetHeight(height) end
  if list.sunderRows then
    if page < #rows and not list.sunderWheel then
      list.sunderWheel = true
      list:EnableMouseWheel(true)
      list:HookScript("OnMouseWheel", function(owner, delta)
        scrollChoices(owner, (owner.sunderOffset or 0)-delta)
      end)
    end
    local previous = list.sunderOffset or 0
    list.sunderOffset, list.sunderPage, list.sunderInset, list.sunderPitch = nil, page, inset, pitch
    scrollChoices(list, previous)
  else
    for index, button in ipairs(rows) do
      button:ClearAllPoints()
      button:SetPoint("TOPLEFT", list, "TOPLEFT", 5, -inset-(index-1)*pitch)
    end
  end
  local dockHeight = readableOffset(self:GetHeight()) or Constants.DOCK_HEIGHT
  local gap = math.max(0, (dockHeight - self.overflowButton:GetHeight()) / 2)
  list:SetFrameStrata("DIALOG")
  list:ClearAllPoints()
  if below and top and below < totalHeight and UIParent:GetHeight() * scale - top > below then
    list:SetPoint("BOTTOMRIGHT", self.overflowButton, "TOPRIGHT", 0, gap)
  else
    list:SetPoint("TOPRIGHT", self.overflowButton, "BOTTOMRIGHT", 0, -gap)
  end
end

function ChatDockMixin:UpdateOverflowButtonHighlight()
  local highlightTexture = self.overflowButton:GetHighlightTexture()
  if highlightTexture then
    highlightTexture:SetTexture(nil)
  end
  if self.overflowButton.sunderText then
    local button = self.overflowButton
    local color = button.sunderHovered and Constants.COLORS.apache or Core:GetThemeColor("tabTextColor") or Constants.COLORS.apache
    button.sunderText:SetTextColor(color.r, color.g, color.b, 1)
    for _, dot in ipairs(button.sunderDots or {}) do
      dot:SetVertexColor(color.r, color.g, color.b, 1)
    end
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
  if button.sunderText == nil then
    button.sunderDots = Core.Components.WindowManager:CreateOverflowDots(button, "LEFT", 4)
    button.sunderText = button:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
    button.sunderText:SetPoint("LEFT", button, "LEFT", 11, 0)
    Core.Components.WindowManager:CenterHeaderLabel(button.sunderText)
    button.sunderMeasure = button:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
    button.sunderMeasure:Hide()
  end
  self:UpdateOverflowButtonHighlight()

  button:HookScript("OnEnter", function ()
    button.sunderHovered = true
    self:UpdateOverflowButtonHighlight()
  end)
  local function resetHover()
    button.sunderHovered = false
    self:UpdateOverflowButtonHighlight()
  end
  button:HookScript("OnLeave", resetHover)
  button:HookScript("OnHide", resetHover)
  self.sunderHooks:HookScript(button.list, "OnHide", function (list)
    list.sunderRows, list.sunderOffset, list.sunderPage = nil, nil, nil
    for _, row in ipairs(list.roomButtons or {}) do
      row.source, row.host, row.controller, row.savedGroup = nil, nil, nil, nil
      row.profile, row.character = nil, nil
    end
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
  local offsets, frames = {}, {}
  local hasPreviousSlot = false

  -- Blizzard initially anchors the viewport to a native tab. Break that
  -- dependency before moving any of those tabs into the scroll child.
  self.scrollFrame:SetScript("OnUpdate", nil)
  self.scrollFrame:ClearAllPoints()
  for index, chatFrame in ipairs(orderedFrames) do
    local tab = _G[chatFrame:GetName().."Tab"]
    if tab and tab:IsShown() then
      frames[#frames+1] = chatFrame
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
      totalWidth = totalWidth + naturalWidth(tab)
      hasPreviousSlot = true
    end
  end

  if gap and gap.index == #orderedFrames + 1 then
    if hasPreviousSlot then
      totalWidth = totalWidth + 1
    end
    totalWidth = totalWidth + gap.width
  end

  self.nativeTabWidth, self.nativeTabOffsets, self.nativeTabFrames = totalWidth, offsets, frames
  local wm = Core.Components.WindowManager
  local available = self:GetWidth() - (self.windowActionWidth or 0) - (self.windowTitleInset or wm:HeaderTitleInset())
  local lead = wm:LayoutRoomTabs(self, totalWidth, available, reason)
  self:LayoutTabViewport(lead, keepSelectedVisible)
end

-- Pick a deterministic run of complete native tabs around the selection.
-- The previous scroll position is relevant only during a drag. Include an
-- active room at the end when it cannot fit after all native slots.
local function nativeSpan(dock, width, room)
  local frames, offsets = dock.nativeTabFrames, dock.nativeTabOffsets
  local index = #frames+1
  local first, last
  if room then
    first, last = room.tabX, room.tabX+room.tabWidth
  elseif #frames > 0 then
    local selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    index = 1
    for i, frame in ipairs(frames) do
      if frame == selected then index = i; break end
    end
    first = offsets[frames[index]]
    last = first+naturalWidth(_G[frames[index]:GetName().."Tab"])
  else
    return 0, width
  end
  local omitted = #frames - (room and 0 or 1)
  for i = index-1, 1, -1 do
    local start = offsets[frames[i]]
    if last-start > width then break end
    first = start
    omitted = omitted-1
  end
  for i = index+1, #frames do
    local finish = offsets[frames[i]]+naturalWidth(_G[frames[i]:GetName().."Tab"])
    if finish-first > width then break end
    last = finish
    omitted = omitted-1
  end
  return first, math.min(width, last-first), omitted
end

-- Counters and available insets can change without a native reorder.
-- Move just the affected suffix. Reparenting here can cause an anchor cycle.
function ChatDockMixin:SetNativeInsets(general, lead, extra)
  local delta = 0
  local offsets = self.nativeTabOffsets
  for _, frame in ipairs(self.nativeTabFrames) do
    local tab = _G[frame:GetName().."Tab"]
    local left = self:IsLeadingTab(tab) and 0 or extra
    local picker = tab == general and lead or 0
    if delta ~= 0 then
      offsets[frame] = offsets[frame]+delta
      tab:SetPoint("LEFT", self.scrollFrame.child, "LEFT", offsets[frame], 0)
    end
    if tab.UpdateTextLayout and (tab.sunderInsetLeft ~= left or tab.sunderInsetRight ~= extra
        or tab.sunderRoomLead ~= picker) then
      local previous = naturalWidth(tab)
      tab.sunderInsetLeft, tab.sunderInsetRight, tab.sunderRoomLead = left, extra, picker
      tab:UpdateTextLayout()
      delta = delta + naturalWidth(tab) - previous
    end
  end
  self.nativeTabWidth = self.nativeTabWidth+delta
  return self.nativeTabWidth
end

-- An unread total beside the bubbles can change the viewport without
-- reparenting Blizzard tabs in the middle of a native update.
function ChatDockMixin:LayoutTabViewport(lead, keepSelectedVisible)
  local viewport, button = self.scrollFrame, self.overflowButton
  local room = self.roomOverflow
  local totalWidth = room and room.tabX+room.tabWidth or self.nativeTabWidth
  local inset = (self.windowTitleInset or Core.Components.WindowManager:HeaderTitleInset()) + lead
  viewport:SetPoint("LEFT", self, "LEFT", inset, 0)
  local actions = self.windowActionWidth or 0
  local width = math.max(1, self:GetWidth()-actions-inset)
  local hidden, rooms = {}, self.hiddenRoomTabs or {}
  self.hiddenNativeTabs = hidden
  local drag = keepSelectedVisible == false
  local overflow = #rooms > 0 or room or totalWidth > width and (#self.nativeTabFrames > 1 or drag)
  if overflow then
    width = math.max(1, width-self:OverflowSpace(math.max(1, #rooms)))
  end

  local first, span = 0, width
  if drag then
    first = math.min(viewport:GetHorizontalScroll(), math.max(0, totalWidth-width))
  elseif room or totalWidth > width then
    local omitted
    first, span, omitted = nativeSpan(self, width, room)
    if overflow and omitted and #rooms+omitted >= 10 then
      width = math.max(1, self:GetWidth()-actions-inset-self:OverflowSpace(#rooms+omitted))
      first, span = nativeSpan(self, width, room)
    end
  end
  local selected = FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
  local active = selected and self.nativeTabOffsets[selected] and _G[selected:GetName().."Tab"]
  if drag or room or not active or not active.SetDockTitleLimit or naturalWidth(active) <= span then active = nil end
  if self.compactTab and self.compactTab ~= active then self.compactTab:SetDockTitleLimit(nil) end
  self.compactTab = active
  if active then active:SetDockTitleLimit(span) end
  for _, frame in ipairs(self.nativeTabFrames) do
    local start = self.nativeTabOffsets[frame]
    if start >= first+span or start+_G[frame:GetName().."Tab"]:GetWidth() <= first then
      hidden[#hidden+1] = frame
    end
  end
  if self.PositionMainTabs then self:PositionMainTabs(first,span,drag) end
  local shortcut = Core.Components.WindowManager.roomShortcut
  if shortcut and shortcut:GetParent()==self then
    local x = self.mainGeneralX or self.nativeTabOffsets[_G.ChatFrame1]
    shortcut:SetShown(not drag and x and x>=first and x+shortcut:GetWidth()<=first+span+.5 or false)
  end
  local count = #hidden+#rooms
  local list = button.list
  if count > 0 or drag and overflow then
    -- Reserve the lane for edge scrolling. During a drag the visible
    -- slots are transient and the picker cannot accept a selection.
    if button.sunderText and not drag then button.sunderText:SetText(tostring(count)) end
    button:ClearAllPoints()
    button:SetPoint("RIGHT", self, "RIGHT", -actions, 0)
    button:SetShown(not drag)
    viewport:SetPoint("RIGHT", button, "LEFT", -5-(width-span), 0)
    if list:IsShown() then
      if drag or not sameOverflow(self, list) then
        list:Hide()
      else
        self:StyleOverflowList()
      end
    end
  else
    button:Hide()
    list:Hide()
    viewport:SetPoint("RIGHT", self, "RIGHT", -actions, 0)
  end
  viewport.child:SetWidth(math.max(1, totalWidth, width))
  viewport:SetHorizontalScroll(first)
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
    if (not canaccessvalue or canaccessvalue(center)) and center and cursorX < center then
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

local function dragX()
  local x,scale=GetCursorPosition(),UIParent:GetEffectiveScale()
  if canaccessvalue and (not canaccessvalue(x) or not canaccessvalue(scale)) then return end
  if type(x)=="number" and type(scale)=="number" and scale>0 then return x/scale end
end

function ChatDockMixin:UpdateTabDrag(elapsed)
  local drag = self.tabDrag
  if drag == nil then
    return
  end

  local cursorX = dragX()
  if not cursorX or InCombatLockdown() then self:StopTabDrag(drag.tab,true);return end
  if drag.transfer then
    local manager=Core.Components.WindowManager
    if not manager:GroupDropCurrent(drag.drop) then self:StopTabDrag(drag.tab,true);return end
    drag.drop = manager:UpdateGroupDrop(drag,false)
    self.insertHighlight:Hide()
    if not drag.drop or drag.drop.target then return end
  end
  self:AutoScrollTabDrag(cursorX, elapsed)
  if drag.keepSlots then return end
  local dropIndex = self:GetDropIndex(cursorX, drag.remainingFrames)
  if dropIndex ~= drag.dropIndex then
    drag.dropIndex = dropIndex
    self:LayoutDockedTabs(drag.remainingFrames, false, {
      index = dropIndex,
      width = drag.tab:GetWidth(),
    })
  end

  if drag.transfer then return end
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
  if InCombatLockdown() then return true end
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
  if canaccessvalue and (not canaccessvalue(left) or not canaccessvalue(bottom)) then return true end
  if draggedFrame == nil or left == nil or bottom == nil then
    return false
  end

  if Constants.ENV ~= "retail" then
    _G.SELECTED_CHAT_FRAME = draggedFrame
    FCF_SelectDockFrame(draggedFrame)
  end
  local manager=Core.Components.WindowManager
  local serials=Core.db.char and Core.db.char.nativeGroupSerials
  self.tabDrag = {
    profile = Core.db.profile,
    serial = serials and serials[draggedFrame:GetName()],
    transfer = manager.CanDetachGroupFrame and manager:CanDetachGroupFrame(draggedFrame),
    button = button or "LeftButton",
    dropIndex = draggedIndex,
    draggedFrame = draggedFrame,
    remainingFrames = remainingFrames,
    tab = tab,
  }

  if self.tabDrag.transfer and self.mainTabRanks then
    -- Leave the gap at the old mixed slot. Rebuilding a native-only
    -- placeholder would move room targets under the held pointer.
    self.tabDrag.keepSlots=true
    local shortcut=manager.roomShortcut
    if shortcut and shortcut:GetParent()==self then shortcut:Hide() end
    if self.overflowButton then
      self.overflowButton.list:Hide()
      self.overflowButton:Hide()
    end
  else
    self:LayoutDockedTabs(remainingFrames, false, {
      index = draggedIndex,
      width = tab:GetWidth(),
    })
  end

  tab:SetMovable(true)
  tab:SetParent(UIParent)
  tab:SetFrameStrata("DIALOG")
  tab:ClearAllPoints()
  tab:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
  tab:StartMoving()
  tab:LockHighlight()
  if not tab.sunderCancelDrag then
    tab.sunderCancelDrag=true
    tab:HookScript("OnHide",function(b)self:StopTabDrag(b,true)end)
  end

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

function ChatDockMixin:StopTabDrag(tab,cancel)
  local drag = self.tabDrag
  if drag == nil or drag.tab ~= tab then
    return
  end

  local manager=Core.Components.WindowManager
  local cursorX=dragX()
  local serials=Core.db.char and Core.db.char.nativeGroupSerials
  cancel=cancel or not cursorX or InCombatLockdown() or Core.db.profile~=drag.profile
    or not manager:CanMove(manager:Settings("main")) or not drag.draggedFrame.isDocked
    or drag.serial~=(serials and serials[drag.draggedFrame:GetName()])
  local drop,blocked
  if drag.transfer and not manager:GroupDropCurrent(drag.drop) then cancel=true end
  if drag.transfer and not cancel then
    drop,blocked=manager:UpdateGroupDrop(drag,false)
    cancel=blocked
  end
  if drag.transfer then manager:ClearGroupDrop(drag) end
  if not cancel and not drag.transfer then drag.dropIndex=self:GetDropIndex(cursorX,drag.remainingFrames) end

  self.tabDrag = nil
  tab:StopMovingOrSizing()
  tab:SetScript("OnUpdate", nil)
  tab:SetMovable(false)
  tab:SetFrameStrata("LOW")
  tab:UnlockHighlight()
  FCFDock_HideInsertHighlight(GENERAL_CHAT_DOCK)

  tab:SetParent(self.scrollFrame.child)
  tab:ClearAllPoints()
  tab:SetPoint("LEFT", self.scrollFrame.child, "LEFT", 0, 0)

  if not cancel then
    if drag.transfer then
      if drop then manager:CommitGroupDrop(drag,drop,false)
      else manager:SeparateDraggedTab(drag) end
    else
      table.insert(drag.remainingFrames,drag.dropIndex,drag.draggedFrame)
      self:SaveTabOrder(drag.remainingFrames)
    end
  end
  self:UpdateTabOrder()
end
