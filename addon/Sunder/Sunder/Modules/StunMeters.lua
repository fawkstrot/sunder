local Core, Constants = unpack(select(2, ...))
local L = Core.Translate or string.format
local Meters = Core:GetModule("StunMeters")

local units = {"target", "focus"}
local unitOrder = {target = 1, focus = 2, nameplate = 3}
local maxScannedAuras = 128
local profileEvents = {"OnProfileChanged", "OnProfileCopied", "OnProfileReset"}
local previewLength = 12
local previewTimeline = {
  {spellID = 1833, category = "stun", name = "Cheap Shot", icon = 132092, unit = "target", source = "player", start = 0, duration = 4},
  {spellID = 408, category = "stun", name = "Kidney Shot", icon = 132298, unit = "target", source = "player", start = 2, duration = 3},
  {spellID = 122, category = "root", name = "Frost Nova", icon = 135848, unit = "target", source = "other", start = 1, duration = 5},
  {spellID = 6770, category = "incapacitate", name = "Sap", icon = 132310, unit = "focus", source = "player", start = 0, duration = 8},
  {spellID = 1776, category = "incapacitate", name = "Gouge", icon = 132155, unit = "target", source = "player", start = 7, duration = 3},
  {spellID = 2094, category = "disorient", name = "Blind", icon = 136175, unit = "target", source = "player", start = 9, duration = 3},
  {spellID = 853, category = "stun", name = "Hammer of Justice", icon = 135963, unit = "nameplate", source = "other", start = 1, duration = 5},
  {spellID = 1833, category = "stun", name = "Cheap Shot", icon = 132092, unit = "nameplate", source = "player", start = 3, duration = 4},
}

local function publicValue(value)
  return not issecretvalue or not issecretvalue(value)
end

