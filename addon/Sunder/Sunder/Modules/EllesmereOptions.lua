local Core = unpack(select(2, ...))
local Ellesmere = Core:GetModule("Ellesmere")
local MODULE, PAGE = "settings", "Quick access"
local ACTION = "Open Sunder settings"

local function moduleKey(api)
  if api and api == Ellesmere.shortcutAPI and type(api.GetPluginModuleKey) == "function" then
    local ok, value = pcall(api.GetPluginModuleKey, "Sunder", MODULE)
    if ok and type(value) == "string" then return value end
  end
end

-- Search, cache restores and page construction must never open another window.
-- In particular, a delayed mover link must not dismiss a different page.
local function handoff(api, key)
  if not key or api ~= _G.EllesmereUI or api ~= Ellesmere.shortcutAPI or Ellesmere.editDisabled then return end
  local ok, active = pcall(function()
    return api:IsShown() and api:GetActiveModule() == key and api:GetActivePage() == PAGE
  end)
  return ok and active and pcall(api.Hide, api)
end

-- A player can also use the command printed next to the button.
function Ellesmere:DismissShortcut()
  if self.shortcut and self.shortcut:IsVisible() then
    local api = self.shortcutAPI
    return handoff(api, moduleKey(api))
  end
end

-- Ellesmere calls preSelectFn only for an explicit Element Options request.
-- Let its save/discard dialog and page refresh finish before opening Sunder.
function Ellesmere:EditOptions(key, section, frame)
  local api = _G.EllesmereUI
  local module = moduleKey(api)
  if not module then return end
  return {module=module, page=PAGE, preSelectFn=function()
    local entry = self.editElements and self.editElements[key]
    if not entry or entry.frame ~= frame then return end
    local owner = entry.getOwner and entry.getOwner()
    C_Timer.After(0, function()
      if not self.editElements or self.editElements[key] ~= entry or entry.element.isHidden() then return end
      if entry.getOwner and owner ~= entry.getOwner() then return end
      if not handoff(api, module) then return end
      local config = Core:GetModule("Config")
      if section == "windows" and config.InspectWindow then
        config:InspectWindow(key == "Sunder_Chat" and "main" or frame:GetName())
      else
        config:OpenSettings(section)
      end
    end)
  end}
end

local function buildPage(_, parent, y)
  local api = Ellesmere.shortcutAPI
  if not api or api ~= _G.EllesmereUI then return 0 end
  if api.IsSearchPrebuild and api.IsSearchPrebuild() then
    api.Widgets:Button(parent, ACTION, y, function() end)
    return 72
  end

  -- A forced rebuild can replace the parent. Keep just one button and emblem.
  local slot = Ellesmere.shortcut
  if not slot then
    slot = CreateFrame("Frame", nil, parent)
    Ellesmere.shortcut = slot
    slot:SetHeight(48)
    local emblem = slot:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture("Interface\\AddOns\\Sunder\\Media\\Brand\\SunderSettings")
    emblem:SetSize(32,32)
    emblem:SetPoint("LEFT")
    slot.button = Core.Components.CreateOptionAction(slot)
    slot.button:SetPoint("LEFT", emblem, "RIGHT", 12, 0)
    slot.button:Bind(ACTION, nil, function()
      if Ellesmere:DismissShortcut() then Core:GetModule("Config"):OpenSettings("home") end
    end, 184, "primary")
    slot.button:SetDisabled(false)
    slot.button:Show()
    slot.hint = slot:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    slot.hint:SetPoint("LEFT", slot.button, "RIGHT", 16, 0)
    slot.hint:SetPoint("RIGHT", slot, "RIGHT", 0, 0)
    slot.hint:SetJustifyH("LEFT")
    slot.hint:SetTextColor(.77, .77, .77)
  else
    slot:ClearAllPoints()
    slot:SetParent(parent)
  end
  slot:SetPoint("TOPLEFT", parent, "TOPLEFT", 45, y-12)
  slot:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -45, y-12)
  slot.button:SetFrameLevel(slot:GetFrameLevel()+2)
  Core:GetModule("Fonts"):ApplyLabel(slot.hint, 14)
  slot.hint:SetText("Use |cffffdfac/sunder|r for direct access.")
  slot:Show()
  return 72
end

function Ellesmere:RegisterOptions()
  local api = _G.EllesmereUI
  if not api or api == self.shortcutAPI or type(api.RegisterPlugin) ~= "function" then return end
  local ok, registered = pcall(api.RegisterPlugin, "Sunder", {
    label="Sunder",
    modules={{key=MODULE, title="Settings", pages={PAGE}, buildPage=buildPage}},
  })
  if ok and registered then self.shortcutAPI = api end
end

function Ellesmere:OnEnable()
  self:RegisterOptions()
end
