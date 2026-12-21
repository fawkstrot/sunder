"""Exercise public nameplate lifecycle, routing, and bounded overlay allocation."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"])
lua = LuaRuntime()
lua.execute(
    """
local function noop() end
local Frame = {}
Frame.__index = Frame
function Frame:SetParent(parent) self.parent = parent end
function Frame:GetParent() return self.parent end
function Frame:ClearAllPoints() self.anchor = nil end
function Frame:SetPoint(...) self.anchor = {...} end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetHeight(height) self.height = height end
function Frame:SetShown(shown) self.shown = shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:IsVisible()
  return self.shown and (not self.parent or self.parent:IsVisible())
end
function Frame:IsForbidden() return self.forbidden == true end
function Frame:GetUnit()
  assert(not self.forbidden, "Must not inspect a forbidden nameplate")
  return self.unit
end
function Frame:EnableMouse(enabled) self.mouse = enabled end
function Frame:SetMouseClickEnabled(enabled) self.clicks = enabled end
function Frame:SetMouseMotionEnabled(enabled) self.motion = enabled end
function Frame:EnableMouseWheel(enabled) self.wheel = enabled end
function Frame:SetScript(script, handler) self.scripts[script] = handler end
function Frame:RegisterEvent(event) self.events[event] = true end
function Frame:UnregisterEvent(event) self.events[event] = nil end
function Frame:UnregisterAllEvents() self.events = {} end
function Frame:GetFrameLevel() return 1 end
Frame.SetFrameLevel = noop
Frame.SetFrameStrata = noop
Frame.SetClampedToScreen = noop
function CreateFrame(_, _, parent)
  return setmetatable({parent=parent, shown=true, events={}, scripts={}}, Frame)
end
UIParent = CreateFrame("Frame")

local secret = setmetatable({}, {
  __index = function() error("secret cannot be inspected") end,
})
secretToken = secret
function issecretvalue(value) return value == secret end
function UnitGUID() error("Nameplate routing must not look up unit GUIDs") end
function UnitName() error("Nameplate routing must not look up unit names") end
function UnitIsUnit() return secret end
function InCombatLockdown() return combat == true end

