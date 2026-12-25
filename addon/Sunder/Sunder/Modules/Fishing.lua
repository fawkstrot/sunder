local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local F = Core:GetModule("Fishing")
local fishingIDs = {7620,7731,7732,18248,33095,51294,88868,110410,131474,131490,131476}
local interactCVars = {SoftTargetInteract="3", SoftTargetInteractArc="2", SoftTargetInteractRange="60"}
local function cfg() return Core.db.profile.fishing end
local function loaded(name)
  local fn = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  return fn and fn(name)
end
function F:Notify(text) Core:GetModule("Config"):Print(text) end
function F:FishingSpell()
  local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsSpellKnown
  for _, id in ipairs(fishingIDs) do if known and known(id) then return id end end
end
function F:IsFishing()
  local name, _, _, _, _, _, _, id = UnitChannelInfo("player")
  if not name then return false end
  for _, candidate in ipairs(fishingIDs) do if id == candidate then return true end end
  local localized = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(7620)
    or GetSpellInfo and GetSpellInfo(7620)
  return localized ~= nil and name == localized
end
function F:PoleEquipped()
  local item = GetInventoryItemID("player", 16)
  if not item then return false end
  local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not instant then return nil end
  local _, _, _, _, _, class, subclass = instant(item)
  if class == nil or subclass == nil then return nil end
  local pole = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole or 20
  return class == 2 and subclass == pole
end
function F:Unavailable()
  if loaded("BetterFishing") then return L("Disable Better Fishing in AddOns and reload before enabling Sunder Fishing.") end
  if not (RegisterStateDriver and SetOverrideBindingClick and SetOverrideBinding and ClearOverrideBindings
    and GetCVar and SetCVar and GetCVar("SoftTargetInteract") ~= nil
    and GetCVar("SoftTargetInteractArc") ~= nil and GetCVar("SoftTargetInteractRange") ~= nil) then
    return L("Fishing requires secure state drivers and soft interaction; this client is not supported.")
  end
  if not self:FishingSpell() then return L("Learn Fishing before enabling Fishing Mode.") end
end
function F:RestoreCVars()
  if InCombatLockdown() then return end
  for name, old in pairs(self.cvars or {}) do
    -- Do not overwrite a user's or another addon's later change.
    if GetCVar(name) == interactCVars[name] then SetCVar(name, old) end
  end
  self.cvars = nil
end
function F:ApplyCVars()
  self.cvars = self.cvars or {}
  for name, value in pairs(interactCVars) do
    if self.cvars[name] == nil then self.cvars[name] = GetCVar(name) end
    SetCVar(name, value)
  end
end
function F:EnsureButton()
  if self.owner then return end
  self.owner = CreateFrame("Frame", "SunderFishingFrame", UIParent, "SecureHandlerStateTemplate")
  -- Installed out of combat. The restricted handler clears this exact owner's
  -- overrides in combat; insecure PLAYER_REGEN_DISABLED code must never do so.
  self.owner:SetAttribute("_onstate-combat", [[
    if newstate == "combat" then self:ClearBindings() end
  ]])
  RegisterStateDriver(self.owner, "combat", "[combat] combat; peace")
  self.button = CreateFrame("Button", "SunderFishingButton", UIParent, "SecureActionButtonTemplate")
  self.button:RegisterForClicks("AnyDown", "AnyUp")
  self.button:SetAttribute("type", "spell")
  self.button:SetScript("PreClick", function()
    -- Recheck inventory and the pole even if the client delayed an event.
    if not InCombatLockdown() and self.applied and self.applied ~= "Interact" then
      self:UpdateLure()
      -- A second press during the application cast must not restart it.
      if cfg().autoLure and UnitCastingInfo and UnitCastingInfo("player") then
        self.button:SetAttribute("type", nil)
      end
    end
  end)
  self.button:SetScript("PostClick", function()
    if not InCombatLockdown() and self.button:GetAttribute("type") == nil then
      self.button:SetAttribute("type", self.armedLure and "macro" or "spell")
    end
  end)
