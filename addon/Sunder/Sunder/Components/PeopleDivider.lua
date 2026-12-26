local Core = unpack(select(2, ...))
local Manager = Core.Components.WindowManager
local L = Core.Translate or string.format
local icons = "Interface\\AddOns\\Sunder\\Media\\Icons\\"

Manager.PEOPLE_SIDEBAR_WIDTH = 130
Manager.PEOPLE_TRANSCRIPT_RESERVE = 220

local function sidebarWidths(host)
  local extra = math.max(0, math.min(60, (Manager:MemberListSize() - 14) * 7))
  -- At the standard inset a 100-unit roster has 84 units for its controls.
  -- Preserve that interior when larger insets would consume the search field.
  local minimum = 100
  if host and Manager:FloatingRoster(host) then
    minimum = math.max(minimum, 84 + 2 * Manager:BodyPadding())
  end
  return minimum + extra, Manager.PEOPLE_SIDEBAR_WIDTH + extra
end

local function transcriptWidth(host,minimum)
  local reserve = Manager.PEOPLE_TRANSCRIPT_RESERVE
  if host and Manager:FloatingRoster(host) then
    local text = Manager:MinimumTextWidth(tonumber(Core.db.profile.messageFontSize) or 13)
    reserve = math.max(reserve, math.min(text, Manager:ReadingWidth() - minimum))
  end
  return reserve
end

function Manager:MinimumRosterWidth(host)
  local minimum = sidebarWidths(host)
  return minimum + transcriptWidth(host, minimum)
end

-- Keep the preference separate from the width that fits the current window.
-- Hosts without a people list (e.g. the archive) use the automatic width.
local function fit(width, preferred, host)
  local minimum, automatic = sidebarWidths(host)
  return Manager:SidebarWidth(width, tonumber(preferred) or automatic, minimum, 9999, transcriptWidth(host, minimum))
end

local function widthKey(host)
  return host.inMain and "dockedPeoplePaneWidth" or "peoplePaneWidth"
end

function Manager:PeopleSidebarWidth(width, host)
  if type(host) ~= "table" then return fit(width) end
  local settings = host:HubSettings()
  -- A queued layout can outlive a retired conversation group.
  if not settings then return fit(width) end
  local drag = host.peopleDivider and host.peopleDivider.drag
  local key = widthKey(host)
  if drag and drag.settings == settings and drag.key == key then return fit(width, drag.width, host) end
  -- Until the first docked drag, inherit the floating choice without copying it.
  return fit(width, settings[key] or settings.peoplePaneWidth, host)
end

local function layout(host)
  if host.roomController then host:LayoutHub() else host:ResizePeoplePane() end
end

local function available(host)
  local settings = host:HubSettings()
  return settings and not host.dockTransition and Manager:CanMove(settings) and not host.minimized
    and not host.collapseAnimation and not InCombatLockdown()
end

local function clearHint(button)
  button.hover = nil
  button.hint:SetScript("OnUpdate", nil)
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  if not button.drag then button.mark:Hide() end
end

-- The seam follows the column, but the arrows straddle the pointer even
-- when the player moves vertically or the column reaches its width limit.
local function positionHint(hint, x, y)
  local scale = hint:GetEffectiveScale()
  x, y = x / scale, y / scale
  if x == hint.x and y == hint.y then return end
  hint.x, hint.y = x, y
  hint:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

local function followPointer(hint)
  positionHint(hint, GetCursorPosition())
end

local function showHint(button)
  local r, g, b = button.host:InterfaceAccent()
  button.line:SetColorTexture(r, g, b, .8)
  -- Keep the cue distinct from the accent-colored scroll thumb beside it.
  button.left:SetVertexColor(.8 + r * .2, .8 + g * .2, .8 + b * .2)
  button.right:SetVertexColor(.8 + r * .2, .8 + g * .2, .8 + b * .2)
  followPointer(button.hint)
  button.mark:Show()
end

local function enter(button)
  if not available(button.host) then return end
  showHint(button)
  if button.drag then return end
  button.hint:SetScript("OnUpdate", followPointer)
  local token = {}
  button.hover = token
  C_Timer.After(.4, function()
    if button.hover ~= token or not button:IsVisible() or not available(button.host) then return end
    GameTooltip:SetOwner(button, "ANCHOR_CURSOR")
    GameTooltip:AddLine(L("Drag to resize the name list."), 1, 1, 1)
    GameTooltip:AddLine(L("Double-click to reset."), .8, .8, .8)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end)
end

local function stop(button)
  button:SetScript("OnUpdate", nil)
  button.drag = nil
  clearHint(button)
