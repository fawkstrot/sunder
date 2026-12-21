local Core, Constants = unpack(select(2, ...))
local Ellesmere = Core:GetModule("Ellesmere")

local UpdateConfig = Constants.ACTIONS.UpdateConfig
local FRAME_LOOK_MODULES = {
  {key="damagemeters", addon="EllesmereUIDamageMeters", getter="DMForever"},
  {key="minimap", addon="EllesmereUIMinimap", getter="MinimapForever"},
}
local FRAME_LOOK_ADDONS = {EllesmereUI=true, EllesmereUIOptions=true}
for _, surface in ipairs(FRAME_LOOK_MODULES) do FRAME_LOOK_ADDONS[surface.addon]=true end

-- Colors that follow EllesmereUI's accent while they keep Sunder's defaults.
local ACCENT_KEYS = {
  "tabTextColor",
  "tabHighlightTextColor",
  "tabMessageSeparatorColor",
  "editBoxMessageSeparatorColor",
  "unreadMessageSeparatorColor",
}
local isAccentKey = {}
for _, key in ipairs(ACCENT_KEYS) do isAccentKey[key] = true end

-- Colors saved through WoW's color picker come back as 32-bit floats, so compare within half a color step.
local COLOR_TOLERANCE = 0.5 / 255

local function sameColor(left, right)
  if type(left) ~= "table" or type(right) ~= "table" then return false end
  for _, channel in ipairs({"r", "g", "b"}) do
    if math.abs((tonumber(left[channel]) or 0) - (tonumber(right[channel]) or 0)) > COLOR_TOLERANCE then
      return false
    end
  end
  return true
end

-- Optional providers can be partially loaded, disabled or fail independently.
local function callSkin(callback, ...)
  if type(callback) ~= "function" then return false end
  return pcall(callback, ...)
end

local function skinWindow(S, window, parts)
  local ok, applied
  if Ellesmere:IsActive() then ok, applied = callSkin(S.Shell, window.frame) end
  if not ok or applied == false then
    Core.Components.WindowManager:PresentDialogBacking(window.frame)
    return
  end
  if window.frame.sunderDialogBacking then window.frame.sunderDialogBacking:Hide() end
  for _, child in ipairs({window.frame:GetChildren()}) do
    if child:GetObjectType() == "Button" then
      if child.GetText and child:GetText() == _G.CLOSE then
        callSkin(S.Button, child)
      elseif child.SetBackdrop and S.Panel then
        -- The status bar is the only other button with a backdrop.
        callSkin(S.Panel, child, {inset = true})
      end
    end
  end
  for _, part in ipairs(parts or {}) do
    if part.type == "EditBox" and S.EditBox then
      callSkin(S.EditBox, part.editbox)
    elseif (part.type == "MultiLineEditBox" or part.type == Core.OptionMultiline) and S.Panel then
      callSkin(S.Panel, part.scrollBG, {inset = true})
    end
  end
end

function Ellesmere:OnInitialize()
  self.pendingWindows = {}
  local EllesmereUI = _G.EllesmereUI
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("ADDON_LOADED")
  events:SetScript("OnEvent", function (_, event, addon)
    if event == "ADDON_LOADED" and not FRAME_LOOK_ADDONS[addon] then return end
    if self.frameLookPending then return end
    self.frameLookPending = true
    C_Timer.After(0, function ()
      self.frameLookPending = nil
      self:RefreshFrameLook()
    end)
  end)
  self.frameLookEvents = events
  if not (EllesmereUI and EllesmereUI.RegisterSkin) then return end

  -- EllesmereUI calls this at login only while its skinning is enabled for Sunder.
  callSkin(EllesmereUI.RegisterSkin, "Sunder", function (S)
    if type(S) ~= "table" then return end
    self.skin = S
    for _, pending in ipairs(self.pendingWindows) do
      skinWindow(S, pending.window, pending.parts)
    end
    self.pendingWindows = {}
    callSkin(S.OnLooksChanged, function () self:RefreshLooks() end)
    self:RefreshLooks()
  end)
end

