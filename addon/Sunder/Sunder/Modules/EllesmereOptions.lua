local Core, Constants = unpack(select(2, ...))
local Ellesmere = Core:GetModule("Ellesmere")

local UPDATE_CONFIG = Constants.EVENTS.UPDATE_CONFIG
local APP = "Sunder"
local PLUGIN_ID = "Sunder"

-- WoW provides these globals at runtime, so suppress Luacheck's undefined-global warning while localizing them.
-- luacheck: push ignore 113
local C_Timer = C_Timer
local CreateFrame = CreateFrame
local StaticPopup_Show = StaticPopup_Show
local StaticPopupDialogs = StaticPopupDialogs
-- luacheck: pop

----
-- Mirrors Sunder's AceConfig options in the EllesmereUI options panel, so both panels always offer the same settings.
-- Options are evaluated the way AceConfigDialog evaluates them: inherited handlers, getters and setters,
-- cascading hidden and disabled states, and the info table AceConfig passes to every callback.

local INHERITED = {get = true, set = true, func = true, validate = true, confirm = true, handler = true}
local DISCRETE_TYPES = {toggle = true, select = true, multiselect = true, execute = true, input = true}
local DISABLED_ALPHA = 0.35
local ROW_GAP = 4

local function getRoot()
  local registry = Core.Libs.AceConfigRegistry
  return registry:GetOptionsTable(APP, "dialog", "Sunder-1.0")
end

