local Core, Constants = unpack(select(2, ...))
local Manager = Core.Components.WindowManager

-- Fraction of the free screen space on each side of an anchored window.
local anchors = {
  TOPLEFT={0,1}, TOP={.5,1}, TOPRIGHT={1,1},
  LEFT={0,.5}, CENTER={.5,.5}, RIGHT={1,.5},
  BOTTOMLEFT={0,0}, BOTTOM={.5,0}, BOTTOMRIGHT={1,0},
}

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and type(value)=="number" and math.abs(value)<math.huge
end

local function unavailable(text, code)
  return false, Core.Localize and Core:Localize(text) or text, code
end

local function canPosition(window)
  if not window then return unavailable("Select an available window.") end
  if InCombatLockdown() then return unavailable("Wait until combat ends to move this window.") end
  if not Manager:CanMove(window.settings) then return unavailable("Unlock this window to move it.", "locked") end
  local grouped=Manager:GroupedWindowHost(window)
  if grouped and (Manager:IsParked(grouped) or grouped.minimized or grouped.tabGroup.restoreRect) then
    return unavailable("Select and restore this tab before moving it.")
  end
  if grouped and Manager:GroupLocked(grouped) then return unavailable("Unlock all tabs to move this window.", "locked") end
  if Core.sunderEllesmereEditing then return unavailable("Finish editing the layout first.") end
  local host, frame, state = window.host, window.frame, window.state or window.settings
  local root = window.kind=="main" and frame and frame.layoutContainer
  if Manager:UsesMainGeometry(host) or (host and (host.minimized or host.tabMinimized or host.maximized or host.collapseAnimation))
    or (root and root.mainBodyClipped) or (window.kind=="main" and Core.db.profile.mainChatRestore)
    or state.roomRestore or state.maximized then
    return unavailable("Restore this window before moving it.")
  end
  if frame and (frame.sunderResizeState or frame.windowMoveStop or frame.nativeDragTarget or frame.dragOffsetX)
    or host and host.hubMoving then
    return unavailable("Finish moving or resizing this window first.")
  end
  return true
end

function Manager:CanPositionWindow(id)
  return canPosition(self:SizeWindow(id))
end

function Manager:WindowPosition(id)
  local window = self:SizeWindow(id)
  if not window then return end
  if window.kind=="main" then
    local profile = Core.db.profile
    local position = profile.mainChatRestore and profile.mainChatRestore.anchor or profile.positionAnchor
    if position then return position.point, position.xOfs, position.yOfs end
  elseif window.kind=="room" and not self:GroupedWindowHost(window) then
    local settings = window.state.roomRestore or window.settings
    return settings.hubPoint or "CENTER", settings.hubX or 0, settings.hubY or 0
  else
    local frame = window.frame
    local point, parent, relative, x, y = frame:GetPoint(1)
    if anchors[point] and parent==UIParent and relative==point and readable(x) and readable(y) then
      return point, x, y
    end
    -- A native frame may be relative to another frame or a different corner.
    local left, bottom = frame:GetLeft(), frame:GetBottom()
    if readable(left) and readable(bottom) then
      local scale = UIParent:GetEffectiveScale()/frame:GetEffectiveScale()
      return "BOTTOMLEFT", left-UIParent:GetLeft()*scale, bottom-UIParent:GetBottom()*scale
    end
  end
  return "CENTER", 0, 0
end

local function clamp(offset, space, fraction)
  -- On a smaller display keep the top-right title actions reachable.
  if space<0 then return (1-fraction)*space end
  return math.max(-fraction*space, math.min((1-fraction)*space, offset))
end

function Manager:SetWindowPosition(id, point, x, y)
  local anchor = anchors[point]
  if not anchor or not readable(x) or not readable(y) or math.abs(x)>9999 or math.abs(y)>9999 then return false end
  local window = self:SizeWindow(id)
  local allowed, reason = canPosition(window)
  if not allowed then return false, reason end
  local frame = window.frame
  local width, height
  if frame and frame.GetWidth then
    width, height = frame:GetWidth(), frame:GetHeight()
  else
    width, height = self:ReadWindowSize(window)
  end
  if not readable(width) or not readable(height) then return false end
  local scale = frame and frame.GetEffectiveScale and UIParent:GetEffectiveScale()/frame:GetEffectiveScale() or 1
  -- Native offsets refer to the body, with the title immediately above it.
  local header = window.kind=="native" and self:HeaderHeight() or 0
  x = clamp(x, UIParent:GetWidth()*scale-width, anchor[1])
  y = clamp(y+header*anchor[2], UIParent:GetHeight()*scale-height-header, anchor[2])-header*anchor[2]

  if window.kind=="main" then
    Core.db.profile.positionAnchor = {point=point,xOfs=x,yOfs=y}
    Core:Dispatch(Constants.ACTIONS.UpdateConfig("framePosition"))
  else
    if frame then
      frame:ClearAllPoints()
      frame:SetPoint(point, UIParent, point, x, y)
    end
    local grouped=self:GroupedWindowHost(window)
    if grouped then
      self:GroupGeometryChanged(grouped)
    elseif window.kind=="room" then
      local settings = window.settings
      settings.hubPoint, settings.hubX, settings.hubY = point, x, y
    else
      if not frame.isTemporary and not window.window.temporary and FCF_SavePositionAndDimensions then
        FCF_SavePositionAndDimensions(frame)
      end
      local whispers = Core:GetModule("Whispers")
      local record = whispers.records and whispers.records[frame]
      if record then
        record.saved = record.saved or {}
        record.saved.point, record.saved.x, record.saved.y = point, x, y
        whispers:Save()
      end
    end
  end
  local config = Core:GetModule("Config", true)
  if config and config.WindowGeometryChanged then config:WindowGeometryChanged() end
  return true
end

function Manager:ResetWindowPosition(id)
  return self:SetWindowPosition(id, "CENTER", 0, 0)
end
