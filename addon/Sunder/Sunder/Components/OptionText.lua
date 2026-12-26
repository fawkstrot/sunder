local Core = unpack(select(2, ...))
function Core:AlignOptionEditor(box)
  box:SetJustifyH("LEFT")
  box:SetJustifyV("TOP")
end

local gui = Core.Libs.AceGUI
if not (gui and gui.WidgetRegistry and gui.RegisterWidgetType) then return end

-- An anchored font string may report its full natural width even when
-- clipped. Compare against the control minus its check/arrow and insets.
local function clippedValue(label, frame, inset)
  local text = label:GetText()
  if not text or text == "" then return end
  if label:IsTruncated() or Core.Components.WindowManager:TextWidth(label, text, 12) > frame:GetWidth() - inset then
    return (text:gsub("|", "||"))
  end
end

-- Only the standalone Frame reports validation in a readable footer.
-- Leave the embedded host's error popup and other hosts alone.
local function bindWarning(widget, draft, root)
  local hint = widget.draftWarning
  if not hint then
    hint = widget.frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    widget.draftWarning = hint
    hint:SetPoint("LEFT", widget.button, "RIGHT", 8, 0)
    hint:SetPoint("RIGHT", widget.frame, "RIGHT", -4, 0)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetTextColor(1, .5, .5)
    hint:Hide()
  end
  local message = draft.invalid()
  local accept, release = widget.events.OnEnterPressed, widget.events.OnRelease
  local widthSet = widget.OnWidthSet
  local active
  local function clear(keepDraft)
    if not keepDraft then draft.rejected = nil end
    if active and root.statustext:GetText() == message then root:SetStatusText() end
    active = false
    hint:Hide()
  end
  local function layout()
    local status = root.statustext:GetText()
    -- A resize may move our inline warning back to an empty footer.
    -- A cleared or replaced footer no longer belongs to this rejection.
    if status ~= message and not (hint:IsShown() and (not status or status == "")) then return clear() end
    hint:Show()
    if clippedValue(hint, widget.frame, widget.button:GetWidth() + 12) then
      hint:Hide()
      if status ~= message then root:SetStatusText(message) end
    elseif status == message then
      root:SetStatusText()
    end
  end
  function widget:OnWidthSet(width)
    if widthSet then widthSet(self, width) end
    if active then layout() end
  end
  widget:SetCallback("OnRelease", function(...)
    clear(true)
    widget.OnWidthSet = widthSet
    if release then return release(...) end
  end)
  widget:SetCallback("OnTextChanged", function(owner, event, value)
    if draft.rejected ~= value then clear() end
    return draft.changed(owner, event, value)
  end)
  local function show()
    active = true
    hint:SetText(message)
    hint:Show()
    layout()
  end
  widget:SetCallback("OnEnterPressed", function(owner, event, value)
    -- On success AceConfig may have already recycled the editor.
    clear()
    local rejected = accept(owner, event, value)
    if rejected and root.statustext:GetText() == message then
      draft.rejected = value
      show()
    end
    return rejected
  end)
  -- The same pending paste can outlive a widget during AceConfig refresh.
  if draft.rejected and draft.pending() then show() end
end

-- AceConfig supplies arg after SetText, and AceGUI clears callbacks on release.
-- Rebind only the current draft, including after a confirmation refresh.
local function bindDraft(widget, draft)
  if type(draft) ~= "table" or not draft.changed then return end
  local root = draft.invalid and widget.GetUserData and widget:GetUserData("rootframe")
  if root and root.type == "Frame" and root.SetStatusText and root.statustext
      and root.statustext.GetText and widget.events and widget.events.OnEnterPressed then
    bindWarning(widget, draft, root)
  else
    widget:SetCallback("OnTextChanged", draft.changed)
  end
  if draft.pending() then
    if widget.editBox then
      widget.button:Enable()
    else
      widget.button:Show()
      widget.editbox:SetTextInsets(0, 20, 3, 3)
    end
  end
end

local function readable(v)
  return (not _G.issecretvalue or not issecretvalue(v)) and (not _G.canaccessvalue or canaccessvalue(v))
    and type(v) == "number"
end