-- Same ordering as AceConfigDialog: by order (default 100), negative orders last, then by name.
local function sortedArgs(group)
  local list = {}
  for key, option in pairs(group.args or {}) do
    local name = type(option.name) == "string" and option.name or key
    list[#list + 1] = {key = key, option = option, name = name}
  end
  table.sort(list, function (left, right)
    local leftOrder, rightOrder = left.option.order or 100, right.option.order or 100
    if leftOrder == rightOrder then return tostring(left.name):upper() < tostring(right.name):upper() end
    if (leftOrder < 0) ~= (rightOrder < 0) then return leftOrder >= 0 end
    return leftOrder < rightOrder
  end)
  return list
end

local function childOf(chain, path, entry)
  local nodes, keys = {unpack(chain)}, {unpack(path)}
  nodes[#nodes + 1], keys[#keys + 1] = entry.option, entry.key
  return nodes, keys
end

-- A chain is the list of nodes from the root group down to one option; path holds their keys.
local function inherited(chain, field)
  for index = #chain, 1, -1 do
    local value = chain[index][field]
    if value ~= nil then return value end
  end
end

local function makeInfo(chain, path)
  local option = chain[#chain]
  local info = {}
  for index, key in ipairs(path) do info[index] = key end
  info.options, info.option, info.arg, info.type = chain[1], option, option.arg, option.type
  info.handler = inherited(chain, "handler")
  info.uiType, info.uiName, info.appName = "dialog", APP, APP
  return info
end

-- Calls a function or handler method, or returns a plain value, as AceConfig does.
local function resolve(value, info, ...)
  if type(value) == "function" then return value(info, ...) end
  if type(value) == "string" and info.handler and type(info.handler[value]) == "function" then
    return info.handler[value](info.handler, info, ...)
  end
  return value
end

local function field(chain, path, name, ...)
  local value = INHERITED[name] and inherited(chain, name) or chain[#chain][name]
  if value == nil or value == false and (name == "get" or name == "set") then return nil end
  return resolve(value, makeInfo(chain, path), ...)
end

local function isFlagged(chain, path, name)
  for depth = 1, #chain do
    if chain[depth][name] ~= nil then
      local subChain, subPath = {unpack(chain, 1, depth)}, {unpack(path, 1, depth - 1)}
      if resolve(chain[depth][name], makeInfo(subChain, subPath)) then return true end
    end
  end
  return false
end

-- EUI refreshes values on a cached page itself. Keep checks only for
-- properties it cannot update in place, such as visibility and list entries.
local function watch(ctx, changed)
  ctx.layout[#ctx.layout + 1] = changed
end

local function layoutChanged(layout)
  for _, changed in ipairs(layout) do if changed() then return true end end
  return false
end

local function rowFlag(ctx, chain, path, name)
  local value = isFlagged(chain, path, name)
  if chain[#chain][name] ~= nil then
    watch(ctx, function () return value ~= isFlagged(chain, path, name) end)
  end
  return value
end

local function textOf(chain, path, name, ctx)
  -- Names and descriptions are literal strings, even if the handler
  -- happens to expose a method of that name (such as AceDB's Reset).
  local value = chain[#chain][name]
  if type(value) == "function" then
    value = value(makeInfo(chain, path))
    if ctx and not (chain[#chain].arg == "liveDescription" and value ~= "" and _G.EllesmereUI.RegisterWidgetRefresh) then
      watch(ctx, function () return value ~= textOf(chain, path, name) end)
    end
  end
  return type(value) == "string" and value or ""
end

local confirmDialog = "SUNDER_ELLESMERE_CONFIRM"

local function showConfirmation(text, action)
  StaticPopupDialogs[confirmDialog] = StaticPopupDialogs[confirmDialog] or {
    text = "%s", button1 = _G.YES, button2 = _G.NO, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function (_, data) data() end,
  }
  StaticPopup_Show(confirmDialog, text, nil, action)
end

local function activeModule(api, key)
  if type(api.GetPluginModuleKey) ~= "function" or type(api.GetActiveModule) ~= "function" then return false end
  local ok, active = pcall(api.GetActiveModule, api)
  if not ok or not active then return false end
  local found, module = pcall(api.GetPluginModuleKey, PLUGIN_ID, key)
  return found and module == active
end

function Ellesmere:DismissOptions(path)
  local api = _G.EllesmereUI
  if not api or type(api.IsShown) ~= "function" or type(api.Hide) ~= "function" then return end
  local module, page = self:GetOptionsDestination(path)
  if not activeModule(api, module) then return end
  if type(api.GetActivePage) == "function" then
    local ok, current = pcall(api.GetActivePage, api)
    if not ok or current ~= page then return end
  end
  local ok, shown = pcall(api.IsShown, api)
  if ok and shown then pcall(api.Hide, api) end
end

-- Rebuilds are deferred so a setter never tears down the widget that is calling it.
function Ellesmere:ScheduleOptionsRefresh(force)
  self.optionsRefreshForce = self.optionsRefreshForce or force
  if self.optionsRefreshPending then return end
  self.optionsRefreshPending = true
  C_Timer.After(0, function ()
    self.optionsRefreshPending = false
    local forced = self.optionsRefreshForce
    self.optionsRefreshForce = false
    local EllesmereUI = _G.EllesmereUI
    if not EllesmereUI or type(EllesmereUI.RefreshPage) ~= "function" then return end
    local layout = self.optionLayout
    if not layout or not activeModule(EllesmereUI, layout.key) then return end
    if forced and layout.editingField then
      layout.refreshAfterEdit = true
      return
    end
    local rebuild = forced and layoutChanged(layout)
    -- Even RefreshPage(false) rebuilds static pages with no widget callbacks.
    if rebuild or layout.refresh then EllesmereUI:RefreshPage(rebuild) end
  end)
end

local function commitChange(self, value, info, ...)
  resolve(value, info, ...)
  if info.type == "execute" and (info.arg == "navigation" or info.arg == "openWindow") then return end
  if info.type == "input" and info.arg == "windowDimension" then
    Core:GetModule("Config"):WindowGeometryChanged()
    return
  end
  local discrete = DISCRETE_TYPES[info.type]
  if discrete then
    -- Keep the standalone panel in sync and check the visible page's layout.
    local registry = Core.Libs.AceConfigRegistry
    registry:NotifyChange(APP)
  else
    -- Sliders and color pickers call this continuously, so they only re-read values in place.
    self:ScheduleOptionsRefresh(false)
  end
end

local function applyChange(self, chain, path, method, ...)
  local value = inherited(chain, method)
  if not value or isFlagged(chain, path, "disabled") or isFlagged(chain, path, "hidden") then return end
  local info = makeInfo(chain, path)
  local confirm = inherited(chain, "confirm")
  local text = confirm and resolve(confirm, info, ...)
  if not text then return commitChange(self, value, info, ...) end
  if type(text) ~= "string" then
    text = info.option.confirmText or textOf(chain, path, "name")
  end
  -- AceConfig passes the original info and arguments to the accepted action.
  local args, count, profile = {...}, select("#", ...), Core.db.profile
  showConfirmation(text, function ()
    local target = profile
    profile = nil
    if target ~= Core.db.profile or isFlagged(chain, path, "disabled") or isFlagged(chain, path, "hidden") then return end
    commitChange(self, value, info, unpack(args, 1, count))
  end)
end

-- The search pre-build pass hands out stand-in frames that cannot parent real ones.
local function dim(ctx, frame, disabled)
  if not disabled or not frame or ctx.prebuild then return end
  frame:SetAlpha(DISABLED_ALPHA)
  local blocker = CreateFrame("Frame", nil, frame)
  blocker:SetAllPoints()
  blocker:SetFrameLevel(frame:GetFrameLevel() + 20)
  blocker:EnableMouse(true)
end

local function makeLabel(parent, size)
  local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  local path, _, flags = label:GetFont()
  if path then label:SetFont(path, size, flags) end
  Core:GetModule("Fonts"):ApplyLabel(label, size)
  label:SetJustifyH("LEFT")
  label:SetWordWrap(true)
  return label
end

-- Native execute rows use 200px buttons; fit our actions without changing EUI globally.
local function fitActionRow(frame)
  if not frame or not frame.GetChildren then return end
  local rowHeight = 50
  for _, button in ipairs({frame:GetChildren()}) do
    if button.IsObjectType and button:IsObjectType("Button") then
      local labels, measured = {}, 0
      for _, region in ipairs({button:GetRegions()}) do
        if region.IsObjectType and region:IsObjectType("FontString") then
          labels[#labels + 1] = region
          measured = math.max(measured, region:GetStringWidth() or 0)
        end
      end
      local width = math.min(math.max(200, measured + 36), math.max(80, frame:GetWidth() - 40))
      button:SetWidth(width)
      local textHeight = 16
      for _, label in ipairs(labels) do
        label:SetWidth(width - 28); label:SetWordWrap(true)
        if label.SetMaxLines then label:SetMaxLines(0) end
        textHeight = math.max(textHeight, label:GetStringHeight() or 0)
      end
      button:SetHeight(math.max(32, textHeight + 16))
      rowHeight = math.max(rowHeight, textHeight + 32)
    end
  end
  frame:SetHeight(rowHeight)
  return rowHeight
end

local function readable(value)
  return (not _G.canaccessvalue or _G.canaccessvalue(value)) and value
end

-- Reserve the name and the two row insets before enlarging EUI's 200-wide
-- selector. Keep a stable column across choices, including later refreshes.
local function dropdownWidth(frame)
  if not frame.GetWidth or not frame.GetRegions then return end
  local width = frame:GetWidth()
  if not readable(width) then return end
  for _, region in ipairs({frame:GetRegions()}) do
    if region.IsObjectType and region:IsObjectType("FontString") and region.GetStringWidth then
      local nameWidth = region:GetStringWidth()
      if not readable(nameWidth) then return end
      return math.min(320, width * .36, width - nameWidth - 56)
    end
  end
end

-- The native popup keeps its own width. Use EUI's menu callbacks to reveal
-- a clipped item without changing global widget scripts or stored names.
local function showClippedChoice(_, item)
  local label = item and item._label
  local tooltip = _G.GameTooltip
  if not tooltip or not label or not label.IsTruncated or not label.GetText then return end
  local clipped = label:IsTruncated()
  if not readable(clipped) then return end
  local text = label:GetText()
  if not readable(text) then return end
  tooltip:SetOwner(item, "ANCHOR_RIGHT")
  tooltip:SetText(text, 1, 1, 1, true)
  tooltip:Show()
end

local function hideClippedChoice(_, item)
  local tooltip = _G.GameTooltip
  if tooltip and item and tooltip:IsOwned(item) then tooltip:Hide() end
end

local function containDropdownText(frame)
  if not frame or not frame.GetChildren then return end
  local width = dropdownWidth(frame)
  for _, button in ipairs({frame:GetChildren()}) do
    if button.IsObjectType and button:IsObjectType("Button") and button.GetWidth then
      local current = button:GetWidth()
      if not readable(current) then return end
      if width and width > current and button.SetWidth then
        button:SetWidth(width)
        current = width
      end
      for _, region in ipairs({button:GetRegions()}) do
        if region.IsObjectType and region:IsObjectType("FontString") then
          region:SetWidth(math.max(20, current - 40))
          region:SetWordWrap(false)
          if region.SetMaxLines then region:SetMaxLines(1) end
        end
      end
    end
  end
end

local DESCRIPTION_SIZES = {small = 12, medium = 14, large = 16}

local function watchDimension(ctx, update)
  local layout = ctx.layout
  layout.dimensions = layout.dimensions or {}
  table.insert(layout.dimensions, update)
end

function Ellesmere:RefreshWindowDimensions()
  local api, layout = _G.EllesmereUI, self.optionLayout
  if not api or not layout or not layout.dimensions or not activeModule(api, layout.key) then return end
  if api.IsShown and not api:IsShown() then return end
  for _, update in ipairs(layout.dimensions) do update() end
end

function Ellesmere:RefreshFeatureOptions(section, valuesOnly)
  local api, layout = _G.EllesmereUI, self.optionLayout
  if not api or not layout or layout.key ~= section or not activeModule(api, section) then return end
  if api.IsShown and not api:IsShown() then return end
  if layout.editingField and not valuesOnly then layout.refreshAfterEdit = true end
  self:ScheduleOptionsRefresh(not (valuesOnly or layout.editingField))
end

local function descriptionRow(ctx, text, fontSize, liveText, dimension, option)
  if text == "" or text == " " then return ctx.y - (text == " " and 12 or 0) end
  if ctx.prebuild then return ctx.y - 30 end
  local width = ctx.parent:GetWidth() - ctx.pad * 2
  local frame = CreateFrame("Frame", nil, ctx.parent)
  frame:SetPoint("TOPLEFT", ctx.parent, "TOPLEFT", ctx.pad, ctx.y)
  frame:SetWidth(width)
  local inset, imageHeight = 20, 0
  if option and option.image and width >= 200 then
    local imageWidth = tonumber(option.imageWidth) or 32
    imageHeight = tonumber(option.imageHeight) or 32
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("LEFT",frame,"LEFT",inset,0)
    icon:SetSize(imageWidth, imageHeight)
    icon:SetTexture(option.image)
    inset = inset + imageWidth + 12
  end
  local label = makeLabel(frame, DESCRIPTION_SIZES[fontSize] or 13)
  label:SetPoint("LEFT", frame, "LEFT", inset, 0)
  label:SetWidth(math.max(1, width - inset - 20))
  label:SetText(text)
  local height = math.max(imageHeight, label:GetStringHeight()) + 16
  local EllesmereUI = _G.EllesmereUI
  if dimension then
    watchDimension(ctx, function () label:SetText(liveText()) end)
  elseif liveText and EllesmereUI and EllesmereUI.RegisterWidgetRefresh then
    ctx.layout.refresh = true
    height = math.max(height, (DESCRIPTION_SIZES[fontSize] or 13) * 3 + 16)
    EllesmereUI.RegisterWidgetRefresh(function () label:SetText(liveText()) end)
  end
  frame:SetHeight(height)
  return ctx.y - height - ROW_GAP, frame
end

-- Measure the two real labels before constraining either one. Keep the
-- original full-width layout when either translation needs more room.
local function dimensionPair(ctx, left, right)
  local width = math.floor((ctx.parent:GetWidth() - 2 * ctx.pad - 12) / 2)
  local labelWidth = width - 220 -- 40 padding, 90 Accept, 64 input and two gaps
  if labelWidth < 60 or left.labelWidth > labelWidth or right.labelWidth > labelWidth then return end
  local height = math.max(50, left.labelHeight + 16, right.labelHeight + 16)
  for index, cell in ipairs({left, right}) do
    cell.frame:ClearAllPoints()
    cell.frame:SetPoint("TOPLEFT", ctx.parent, "TOPLEFT", ctx.pad + (index - 1) * (width + 12), left.y)
    cell.frame:SetSize(width, height)
    cell.label:SetWidth(labelWidth)
    cell.box:SetWidth(64)
  end
  return left.y - height - ROW_GAP
end

-- A write-only input such as AceDB's New profile is an action. Enter or
-- Accept commits it, while a normal editable setting can also save on blur.
local function inputRow(ctx, text, option, getText, commit)
  local multiline = option.multiline
  local characterInput = Core.CharacterInput and option.dialogControl == Core.CharacterInput
  local editorHeight = multiline and math.max(3, tonumber(multiline) or 4) * 14
  -- Reserve the label and gaps (32), both scroll insets (12) and the
  -- action footer (42). One spare unit absorbs fractional pixel rounding
  -- so an empty editor does not advertise overflow at different scales.
  local height = editorHeight and editorHeight + 87 or 50
  if ctx.prebuild then return ctx.y - height end
  local width = ctx.parent:GetWidth() - ctx.pad * 2
  local frame = CreateFrame("Frame", nil, ctx.parent)
  frame:SetPoint("TOPLEFT", ctx.parent, "TOPLEFT", ctx.pad, ctx.y)
  frame:SetSize(width, height)
  local label = makeLabel(frame, 14)
  label:SetText(text)
  local dimension = option.arg == "windowDimension" and not multiline
  local naturalWidth = dimension and label:GetStringWidth()

  local api = _G.EllesmereUI
  local styled = type(api.MakeStyledButton) == "function" and api.WB_COLOURS
  local accept = CreateFrame("Button", nil, frame, not styled and "UIPanelButtonTemplate" or nil)
  accept:SetSize(90, 26)
  local stacked = multiline or width < 500
  if stacked then
    label:SetPoint("TOPLEFT", 20, -8)
    label:SetWidth(width - 40)
    accept:SetPoint("BOTTOMRIGHT", -20, 8)
  else
    label:SetPoint("LEFT", 20, 0)
    label:SetWidth(width - 400)
    accept:SetPoint("RIGHT", -20, 0)
  end
  local labelHeight = label:GetStringHeight()

  local editBox
  if multiline then
    height = height + math.max(0, labelHeight - 16)
    local container = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    container:SetPoint("TOPLEFT", 20, -labelHeight - 16)
    container:SetPoint("BOTTOMRIGHT", -20, 42)
    local scroll = CreateFrame("ScrollFrame", nil, container, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    editBox = CreateFrame("EditBox", nil, scroll)
    -- Seed a visible area before native multiline reflow. A width-only
    -- scroll child can stay at zero height even after it receives text.
    editBox:SetSize(width - 80, editorHeight)
    editBox:SetMultiLine(true)
    editBox:SetFontObject("ChatFontNormal")
    Core:AlignOptionEditor(editBox)
    scroll:SetScrollChild(editBox)
    editBox:SetScript("OnCursorChanged", function(box, _, y, _, lineHeight)
      if not box:HasFocus() then return end
      local offset, page = scroll:GetVerticalScroll(), scroll:GetHeight()
      local top = math.max(0, -y)
      if top < offset then
        scroll:SetVerticalScroll(top)
      elseif top + lineHeight > offset + page then
        scroll:SetVerticalScroll(top + lineHeight - page)
      end
    end)
    -- The whole frame focuses even a one-line or empty editor.
    container:EnableMouse(true)
    container:SetScript("OnMouseDown", function () editBox:SetFocus() end)
    if Ellesmere.skin then
      pcall(Ellesmere.skin.Panel, container, {inset = true})
    elseif api.PanelPP and api.PanelPP.CreateBorder then
      local background = container:CreateTexture(nil, "BACKGROUND")
      background:SetAllPoints()
      background:SetColorTexture(0, 0, 0, .25)
      api.PanelPP.CreateBorder(container, 1, 1, 1, .3)
    end
    Core.Components.WindowManager:BindWidgetScrollRail(scroll,scroll.ScrollBar,editBox)
  else
    editBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    editBox:SetSize(math.max(40, math.min(240, width - 142)), 24)
    editBox:SetPoint("RIGHT", accept, "LEFT", -12, 0)
    height = math.max(height, labelHeight + (stacked and 50 or 16))
    if Ellesmere.skin then pcall(Ellesmere.skin.EditBox, editBox) end
  end
  frame:SetHeight(height)
  editBox:SetAutoFocus(false)
  local initial = getText() or ""
  local expected, profile, revision = initial, Core.db.profile, Core.optionEditRevision
  local function retired()
    return profile ~= Core.db.profile or revision ~= Core.optionEditRevision
  end
  editBox:SetText(initial)
  if option.get ~= false then
    watch(ctx, function () return retired() or initial ~= (getText() or "") end)
  end
  -- Accept also clears focus, so remember the text it just submitted instead of reporting a rejection twice.
  local submitted
  if option.arg == "windowDimension" then
    watchDimension(ctx, function ()
      if retired() or (editBox.HasFocus and editBox:HasFocus()) then return end
      initial = getText() or ""
      expected, submitted = initial, nil
      editBox:SetText(initial)
    end)
  end
  local function submit()
    local value = editBox:GetText()
    if characterInput then
      if value == "" then return end
      local problem = commit(value)
      if problem then
        label:SetText("|cffffaa66"..problem.."|r")
      else
        editBox:SetText("")
      end
      return
    end
    -- Releasing a pooled row clears its focus. A late blur, Enter or Accept
    -- must not write the old contents over a reset or a different profile.
    local current = getText() or ""
    if option.get ~= false and (retired() or expected ~= current) then
      expected, submitted = current, nil
      editBox:SetText(current)
      return
    end
    if value == current or value == submitted then return end
    submitted = value
    commit(value)
    expected = getText() or ""
    -- Rejected, newly locked and clamped edits all need the actual value
    -- on blur, even when the setter did not emit a geometry notification.
    if dimension and value ~= expected then editBox:SetText(expected) end
  end
  editBox:HookScript("OnTextChanged", function (_, userInput)
    if userInput then submitted = nil end
    if characterInput then label:SetText(text) end
  end)
  if not multiline then
    editBox:SetScript("OnEnterPressed", function (box) submit(); box:ClearFocus() end)
  end
  editBox:SetScript("OnEscapePressed", function (box)
    box:SetText(getText() or "")
    box:ClearFocus()
  end)
  -- Choosing a suggestion or leaving a partially typed name must never add it.
  if characterInput then Core:BindCharacterInput(editBox)
  elseif option.get ~= false then editBox:HookScript("OnEditFocusLost", submit) end
  if dimension or ctx.layout.key == "fishing" then
    local layout = ctx.layout
    editBox:HookScript("OnEditFocusGained", function () layout.editingField = editBox end)
    editBox:HookScript("OnEditFocusLost", function ()
      if layout.editingField ~= editBox then return end
      layout.editingField = nil
      if layout.refreshAfterEdit then
        layout.refreshAfterEdit = nil
        if Ellesmere.optionLayout == layout then Ellesmere:ScheduleOptionsRefresh(true) end
      end
    end)
  end
  local function onAccept()
    submit()
    editBox:ClearFocus()
  end
  if styled then
    api.MakeStyledButton(accept, _G.ACCEPT or "Accept", 13, api.WB_COLOURS, onAccept)
  else
    accept:SetText(_G.ACCEPT or "Accept")
    accept:SetScript("OnClick", onAccept)
    if Ellesmere.skin then pcall(Ellesmere.skin.Button, accept) end
  end
  if dimension then
    local cell = {frame=frame, label=label, box=editBox, y=ctx.y,
      labelWidth=naturalWidth, labelHeight=labelHeight}
    local left = ctx.leftDimension
    if left then
      ctx.leftDimension = nil
      local nextY = dimensionPair(ctx, left, cell)
      if nextY then return nextY, frame end
    else
      ctx.leftDimension = cell
    end
  end
  return ctx.y - height - ROW_GAP, frame
end

local function valuesOf(chain, path, ctx)
  local option = chain[#chain]
  local values = resolve(option.values, makeInfo(chain, path)) or {}
  local labels = {}
  for key, label in pairs(values) do
    -- Font pickers list font names mapped to file paths; the names are what users choose.
    labels[key] = option.dialogControl == "LSM30_Font" and key or label
  end
  local sorting = option.sorting and resolve(option.sorting, makeInfo(chain, path))
  local order = sorting
  if type(order) ~= "table" then
    order = {}
    for key in pairs(labels) do order[#order + 1] = key end
    table.sort(order, function (left, right) return tostring(labels[left]) < tostring(labels[right]) end)
  end
  if ctx and (type(option.values) ~= "table" or type(option.sorting) == "function") then
    watch(ctx, function ()
      local current, keys = valuesOf(chain, path)
      if #keys ~= #order or current[""] ~= labels[""] then return true end
      for index, key in ipairs(keys) do
        if key ~= order[index] or current[key] ~= labels[key] then return true end
      end
    end)
  end
  return labels, order
end

-- Setters for discrete choices run behind the option's confirm prompt, like AceConfigDialog.
local function setter(self, chain, path)
  return function (value) applyChange(self, chain, path, "set", value) end
end

-- EUI reserves keys beginning with "---" for dividers and "_noLoc" for
-- metadata. Prefix every profile key so even a literal prefix is reversible.
local function profileDropdown(labels, order, get, set)
  local choices, keys = {_noLoc = true}, {}
  local prefix = "profile:"
  for name, label in pairs(labels) do choices[prefix..name] = label end
  for index, name in ipairs(order) do keys[index] = prefix..name end
  return choices, keys, function () return prefix..get() end, function (key)
    if key ~= prefix and type(choices[key]) == "string" then set(key:sub(#prefix + 1)) end
  end
end

local renderGroup

local function renderOption(self, ctx, chain, path)
  local option = chain[#chain]
  local W = ctx.widgets
  local name = textOf(chain, path, "name", ctx)
  local tooltip = textOf(chain, path, "desc", ctx)
  tooltip = tooltip ~= "" and tooltip or nil
  local disabled = rowFlag(ctx, chain, path, "disabled")
  local kind = option.type
  if kind ~= "input" or option.arg ~= "windowDimension" then ctx.leftDimension = nil end
  local frame, height

  if kind == "group" then
    -- Unnamed rows of descriptions (a command beside what it does) read as one line.
    if name == "" and option.inline then
      local texts, onlyDescriptions = {}, true
      for _, entry in ipairs(sortedArgs(option)) do
        if entry.option.type ~= "description" then
          onlyDescriptions = false
          break
        end
        local childChain, childPath = childOf(chain, path, entry)
        texts[#texts + 1] = textOf(childChain, childPath, "name", ctx)
      end
      if onlyDescriptions and #texts > 1 then
        ctx.y = descriptionRow(ctx, table.concat(texts, "  "), "medium")
        return
      end
    end
    if name ~= "" then
      local _, headerHeight = W:SectionHeader(ctx.parent, name, ctx.y)
      ctx.y = ctx.y - headerHeight
    end
    renderGroup(self, ctx, chain, path)
    return
  elseif kind == "header" then
    frame, height = W:SectionHeader(ctx.parent, name, ctx.y)
  elseif kind == "description" then
    if option.arg=="chatPreview" then
      -- Only one real Appearance page is active. Reparent the sample when
      -- Ellesmere retires a page wrapper, never into search's stand-in tree.
      if not ctx.prebuild and ctx.parent.CreateFontString then
        local preview=self.chatPreview or Core.Components.CreateChatAppearancePreview(ctx.parent)
        if preview then
          self.chatPreview=preview
          if preview:GetParent()~=ctx.parent then
            preview:Hide()
            preview:SetParent(ctx.parent)
          end
          preview:ClearAllPoints()
          preview:SetPoint("TOPLEFT",ctx.parent,"TOPLEFT",ctx.pad,ctx.y-8)
          preview:SetPoint("TOPRIGHT",ctx.parent,"TOPRIGHT",-ctx.pad,ctx.y-8)
          preview:Show()
          preview:Refresh()
          ctx.y=ctx.y-preview:GetHeight()-16
        end
      end
      return
    end
    local y
    local dimension = option.arg == "windowDimension"
    local liveText = (dimension or option.arg == "liveDescription") and function () return textOf(chain, path, "name") end
    y, frame = descriptionRow(ctx, name, option.fontSize, liveText, dimension, option)
    ctx.y = y
    dim(ctx, frame, disabled)
    return
  elseif kind == "toggle" then
    ctx.layout.refresh = true
    frame, height = W:Toggle(ctx.parent, name, ctx.y,
      function () return field(chain, path, "get") and true or false end,
      setter(self, chain, path),
      tooltip)
  elseif kind == "range" then
    ctx.layout.refresh = true
    -- Ellesmere clamps the editable number and the track to the same range.
    local minimum = option.min or option.softMin or 0
    local maximum = option.max or option.softMax or 100
    watch(ctx, function ()
      return minimum ~= (option.min or option.softMin or 0) or maximum ~= (option.max or option.softMax or 100)
    end)
    local scale = option.isPercent and 100 or 1
    local step = (option.step or option.bigStep or 1) * scale
    if option.isPercent then name = name.." (%)" end
    frame, height = W:Slider(ctx.parent, name, ctx.y, minimum * scale, maximum * scale, step,
      function () return (field(chain, path, "get") or minimum) * scale end,
      function (value) applyChange(self, chain, path, "set", value / scale) end,
      tooltip)
  elseif kind == "select" then
    ctx.layout.refresh = true
    local labels, order = valuesOf(chain, path, ctx)
    local get = function () return field(chain, path, "get") end
    local set = setter(self, chain, path)
    -- These menus contain data. EUI's dropdown otherwise translates even
    -- player-created names that happen to match its own catalog entries.
    if path[1] == "profile" then
      labels, order, get, set = profileDropdown(labels, order, get, set)
    elseif type(option.values) == "function" or option.dialogControl == "LSM30_Font" or path[#path-1]=="inspector" then
      labels._noLoc = labels._noLoc or true
    end
    if not ctx.prebuild and labels._menuOpts == nil then
      labels._menuOpts = {maxTextWidthPct = .87, onItemHover = showClippedChoice, onItemLeave = hideClippedChoice}
    end
    frame, height = W:Dropdown(ctx.parent, name, ctx.y, labels, get, set, order, tooltip)
    if not ctx.prebuild then containDropdownText(frame) end
  elseif kind == "multiselect" then
    frame, height = W:SectionHeader(ctx.parent, name, ctx.y, tooltip)
    ctx.y = ctx.y - height
    dim(ctx, frame, disabled)
    local labels, order = valuesOf(chain, path, ctx)
    if #order > 0 then ctx.layout.refresh = true end
    for _, key in ipairs(order) do
      local row, rowHeight = W:Checkbox(ctx.parent, tostring(labels[key]), ctx.y,
        function () return field(chain, path, "get", key) and true or false end,
        function (value) applyChange(self, chain, path, "set", key, value) end,
        tooltip)
      ctx.y = ctx.y - rowHeight
      dim(ctx, row, disabled)
    end
    return
  elseif kind == "color" then
    ctx.layout.refresh = true
    frame, height = W:ColorPicker(ctx.parent, name, ctx.y,
      function () return field(chain, path, "get") end,
      function (r, g, b, a) applyChange(self, chain, path, "set", r, g, b, a) end,
      option.hasAlpha)
  elseif kind == "execute" then
    local function activate() applyChange(self, chain, path, "func") end
    if option.arg=="disclosure" and not ctx.prebuild and ctx.parent.CreateFontString then
      local index=ctx.disclosureCount+1
      local row=ctx.disclosures[index] or Core.Components.CreateOptionDisclosure(ctx.parent)
      if row then
        ctx.disclosures[index],ctx.disclosureCount=row,index
        row:ClearAllPoints()
        if row:GetParent()~=ctx.parent then row:SetParent(ctx.parent) end
        row:SetPoint("TOPLEFT",ctx.parent,"TOPLEFT",ctx.pad,ctx.y)
        row:SetPoint("TOPRIGHT",ctx.parent,"TOPRIGHT",-ctx.pad,ctx.y)
        row.activate=activate
        row:SetDisclosure(name,option,disabled,ctx.parent:GetWidth()-2*ctx.pad)
        row:Show()
        ctx.y=ctx.y-row:GetHeight()
        return
      end
    end
    frame, height = W:Button(ctx.parent, name, ctx.y, activate)
    if not ctx.prebuild then height = fitActionRow(frame) or height end
  elseif kind == "input" then
    local y
    y, frame = inputRow(ctx, name, option,
      function () local value = field(chain, path, "get"); return type(value) == "string" and value or "" end,
      function (value)
        local valid = field(chain, path, "validate", value)
        if type(valid) == "string" then
          Core:GetModule("Config"):Print(valid)
          return valid
        end
        if valid ~= false then applyChange(self, chain, path, "set", value) end
      end)
    ctx.y = y
    dim(ctx, frame, disabled)
    return
  else
    return
  end

  if not ctx.prebuild then Core:GetModule("Fonts"):StyleTree(frame) end
  ctx.y = ctx.y - (height or 0)
  dim(ctx, frame, disabled)
end

-- Pair related actions when EUI can index both buttons independently. Leave
-- room for the native 20px inset on each side.
local function pairedButton(self, chain, path, width)
  return {
    type = "button", text = textOf(chain, path, "name"), width = width,
    disabled = function () return isFlagged(chain, path, "disabled") end,
    onClick = function () applyChange(self, chain, path, "func") end,
  }
end

renderGroup = function (self, ctx, chain, path)
  local group = chain[#chain]
  local args = group.args
  watch(ctx, function () return args ~= group.args end)
  local buttonWidth, leftChain, leftPath
  if (path[1] == "home" or path[1] == "chat" or path[1] == "about") and type(ctx.widgets.DualRow) == "function" then
    local available = ctx.prebuild and 320 or math.floor(ctx.parent:GetWidth() / 2) - ctx.pad - 40
    if available >= 280 then buttonWidth = math.min(320, available) end
  end
  local function flush()
    if leftChain then renderOption(self, ctx, leftChain, leftPath) end
    leftChain, leftPath = nil, nil
  end
  for _, entry in ipairs(sortedArgs(group)) do
    local option = entry.option
    if not option.dialogHidden then
      local childChain, childPath = childOf(chain, path, entry)
      if not rowFlag(ctx, childChain, childPath, "hidden") then
        if buttonWidth and option.type == "execute" and (option.arg == "openWindow" or option.relWidth == .49
            or (path[1] == "home" and option.arg == "navigation")) then
          if leftChain then
            rowFlag(ctx, leftChain, leftPath, "disabled")
            rowFlag(ctx, childChain, childPath, "disabled")
            local frame, height = ctx.widgets:DualRow(ctx.parent, ctx.y,
              pairedButton(self, leftChain, leftPath, buttonWidth), pairedButton(self, childChain, childPath, buttonWidth))
            if not ctx.prebuild then Core:GetModule("Fonts"):StyleTree(frame) end
            ctx.y = ctx.y - height
            leftChain, leftPath = nil, nil
          else
            leftChain, leftPath = childChain, childPath
          end
        else
          flush()
          renderOption(self, ctx, childChain, childPath)
        end
      end
    end
  end
  flush()
  ctx.leftDimension = nil
end

local function getPages(group)
  local pages = {}
  if group.childGroups == "tab" or group.childGroups == "tree" then
    for _, child in ipairs(sortedArgs(group)) do
      local option = child.option
      if option.type == "group" and not option.inline and not option.dialogHidden and option.hidden ~= true then
        pages[#pages + 1] = child
      end
    end
  end
  return pages
end

local function getOptionChain(root, path)
  local chain = {root}
  local node = root
  for _, key in ipairs(path) do
    node = node.args and node.args[key]
    if not node then return end
    chain[#chain + 1] = node
  end
  return chain
end

function Ellesmere:GetOptionsDestination(path)
  for length = #path, 1, -1 do
    local route = self.optionRoutes and self.optionRoutes[table.concat(path, "/", 1, length)]
    if route then return route.module, route.page end
  end
  return path[1]
end

function Ellesmere:BuildOptionModules(root)
  local modules = {}
  self.optionRoutes = {}

  local function addModule(key, title, group, basePath, entries)
    local pages, paths, layouts = {}, {}, {}
    local function addPage(name, path)
      pages[#pages + 1], paths[name] = name, path
      self.optionRoutes[table.concat(path, "/")] = {module = key, page = name}
    end
    for _, entry in ipairs(entries) do
      local path = {unpack(basePath)}
      path[#path + 1] = entry.key
      addPage(entry.name, path)
    end
    if #pages == 0 then addPage(title, basePath) end
    self.optionRoutes[table.concat(basePath, "/")] = {module = key, page = pages[1]}

    modules[#modules + 1] = {
      key = key,
      title = title,
      description = type(group.desc) == "string" and group.desc or nil,
      pages = pages,
      buildPage = function (pageName, parent, yOffset)
        local path = {unpack(paths[pageName] or basePath)}
        local chain = getOptionChain(getRoot(), path)
        if not chain then return 0 end
        local api = _G.EllesmereUI
        local ctx = {parent = parent, y = yOffset, widgets = api.Widgets, layout = {key = key},
          pad = api.CONTENT_PAD or 45, prebuild = api.IsSearchPrebuild and api.IsSearchPrebuild()}
        -- Cached pages can coexist. Rebind only rows from this page's last build.
        if not ctx.prebuild then
          ctx.disclosures=(layouts[pageName] and layouts[pageName].disclosures) or {}
          ctx.layout.disclosures=ctx.disclosures
          ctx.disclosureCount=0
          for _,row in ipairs(ctx.disclosures) do
            row.activate=nil
            row:Hide()
          end
        end
        renderGroup(self, ctx, chain, path)
        if not ctx.prebuild then
          layouts[pageName], self.optionLayout = ctx.layout, ctx.layout
        end
        return math.abs(ctx.y - yOffset) + 20
      end,
      onPageCacheRestore = function (pageName)
        local layout = layouts[pageName]
        self.optionLayout = layout
        if layout and layoutChanged(layout) then self:ScheduleOptionsRefresh(true) end
      end,
    }
  end

  for _, entry in ipairs(sortedArgs(root)) do
    local key, group = entry.key, entry.option
    if group.type == "group" and not group.dialogHidden then
      if key == "chat" and group.childGroups == "tree" then
        -- All current Chat sections are pages in one module. Retain the
        -- nested-module adapter for legacy third-party section providers.
        local chatPages, sections = {}, {}
        for _, page in ipairs(getPages(group)) do
          if #getPages(page.option) > 0 then sections[#sections + 1] = page
          else chatPages[#chatPages + 1] = page end
        end
        addModule(key, entry.name, group, {key}, chatPages)
        for _, section in ipairs(sections) do
          local title = section.key == "appearance" and "Chat appearance" or section.name
          addModule("chat_"..section.key, title, section.option, {key, section.key}, getPages(section.option))
        end
      else
        addModule(key, entry.name, group, {key}, getPages(group))
      end
    end
  end
  return modules
end

function Ellesmere:RegisterOptions()
  local EllesmereUI = _G.EllesmereUI
  if self.optionsRegistered or not EllesmereUI or type(EllesmereUI.RegisterPlugin) ~= "function" then return end
  local root = getRoot()
  if not root then return end
  local ok, registered = pcall(EllesmereUI.RegisterPlugin, PLUGIN_ID, {
    label = "Sunder",
    modules = self:BuildOptionModules(root),
  })
  self.optionsRegistered = ok and registered or false
  if not self.optionsRegistered then return end

  local registry = Core.Libs.AceConfigRegistry
  registry.RegisterCallback(self, "ConfigTableChange", function (_, appName)
    if appName == APP then self:ScheduleOptionsRefresh(true) end
  end)
  Core:Subscribe(UPDATE_CONFIG, function () self:ScheduleOptionsRefresh(false) end)
  for _, event in ipairs({"OnProfileChanged", "OnProfileCopied", "OnProfileReset"}) do
    Core.db.RegisterCallback(self, event, function () self:ScheduleOptionsRefresh(true) end)
  end
end

function Ellesmere:OnEnable()
  self:RegisterOptions()
end
