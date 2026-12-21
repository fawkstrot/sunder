local Core = unpack(select(2, ...))

local function editableAxes(target)
  local wm = Core.Components.WindowManager
  if not wm.CanEditSizeAxis then return true, true end
  return wm:CanEditSizeAxis(target, "width") ~= false, wm:CanEditSizeAxis(target, "height") ~= false
end

-- Cursor deltas avoid native sizing changing chat's anchors or lock state.
Core.Components.CreateResizeHandle = function (overlay, options)
  local function allowed()
    return (not options.settings or Core.Components.WindowManager:CanMove(options.settings())) and options.allowed()
  end
  local handle = CreateFrame("Button", nil, overlay)
  handle:SetSize(24, 24)
  handle:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", -2, 2)
  handle:SetFrameLevel(overlay:GetFrameLevel() + 2)
  handle:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  handle:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  handle:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

  function handle:FinishResize()
    if not self.resizeState then return end
    local state=self.resizeState
    if state.target.sunderResizeState==state then state.target.sunderResizeState=nil end
    self.resizeState = nil
    self:SetScript("OnUpdate", nil)
    if options.finish then options.finish() end
    local wm = Core.Components.WindowManager
    if wm.WindowGeometryChanged and (state.width ~= state.lastWidth or state.height ~= state.lastHeight) then
      wm:WindowGeometryChanged(state.target)
    end
  end

  function handle:UpdateResize(finishing)
    local state = self.resizeState
    if not state then return end
    if not allowed() or not finishing and not IsMouseButtonDown("LeftButton") then
      self:FinishResize()
      return
    end
    local editWidth, editHeight = editableAxes(state.target)
    if not editWidth and not editHeight then self:FinishResize(); return end
    local x, y = GetCursorPosition()
    local minWidth,minHeight=Core.Components.WindowManager:MinimumWindowSize(state.target.sunderWindowHost)
    local width, height = state.lastWidth, state.lastHeight
    if editWidth then
      width = math.max(minWidth, math.min(9999, math.floor(state.width + (x - state.x) / state.scale + 0.5)))
    end
    if editHeight then
      height = math.max(minHeight, math.min(9999, math.floor(state.height - (y - state.y) / state.scale + 0.5)))
    end
    if width ~= state.lastWidth or height ~= state.lastHeight then
      state.lastWidth, state.lastHeight = width, height
      options.apply(width, height)
    end
  end

  handle:SetScript("OnMouseDown", function (_, button)
    if button ~= "LeftButton" or not allowed() then return end
    local target, width, height = options.begin()
    if not target then return end
    local editWidth, editHeight = editableAxes(target)
    if not editWidth and not editHeight then return end
    local scale = target:GetEffectiveScale()
    local left, top = target:GetLeft(), target:GetTop()
    if not scale or scale <= 0 or not left or not top then return end
    -- A fixed upper-left corner makes every anchor behave identically.
    target:ClearAllPoints()
    local parentScale = UIParent:GetEffectiveScale() / scale
    target:SetPoint("TOPLEFT", UIParent, "TOPLEFT",
      left - UIParent:GetLeft() * parentScale, top - UIParent:GetTop() * parentScale)
    local x, y = GetCursorPosition()
    handle.resizeState = {target=target,x = x, y = y, scale = scale, width = width, height = height,
      lastWidth = width, lastHeight = height}
    target.sunderResizeState=handle.resizeState
    handle:SetScript("OnUpdate", function () handle:UpdateResize() end)
  end)
  handle:SetScript("OnMouseUp", function (_, button)
    if button == "LeftButton" then handle:UpdateResize(true); handle:FinishResize() end
  end)
  handle:SetScript("OnHide", function () handle:FinishResize() end)
  return handle
end