local function publicTable(value)
  return publicValue(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function number(value)
  if publicValue(value) and type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

local function stringValue(value)
  if publicValue(value) and type(value) == "string" and value ~= "" then return value end
end

local function isTrue(value)
  return publicValue(value) and value == true
end

local function query(read, ...)
  if read then
    local ok, result = pcall(read, ...)
    if ok then return result end
  end
end

local function canTrack(unit, settings)
  if settings.enemiesOnly then return isTrue(query(UnitCanAttack, "player", unit)) end
  return isTrue(query(UnitExists, unit))
end

local function isAllowed(settings, spellID, category, entry)
  local categories, spells = settings.categories, settings.spells
  return (not categories or categories[category] ~= false) and
    (not spells or (spells[tostring(spellID)] ~= false and (not entry or spells[tostring(entry.id)] ~= false)))
end

local function sourceOf(aura)
  local own = aura.isFromPlayerOrPlayerPet
  if publicValue(own) and type(own) == "boolean" then return own and "player" or "other" end
  local source = stringValue(aura.sourceUnit)
  if source then
    if source == "player" or source == "pet" or source == "vehicle" then return "player" end
    local mine = query(UnitIsUnit, source, "player")
    local pet = query(UnitIsUnit, source, "pet")
    local vehicle = query(UnitIsUnit, source, "vehicle")
    if isTrue(mine) or isTrue(pet) or isTrue(vehicle) then return "player" end
    if publicValue(mine) and mine == false and publicValue(pet) and pet == false and
      publicValue(vehicle) and vehicle == false then return "other" end
  end
  return "unknown"
end

local function readRow(aura, unit, unitName, settings, now)
  if not publicTable(aura) then return end
  local spellID = number(aura.spellId)
  if not spellID then return end
  local entry = Core.StunMetersSpells[spellID]
  if not entry and not isTrue(query(C_Spell and C_Spell.IsSpellCrowdControl, spellID)) then return end
  local category = entry and entry.category or "crowdControl"
  if not isAllowed(settings, spellID, category, entry) then return end
  local source = sourceOf(aura)
  if settings.onlyMine and source ~= "player" then return end
  local duration, expirationTime = number(aura.duration), number(aura.expirationTime)
  if not duration or duration <= 0 or not expirationTime or expirationTime <= now then return end
  local name = stringValue(aura.name) or (entry and L(entry.name))
  if not name then return end
  return {
    unit = unit, unitName = unitName, spellID = spellID, category = category, source = source,
    name = name, icon = number(aura.icon) or stringValue(aura.icon),
    duration = duration, expirationTime = expirationTime,
  }
end

function Meters:GetSettings()
  return Core.db and Core.db.profile and Core.db.profile.stunMeters
end

function Meters:HasNativeAPI()
  return type(AuraContainerInbound) == "table" and type(AuraContainerSortMethod) == "table" and
    C_AuraContainerUtil and type(C_AuraContainerUtil.ProcessCustomAuraButtonDurationBarOptions) == "function" and
    AuraUtil and AuraUtil.AuraFilters and AuraUtil.AuraFilters.CrowdControl and
    Core.StunMetersView and not Core.StunMetersView.NativeUnavailable
end

function Meters:HasReadableAPI()
  return C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and UnitExists and UnitGUID
end

function Meters:GetStatus()
  if self:IsPreviewing() then return "Showing a sample encounter." end
  if self:IsPositioning() then return "Moving the Stun Meters anchor." end
  local settings = self:GetSettings()
  if not settings or not settings.enabled then return "Live tracking is off." end
  local view = Core.StunMetersView
  if view and view.NativeError then
    if view.NativeUnavailable then
      if self:HasReadableAPI() then
        return "Native aura display failed to start. Readable auras can still appear where the client allows access."
      end
      return "The client could not start its native aura display."
    end
    return "The native aura display could not start. Stun Meters will retry when restrictions lift."
  end
  if self:HasNativeAPI() then return "Tracking the client's crowd-control auras." end
  if self:HasReadableAPI() then return "Tracking crowd-control auras with readable timing." end
  return "This client does not provide a supported aura display API."
end

function Meters:IsPreviewing()
  return self.previewStart ~= nil
end

function Meters:IsPositioning()
  return self.positioning == true
end

function Meters:CanPosition(settings)
  settings = settings or self:GetSettings()
  return settings ~= nil and Core.Components.WindowManager:CanMove(settings)
    and not (InCombatLockdown and InCombatLockdown())
end

function Meters:StopTimers()
  if self.expiryTimer then self.expiryTimer:Cancel() end
  self.expiryTimer, self.expiryDeadline = nil, nil
  if self.previewTimer then self.previewTimer:Cancel(); self.previewTimer = nil end
end

function Meters:ScheduleExpiry(deadline)
  if deadline == self.expiryDeadline then return end
  if self.expiryTimer then self.expiryTimer:Cancel(); self.expiryTimer = nil end
  self.expiryDeadline = deadline
  if deadline then
    self.expiryTimer = C_Timer.NewTimer(math.max(0.01, deadline - GetTime()), function()
      self.expiryTimer, self.expiryDeadline = nil, nil
      self:Render()
    end)
  end
end

function Meters:UpdateReadableUnit(unit, settings)
  local guid = canTrack(unit, settings) and stringValue(query(UnitGUID, unit))
  local rows = {}
  self.unitState[unit] = guid and {guid = guid, rows = rows} or nil
  if not guid then return end
  local unitName = stringValue(query(UnitName, unit))
  local now = GetTime()
  local filter = settings.onlyMine and "HARMFUL|PLAYER" or "HARMFUL"
  for index = 1, maxScannedAuras do
    local aura = query(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
    if publicValue(aura) and aura == nil then break end
    local row = readRow(aura, unit, unitName, settings, now)
    if row then
      row.key = unit .. ":" .. (number(aura.auraInstanceID) or index)
      rows[#rows + 1] = row
    end
  end
end

function Meters:CollectRows()
  local rows, nextExpiry = {}, nil
  local now = GetTime()
  local target = self.unitState.target
  for _, unit in ipairs(units) do
    local state = self.unitState[unit]
    if state and (unit == "target" or not target or state.guid ~= target.guid) then
      for _, row in ipairs(state.rows) do
        local expires = row.expirationTime
        if expires > now then
          rows[#rows + 1] = row
          if not nextExpiry or expires < nextExpiry then nextExpiry = expires end
        end
      end
    end
  end
  self:ScheduleExpiry(nextExpiry)
  return rows
end

local function sortRows(rows, order)
  table.sort(rows, function(left, right)
    if left.unit ~= right.unit then return unitOrder[left.unit] < unitOrder[right.unit] end
    if order == "newest" then
      local leftStart = left.expirationTime - left.duration
      local rightStart = right.expirationTime - right.duration
      if leftStart ~= rightStart then return leftStart > rightStart end
    elseif order == "ability" and left.name ~= right.name then
      return left.name < right.name
    end
    if left.expirationTime ~= right.expirationTime then return left.expirationTime < right.expirationTime end
    return left.key < right.key
  end)
end

function Meters:BuildNativeSpecs(settings)
  local specs = {}
  local filter = "HARMFUL|CROWD_CONTROL" .. (settings.onlyMine and "|PLAYER" or "")
  local targetGUID = stringValue(query(UnitGUID, "target"))
  local focusGUID = settings.trackFocus and stringValue(query(UnitGUID, "focus"))
  local same = settings.trackFocus and (targetGUID and targetGUID == focusGUID
    or isTrue(query(UnitIsUnit, "target", "focus")))
  for _, unit in ipairs(units) do
    if (unit == "target" or (settings.trackFocus and not same)) and canTrack(unit, settings) then
      specs[unit] = {
        unit = unit, unitName = stringValue(query(UnitName, unit)), filter = filter,
        reject = self.nativeExclusions, serial = self.nativeUnits[unit],
      }
    end
  end
  return specs
end

function Meters:CollectPreviewRows(settings, now)
  local epoch = self.previewStart
  if now - epoch >= previewLength then
    epoch = epoch + math.floor((now - epoch) / previewLength) * previewLength
    self.previewStart = epoch
  end
  local deadline = epoch + previewLength
  local rows = {}
  local showPlates = settings.nameplateMode == "other" or settings.nameplateMode == "all"
  for _, sample in ipairs(previewTimeline) do
    local start = epoch + sample.start
    local expires = start + sample.duration
    local showUnit = sample.unit == "target" or sample.unit == "focus" and settings.trackFocus
      or sample.unit == "nameplate" and showPlates
    if showUnit and (not settings.onlyMine or sample.source == "player")
      and isAllowed(settings, sample.spellID, sample.category, Core.StunMetersSpells[sample.spellID]) then
      if start > now then
        deadline = math.min(deadline, start)
      elseif expires > now then
        deadline = math.min(deadline, expires)
        local spell = C_Spell and query(C_Spell.GetSpellInfo, sample.spellID)
        local name = publicTable(spell) and stringValue(spell.name) or L(sample.name)
        local icon = publicTable(spell) and number(spell.iconID) or sample.icon
        rows[#rows + 1] = {
          key = "preview:" .. sample.unit .. ":" .. sample.spellID, spellID = sample.spellID, name = name, icon = icon,
          unit = sample.unit, unitName = L(sample.unit == "target" and "Training target" or "Training focus"),
          source = sample.source, category = sample.category, duration = sample.duration, expirationTime = expires,
        }
      end
    end
  end
  if self.previewTimer then self.previewTimer:Cancel() end
  self.previewTimer = C_Timer.NewTimer(math.max(0.01, deadline - now), function()
    self.previewTimer = nil
    if self:IsPreviewing() then self:Render() end
  end)
  return rows
end

function Meters:Render()
  local view, settings = Core.StunMetersView, self:GetSettings()
  if not view then return end
  if not settings then view:Hide(); return end
  local liveRows, nativeSpecs
  if settings.enabled then
    if self.backend == "native" then
      nativeSpecs = self:BuildNativeSpecs(settings)
    elseif self.backend == "readable" then
      liveRows = self:CollectRows()
    end
  end
  if self:IsPreviewing() then
    local rows = self:CollectPreviewRows(settings, GetTime())
    sortRows(rows, settings.sort)
    view:Render(rows, settings, "preview")
  elseif self:IsPositioning() then
    view:Render({}, settings, "move")
  elseif settings.enabled then
    liveRows = liveRows or {}
    sortRows(liveRows, settings.sort)
    view:Render(liveRows, settings, "live", nativeSpecs)
    if self.backend == "native" and view.NativeUnavailable then self:RefreshSettings() end
  else
    view:Hide()
  end
end

function Meters:SetPreview(enabled)
  if enabled and InCombatLockdown and InCombatLockdown() then return false end
  self.previewStart = enabled and GetTime() or nil
  if enabled then self.positioning = false end
  self:RefreshSettings()
  return true
end

function Meters:TogglePreview()
  return self:SetPreview(not self:IsPreviewing())
end

function Meters:SetPositioning(enabled)
  if enabled and not self:CanPosition() then return false end
  self.positioning = enabled == true
  if enabled then self.previewStart = nil end
  self:RefreshSettings()
  return true
end

function Meters:TogglePositioning()
  return self:SetPositioning(not self:IsPositioning())
end

function Meters:RefreshSettings()
  local settings = self:GetSettings()
  if self.positioning and not self:CanPosition(settings) then self.positioning = false end
  if not self.active then return end
  self.events:UnregisterAllEvents()
  self:StopTimers()
  self.unitState = {}
  self.nativeExclusions = {}
  self.backend = nil
  if settings and settings.enabled then
    if self:HasNativeAPI() then
      self.backend = "native"
      for spellID, entry in pairs(Core.StunMetersSpells) do
        if not isAllowed(settings, spellID, entry.category, entry) then self.nativeExclusions[spellID] = true end
      end
    elseif self:HasReadableAPI() then
      self.backend = "readable"
      if settings.trackFocus then
        self.events:RegisterUnitEvent("UNIT_AURA", "target", "focus")
      else
        self.events:RegisterUnitEvent("UNIT_AURA", "target")
      end
      self:UpdateReadableUnit("target", settings)
      if settings.trackFocus then self:UpdateReadableUnit("focus", settings) end
    end
    self.events:RegisterEvent("PLAYER_TARGET_CHANGED")
    self.events:RegisterEvent("PLAYER_ENTERING_WORLD")
    self.events:RegisterEvent("UNIT_FACTION")
    if settings.trackFocus then self.events:RegisterEvent("PLAYER_FOCUS_CHANGED") end
  end
  if (settings and settings.enabled) or self:IsPreviewing() or self:IsPositioning() then
    self.events:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.events:RegisterEvent("PLAYER_REGEN_ENABLED")
  end
  local plates = Core.StunMetersPlateView
  if plates then plates:Refresh(settings, self.backend == "native", self.nativeExclusions) end
  self:Render()
end

function Meters:OnEvent(event, unit)
  local settings = self:GetSettings()
  if event == "PLAYER_REGEN_DISABLED" then
    self.previewStart, self.positioning = nil, nil
    self:RefreshSettings()
  elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then
    self.nativeUnits.target = self.nativeUnits.target + 1
    self.nativeUnits.focus = self.nativeUnits.focus + 1
    self:RefreshSettings()
  elseif settings and settings.enabled then
    if event == "PLAYER_TARGET_CHANGED" then unit = "target" end
    if event == "PLAYER_FOCUS_CHANGED" then unit = "focus" end
    if event == "UNIT_FACTION" and publicValue(unit) and unit == "player" then
      self.nativeUnits.target = self.nativeUnits.target + 1
      self.nativeUnits.focus = self.nativeUnits.focus + 1
      self:RefreshSettings()
      return
    end
    if publicValue(unit) and (unit == "target" or (unit == "focus" and settings.trackFocus)) then
      if self.backend == "readable" then self:UpdateReadableUnit(unit, settings) end
      if event ~= "UNIT_AURA" then self.nativeUnits[unit] = self.nativeUnits[unit] + 1 end
      self:Render()
    end
  end
end

function Meters:OnEnable()
  if not self.events then
    self.events = CreateFrame("Frame")
    self.events:SetScript("OnEvent", function(_, event, ...) self:OnEvent(event, ...) end)
  end
  self.active = true
  self.nativeUnits = {target = 0, focus = 0}
  for _, event in ipairs(profileEvents) do Core.db.RegisterCallback(self, event, "OnProfileUpdate") end
  if Core.Subscribe and Constants and Constants.EVENTS then
    self.unsubscribe = Core:Subscribe(Constants.EVENTS.REFRESH_CONFIG, function() self:RefreshSettings() end)
  end
  self:RefreshSettings()
end

function Meters:OnProfileUpdate()
  self.previewStart, self.positioning = nil, nil
  self:RefreshSettings()
end

function Meters:OnDisable()
  self.active = nil
  self.events:UnregisterAllEvents()
  self:StopTimers()
  for _, event in ipairs(profileEvents) do Core.db.UnregisterCallback(self, event) end
  if self.unsubscribe then self.unsubscribe(); self.unsubscribe = nil end
  self.previewStart, self.positioning, self.unitState, self.backend = nil, nil, nil, nil
  if Core.StunMetersPlateView then Core.StunMetersPlateView:Disable() end
  if Core.StunMetersView then Core.StunMetersView:Hide() end
end