end

local function update(button, _, release)
  local host, drag = button.host, button.drag
  if not drag then return end
  if not available(host) or drag.settings ~= host:HubSettings() or drag.key ~= widthKey(host) or not button:IsVisible() then
    stop(button)
    if drag.width ~= drag.initial and not host.dockTransition and host.hub:IsShown() then layout(host) end
    return
  end
  local x, y = GetCursorPosition()
  positionHint(button.hint, x, y)
  local delta = (x - drag.x) / drag.scale
  -- A narrow window can clamp the pane to a fractional width. A click or
  -- a return to the starting point must leave the saved preference intact.
  local width = drag.initial
  if math.abs(delta) >= 2 then
    width = fit(host.hub:GetWidth(), math.floor(drag.initial + delta + .5), host)
  end
  if width ~= drag.width then
    drag.width = width
    layout(host)
  end
  if release or not IsMouseButtonDown("LeftButton") then
    if button.drag == drag and width ~= drag.initial then drag.settings[drag.key] = width end
    stop(button)
  end
end

local function create(host)
  local button = CreateFrame("Button", nil, host.hub)
  host.peopleDivider, button.host = button, host
  local mark = CreateFrame("Frame", nil, button)
  button.mark = mark
  mark:SetAllPoints()
  mark:Hide()
  button.line = mark:CreateTexture(nil, "OVERLAY")
  button.line:SetPoint("TOPLEFT")
  button.line:SetPoint("BOTTOMLEFT")
  button.line:SetWidth(1)
  local hint = CreateFrame("Frame", nil, mark)
  button.hint = hint
  hint:SetSize(32, 14)
  for _, side in ipairs({"left", "right"}) do
    local texture = icons .. side .. ".tga"
    local arrow = hint:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(14, 14)
    arrow:SetTexture(texture)
    arrow:SetPoint(side:upper(), hint, side:upper())
    -- Trace both edges of the thin stroke without a rectangular backdrop.
    for offset = -1, 1, 2 do
      local shadow = hint:CreateTexture(nil, "BACKGROUND")
      shadow:SetTexture(texture)
      shadow:SetVertexColor(.025, .03, .04)
      shadow:SetSize(14, 14)
      shadow:SetPoint("CENTER", arrow, "CENTER", offset, 0)
    end
    button[side] = arrow
  end
  button:SetScript("OnEnter", enter)
  button:SetScript("OnLeave", clearHint)
  button:SetScript("OnHide", stop)
  button:SetScript("OnMouseDown", function(self, mouse)
    if mouse ~= "LeftButton" or not available(host) then return end
    local initial = Manager:PeopleSidebarWidth(host.hub:GetWidth(), host)
    self.drag = {settings = host:HubSettings(), key = widthKey(host), initial = initial, width = initial,
      x = GetCursorPosition(), scale = host.hub:GetEffectiveScale()}
    clearHint(self)
    showHint(self)
    self:SetScript("OnUpdate", update)
  end)
  button:SetScript("OnMouseUp", function(self, mouse)
    if mouse == "LeftButton" then update(self, nil, true) end
  end)
  button:SetScript("OnDoubleClick", function(self, mouse)
    if mouse ~= "LeftButton" or not available(host) then return end
    stop(self)
    host:HubSettings()[widthKey(host)] = nil
    layout(host)
  end)
  function button:Refresh()
    local enabled = not not available(host)
    if not enabled and self.drag then update(self) end
    if self.active ~= enabled then
      self.active = enabled
      if not enabled then clearHint(self) end
      self:EnableMouse(enabled)
    end
  end
  button:SetScript("OnEvent", button.Refresh)
  button:RegisterEvent("PLAYER_REGEN_DISABLED")
  button:RegisterEvent("PLAYER_REGEN_ENABLED")
  return button
end

function Manager:LayoutPeopleDivider(host, width, top)
  local room = host.roomController
  if not width or width <= 0 or host.minimized or host.collapseAnimation or host.isolatedRoom
    or room and (room.compact or room.historyMode or room.infoMode == "guild") then
    if host.peopleDivider then host.peopleDivider:Hide() end
    return
  end
  local button = host.peopleDivider or create(host)
  -- The list rail ends just left of the seam. Extend only into the transcript.
  self:AnchorPeopleDivider(button, host.hub, width, top)
  button:SetWidth(math.max(3, math.min(8, self:BodyPadding())))
  button:SetFrameLevel(host.hub:GetFrameLevel() + 25)
  button:Refresh()
  button:Show()
end
