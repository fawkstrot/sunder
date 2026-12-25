local Core, Constants = unpack(select(2, ...))
local ChatCopy = Core:GetModule("ChatCopy")
local TextProcessing = Core:GetModule("TextProcessing")
local WM = Core.Components.WindowManager
local PAGE_SIZE = 30
local ICON = "Interface\\AddOns\\Sunder\\Media\\Icons\\search.tga"

local function theme()
  return Core:GetModule("Whispers")
end

local function escape(text)
  return text:gsub("|", "||")
end

local function font(region, size, align, height)
  theme():WorkspaceFont(region, size)
  local path, _, flags = region:GetFont()
  if path then region:SetFont(path, size, flags or "") end
  -- A font object can replace alignment. Two horizontal anchors alone also
  -- leave some labels at zero height when the native font changes.
  region:SetJustifyH(align or "LEFT")
  if height then region:SetHeight(height) end
end

local function receipt(result)
  return result.receivedAt and date("%Y-%m-%d %H:%M", result.receivedAt) or "Date unknown"
end

local function continuation(text, index)
  local byte = text:byte(index)
  return byte and byte >= 128 and byte < 192
end

local function clipEnd(text, limit)
  while limit > 0 and continuation(text, limit + 1) do limit = limit - 1 end
  return limit
end

