local Core = unpack(select(2, ...))
function Core:AlignOptionEditor(box)
  box:SetJustifyH("LEFT")
  box:SetJustifyV("TOP")
end

local gui = Core.Libs.AceGUI
if not (gui and gui.WidgetRegistry and gui.RegisterWidgetType) then return end

-- AceConfig supplies arg after SetText, and AceGUI clears callbacks on release.
-- Rebind only the current draft, including after a confirmation refresh.
local function bindDraft(widget, draft)
  if type(draft) ~= "table" or not draft.changed then return end
  widget:SetCallback("OnTextChanged", draft.changed)
  if draft.pending() then
    if widget.editBox then
      widget.button:Enable()
    else
      widget.button:Show()
      widget.editbox:SetTextInsets(0, 20, 3, 3)
    end
  end
end

if gui.WidgetRegistry.EditBox then
  Core.OptionProfileName = "SunderProfileName"
  gui:RegisterWidgetType(Core.OptionProfileName, function()
    local widget = gui.WidgetRegistry.EditBox()
    widget.type = Core.OptionProfileName
    widget.SetCustomData = bindDraft
    return widget
  end, 1)
end
if gui.WidgetRegistry.MultiLineEditBox then
  Core.OptionMultiline = "SunderMultiline"
  gui:RegisterWidgetType(Core.OptionMultiline, function()
    local widget = gui.WidgetRegistry.MultiLineEditBox()
    widget.type = Core.OptionMultiline
    widget.SetCustomData = bindDraft
    Core:AlignOptionEditor(widget.editBox)
    return widget
  end, 1)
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
