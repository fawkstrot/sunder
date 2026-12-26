local Core = unpack(select(2, ...))
local control = "SunderCharacterInput"
Core.CharacterInput = control

local lower = strlower or string.lower
local MAX_ROWS, ROW_HEIGHT = 5, 24
local function readable(value) return not canaccessvalue or canaccessvalue(value) end

-- Only take names. Never scan transcript lines, request a roster or turn a
-- Battle.net display label into a character identity. Rebuild once per focus.
local function contacts()
  local names, seen = {}, {}
  local function remember(key, label)
    if not key or seen[key] then return end
    seen[key] = true
    names[#names + 1] = {key = key, label = label}
  end
  local function add(value) remember(Core.Whitelist:Identity(value)) end
  local function visit(list, limit, callback)
    for k, item in pairs(list or {}) do
      callback(item, k)
      limit = limit - 1
      if limit == 0 then break end
    end
  end
  local function person(entry) if type(entry) == "table" then add(entry.name) end end
  local function whisper(entry)
    if type(entry) == "table" and entry.kind == "WHISPER" and not entry.battleTag then
      add(entry.target)
    end
  end
  local char = Core.db.char
  local whispers = Core:GetModule("Whispers", true)
  -- A normal party can issue commands even with its room closed.
  if GetNumSubgroupMembers then
    local count = GetNumSubgroupMembers()
    if readable(count) and type(count) == "number" then
      for i = 1, math.min(count, 4) do remember(Core.Whitelist:UnitIdentity("party"..i)) end
    end
  end
  visit(char.whitelist, 200, person)
  visit(char.whisperFavorites, 200, add)
  visit(char.whisperPersonDetails, 200, person)
  visit(char.whisperTabs, 100, whisper)
  visit(char.whisperArchive, 500, whisper)
  visit(whispers and whispers.records, 100, function(record, frame)
    if frame.chatType == "WHISPER" and not record.preview then add(frame.chatTarget) end
  end)
  for _, module in ipairs({"PartyChat", "GuildChat"}) do
    local room = Core:GetModule(module, true)
    visit(room and room.members, 500, person)
  end
  local api = C_FriendList
  if api and api.GetNumFriends and api.GetFriendInfoByIndex then
    local ok, count = pcall(api.GetNumFriends)
    if ok and readable(count) and type(count) == "number" then
      for i = 1, math.min(count, 200) do
        local found, friend = pcall(api.GetFriendInfoByIndex, i)
        if found and readable(friend) then person(friend) end
      end
    end
  end
  table.sort(names, function(a, b) return a.key < b.key end)
  return names
end

local function suggestions(box, text, names)
  local prefix, results, seen = lower(text), {}, {}
  local function offer(key, label)
    if key and not seen[key] and key:sub(1, #prefix) == prefix then
      seen[key] = true
      if key == prefix then table.insert(results, 1, label)
      else results[#results + 1] = label end
    end
  end
  -- Use the whisper query independently of Blizzard's global popup, which
  -- can be absent or clipped inside an options panel.
  local filter = AUTOCOMPLETE_LIST and (AUTOCOMPLETE_LIST.WHISPER or AUTOCOMPLETE_LIST.WHISPER_EXTRACT)
  if filter then
    local ok, matches
    local pos = box.GetUTF8CursorPosition and box:GetUTF8CursorPosition() or #text
    if C_AutoComplete and C_AutoComplete.GetAutoCompleteResults then
      ok, matches = pcall(C_AutoComplete.GetAutoCompleteResults, text, MAX_ROWS, pos, true, filter.include, filter.exclude)
    elseif GetAutoCompleteResults then
      ok, matches = pcall(GetAutoCompleteResults, text, filter.include, filter.exclude, MAX_ROWS, pos, true)
    end
    if ok and readable(matches) and type(matches) == "table" then
      for i = 1, math.min(#matches, MAX_ROWS) do
        local match = matches[i]
        if readable(match) and type(match) == "table" then offer(Core.Whitelist:Identity(match.name)) end
      end
    end
  end
  for _, candidate in ipairs(names) do
    if #results >= MAX_ROWS then break end
    offer(candidate.key, candidate.label)
  end
  return results
end

-- One reusable popup above either settings host. Only a deliberate choice
-- fills the box. The existing Accept / Enter path owns the actual edit.
local menu
local function close(box)
  if menu and menu.owner == box then
    menu.owner, menu.matches = nil, nil
    menu:Hide()
    menu:ClearAllPoints()
  end
end

local function selectRow(index)
  if not menu.owner or not menu.matches[index] then return end
  menu.index = index
  local color = Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  local r, g, b = 1, .55, .12
  if color then r, g, b = color.r, color.g, color.b end
  local selected = menu.rows[index]
  selected.accent:SetColorTexture(r, g, b, .18)
  selected.marker:SetColorTexture(.4+.6*r, .4+.6*g, .4+.6*b, 1)
  selected.label:SetTextColor(.65+.35*r, .65+.35*g, .65+.35*b)
  for i, row in ipairs(menu.rows) do
    row.accent:SetShown(i == index)
    row.marker:SetShown(i == index)
    if i ~= index then row.label:SetTextColor(1, 1, 1) end
  end
end

local function fill(index, cycle)
  local box, name = menu.owner, menu.matches and menu.matches[index]
  if not box or not name then return end
  if cycle and #menu.matches > 1 then
    selectRow(index)
    menu.completed = true
  else
    close(box)
  end
  box:SetText(name)
  box:SetCursorPosition(#name)
end

local function createMenu()
  local frame = CreateFrame("Frame", nil, UIParent)
  frame:Hide()
  frame:SetFrameStrata("TOOLTIP")
  frame:SetClampedToScreen(true)
  local background = frame:CreateTexture(nil, "BACKGROUND")
  background:SetAllPoints()
  background:SetColorTexture(.065, .065, .07, .99)
  frame.rows = {}
  for i = 1, MAX_ROWS do
    local row = CreateFrame("Button", nil, frame)
    row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * ROW_HEIGHT)
    row:SetHeight(ROW_HEIGHT)
    row.accent = row:CreateTexture(nil, "ARTWORK")
    row.accent:SetAllPoints()
    row.marker = row:CreateTexture(nil, "OVERLAY")
    row.marker:SetPoint("LEFT")
    row.marker:SetSize(2, ROW_HEIGHT - 6)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Core:GetModule("Fonts"):ApplyLabel(row.label, 13)
    row.label:SetPoint("LEFT", 8, 0)
    row.label:SetPoint("RIGHT", -8, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnEnter", function() selectRow(i) end)
    row:RegisterForClicks("LeftButtonDown")
    row:SetScript("OnClick", function() fill(i) end)
    frame.rows[i] = row
  end
  return frame
end

function Core:BindCharacterInput(box)
  local names
  local function release()
    names = nil
    close(box)
  end
  local function update()
    local text = box:GetText()
    if not readable(text) or text == "" or #text > 128 then return close(box) end
    names = names or contacts()
    local matches = suggestions(box, text, names)
    if #matches == 0 or (#matches == 1 and matches[1] == text) then return close(box) end
    menu = menu or createMenu()
    menu.owner, menu.matches, menu.completed = box, matches, false
    menu:ClearAllPoints()
    menu:SetSize(math.max(220, box:GetWidth()), #matches * ROW_HEIGHT + 4)
    menu:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
    for i, row in ipairs(menu.rows) do
      row.label:SetText(matches[i] or "")
      row:SetShown(matches[i] ~= nil)
    end
    selectRow(1)
    menu:Show()
  end
  box:HookScript("OnTextChanged", function(_, userInput)
    if userInput then update() elseif box:GetText() == "" then close(box) end
  end)
  box:HookScript("OnEditFocusGained", update)
  box:HookScript("OnEditFocusLost", release)
  box:HookScript("OnHide", release)
  box:SetScript("OnTabPressed", function()
    if not menu or menu.owner ~= box then update() end
    if not menu or menu.owner ~= box then return end
    local step = IsShiftKeyDown and IsShiftKeyDown() and -1 or 1
    local index = menu.index
    if menu.completed or step == -1 then index = (index - 1 + step) % #menu.matches + 1 end
    fill(index, true)
  end)
  box:SetScript("OnArrowPressed", function(_, key)
    if not menu or menu.owner ~= box or (key ~= "UP" and key ~= "DOWN") then return end
    menu.completed = false
    selectRow((menu.index - 1 + (key == "UP" and -1 or 1)) % #menu.matches + 1)
  end)
  local submit = box:GetScript("OnEnterPressed")
  box:SetScript("OnEnterPressed", function(self)
    if menu and menu.owner == self and not menu.completed and menu.matches[menu.index] ~= self:GetText() then
      return fill(menu.index)
    end
    release()
    submit(self)
  end)
end

-- Keep the stock EditBox caption and grow its 18-unit slot only when the
-- translated error wraps. AceGUI calls OnWidthSet during full-width layout.
local function bindValidation(widget)
  local box, label = widget.editbox, widget.label
  local caption, rejected, inset = nil, nil, 18
  label:SetWordWrap(true)
  function widget:OnWidthSet()
    if not caption and inset == 18 then return end
    local height = 18
    if caption then
      label:SetHeight(0)
      local measured = label:GetStringHeight()
      height = readable(measured) and type(measured) == "number" and math.max(18, math.ceil(measured)) or 36
    end
    label:SetHeight(height)
    if inset == height then return end
    inset = height
    box:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 7, -height)
    self.alignoffset = height + 12
    self:SetHeight(height + 26)
    return true
  end
  local function refresh()
    if widget:OnWidthSet() and widget.parent and widget.frame:IsVisible() then widget.parent:DoLayout() end
  end
  local function restore()
    if not caption then return end
    label:SetText(caption)
    caption, rejected = nil, nil
    refresh()
  end
  box:HookScript("OnTextChanged", function(input)
    -- An Insert can deliver its change event after the player submits.
    if caption and input:GetText() ~= rejected then restore() end
  end)
  box:HookScript("OnEscapePressed", restore)
  box:HookScript("OnHide", restore)

  -- Enter and Okay share this callback. Cancel before AceConfig emits a
  -- duplicate error in the footer. Keep its failure sound and the draft.
  local setCallback = widget.SetCallback
  function widget:SetCallback(event, callback)
    if event ~= "OnEnterPressed" or type(callback) ~= "function" then return setCallback(self, event, callback) end
    setCallback(self, event, function(owner, key, value)
      local result = Core.Whitelist.ValidateName(nil, value)
      if result == true then
        restore()
        return callback(owner, key, value)
      end
      rejected = value
      caption = caption or label:GetText() or ""
      label:SetText(caption.."   |cffff9977"..result.."|r")
      refresh()
      PlaySound(882)
      return true
    end)
  end
end

-- Keep the autocomplete scripts in a separate AceGUI pool so a reused text
-- field for an unrelated setting never starts suggesting recipients.
local gui = Core.Libs.AceGUI
if gui and gui.WidgetRegistry and gui.WidgetRegistry.EditBox then
  gui:RegisterWidgetType(control, function()
    local widget = gui.WidgetRegistry[Core.OptionInput or "EditBox"]()
    widget.type = control
    Core:BindCharacterInput(widget.editbox)
    bindValidation(widget)
    return widget
  end, 3)
end
