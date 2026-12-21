local Core = unpack(select(2, ...))
local Plates = {entries = {}, byPlate = {}, pool = {}, allocated = 0, epoch = 0, serial = 0}
Core.StunMetersPlateView = Plates

local MAX_OVERLAYS, MAX_VISIBLE = 24, 64
local UPDATE_DELAY = .025
local CROWD_CONTROL = "HARMFUL|CROWD_CONTROL"

local function isPublic(value)
  return not issecretvalue or not issecretvalue(value)
end

local function query(method, ...)
  if method then
    local ok, value = pcall(method, ...)
    if ok and isPublic(value) then return value end
  end
end

local function slotOf(unit)
  if isPublic(unit) and type(unit) == "string" then
    return tonumber(unit:match("^nameplate(%d+)$"))
  end
end

local function isUsable(plate)
  if not (isPublic(plate) and plate) then return false end
  return query(function() return not plate.IsForbidden or not plate:IsForbidden() end) == true
end

local function plateFor(unit)
  local plate = query(C_NamePlate.GetNamePlateForUnit, unit, false)
  if isUsable(plate) then return plate end
end

local function attackable(unit)
  return query(UnitCanAttack, "player", unit) == true
end

local function bounded(value, fallback, low, high)
  if type(value) ~= "number" or value ~= value then value = fallback end
  return math.floor(math.max(low, math.min(high, value)) + .5)
end

function Plates:IsSupported()
  local view = Core.StunMetersView
  return not not (C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlates
    and UnitCanAttack and C_Timer and C_Timer.NewTimer and view and view.CreateNativeColumn and view.LayoutPlateColumn
    and view.HideNativeColumn)
end