function Ellesmere:RefreshFrameLook()
  local ui = _G.EllesmereUI
  local look, globalLook
  if ui and type(ui.RenderedLook) == "function" then
    local ok, value = pcall(ui.RenderedLook)
    if ok then globalLook = value end
  end
  if globalLook == "forever" then
    look = "forever"
  elseif ui and not globalLook then
    -- A mixed suite can still render the two Forever surfaces around chat.
    -- Ellesmere's options are load-on-demand; the live getters are available earlier.
    local style = ui.BlizzStyle and ui.BlizzStyle.Forever
    for _, surface in ipairs(FRAME_LOOK_MODULES) do
      local ok, active
      if type(style) == "function" then
        ok, active = pcall(style, surface.key)
      end
      if not ok then
        local module = ui._ModuleNS and ui._ModuleNS[surface.addon]
        local getter = module and module[surface.getter]
        if type(getter) == "function" then ok, active = pcall(getter) end
      end
      if ok and active == true then look = "forever"; break end
    end
  end
  if self.renderedWindowLook == look then return end
  self.renderedWindowLook = look
  if Core.db then Core:Dispatch(UpdateConfig("windowFrameStyle")) end
end

function Ellesmere:IsActive()
  if not self.skin then return false end
  if self.skin.IsEnabled == nil then return true end
  local ok, enabled = callSkin(self.skin.IsEnabled)
  return ok and not not enabled
end

-- Sunder's AceGUI windows are created once and only hidden, so a skinned frame never returns to AceGUI's pool.
function Ellesmere:SkinWindow(window, parts)
  local fonts = Core:GetModule("Fonts")
  if fonts.StyleTree then
    fonts:StyleTree(window.frame)
    if not window.frame.sunderFontHook and window.frame.HookScript then
      window.frame.sunderFontHook = true
      window.frame:HookScript("OnShow", function(frame) fonts:StyleTree(frame) end)
    end
  end
  if window.sizer_se then window.frame.windowResizeGrip=window.sizer_se end
  for _,part in ipairs(parts or {}) do
    if part.scrollFrame and part.scrollBar then
      Core.Components.WindowManager:BindWidgetScrollRail(part.scrollFrame,part.scrollBar,part.editBox)
    elseif part.scrollframe and part.scrollbar then
      Core.Components.WindowManager:BindWidgetScrollRail(part.scrollframe,part.scrollbar,part.content)
    end
  end
  if self.skin then
    skinWindow(self.skin, window, parts)
    if fonts.StyleTree then fonts:StyleTree(window.frame) end
  else
    Core.Components.WindowManager:PresentDialogBacking(window.frame)
    self.pendingWindows[#self.pendingWindows + 1] = {window = window, parts = parts}
  end
end

-- The cached accent, only while EllesmereUI still skins Sunder.
function Ellesmere:GetActiveAccent()
  return self:IsActive() and self.accent or nil
end

function Ellesmere:GetAccentColor()
  if not self:IsActive() then return nil end
  local ok, r, g, b = callSkin(self.skin.GetAccentColor)
  if not ok or type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then return nil end
  return r, g, b
end

function Ellesmere:GetFontPath()
  -- Typography does not depend on the optional Blizzard-skin child addon.
  local ui = _G.EllesmereUI
  if ui and type(ui.GetFontPath) == "function" then
    local ok, path = pcall(ui.GetFontPath)
    if ok and type(path) == "string" and path ~= "" then return path end
  end
  if not self:IsActive() or not self.skin.GetFont then return nil end
  local ok, path = pcall(self.skin.GetFont)
  return ok and type(path) == "string" and path ~= "" and path or nil
end

-- Re-reads the accent and font when EllesmereUI's looks change, then refreshes everything that uses them.
function Ellesmere:RefreshLooks()
  self:RefreshFrameLook()
  self.accent = nil
  local r, g, b = self:GetAccentColor()
  if r then self.accent = {r = r, g = g, b = b} end
  if not Core.db then return end
  Core:SelectDefaultFont()
  for _, key in ipairs(ACCENT_KEYS) do
    Core:Dispatch(UpdateConfig(key))
  end
  Core:Dispatch(UpdateConfig("emojiDisplay"))
end

local themedColors = {}

-- EllesmereUI's accent while a theme color is left at Sunder's default, otherwise the user's choice.
function Core:GetThemeColor(key)
  local color = self.db.profile[key]
  local accent = isAccentKey[key] and Ellesmere:GetActiveAccent()
  if accent and sameColor(color, self.defaults.profile[key]) then
    local themed = themedColors[key] or {}
    themedColors[key] = themed
    themed.r, themed.g, themed.b, themed.a = accent.r, accent.g, accent.b, color.a
    return themed
  end
  return color
end