local function showChoice(row, label, inset, menu)
  local name = clippedValue(label, row, inset)
  if not name then return end
  -- Both menus open on the tooltip strata. Screen clamping can push a
  -- wide hint behind the rows. Keep ownership on the row but anchor
  -- outside the whole menu on the side with more vertical space.
  local y = menu and select(2, menu:GetCenter())
  local height = UIParent:GetHeight()
  local scale = menu and menu.GetEffectiveScale and menu:GetEffectiveScale()
  local parentScale = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()
  if readable(y) and readable(height) and readable(scale) and readable(parentScale) then
    local above = y * scale < height * parentScale / 2
    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint(above and "BOTTOM" or "TOP", menu, above and "TOP" or "BOTTOM", 0, above and 4 or -4)
  else
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
  end
  GameTooltip:SetText(name, 1, 1, 1, 1, true)
  GameTooltip:Show()
end

local function hideChoice(row)
  Core.Components.WindowManager:HideOwnedTooltip(row)
end

-- Keep AceConfig's option name and help on the closed picker.
local function selectedHint(button, frame, value)
  if not (button and value) then return end
  button:HookScript("OnEnter", function()
    local tip = Core.Libs.AceConfigDialog.tooltip
    if tip and tip:IsOwned(frame) and tip:IsShown() then
      local name = clippedValue(value, frame, 35)
      if name then
        tip:AddLine(name, 1, 1, 1, true)
        tip:Show()
      end
    end
  end)
end

-- SharedMedia lends rows to other addons. Use only empty script slots and
-- return them before the row goes back into the font menu cache.
local function enterFont(row)
  showChoice(row, row.text, 20, row.obj and row.obj.dropdown)
end

local function releaseFont(row)
  hideChoice(row)
  row:SetScript("OnEnter", nil)
  row:SetScript("OnLeave", nil)
  row:SetScript("OnHide", nil)
end

-- Instantiate the stock controls directly so AceGUI only ever pools these
-- frames under our own type. Retain the native edit and selection handlers.
if gui.WidgetRegistry.Dropdown then
  if gui.WidgetRegistry["Dropdown-Item-Toggle"] then
    Core.OptionChoice = "SunderChoice"
    gui:RegisterWidgetType(Core.OptionChoice, function()
      local item = gui.WidgetRegistry["Dropdown-Item-Toggle"]()
      item.type = Core.OptionChoice
      item.text:SetFontObject(_G.GameFontHighlight)
      item.text:SetJustifyH("LEFT")
      if item.frame then
        item.frame:HookScript("OnEnter", function(row)
          showChoice(row, item.text, 26, item.pullout and item.pullout.frame)
        end)
        item.frame:HookScript("OnLeave", hideChoice)
        item.frame:HookScript("OnHide", hideChoice)
      end
      return item
    end, 1)
  end
  Core.OptionDropdown = "SunderDropdown"
  gui:RegisterWidgetType(Core.OptionDropdown, function()
    local widget = gui.WidgetRegistry.Dropdown()
    widget.type = Core.OptionDropdown
    widget.label:SetFontObject(_G.GameFontNormal)
    widget.label:SetJustifyH("LEFT")
    widget.text:SetFontObject(_G.GameFontHighlight)
    widget.text:SetJustifyH("RIGHT")
    selectedHint(widget.button, widget.frame, widget.text)
    selectedHint(widget.button_cover, widget.frame, widget.text)
    return widget
  end, 1)
end
-- SharedMedia previews use the current size when applying a different
-- typeface. Set it once on our own frames, leaving its font list intact.
if gui.WidgetRegistry.LSM30_Font then
  Core.OptionFont = "SunderFont"
  gui:RegisterWidgetType(Core.OptionFont, function()
    local widget = gui.WidgetRegistry.LSM30_Font()
    widget.type = Core.OptionFont
    local label, value = widget.frame.label, widget.frame.text
    if label and value then
      label:SetFontObject(_G.GameFontNormal)
      label:SetJustifyH("LEFT")
      value:SetFontObject(_G.GameFontHighlight)
      value:SetJustifyH("RIGHT")
    end
    -- The SharedMedia menu lends us its content backing and clears that
    -- texture when the menu returns to the shared pool.
    local button = widget.frame.dropButton
    if button and button.HookScript then
      selectedHint(button, widget.frame, value)
      button:HookScript("OnClick", function()
        local menu = widget.dropdown
        if menu and menu.bgTex then menu.bgTex:SetColorTexture(0, 0, 0, 1) end
        if not (menu and menu.contentRepo) then return end
        for _, row in ipairs(menu.contentRepo) do
          if row.text and not (row:GetScript("OnEnter") or row:GetScript("OnLeave") or row:GetScript("OnHide")) then
            row:SetScript("OnEnter", enterFont)
            row:SetScript("OnLeave", hideChoice)
            row:SetScript("OnHide", releaseFont)
          end
        end
      end)
    end
    return widget
  end, 1)