function Plates:Release(entry, discard)
  local lane = entry.lane
  if not lane then return end
  entry.lane = nil
  -- Hide the owned ancestor before a token can paint on a recycled unit.
  local hidden = pcall(lane.holder.Hide, lane.holder)
  local stopped = pcall(Core.StunMetersView.HideNativeColumn, Core.StunMetersView, lane.column)
  local parked = pcall(function()
    lane.holder:ClearAllPoints()
    lane.holder:SetParent(UIParent)
  end)
  if hidden and stopped and parked and lane.column and not discard then self.pool[#self.pool + 1] = lane end
end

function Plates:Forget(unit)
  local entry = self.entries[unit]
  if not entry then return end
  self:Release(entry)
  self.byPlate[entry.plate], self.entries[unit] = nil, nil
  self.visible = self.visible - 1
end

function Plates:Clear()
  if self.timer then self.timer:Cancel(); self.timer = nil end
  for _, entry in pairs(self.entries) do self:Release(entry) end
  self.entries, self.byPlate, self.visible = {}, {}, 0
end

function Plates:Disable()
  if self.eventFrame then self.eventFrame:UnregisterAllEvents() end
  self.active, self.inWorld = false, false
  self:Clear()
end

function Plates:Remember(unit, plate)
  local slot = slotOf(unit)
  if not slot or not isUsable(plate) then return end
  local old = self.entries[unit]
  if old and old.plate == plate then return end
  if old then self:Forget(unit) end
  local reused = self.byPlate[plate]
  if reused then self:Forget(reused) end
  if self.visible >= MAX_VISIBLE then return end
  local enemy = attackable(unit)
  self.entries[unit] = {plate = plate, unit = unit, slot = slot, enemy = enemy}
  self.byPlate[plate] = unit
  self.visible = self.visible + 1
end

function Plates:Seed()
  local visible = query(C_NamePlate.GetNamePlates)
  if type(visible) ~= "table" or (canaccesstable and not canaccesstable(visible)) then return end
  for _, plate in pairs(visible) do
    if isUsable(plate) then
      local unit = query(function() return plate:GetUnit() end)
      if slotOf(unit) and plateFor(unit) == plate then self:Remember(unit, plate) end
    end
  end
end

function Plates:IsSelected(entry, target, focus)
  if self.mode ~= "other" then return false end
  if entry.plate == target or entry.plate == focus then return true end
  if not target and query(UnitIsUnit, entry.unit, "target") == true then return true end
  return not focus and self.trackFocus and query(UnitIsUnit, entry.unit, "focus") == true
end

function Plates:Selection()
  if self.mode ~= "other" then return end
  return plateFor("target"), self.trackFocus and plateFor("focus") or nil
end

function Plates:Queue()
  if self.timer or not self.active or not self.inWorld then return end
  self.timer = C_Timer.NewTimer(UPDATE_DELAY, function()
    self.timer = nil
    if self.active and self.inWorld then self:Sweep() end
  end)
end

function Plates:Acquire()
  local lane = table.remove(self.pool)
  if lane then return lane end
  if self.allocated >= MAX_OVERLAYS then return end
  self.allocated = self.allocated + 1
  local holder = CreateFrame("Frame", nil, UIParent)
  holder:Hide()
  holder:EnableMouse(false)
  if holder.SetMouseClickEnabled then holder:SetMouseClickEnabled(false) end
  if holder.SetMouseMotionEnabled then holder:SetMouseMotionEnabled(false) end
  holder:EnableMouseWheel(false)
  return {holder = holder}
end

function Plates:Draw(entry)
  local view = Core.StunMetersView
  if not entry.lane then
    entry.lane = self:Acquire()
    if not entry.lane then return end
    self.serial = self.serial + 1
    entry.serial = self.serial
  end
  local lane = entry.lane
  lane.holder:SetParent(entry.plate)
  lane.holder:ClearAllPoints()
  lane.holder:SetPoint("TOP", entry.plate, "BOTTOM", 0, -self.gap)
  lane.holder:SetSize(self.width, 1)
  if not lane.column then lane.column = view:CreateNativeColumn(lane.holder) end
  lane.holder:Show()
  local spec = {unit = entry.unit, filter = self.filter, reject = self.exclusions, serial = entry.serial}
  view:LayoutPlateColumn(lane.column, lane.holder, spec, self.style, self.width, self.height, 2, self.limit)
  entry.drawn = self.epoch
end

function Plates:Sweep()
  local target, focus = self:Selection()
  local candidate
  for _, entry in pairs(self.entries) do
    local eligible = entry.enemy and isUsable(entry.plate) and not self:IsSelected(entry, target, focus)
    if not eligible then
      self:Release(entry)
    elseif entry.drawn ~= self.epoch or not entry.lane then
      if entry.failed ~= self.epoch and (not candidate or entry.slot < candidate.slot) then candidate = entry end
    end
  end
  if candidate and not candidate.lane and #self.pool == 0 and self.allocated >= MAX_OVERLAYS then
    candidate = nil
    -- Existing lanes can still receive appearance changes at the holder limit.
    for _, entry in pairs(self.entries) do
      if entry.lane and entry.drawn ~= self.epoch and entry.failed ~= self.epoch then
        candidate = entry
        break
      end
    end
  end
  if not candidate then return end
  if plateFor(candidate.unit) ~= candidate.plate then
    self:Forget(candidate.unit)
  else
    local ok = pcall(self.Draw, self, candidate)
    if not ok then
      candidate.failed = self.epoch
      self:Release(candidate, true)
    end
  end
  -- Blizzard preallocates buttons for each aura group. Build one holder per callback.
  self:Queue()
end

function Plates:RetireSelected()
  local target, focus = self:Selection()
  for _, entry in pairs(self.entries) do
    if entry.lane and self:IsSelected(entry, target, focus) then self:Release(entry) end
  end
end

function Plates:OnEvent(event, unit)
  if event == "PLAYER_LEAVING_WORLD" then
    self.inWorld = false
    self:Clear()
  elseif event == "PLAYER_ENTERING_WORLD" then
    self.inWorld = true
    self:Clear()
    self:Seed()
    self:Queue()
  elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
    if self.mode == "other" then
      self:RetireSelected()
      self:Queue()
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    self.epoch = self.epoch + 1
    self:Queue()
  elseif self.inWorld and slotOf(unit) then
    if event == "NAME_PLATE_UNIT_REMOVED" then
      self:Forget(unit)
      self:Queue()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
      self:Forget(unit)
      self:Remember(unit, plateFor(unit))
      self:RetireSelected()
      self:Queue()
    else
      local entry = self.entries[unit]
      if not entry then return end
      local enemy = attackable(unit)
      if entry.enemy == enemy then return end
      entry.enemy = enemy
      if not enemy then self:Release(entry) end
      self:Queue()
    end
  end
end

function Plates:BuildStyle(settings)
  local style = {
    growDirection = "DOWN", showUnit = false, showSource = false, fontSize = bounded(settings.fontSize, 12, 10, 12),
    sort = settings.sort, barStyle = settings.barStyle, opacity = settings.opacity, showSpark = settings.showSpark,
    onlyMine = settings.onlyMine, colorMode = settings.colorMode, mineColor = settings.mineColor, otherColor = settings.otherColor,
    showIcon = settings.showIcon, showTimer = settings.showTimer,
  }
  return style, bounded(settings.nameplateWidth, 188, 100, 210), bounded(settings.nameplateBarHeight, 19, 16, 26),
    bounded(settings.nameplateGap, 4, 0, 24), bounded(settings.nameplateMaxBars, 1, 1, 3)
end

function Plates:Refresh(settings, active, exclusions)
  local mode = settings and settings.nameplateMode
  if not active or (mode ~= "other" and mode ~= "all") or not self:IsSupported() then
    if self.active then self:Disable() end
    return
  end

  self.mode, self.trackFocus, self.exclusions = mode, settings.trackFocus, exclusions
  self.style, self.width, self.height, self.gap, self.limit = self:BuildStyle(settings)
  self.filter = settings.onlyMine and CROWD_CONTROL .. "|PLAYER" or CROWD_CONTROL
  self.epoch = self.epoch + 1
  if not self.active then
    if not self.eventFrame then
      self.eventFrame = CreateFrame("Frame")
      self.eventFrame:SetScript("OnEvent", function(_, event, unit) self:OnEvent(event, unit) end)
    end
    for _, event in ipairs({"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
      "PLAYER_FOCUS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_ENABLED",
      "UNIT_FACTION", "UNIT_FLAGS"}) do
      self.eventFrame:RegisterEvent(event)
    end
    self.active, self.inWorld, self.visible = true, true, 0
    self:Seed()
  end
  self:RetireSelected()
  self:Queue()
end
