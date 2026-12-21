local Core = unpack(select(2, ...))
function Core:AlignOptionEditor(box)
  box:SetJustifyH("LEFT")
  box:SetJustifyV("TOP")
end

local gui = Core.Libs.AceGUI
if not (gui and gui.WidgetRegistry and gui.RegisterWidgetType) then return end
if gui.WidgetRegistry.MultiLineEditBox then
  Core.OptionMultiline = "SunderMultiline"
  gui:RegisterWidgetType(Core.OptionMultiline, function()
    local widget = gui.WidgetRegistry.MultiLineEditBox()
    widget.type = Core.OptionMultiline
    Core:AlignOptionEditor(widget.editBox)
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