local function preview(result)
  -- Keep the match visible deep inside an unusually long imported message.
  local text = result.text
  local ranges = result.matches or {}
  local first = 1
  if ranges[1] and ranges[1][1] > 960 then
    first = ranges[1][1] - 96
    while continuation(text, first) do first = first + 1 end
  end
  local limit = clipEnd(text, math.min(#text, first + 1023))
  local parts, offset = {}, first
  if first > 1 then parts[1] = "…" end
  local red, green, blue = theme():InterfaceAccent()
  local accent = ("|cff%02x%02x%02x"):format(math.floor(red * 255), math.floor(green * 255), math.floor(blue * 255))
  for _, range in ipairs(ranges) do
    local start, last = range[1], math.min(range[2], limit)
    if start > limit then break end
    if start >= offset then
      parts[#parts + 1] = escape(text:sub(offset, start - 1))
      parts[#parts + 1] = accent..escape(text:sub(start, last)).."|r"
      offset = last + 1
    end
  end
  parts[#parts + 1] = escape(text:sub(offset, limit))
  if #text > limit then parts[#parts + 1] = "…" end
  local display = table.concat(parts)
  return TextProcessing.ColorPersonNames and TextProcessing:ColorPersonNames(display, result) or display
end

local function copyResults(results)
  local lines = {}
  local perLine = math.floor(60000 / math.max(1, #results))
  for i, result in ipairs(results) do
    local line = "["..receipt(result).." · "..result.label.."] "..result.text
    if #line >= perLine then line = line:sub(1, clipEnd(line, perLine - 4)).."…" end
    lines[i] = line
  end
  ChatCopy:ShowText(#results == 1 and "Copy message" or "Copy search results", table.concat(lines, "\n"), true)
end

local function resultRow(view, index)
  if view.rows[index] then return view.rows[index] end
  local row = CreateFrame("Button", nil, view.child)
  view.rows[index] = row
  row.accent = row:CreateTexture(nil, "BACKGROUND")
  row.accent:SetAllPoints()
  row.showContext = WM:CreateTextAction(row, Core:Localize("Show context"), function()
    local pressed = row.contextPress
    row.contextPress = nil
    if pressed and pressed == row.result then view:ShowContext(pressed) end
  end)
  row.showContext:SetScript("OnMouseDown", function() row.contextPress = row.result end)
  row.showContext:HookScript("OnHide", function(button)
    row.contextPress = nil
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  end)
  row.source = row:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  row.source:SetWordWrap(false)
  row.stamp = row:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  row.stamp:SetWordWrap(false)
  row.body = row:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  row.body:SetWordWrap(true)
  row.body:SetNonSpaceWrap(true)
  row.rule = row:CreateTexture(nil, "BORDER")
  row.rule:SetPoint("BOTTOMLEFT")
  row.rule:SetPoint("BOTTOMRIGHT")
  row.rule:SetHeight(1)
  row.rule:SetColorTexture(.65, .7, .78, .12)
  row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  row:GetHighlightTexture():SetVertexColor(.85, .77, .61, .07)
  row:SetScript("OnMouseDown", function(button) button.pressedResult = button.result end)
  row:SetScript("OnClick", function(button)
    if button.result and button.result == button.pressedResult then copyResults({button.result}) end
    button.pressedResult = nil
  end)
  row:SetScript("OnEnter", function(button)
    GameTooltip:SetOwner(button, "ANCHOR_CURSOR")
    if button.result then GameTooltip:AddLine(escape(button.result.label), .76, .80, .87) end
    GameTooltip:AddLine("Click to copy this message.", 1, 1, 1)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnHide", function(button)
    if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  end)
  return row
end

local function layoutNavigation(action, back, size, height, available)
  local label = action:GetFontString()
  font(label, size, "CENTER", height)
  if not action.arrow then
    local arrow = action:CreateTexture(nil, "ARTWORK")
    action.arrow = arrow
    arrow:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\"..(back and "left" or "right")..".tga")
    arrow:SetSize(10, 10)
    arrow:SetPoint(back and "LEFT" or "RIGHT", back and 5 or -5, 0)
    label:ClearAllPoints()
    label:SetPoint("TOPLEFT", action, "TOPLEFT", back and 18 or 6, -1)
    label:SetPoint("BOTTOMRIGHT", action, "BOTTOMRIGHT", back and -6 or -18, 1)
  end
  local r, g, b = theme():InterfaceAccent()
  action.arrow:SetVertexColor(r, g, b)
  label:SetTextColor(r, g, b)
  action:SetSize(math.min(available, WM:TextWidth(label, action:GetText(), size) + 28), height)
end

local function showRows(view, reset)
  local scroll, child = view.scroll, view.child
  local width = math.max(1, scroll:GetWidth() - WM.SCROLL_RAIL_WIDTH - 2)
  local pad, bodySize, detail = view.padding, view.bodySize, view.detailSize
  local top = 0
  child:SetWidth(math.max(1, scroll:GetWidth()))
  for index, result in ipairs(view.results) do
    local row = resultRow(view, index)
    row.result = result
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -top)
    row:SetWidth(width)
    row:Show()
    font(row.source, detail)
    font(row.stamp, detail, "RIGHT")
    font(row.body, bodySize)
    row.body:SetJustifyV("TOP")
    local inset = pad
    local vertical = math.max(5, pad)
    row.stamp:SetText(receipt(result))
    local available = width - inset * 2
    local stampWidth = math.min(available, WM:TextWidth(row.stamp, row.stamp:GetText(), detail) + 2)
    local stacked = available - stampWidth < detail * 6
    local metadataHeight = (detail + 5) * (stacked and 2 or 1)
    row.stamp:ClearAllPoints()
    row.stamp:SetPoint("TOPRIGHT", row, "TOPRIGHT", -inset, -vertical - (stacked and detail + 5 or 0))
    row.stamp:SetWidth(stampWidth)
    row.stamp:SetTextColor(.68, .73, .81)
    row.source:ClearAllPoints()
    row.source:SetPoint("TOPLEFT", row, "TOPLEFT", inset, -vertical)
    row.source:SetWidth(stacked and available or available - stampWidth - 6)
    row.source:SetText(escape(result.label))
    row.source:SetTextColor(.76, .80, .87)
    row.body:ClearAllPoints()
    row.body:SetPoint("TOPLEFT", row, "TOPLEFT", inset, -vertical - metadataHeight)
    row.body:SetWidth(math.max(1, width - inset * 2))
    row.body:SetText(preview(result))
    row.body:SetTextColor(.91, .93, .96)
    local height = vertical * 2 + metadataHeight + math.max(bodySize, row.body:GetStringHeight())
    local red, green, blue = theme():InterfaceAccent()
    row.accent:SetColorTexture(red, green, blue, .14)
    row.accent:SetShown(result.selected == true)
    local action = row.showContext
    action:SetShown(not view.returnPage)
    if not view.returnPage then
      local actionHeight = math.max(24, detail + 8)
      action:ClearAllPoints()
      action:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -inset, vertical - 3)
      layoutNavigation(action, false, detail + 1, actionHeight, width - 2 * inset)
      height = height + actionHeight
    elseif result.selected then
      view.matchTop, view.matchHeight = top, height
    end
    row:SetHeight(height)
    top = top + height
  end
  for index = #view.results + 1, #view.rows do
    local row = view.rows[index]
    row.result, row.pressedResult, row.contextPress = nil, nil, nil
    row:Hide()
  end
  child:SetHeight(math.max(1, top))
  if reset then scroll:SetVerticalScroll(0) end
  WM:UpdateListScrollIndicator(scroll, child, scroll:IsVisible())
end

local function showCount(view)
  if view.returnPage then return end
  local count = view.count
  if not count or count == 0 then return view.status:SetText("") end
  if count == 1 then return view.status:SetText(view.hasQuery and "1 match" or "1 message") end
  local first = (view.page - 1) * PAGE_SIZE + 1
  local last = first + #view.results - 1
  local function fits(text)
    view.status:SetText(text)
    return WM:TextWidth(view.status, text, view.detailSize) <= view.statusWidth
  end
  local noun = view.hasQuery and "matches" or "messages"
  if fits(("%d–%d of %d %s"):format(first, last, count, noun)) then return end
  if fits(("%d–%d / %d"):format(first, last, count)) then return end
  view.status:SetText(("%d / %d"):format(view.page, math.ceil(count / PAGE_SIZE)))
end

local function layout(view)
  if view.layingOut then return end
  view.layingOut = true
  local root, header = view.root, view.header
  local pad, size = WM:BodyPadding(), theme():InterfaceTextSize()
  view.padding = pad
  view.bodySize = math.max(10, math.min(32, tonumber(Core.db.profile.messageFontSize) or size))
  -- Messages and tabs can use independent sizes. Keep nearby controls
  -- legible alongside large messages even when the tab font stays small.
  size = math.max(size, math.floor(view.bodySize * .9))
  view.detailSize = math.max(12, WM:PersonDetailSize(theme()), math.floor(view.bodySize * .8))
  local controlHeight = math.max(24, size + 10)
  local headerHeight,headerRow = WM:HeaderHeight(),WM:HeaderRowHeight()
  local footerInset = math.max(4, pad)
  font(view.copy:GetFontString(), size, "CENTER", controlHeight)
  local copyWidth = WM:TextWidth(view.copy:GetFontString(), view.copy:GetText(), size) + 14
  local footerWidth = pad + footerInset + 22 + controlHeight * 2 + 12 + copyWidth
  -- A separate Whispers type size can exceed the native tab minimum.
  view.minimumWorkspaceWidth = footerWidth + view.detailSize * 6
  -- Empty hints use the interface font, which can be larger than messages.
  local rowHeight = math.max(5, pad) * 2 + view.detailSize + 11 + math.ceil(view.bodySize * 1.3)
    + math.max(24, view.detailSize + 8)
  local hintHeight = 2 * math.ceil(size * 1.3) + 8
  view.minimumContentHeight = headerHeight + pad + footerInset + 3 * controlHeight + 12 + math.max(rowHeight, hintHeight)
  local width, height = WM:ClampWindowSize(root:GetWidth(), root:GetHeight(), view)
  if width ~= root:GetWidth() or height ~= root:GetHeight() then root:SetSize(width, height) end
  header:SetHeight(headerHeight)
  WM:ApplyWindowTitle(view.title)
  view.title:SetJustifyH("LEFT")
  view.close:SetSize(WM:HeaderButtonSize(), headerRow)
  theme():StyleWindowIcon(view.close)
  WM:StyleHeaderAction(view.close)
  -- Search sits over the live transcripts it reads.
  WM:ApplySurface(root, {opacity = 1, headerOpacity = 1, fade = false})

  view.field:ClearAllPoints()
  view.field:SetPoint("TOPLEFT", header, "BOTTOMLEFT", pad, -pad)
  view.field:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -pad, -pad)
  view.field:SetHeight(controlHeight)
  font(view.input, size)
  font(view.placeholder, size, "LEFT", controlHeight)
  view.placeholder:SetTextColor(.63, .68, .74)
  local prompt = "Find words or a quoted phrase"
  view.placeholder:SetText(prompt)
  if WM:TextWidth(view.placeholder, prompt, size) > width - 2 * pad - 27 - controlHeight - 6 then
    view.placeholder:SetText("Find text")
  end
  view.clear:SetSize(controlHeight, controlHeight)
  view.clear.icon:SetSize(14, 14)

  view.scopes:ClearAllPoints()
  view.scopes:SetPoint("TOPLEFT", view.field, "BOTTOMLEFT", 0, -4)
  view.scopes:SetPoint("TOPRIGHT", view.field, "BOTTOMRIGHT", 0, -4)
  view.scopes:SetHeight(controlHeight)
  local hasContext = view.context.scope ~= "all"
  for index, button in ipairs(view.scopeButtons) do
    button:ClearAllPoints()
    local scopeWidth = (width - pad * 2) / (hasContext and 2 or 1)
    button:SetPoint("TOPLEFT", view.scopes, "TOPLEFT", hasContext and (index - 1) * scopeWidth or 0, 0)
    button:SetSize(scopeWidth, controlHeight)
    button:SetShown(hasContext or index == 2)
    font(button:GetFontString(), size, "CENTER", controlHeight)
    if index == 1 then
      local label = escape(view.context.label or "This window")
      button:SetText(label)
      local compact = WM:TextWidth(button:GetFontString(), label, size) > scopeWidth - 6
      WM:SetTextActionLabel(button, compact and "This chat" or label, nil, compact and label or nil)
    end
    button:Refresh()
  end

  view.next:ClearAllPoints()
  view.next:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", -footerInset - 22, footerInset)
  view.next:SetSize(controlHeight, controlHeight)
  view.previous:SetSize(controlHeight, controlHeight)
  view.copy:SetSize(copyWidth, controlHeight)
  font(view.status, view.detailSize)
  view.status:SetTextColor(.68, .73, .81)
  view.status:ClearAllPoints()
  view.status:SetPoint("TOPLEFT", root, "BOTTOMLEFT", pad, footerInset + controlHeight)
  view.status:SetPoint("BOTTOMRIGHT", view.copy, "BOTTOMLEFT", -6, 0)
  view.statusWidth = width - footerWidth
  showCount(view)
  font(view.empty, size, "CENTER")
  view.empty:SetTextColor(.69, .74, .81)
  view.empty:SetWidth(math.max(1, width - pad * 2 - 20))
  view.scroll:ClearAllPoints()
  local browsing = not view.returnPage
  view.field:SetShown(browsing)
  view.scopes:SetShown(browsing)
  view.previous:SetShown(browsing)
  view.next:SetShown(browsing)
  view.copy:SetShown(browsing)
  view.status:SetShown(browsing)
  view.back:SetShown(not browsing)
  if browsing then
    view.title:SetText("Search messages")
    view.scroll:SetPoint("TOPLEFT", view.scopes, "BOTTOMLEFT", -pad, -4)
    view.scroll:SetPoint("BOTTOMRIGHT", view.next, "TOPRIGHT", footerInset + 22, 4)
  else
    view.title:SetText(escape(view.returnPage.label))
    view.back:ClearAllPoints()
    view.back:SetPoint("TOPLEFT", header, "BOTTOMLEFT", pad, -pad)
    layoutNavigation(view.back, true, size, controlHeight, width - 2 * pad)
    view.scroll:SetPoint("TOPLEFT", view.back, "BOTTOMLEFT", -pad, -4)
    view.scroll:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, 22)
  end
  showRows(view)
  view.layingOut = nil
end

local function search(view, page)
  view.requestID = (view.requestID or 0) + 1
  local requestID = view.requestID
  local query = view.input:GetText() or ""
  view.query = query
  view.hasQuery = query:find("%S") ~= nil
  view.results, view.count = {}, nil
  view.status:SetText("")
  view.empty:SetText(view.hasQuery and "Searching…" or "Loading messages…")
  view.empty:Show()
  view.previous:SetEnabled(false)
  view.next:SetEnabled(false)
  view.copy:SetEnabled(false)
  showRows(view, true)
  local context = view.context
  local frame = context.frame
  if context.temporary then
    local target = frame.chatTarget
    if not frame.inUse or (canaccessvalue and not canaccessvalue(target))
      or target ~= context.target or frame.chatType ~= context.kind then frame = nil end
  end
  ChatCopy:SearchMessages({
    query = query, scope = view.scope, frame = frame, archive = context.archive,
    label = context.label, archiveKey = context.archiveKey, page = page, pageSize = PAGE_SIZE,
  }, function(results, count, currentPage)
    if requestID ~= view.requestID or not view.root:IsShown() then return end
    view.results, view.page, view.count = results, currentPage, count
    showCount(view)
    if count == 0 then
      local all = view.scope == "all"
      if view.hasQuery then
        view.empty:SetText(all and "No matching messages in your history." or "No matches in this chat.\nTry All history.")
      else
        view.empty:SetText(all and "No saved or recent messages." or "No messages in this chat.")
      end
    end
    view.empty:SetShown(count == 0)
    view.previous:SetEnabled(currentPage > 1)
    view.next:SetEnabled(currentPage * PAGE_SIZE < count)
    view.copy:SetEnabled(#results > 0)
    showRows(view, true)
  end)
end

local function setScope(view, scope)
  if view.scope == scope then return end
  view.scope = scope
  for _, button in ipairs(view.scopeButtons) do button:Refresh() end
  search(view, 1)
end

local function createScopeButton(view, scope, text)
  local button = WM:CreateTextAction(view.scopes, text, function()
    if view.context then setScope(view, scope == "local" and view.context.scope or scope) end
  end, true)
  function button:Refresh()
    local active = scope == view.scope or scope == "local" and view.scope ~= "all"
    WM:StyleFilterButton(self, active, self.hovered, theme():InterfaceAccent())
  end
  button:HookScript("OnEnter", function()
    button.hovered = true
    button:Refresh()
  end)
  button:HookScript("OnLeave", function() button.hovered = nil; button:Refresh() end)
  button:HookScript("OnHide", function()
    button.hovered = nil
    button:Refresh()
  end)
  return button
end

local function createView()
  local view = { rows = {}, results = {}, hubActionButtons = {} }
  local settings = {}
  function view:HubSettings() return settings end
  local root = CreateFrame("Frame", "SunderMessageSearch", UIParent)
  view.root = root
  root.sunderWindowHost = view
  root:SetFrameStrata("DIALOG")
  root:SetToplevel(true)
  root:SetClampedToScreen(true)
  root:EnableMouse(true)
  root:SetSize(WM:ClampWindowSize(660, 500, view))
  root:SetPoint("CENTER", UIParent, "CENTER")
  root:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, root:GetName()) end

  local header = CreateFrame("Frame", nil, root)
  view.header = header
  header:SetFrameLevel(root:GetFrameLevel() + 3)
  header:SetPoint("TOPLEFT")
  header:SetPoint("TOPRIGHT")
  local function stop() WM:StopNativeMove(view, root) end
  local function start() WM:StartNativeMove(view, root, nil, stop) end
  WM:BindDrag(header, start, stop)
  view.close = WM:CreateWindowAction(header, "Close", view, function() root:Hide() end)
  view.close:SetPoint("RIGHT", header, "RIGHT", -4, 0)
  view.hubActionButtons.Close = view.close
  view.title = header:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
  view.title:SetPoint("LEFT", header, "LEFT", WM:HeaderTitleInset(), 0)
  view.title:SetPoint("RIGHT", view.close, "LEFT", -4, 0)
  view.title:SetWordWrap(false)
  WM:CenterHeaderLabel(view.title)
  view.title:SetText("Search messages")

  local field = CreateFrame("Frame", nil, root)
  view.field = field
  local fill = field:CreateTexture(nil, "BACKGROUND")
  fill:SetAllPoints()
  fill:SetColorTexture(.45, .50, .6, .10)
  local rule = field:CreateTexture(nil, "BORDER")
  rule:SetPoint("BOTTOMLEFT")
  rule:SetPoint("BOTTOMRIGHT")
  rule:SetHeight(1)
  local icon = field:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ICON)
  icon:SetVertexColor(.70, .75, .84)
  icon:SetSize(15, 15)
  icon:SetPoint("LEFT", field, "LEFT", 6, 0)
  local input = CreateFrame("EditBox", nil, field)
  view.input = input
  input:SetAutoFocus(false)
  input:SetMaxLetters(180)
  input:SetTextInsets(0, 0, 0, 0)
  input:SetPoint("TOPLEFT", field, "TOPLEFT", 27, 0)
  view.clear = WM:CreateAction(field, "close", "Clear search", function() input:SetText(""); input:SetFocus() end)
  view.clear:SetPoint("RIGHT", field, "RIGHT")
  input:SetPoint("BOTTOMRIGHT", view.clear, "BOTTOMLEFT", -2, 0)
  view.placeholder = input:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  view.placeholder:SetPoint("LEFT", 4, 0)
  view.placeholder:SetPoint("RIGHT")
  view.placeholder:SetWordWrap(false)
  local function updateFocus()
    local r, g, b = theme():InterfaceAccent()
    rule:SetColorTexture(r, g, b, input:HasFocus() and .8 or .22)
  end
  input:SetScript("OnEditFocusGained", updateFocus)
  input:SetScript("OnEditFocusLost", updateFocus)
  input:SetScript("OnTextChanged", function()
    -- A queued edit notification can arrive after OnHide released the source.
    if view.opening or view.returnPage or not view.context or not root:IsShown() then return end
    local query = input:GetText() or ""
    if query == view.query then return end
    local hasText = query ~= ""
    view.placeholder:SetShown(not hasText)
    view.clear:SetShown(hasText)
    search(view, 1)
  end)
  input:SetScript("OnEnterPressed", function() input:ClearFocus() end)
  input:SetScript("OnEscapePressed", function()
    if input:GetText() ~= "" then input:SetText("") else root:Hide() end
  end)
  view.clear:Hide()
  updateFocus()

  view.scopes = CreateFrame("Frame", nil, root)
  view.scopeButtons = {
    createScopeButton(view, "local", "This window"),
    createScopeButton(view, "all", "All history"),
  }
  view.status = root:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  view.status:SetWordWrap(false)
  view.next = WM:CreateAction(root, "right", "Next page", function() search(view, view.page + 1) end)
  view.previous = WM:CreateAction(root, "left", "Previous page", function() search(view, view.page - 1) end)
  view.previous:SetPoint("RIGHT", view.next, "LEFT", -2, 0)
  view.copy = WM:CreateTextAction(root, "Copy page", function() copyResults(view.results) end)
  view.copy:SetPoint("RIGHT", view.previous, "LEFT", -4, 0)

  local scroll = CreateFrame("ScrollFrame", nil, root)
  view.scroll = scroll
  function view:ShowContext(result)
    if self.returnPage then return end
    self.returnPage = {results = self.results, scroll = scroll:GetVerticalScroll(), label = result.label}
    input:ClearFocus()
    self.results = ChatCopy:MessageContext(result) or {}
    self.empty:SetText(Core:Localize("This message is no longer available."))
    self.empty:SetShown(#self.results == 0)
    layout(self)
    local offset = 0
    if #self.results > 0 then
      offset = self.matchTop - math.max(0, (scroll:GetHeight() - self.matchHeight) / 2)
    end
    scroll:SetVerticalScroll(math.max(0, math.min(offset, self.child:GetHeight() - scroll:GetHeight())))
  end
  view.back = WM:CreateTextAction(root, Core:Localize("Back to results"), function()
    local page = view.returnPage
    if not page then return end
    view.results, view.returnPage = page.results, nil
    view.empty:Hide()
    layout(view)
    scroll:SetVerticalScroll(math.max(0, math.min(page.scroll, view.child:GetHeight() - scroll:GetHeight())))
  end)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(1, 1)
  view.child = child
  scroll:SetScrollChild(child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta)
    local maximum = math.max(0, child:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0, math.min(maximum, scroll:GetVerticalScroll() - delta * view.bodySize * 3)))
  end)
  scroll:SetScript("OnVerticalScroll", function()
    WM:UpdateListScrollIndicator(scroll, child, scroll:IsVisible())
  end)
  view.empty = scroll:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  view.empty:SetPoint("CENTER")
  view.empty:SetWordWrap(true)
  view.resize = WM:CreateWindowResizer(root, {
    allowed = function() return root:IsShown() end,
    begin = function() return root, root:GetWidth(), root:GetHeight() end,
    apply = function(width, height) root:SetSize(width, height) end,
  })
  root:SetScript("OnSizeChanged", function() if root:IsShown() and view.context then layout(view) end end)
  root:SetScript("OnHide", function()
    input:ClearFocus()
    view.resize:FinishResize()
    if root:IsShown() then return end
    ChatCopy:CancelSearch()
    view.returnPage = nil
    view.context, view.query, view.count, view.results = nil, nil, nil, {}
    showRows(view, true)
  end)
  local themeKeys = {font=true, tabFontSize=true, messageFontSize=true, bodyPadding=true,windowFrameStyle=true,
    chatBackgroundColor=true, headerBackgroundColor=true, backgroundFade=true,
    backgroundFadeLeftPercent=true, backgroundFadeRightPercent=true, tabHighlightTextColor=true,
    windowMinWidth=true, windowMinHeight=true, whispers=true}
  ChatCopy:WatchMessageFilter(function()
    if not root:IsShown() or not view.context then return end
    ChatCopy:CancelSearch()
    view.returnPage = nil
    search(view, 1)
    layout(view)
  end)
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function(key)
    if themeKeys[key] and root:IsShown() then layout(view) end
  end)
  return view
end

local function open(scope, context)
  local view = ChatCopy.searchView or createView()
  ChatCopy.searchView = view
  local sameSource = view.context and view.context.frame == context.frame and view.context.archive == context.archive
  view.context = context
  view.returnPage = nil
  view.scope = scope
  view.opening = true
  if not sameSource then
    view.input:SetText("")
    view.placeholder:Show()
    view.clear:Hide()
  end
  view.opening = nil
  view.root:Show()
  if view.root.Raise then view.root:Raise() end
  layout(view)
  search(view, 1)
  view.input:SetFocus()
end

local function nativeContext(frame)
  if not frame then return {scope = "all"} end
  local history = Core:GetModule("WhisperTabs", true)
  local archives = Core.db.char and Core.db.char.whisperArchive
  local key = history and history.ArchiveKey and archives and history:ArchiveKey(frame)
  local target = frame.chatTarget
  if frame.isTemporary and canaccessvalue and not canaccessvalue(target) then
    return {scope = "all"}
  end
  return {scope = "window", frame = frame, archive = key and archives[key], archiveKey = key,
    temporary = frame.isTemporary, target = target, kind = frame.chatType,
    label = ChatCopy.PlainMessageText(ChatCopy.GetFrameLabel(frame)) or "Chat"}
end

function ChatCopy:ShowSearch(chatFrame)
  local context = nativeContext(chatFrame or self.GetSelectedFrame())
  open(context.scope, context)
end

function ChatCopy:ShowAllSearch(chatFrame)
  open("all", nativeContext(chatFrame or self.GetSelectedFrame()))
  return self.searchView.root:IsShown()
end

function ChatCopy:ShowArchive(entry, key)
  open("archive", {scope = "archive", archive = entry, archiveKey = key,
    label = entry.displayName or entry.target or entry.battleTag or "Whisper"})
end