clock, created, binds, scans = 0, 0, 0, 0
plates, plateOrder, lanes, timers = {}, {}, {}, {}
aliases = {}
function addPlate(unit, attackable, forbidden, frame)
  local new = not frame
  frame = frame or CreateFrame("Frame", nil, UIParent)
  frame.unit, frame.attackable, frame.forbidden = unit, attackable, forbidden
  frame:Show()
  plates[unit] = frame
  if new then plateOrder[#plateOrder+1] = frame end
  return frame
end
function dropPlate(unit)
  local plate = assert(plates[unit])
  plates[unit], plate.unit = nil, nil
  plate:Hide()
  return plate
end
function UnitExists(unit) return plates[aliases[unit] or unit] ~= nil end
function UnitCanAttack(source, unit)
  assert(source == "player" and type(unit) == "string" and unit ~= "")
  local plate = plates[aliases[unit] or unit]
  if plate and plate.forbidden then error("Must not read forbidden plate unit") end
  return plate and plate.attackable or false
end
C_NamePlate = {
  GetNamePlates = function(includeForbidden)
    assert(not includeForbidden)
    scans = scans + 1
    return plateOrder
  end,
  GetNamePlateForUnit = function(unit, includeForbidden)
    assert(not includeForbidden and type(unit) == "string")
    local plate = plates[aliases[unit] or unit]
    return plate and not plate.forbidden and plate or nil
  end,
}
C_Timer = {NewTimer=function(delay, callback)
  assert(delay > 0)
  local timer = {time=clock + delay, callback=callback}
  function timer:Cancel() self.canceled = true end
  timers[#timers+1] = timer
  return timer
end}
function tick()
  local nextTimer
  for _, timer in ipairs(timers) do
    if not timer.canceled and (not nextTimer or timer.time < nextTimer.time) then
      nextTimer = timer
    end
  end
  if not nextTimer then return false end
  clock, nextTimer.canceled = nextTimer.time, true
  nextTimer.callback()
  return true
end
function drain(limit)
  for _ = 1, limit or 200 do if not tick() then return end end
  error("The nameplate queue did not drain")
end

local adapter = {}
function adapter:CreateNativeColumn(holder)
  local lane = {holder=holder}
  created = created + 1
  lanes[#lanes+1] = lane
  return lane
end
function adapter:LayoutPlateColumn(lane, holder, spec, style, width, height, spacing, limit)
  assert(holder == lane.holder and holder:IsVisible(), "Bind only a visible attached holder")
  assert(holder.parent == plates[spec.unit], "A lane was bound to an inactive or stale unit")
  binds = binds + 1
  lane.unit, lane.spec, lane.style = spec.unit, spec, style
  lane.width, lane.height, lane.spacing, lane.limit = width, height, spacing, limit
  lane.enabled = true
  return true
end
function adapter:HideNativeColumn(lane) lane.enabled = false end
function laneFor(unit)
  for _, lane in ipairs(lanes) do
    if lane.enabled and lane.unit == unit then return lane end
  end
end
function activeCount()
  local count = 0
  for _, lane in ipairs(lanes) do if lane.enabled then count = count + 1 end end
  return count
end
Core = {StunMetersView=adapter}
Constants = {EVENTS={UPDATE_CONFIG="update", REFRESH_CONFIG="refresh"}}
function Core:Subscribe() return noop end
"""
)
lua.execute(
    'assert(loadstring(...))("Sunder", {Core, Constants})',
    (root / "Sunder" / "Modules" / "StunMetersNameplates.lua").read_text(encoding="utf-8"),
)
lua.execute(
    """
local overlay = assert(Core.StunMetersPlateView)
local function fire(event, ...)
  local frame = assert(overlay.eventFrame)
  assert(frame.events[event], "Expected event registration for " .. event)
  frame.scripts.OnEvent(frame, event, ...)
end
local settings = {
  enabled=true, nameplateMode="off", nameplateWidth=108, nameplateBarHeight=18,
  nameplateGap=4, nameplateMaxBars=2, trackFocus=true,
}
local exclusions = {[3409]=true}

local first = addPlate("nameplate1", true)
addPlate("nameplate2", true)
addPlate("nameplate3", true)
addPlate("nameplate4", false)
addPlate("nameplate5", true, true)
aliases.target, aliases.focus = "nameplate2", "nameplate3"
overlay:Refresh(settings, true, exclusions)
assert(created == 0 and scans == 0 and not tick(), "Opt-out must do no work")

settings.nameplateMode = "other"
overlay:Refresh(settings, false, exclusions)
assert(created == 0 and scans == 0 and not tick(), "Unsupported native backend must do no work")
overlay:Refresh(settings, true, exclusions)
drain()
local initial = assert(laneFor("nameplate1"), "Warm enumeration failed for an already visible enemy")
assert(activeCount() == 1 and scans >= 1, "Target, focus, friendly and forbidden plates must be excluded")
assert(initial.holder.parent == first and initial.holder.anchor[1] == "TOP")
assert(initial.holder.anchor[3] == "BOTTOM" and initial.holder.anchor[5] == -4)
assert(initial.width == 108 and initial.height == 18 and initial.limit == 2)
assert(not initial.holder.mouse and not initial.holder.clicks and not initial.holder.motion and not initial.holder.wheel)
assert(initial.spec.filter == "HARMFUL|CROWD_CONTROL" and initial.spec.reject == exclusions)
assert(not overlay.eventFrame.events.UNIT_AURA and not overlay.eventFrame.events.FORBIDDEN_NAME_PLATE_UNIT_ADDED)

-- Focus is included when the master stack has no enabled focus lane.
settings.trackFocus = false
overlay:Refresh(settings, true, exclusions)
drain()
assert(laneFor("nameplate3") and not laneFor("nameplate2"))

-- Target changes release the newly selected plate and backfill the old target.
aliases.target = "nameplate1"
fire("PLAYER_TARGET_CHANGED")
assert(not laneFor("nameplate1"), "Switching target left a duplicate over its plate")
drain()
assert(laneFor("nameplate2"))

settings.nameplateMode, settings.onlyMine = "all", true
overlay:Refresh(settings, true, exclusions)
drain()
assert(activeCount() == 3, "All enemies mode must allow a target nameplate timer")
assert(laneFor("nameplate1").spec.filter == "HARMFUL|CROWD_CONTROL|PLAYER")

-- Removal is independent of the native lookup, which the driver clears first.
local prior = assert(laneFor("nameplate1"))
local priorSerial = prior.spec.serial
local createdBeforeRecycle = created
local recycled = dropPlate("nameplate1")
fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
assert(not prior.enabled and not prior.holder:IsShown())
addPlate("nameplate1", true, false, recycled)
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
drain()
local nextLane = assert(laneFor("nameplate1"))
assert(created == createdBeforeRecycle, "Recycled nameplate should reuse an existing holder")
assert(nextLane.spec.serial ~= priorSerial, "Repeated unit token must refresh the native aura assignment")

-- Remove queued leases before they can bind to a recycled nameplate slot.
addPlate("nameplate6", true)
fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
local old = dropPlate("nameplate6")
fire("NAME_PLATE_UNIT_REMOVED", "nameplate6")
addPlate("nameplate6", true, false, old)
fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
drain()
assert(laneFor("nameplate6"))
fire("NAME_PLATE_UNIT_ADDED", secretToken)
drain()

-- A disabled view retires pooled subscriptions and cancels pending work.
addPlate("nameplate7", true)
fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
local bindsBeforeDisable = binds
overlay:Disable()
drain()
assert(bindsBeforeDisable == binds and activeCount() == 0)
assert(not next(overlay.eventFrame.events), "Disabling must unregister nameplate observations")

-- A busy pull grows at most one new native container per driver tick.
for index = 8, 44 do addPlate("nameplate" .. index, true) end
overlay:Refresh(settings, true, exclusions)
local before = created
assert(tick() and created <= before + 1, "Queued allocation must yield after at most one container")
drain()
assert(created <= 24 and activeCount() <= 24, "Native nameplate holder allocation must stay bounded")
overlay:Disable()
assert(activeCount() == 0 and not tick())
"""
)
print("Stun Meters nameplate routing passed: opted-in lifecycle, identity, recycling, and bounded allocation.")