end
local keyHelp = "Use a key such as SPACE, F8 or SHIFT-F. Enter, Escape and the primary mouse buttons are reserved."
local namedKeys = {SPACE=true,TAB=true,BACKSPACE=true,INSERT=true,DELETE=true,HOME=true,END=true,
  PAGEUP=true,PAGEDOWN=true,UP=true,DOWN=true,LEFT=true,RIGHT=true,MOUSEWHEELUP=true,MOUSEWHEELDOWN=true,
  NUMPADPLUS=true,NUMPADMINUS=true,NUMPADMULTIPLY=true,NUMPADDIVIDE=true,NUMPADDECIMAL=true}
local function fishingKey(key)
  key = tostring(key or ""):upper():gsub("%s+", "")
  if #key > 40 then return end
  -- Keep chat/escape and primary mouse input available. Native binding tokens,
  -- modifiers and punctuation keys are accepted; reject commands/macro text.
  local base, seen = key, {}
  for _ = 1, 3 do
    local modifier, rest = base:match("^(%a+)%-(.+)$")
    if not modifier then break end
    if seen[modifier] or (modifier ~= "ALT" and modifier ~= "CTRL" and modifier ~= "SHIFT") then return end
    seen[modifier], base = true, rest
  end
  local fkey = tonumber(base:match("^F([1-9]%d?)$"))
  local mouse = tonumber(base:match("^BUTTON([1-9]%d?)$"))
  if namedKeys[base] or (#base == 1 and base:match("[%w%p]"))
    or base:match("^NUMPAD%d$") or (fkey and fkey <= 24)
    or (mouse and mouse >= 3 and mouse <= 31) then return key end
end
function F:Refresh()
  if InCombatLockdown() then return end
  if self.owner then ClearOverrideBindings(self.owner) end
  self.applied = nil
  self:RestoreCVars()
  self.problem = self.wanted and self:Unavailable() or nil
  -- Saved profiles can supply keys without going through SetKey.
  local key = self.wanted and fishingKey(cfg().key)
  if self.wanted and not key then self.problem = L("Invalid fishing key.").." "..L(keyHelp) end
  if not key or self.problem or self.disabled then self:StopLure(); return end
  self:EnsureButton()
  self.button:SetAttribute("spell", self:FishingSpell())
  self.button:SetAttribute("useOnKeyDown", GetCVar("ActionButtonUseKeyDown") == "1")
  if self:IsFishing() then
    self:ApplyCVars()
    SetOverrideBinding(self.owner, true, key, "INTERACTTARGET")
    self.applied = "Interact"
  else
    SetOverrideBindingClick(self.owner, true, key, "SunderFishingButton", "LeftButton")
    self.applied = "Cast"
  end
  self:UpdateLure()
end
function F:SetMode(value)
  self.wanted = not not value
  self:Refresh()
end
function F:Status()
  local auto = L(cfg().autoPole and "Automatic pole detection on." or "Automatic pole detection off.").." "
  if InCombatLockdown() then return auto..L(self.wanted and "Fishing suspended in combat; requested mode: on." or "Fishing suspended in combat; requested mode: off.") end
  if self.problem then return auto..self.problem end
  if self.applied then return auto..L("Fishing Mode on: %s - %s.", cfg().key, L(self.applied))..self:LureStatus() end
  if cfg().autoPole then
    local pole = self:PoleEquipped()
    if pole == nil then return auto..L("Waiting for main-hand item information.") end
    if not pole then return auto..L("Fishing Mode off: equip a fishing pole in your main hand.") end
    return auto..L("Fishing Mode manually off; use /sunder fish on or re-equip your pole.")
  end
  return auto..L("Fishing Mode off.")
end
function F:SetKey(key)
  key = fishingKey(key)
  if not key then return false end
  cfg().key = key; self:Refresh(); return true
end
function F:EquipmentChanged()
  if not cfg().autoPole then
    self.pendingPole = nil
    if self.wanted then self:UpdateLure() end
    return
  end
  local pole = self:PoleEquipped()
  self.pendingPole = pole == nil
  if pole ~= nil then self:SetMode(pole) end
  if pole == nil then self:UpdateLure() end
end
function F:LootReady()
  -- LOOT_READY precedes the ordinary loot window. Only the native fishing-loot
  -- flag authorizes collection; never use a timer to guess the loot source.
  if not self.wanted or self.disabled or cfg().autoLoot == false or loaded("BetterFishing")
    or InCombatLockdown() or not (IsFishingLoot and GetNumLootItems and LootSlot)
    or not IsFishingLoot() then return end
  for slot = math.min(GetNumLootItems(), 50), 1, -1 do LootSlot(slot) end
end
function F:Command(input)
  input = (input or "toggle"):lower():match("^%s*(.-)%s*$")
  if input == "save pole" or input == "save weapons" then self:Notify(L("Choose your two equipment sets in /sunder fish options; saving individual gear has been replaced.")); return
  elseif input == "equipment" then self:OpenFishingEquipmentManager(); return
  elseif input == "macro" then self:WriteFishingMacro(true); return
  elseif input == "options" then Core:GetModule("Config"):OpenSettings("fishing"); return
  elseif input == "toggle" or input == "" then self:SetMode(not self.wanted)
  elseif input == "on" then self:SetMode(true)
  elseif input == "off" then self:SetMode(false)
  elseif input == "lure on" or input == "lure off" then
    cfg().autoLure = input == "lure on"
    self:UpdateLure()
    self:RefreshFishingOptions()
    self:Notify(cfg().autoLure and L("Auto-apply lures on.") or L("Auto-apply lures off."))
    return
  elseif input == "key" or input:match("^key%s+") then
    if not self:SetKey(input:match("^key%s+(.+)$")) then self:Notify(L(keyHelp)); return end
  elseif input == "auto on" or input == "auto off" then
    cfg().autoPole = input == "auto on"; self:EquipmentChanged()
  elseif input ~= "status" then
    self:Notify("/sunder fish [toggle|on|off|status|options|key SPACE|auto on|auto off|lure on|lure off|equipment|macro]"); return
  end
  if input ~= "status" then self:RefreshFishingOptions() end
  self:Notify(self:Status())
end
local function handleEvent(self, event, unit)
  if event == "BAG_UPDATE_DELAYED" or event == "WEAPON_ENCHANT_CHANGED" or event == "UNIT_INVENTORY_CHANGED" then
    if self.applied and (event ~= "UNIT_INVENTORY_CHANGED" or unit == "player") then self:UpdateLure() end
    return
  end
  if self.ScheduleFishingMacro and (event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD"
    or event == "PLAYER_REGEN_ENABLED" or event == "GET_ITEM_INFO_RECEIVED"
    or event == "EQUIPMENT_SETS_CHANGED" or event == "EQUIPMENT_SWAP_FINISHED") then self:ScheduleFishingMacro() end
  if event == "LOOT_READY" then self:LootReady()
  elseif event == "PLAYER_REGEN_DISABLED" then
    self.applied = nil -- Secure state driver releases bindings, not this event.
    self:StopLure()
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if unit == 16 then self:EquipmentChanged() end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if self.pendingPole then self:EquipmentChanged()
    elseif self.applied and (self.waitingLurePole or self:IsLureItem(unit)) then self:UpdateLure() end
  elseif event == "PLAYER_ENTERING_WORLD" then self:EquipmentChanged(); self:Refresh()
  elseif event:match("^UNIT_") then
    if unit == "player" then self:Refresh() end
  elseif event == "CVAR_UPDATE" then
    if unit and unit:lower() == "actionbuttonusekeydown" then self:Refresh() end
  else self:Refresh() end
end
local function shutdown(self, logout)
  self.disabled = true
  self.wanted, self.pendingPole = false, nil
  if InCombatLockdown() then
    self.applied = nil
    self:StopLure()
  else
    self:Refresh()
  end
  if self.events then
    self.events:UnregisterAllEvents()
    -- Keep one cleanup event if disabling during lockdown.
    if not logout and InCombatLockdown() then
      self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
      self.events:SetScript("OnEvent", function() self:Refresh(); self.events:UnregisterAllEvents() end)
    end
  end
end

function F:OnEvent(event, unit)
  -- AceDB may already have stripped profile defaults. Skip options refresh.
  if event == "PLAYER_LOGOUT" then return shutdown(self, true) end
  local action, wanted, pending, problem = self.applied, self.wanted, self.pendingPole, self.problem
  local lure, stock = self.lureText, self.lureStock
  handleEvent(self, event, unit)
  if event == "EQUIPMENT_SETS_CHANGED" or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED"
    or wanted ~= self.wanted or pending ~= self.pendingPole or problem ~= self.problem
    or (not action) ~= (not self.applied) then
    self:RefreshFishingOptions()
  elseif event == "SPELLS_CHANGED" or action ~= self.applied or lure ~= self.lureText or stock ~= self.lureStock then
    self:RefreshFishingOptions(true)
  end
end
function F:OnEnable()
  self.disabled = nil; self.wanted = false
  self.events = self.events or CreateFrame("Frame")
  self.events:RegisterEvent("BAG_UPDATE_DELAYED")
  self.events:RegisterEvent("UNIT_INVENTORY_CHANGED")
  if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("WEAPON_ENCHANT_CHANGED") then
    self.events:RegisterEvent("WEAPON_ENCHANT_CHANGED")
  end
  for _, event in ipairs({"PLAYER_ENTERING_WORLD","PLAYER_EQUIPMENT_CHANGED","GET_ITEM_INFO_RECEIVED",
    "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE","SPELLS_CHANGED","CVAR_UPDATE","ADDON_LOADED","PLAYER_LOGOUT","LOOT_READY","EQUIPMENT_SETS_CHANGED","EQUIPMENT_SWAP_FINISHED"}) do self.events:RegisterEvent(event) end
  self.events:SetScript("OnEvent", function(_, ...) self:OnEvent(...) end)
  if not self.profileCallbacks then
    self.profileCallbacks = true
    for _, event in ipairs({"OnProfileChanged","OnProfileCopied","OnProfileReset"}) do
      Core.db.RegisterCallback(self, event, function() self:SetMode(false); self:EquipmentChanged() end)
    end
  end
  self:EquipmentChanged()
end
function F:OnDisable()
  shutdown(self, false)
end
local function keyStatus()
  local key = fishingKey(cfg().key)
  if not key then return L("Invalid fishing key.").." "..L(keyHelp) end
  if InCombatLockdown() then return L("Fishing pauses in combat. %s keeps its usual action.", key) end
  local problem = F.problem or F:Unavailable()
  if problem then
    local state = F.wanted and L("Fishing requested. %s is inactive.", key)
      or L("Fishing is off. %s keeps its usual action.", key)
    return problem.." "..state
  end
  if F.applied == "Interact" then return L("Press %s at the splash to reel in.", key) end
  if F.applied == "Apply lure" then return L("Press %s to apply a lure, then press again to cast.", key) end
  if F.applied == "Cast" then return L("Press %s to cast.", key) end
  if F.wanted then return L("Fishing requested. %s is inactive.", key) end
  if cfg().autoPole then
    local pole = F:PoleEquipped()
    if pole == nil then return L("Waiting for main-hand item information.") end
    if not pole then return L("Equip a fishing pole to use %s for fishing.", key) end
  end
  return L("Fishing is off. %s keeps its usual action.", key)
end
local function luresHidden() return not cfg().autoLure end
local function gearDisabled()
  return InCombatLockdown() or not F:EquipmentSetsAvailable()
end
local function equipmentSet(role, label, order)
  return {
    type="select", name=label, order=order, width="full", disabled=gearDisabled,
    values=function() return F:FishingSetChoices(role) end,
    get=function() return F:GetFishingSet(role) end,
    set=function(_,value) F:SetFishingSet(role,value) end,
  }
end
Core:RegisterFeature("fishing", {name="Fishing", order=40,
  resetPrompt="Turn off Fishing Mode and reset the fishing key, automatic switching, loot and lures? Your equipment sets will be kept.",
  resetOptions=function()
    local settings = cfg()
    for key,value in pairs(Core.defaults.profile.fishing) do settings[key]=value end
    F:SetMode(false)
  end,
  buildOptions=function()
  local args={
  casting={type="header",order=0,name="Casting and retrieval"},
  mode={type="toggle",name="Fishing mode",order=1,desc="Request fishing for this session. Your usual key returns in combat or when fishing is off.",
    get=function() return not not F.wanted end,set=function(_,v) F:SetMode(v); F:Notify(F:Status()) end},
  status={type="description",order=0.5,arg="liveDescription",name=keyStatus},
  intro={type="description",order=3.5,name="Press once to cast and again at the splash. Your saved key bindings stay the same."},
  key={type="input",name="Fishing key",order=3,desc=keyHelp,get=function() return cfg().key end,
    validate=function(_,v) return fishingKey(v) and true or keyHelp end,
    set=function(_,v) if not F:SetKey(v) then F:Notify(L(keyHelp)) end end},
  autoPole={type="toggle",name="Follow equipped fishing pole",order=4,
    desc="Turn Fishing Mode on when you equip a pole and off when you remove it. Also checks your main hand at login.",
    get=function() return cfg().autoPole end,set=function(_,v) cfg().autoPole=v; F:EquipmentChanged() end},
  autoLoot={type="toggle",name="Auto-loot fishing catches",desc="Collect fishing loot before the loot window opens while Fishing Mode is on. Other loot and global auto-loot settings are unchanged. Full bags and required confirmations still follow native rules.",order=4.5,get=function() return cfg().autoLoot ~= false end,set=function(_,v) cfg().autoLoot=v end},
  lures={type="header",order=5.05,name="Lures"},
  autoLure={type="toggle",order=5.1,name="Auto-apply lures",desc="Spend one lure on the next fishing keypress when your pole has no temporary enchant. Press again to cast.",get=function() return cfg().autoLure end,set=function(_,v) cfg().autoLure=v; F:UpdateLure() end},
  lureStatus={type="description",order=5.15,arg="liveDescription",name=function() return F:LureStatus() end,
    hidden=function() return luresHidden() or not F.applied end},
  lureChoice={type="select",order=5.2,name="Lure preference",hidden=luresHidden,width="full",desc="Best picks the highest usable bonus. A specific choice never spends other lures.",values=function() return F:LureChoices() end,get=function() return cfg().lureChoice end,set=function(_,v) cfg().lureChoice=v; F:UpdateLure() end},
  lureDetail={type="description",order=5.25,name=function() return F:LureChoiceDetail() or "" end,
    hidden=function() return luresHidden() or not F:LureChoiceDetail() end},
  lureDisplay={type="toggle",order=5.3,hidden=luresHidden,name="Show lure timer",desc="Show the next lure or remaining time below screen center during Fishing Mode.",get=function() return cfg().lureDisplay end,set=function(_,v) cfg().lureDisplay=v; F:UpdateLure() end},
  lureAlerts={type="toggle",order=5.4,hidden=luresHidden,name="Low lure warning",desc="Warn in chat at three or fewer remaining and when empty.",get=function() return cfg().lureAlerts end,set=function(_,v) cfg().lureAlerts=v; F:UpdateLure() end},
  gear={type="header",order=6,name="Equipment sets"},
  gearHelp={type="description",order=6.1,name="Save one set with your fishing pole and another with your usual weapons. Include the main hand in both. Ignore other slots for a weapons-only swap.",
    hidden=function() return not F:EquipmentSetsAvailable() end},
  equipment={type="execute",name="Open Equipment Manager",order=6.5,arg="openWindow",func=function() return F:OpenFishingEquipmentManager() end,disabled=gearDisabled},
  gearStatus={type="description",order=7,arg="liveDescription",name=function() return F:FishingGearStatus() end},
  fishingSet=equipmentSet("fishingSet","Fishing equipment set",8),
  normalSet=equipmentSet("normalSet","Normal equipment set",9),
  macroHelp={type="description",order=9.5,name="Choosing both sets lets Sunder create or overwrite Sunder Fish. Drag it from /macro to your action bar and use a separate key to swap gear.",
    hidden=function() return not F:EquipmentSetsAvailable() end},
  macro={type="execute",name="Create or update Sunder Fish",order=10,func=function() F:WriteFishingMacro(true) end,disabled=gearDisabled},
  }
  Core:AddDisclosure(args,"gearSetup",5.9,"Set up gear and macro","Hide gear and macro setup",
    {"gear","gearHelp","equipment","gearStatus","fishingSet","normalSet","macroHelp","macro"})
  return {type="group",args=args}
end})