end
if gui.WidgetRegistry.Slider then
  Core.OptionSlider = "SunderSlider"
  gui:RegisterWidgetType(Core.OptionSlider, function()
    local widget = gui.WidgetRegistry.Slider()
    widget.type = Core.OptionSlider
    widget.editbox:SetFontObject(_G.GameFontHighlight)
    widget.editbox:SetJustifyH("CENTER")
    widget.editbox:SetHeight(18)
    widget.lowtext:SetFontObject(_G.GameFontHighlight)
    widget.hightext:SetFontObject(_G.GameFontHighlight)
    local acquire = widget.OnAcquire
    function widget:OnAcquire()
      acquire(self)
      self:SetHeight(48)
    end
    return widget
  end, 1)
end
if gui.WidgetRegistry.EditBox then
  Core.OptionInput = "SunderInput"
  Core.OptionProfileName = "SunderProfileName"
  local function input()
    local widget = gui.WidgetRegistry.EditBox()
    widget.type = Core.OptionInput
    widget.label:SetFontObject(_G.GameFontNormal)
    widget.label:SetJustifyH("LEFT")
    return widget
  end
  gui:RegisterWidgetType(Core.OptionInput, input, 1)
  gui:RegisterWidgetType(Core.OptionProfileName, function()
    local widget = input()
    widget.type = Core.OptionProfileName
    widget.SetCustomData = bindDraft
    return widget
  end, 2)
end
if gui.WidgetRegistry.MultiLineEditBox then
  Core.OptionMultiline = "SunderMultiline"
  gui:RegisterWidgetType(Core.OptionMultiline, function()
    local widget = gui.WidgetRegistry.MultiLineEditBox()
    widget.type = Core.OptionMultiline
    widget.SetCustomData = bindDraft
    Core:AlignOptionEditor(widget.editBox)
    widget.label:SetFontObject(_G.GameFontNormal)
    widget.label:SetJustifyH("LEFT")
    widget.label:SetHeight(16)
    local setLabel = widget.SetLabel
    function widget:SetLabel(text)
      setLabel(self, text)
      -- Ace reserves ten units for a small caption. Reuse its layout with
      -- room for the normal font, preserving the unlabeled copy views.
      if self.labelHeight > 0 then
        self.labelHeight = 16
        self:SetNumLines(self.numlines)
      end
    end
    return widget
  end, 2)
end
if gui.WidgetRegistry.Heading then
  Core.OptionHomeHeading = "SunderHomeHeading"
  gui:RegisterWidgetType(Core.OptionHomeHeading, function()
    local widget = gui.WidgetRegistry.Heading()
    widget.type = Core.OptionHomeHeading
    local acquire = widget.OnAcquire
    function widget:OnAcquire()
      acquire(self)
      -- Ace restores centered anchors on release. Keep its trailing rule
      -- attached to the natural text width as the interface font changes.
      self.label:ClearAllPoints()
      self.label:SetPoint("LEFT", self.frame, "LEFT", 4, 0)
      self.label:SetJustifyH("LEFT")
      self.left:Hide()
      self.right:SetAlpha(.33)
    end
    return widget
  end, 1)
end
if not gui.WidgetRegistry.Label then return end

-- AceConfigDialog reapplies a font after OnAcquire. Some client fonts also
-- replace the label's alignment. Keep this correction out of Ace's Label pool.
Core.OptionLabel = "SunderOptionLabel"
gui:RegisterWidgetType(Core.OptionLabel, function()
  local widget = gui.WidgetRegistry.Label()
  widget.type = Core.OptionLabel
  local setFont = widget.SetFontObject
  function widget:SetFontObject(font)
    setFont(self, font)
    self:SetJustifyH("LEFT")
  end
  return widget
end, 1)
