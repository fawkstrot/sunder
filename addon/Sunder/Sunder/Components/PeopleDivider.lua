local Core = unpack(select(2, ...))
local Manager = Core.Components.WindowManager
local L = Core.Translate or string.format
local icons = "Interface\\AddOns\\Sunder\\Media\\Icons\\"

Manager.PEOPLE_SIDEBAR_WIDTH = 130
Manager.PEOPLE_TRANSCRIPT_RESERVE = 220

-- Keep the preference separate from the width that fits the current window.
-- Hosts without a people list (e.g. the archive) use the automatic width.
local function fit(width, preferred)
  local extra = math.max(0, math.min(60, ((tonumber(Core.db.profile.tabFontSize) or 13) - 14) * 7))
  local target = tonumber(preferred) or Manager.PEOPLE_SIDEBAR_WIDTH + extra
  return Manager:SidebarWidth(width, target, 100 + extra, 9999, Manager.PEOPLE_TRANSCRIPT_RESERVE)
end

function Manager:PeopleSidebarWidth(width, host)
  if type(host) ~= "table" then return fit(width) end
  local settings = host:HubSettings()
  -- A queued layout can outlive a retired conversation group.
  if not settings then return fit(width) end
  local drag = host.peopleDivider and host.peopleDivider.drag
  return fit(width, drag and drag.settings == settings and drag.width or settings.peoplePaneWidth)
end

local function layout(host)
  if host.roomController then host:LayoutHub() else host:ResizePeoplePane() end
end

local function available(host)
  local settings = host:HubSettings()
  return settings and Manager:CanMove(settings) and not host.minimized
    and not host.collapseAnimation and not InCombatLockdown()
end

local function clearHint(button)
  button.hover = nil
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
  if not button.drag then button.mark:Hide() end
end

local function enter(button)
  if not available(button.host) then return end
  local r, g, b = button.host:InterfaceAccent()
  button.line:SetColorTexture(r, g, b, .8)
  button.left:SetVertexColor(r, g, b)
  button.right:SetVertexColor(r, g, b)
  -- Show the horizontal cue close to the pointer without covering its tip.
  local _, y = GetCursorPosition()
  local offset = button:GetTop() - y / button:GetEffectiveScale()
  local height = button:GetHeight()
  offset = offset + (offset < height - 32 and 20 or -20)
  button.hint:SetPoint("CENTER", button, "TOPLEFT", 1, -math.max(10, math.min(height - 10, offset)))
  button.mark:Show()
  if button.drag then return end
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
  if not available(host) or drag.settings ~= host:HubSettings() or not button:IsVisible() then
    stop(button)
    if drag.width ~= drag.initial and host.hub:IsShown() then layout(host) end
    return
  end
  local delta = (GetCursorPosition() - drag.x) / drag.scale
  -- A narrow window can clamp the pane to a fractional width. A click or
  -- a return to the starting point must leave the saved preference intact.
  local width = drag.initial
  if math.abs(delta) >= 2 then
    width = fit(host.hub:GetWidth(), math.floor(drag.initial + delta + .5))
  end
  if width ~= drag.width then
    drag.width = width
    layout(host)
  end
  if release or not IsMouseButtonDown("LeftButton") then
    if button.drag == drag and width ~= drag.initial then drag.settings.peoplePaneWidth = width end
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
  button.line:SetWidth(2)
  local hint = CreateFrame("Frame", nil, mark)
  button.hint = hint
  hint:SetSize(36, 18)
  for _, side in ipairs({"left", "right"}) do
    -- Fade behind the arrows so they stay legible over the rail and chat.
    local shadow = hint:CreateTexture(nil, "BACKGROUND")
    shadow:SetSize(18, 18)
    shadow:SetPoint(side:upper())
    shadow:SetColorTexture(.025, .03, .04, .92)
    if shadow.SetGradient and CreateColor then
      local dark, clear = CreateColor(1,1,1,1), CreateColor(1,1,1,0)
      shadow:SetGradient("HORIZONTAL", side == "left" and clear or dark, side == "left" and dark or clear)
    end
    local arrow = hint:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(18, 18)
    arrow:SetTexture(icons .. side .. ".tga")
    arrow:SetPoint("CENTER", hint, "CENTER", side == "left" and -7 or 7, 0)
    button[side] = arrow
  end
  button:SetScript("OnEnter", enter)
  button:SetScript("OnLeave", clearHint)
  button:SetScript("OnHide", stop)
  button:SetScript("OnMouseDown", function(self, mouse)
    if mouse ~= "LeftButton" or not available(host) then return end
    local initial = Manager:PeopleSidebarWidth(host.hub:GetWidth(), host)
    self.drag = {settings = host:HubSettings(), initial = initial, width = initial,
      x = GetCursorPosition(), scale = host.hub:GetEffectiveScale()}
    clearHint(self)
    self:SetScript("OnUpdate", update)
  end)
  button:SetScript("OnMouseUp", function(self, mouse)
    if mouse == "LeftButton" then update(self, nil, true) end
  end)
  button:SetScript("OnDoubleClick", function(self, mouse)
    if mouse ~= "LeftButton" or not available(host) then return end
    stop(self)
    host:HubSettings().peoplePaneWidth = nil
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
