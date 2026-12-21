"""Stun Meters native delegation and readable-aura lifecycle."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"])
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(
    '''
meter, callbacks, config = {}, {}, {enabled=false, onlyMine=false, trackFocus=false, categories={}, spells={}}
clock, combat, reads, renders = 200, false, 0, 0
units = {target={guid="target-1", name="Target", hostile=true}, focus={guid="focus-1", name="Focus", hostile=true}}
auras = {target={}, focus={}}
timerQueue = {}
function GetTime() return clock end
function InCombatLockdown() return combat end
function UnitExists(unit) return units[unit] ~= nil end
function UnitCanAttack(_, unit) return units[unit] and units[unit].hostile or false end
function UnitName(unit) return units[unit] and units[unit].name end
function UnitGUID(unit) return units[unit] and units[unit].guid end
function UnitIsUnit(left, right)
  if unitAlias and left == "target" and right == "focus" then return true end
  return left == right or (UnitGUID(left) ~= nil and UnitGUID(left) == UnitGUID(right))
end
local secret = setmetatable({}, {__index=function() error("attempt to index secret value") end})
local private = setmetatable({}, {__index=function() error("attempt to inspect private table") end})
function issecretvalue(value) return value == secret end
function canaccesstable(value) return value ~= private end
secretValue, privateTable = secret, private
function CreateFrame()
  local frame = {registrations={}}
  function frame:SetScript(event, handler) self[event] = handler end
  function frame:RegisterEvent(event) self.registrations[event] = true end
  function frame:RegisterUnitEvent(event, ...) self.registrations[event] = {...} end
  function frame:UnregisterAllEvents() self.registrations = {} end
  return frame
end
C_Timer = {NewTimer=function(delay, callback)
  local timer = {deadline=clock + delay, callback=callback}
  function timer:Cancel() self.canceled=true end
  timerQueue[#timerQueue+1]=timer
  return timer
end}
function advance(seconds)
  local endTime = clock + seconds
  repeat
    local nextTimer
    for _, timer in ipairs(timerQueue) do
      if not timer.canceled and timer.deadline <= endTime and
        (not nextTimer or timer.deadline < nextTimer.deadline) then nextTimer = timer end
    end
    if not nextTimer then break end
    clock = nextTimer.deadline
    nextTimer.canceled = true
    nextTimer.callback()
  until false
  clock = endTime
end
function pending()
  local count = 0
  for _, timer in ipairs(timerQueue) do if not timer.canceled then count = count + 1 end end
  return count
end
function aura(spell, seconds, mine, remaining)
  return {
    spellId=spell, auraInstanceID=spell, name="Aura " .. spell, icon=spell + 1,
    duration=seconds, expirationTime=clock + (remaining or seconds), isFromPlayerOrPlayerPet=mine,
  }
end
C_UnitAuras = {GetAuraDataByIndex=function(unit, index, filter)
  reads = reads + 1
  assert(filter == "HARMFUL" or filter == "HARMFUL|PLAYER")
  if auraAccessDenied then error("Untrusted unit aura access") end
  return auras[unit][index]
end}
C_Spell = {IsSpellCrowdControl=function(spellID)
  assert(not issecretvalue(spellID))
  return spellID == 6666
end}
view = {}
function view:Render(rows, settings, mode, specs)
  renders = renders + 1
  self.rows, self.mode, self.specs = rows, mode, specs
  if rejectNative and specs then self.NativeUnavailable = true end
end
function view:Hide() self.rows, self.mode, self.specs = nil, nil, nil end
core = {StunMetersView=view, db={profile={stunMeters=config}}, Components={},
  defaults={profile={stunMeters={position={x=260,y=130}}}},
  Libs={AceConfigRegistry={NotifyChange=function() end}}}
core.db.RegisterCallback = function(owner, event, method) callbacks[event]=function() owner[method](owner) end end
core.db.UnregisterCallback = function(_, event) callbacks[event]=nil end
function core:GetModule(name)
  if name=="Config" then return {Print=function(_,text) notice=text end} end
  assert(name=="StunMeters"); return meter
end
function core:RegisterFeature(id, feature) assert(id=="stunMeters"); meterFeature=feature end
function core:Subscribe(event, callback)
  callbacks[event]=callback
  return function() callbacks[event]=nil end
end
constants = {EVENTS={REFRESH_CONFIG="refresh"}}
function fire(event, ...)
  assert(meter.events.registrations[event], event .. " should be registered")
  meter.events.OnEvent(meter.events, event, ...)
end
'''
)
for module in ("Components/WindowManager.lua", "Modules/StunMetersSpells.lua", "Modules/StunMeters.lua",
               "Modules/StunMetersOptions.lua"):
    lua.execute(
        'assert(loadstring(...))("Sunder", {core, constants})',
        (root / "Sunder" / module).read_text(encoding="utf-8"),
    )
lua.execute(
    '''
meter:OnEnable()
assert(not next(meter.events.registrations) and reads == 0 and pending() == 0)
assert(not view.mode and meter:GetStatus():find("off", 1, true))

-- Preview is independently playable with live tracking off and changes only synthetic rows.
assert(meter:SetPreview(true))
assert(view.mode == "preview" and #view.rows == 1 and view.rows[1].name == "Cheap Shot")
advance(2)
assert(view.mode == "preview" and #view.rows == 3 and pending() == 1)
assert(view.rows[1].source == "player" and view.rows[3].source == "other")
assert(not next(auras.target) and not config.enabled and reads == 0)
combat = true
fire("PLAYER_REGEN_DISABLED")
assert(not meter:IsPreviewing() and not view.mode and pending() == 0)
assert(not meter:SetPreview(true) and not meter:SetPositioning(true))
combat = false
assert(meter:SetPositioning(true) and view.mode == "move")
callbacks.OnProfileChanged()
assert(not meter:IsPositioning() and not view.mode)

-- Locking ends a move. Stale UI callbacks, slash commands and direct requests
-- cannot move the stack or interfere with a separate preview.
local display = meterFeature.buildOptions().args.display.args
local plates = meterFeature.buildOptions().args.nameplates.args
config.opacity = .96
local opacity = display.opacity
local steps = (opacity.get({"opacity"}) - opacity.min) / opacity.step
assert(math.abs(steps - math.floor(steps + .5)) < .001, "cannot select the default 96% opacity")
config.position = {x=-55, y=120}
display.move.func()
assert(meter:IsPositioning() and view.mode=="move")
display.movementLocked.set({"movementLocked"},true)
assert(not meter:IsPositioning() and not view.mode, "locking left the stack in positioning mode")
assert(display.move.disabled() and display.resetPosition.disabled())
display.resetPosition.func()
assert(config.position.x==-55 and config.position.y==120, "reset bypassed the position lock")
meter:RunLayoutCommand("move")
assert(not meter:IsPositioning() and notice:find("Unlock",1,true))
assert(meter:SetPreview(true))
assert(not meter:SetPositioning(true) and meter:IsPreviewing() and view.mode=="preview")
display.movementLocked.set({"movementLocked"},false)
assert(meter:IsPreviewing() and not display.move.disabled() and not display.resetPosition.disabled())
meter:SetPreview(false)
combat=true
assert(display.move.disabled() and display.resetPosition.disabled())
display.resetPosition.func()
assert(config.position.x==-55 and config.position.y==120)
combat=false
display.resetPosition.func()
assert(config.position.x==260 and config.position.y==130)
plates.nameplateMode.set({"nameplateMode"},"other")
plates.preview.func()
plates.nameplateMode.set({"nameplateMode"},"off")
assert(meter:IsPreviewing() and not plates.preview.disabled(), "disabling plates stranded the active preview")
plates.preview.func()
assert(not meter:IsPreviewing() and plates.preview.disabled())

-- Readable fallback accepts effective aura duration, live source, other classes, and unknown client CC.
config.enabled, config.trackFocus = true, true
auras.target = {aura(8643, 1.5, true), aura(118, 8, false), aura(6666, 3, nil),
  aura(7777, 4, false), secretValue, privateTable}
auras.focus = {aura(6770, 6, true)}
meter:RefreshSettings()
assert(meter.backend == "readable" and #view.rows == 4 and pending() == 1)
assert(view.rows[1].duration == 1.5 and view.rows[1].expirationTime == clock + 1.5)
assert(view.rows[2].category == "crowdControl" and view.rows[2].source == "unknown")
assert(view.rows[3].spellID == 118 and view.rows[3].source == "other")
assert(view.rows[4].unit == "focus")
advance(1.5)
assert(#view.rows == 3 and view.rows[1].spellID == 6666)

-- A refreshed stun takes its new client expiry and retires on an early break in combat.
combat = true
fire("PLAYER_REGEN_DISABLED")
local refreshed = aura(8643, 3, true, .75)
auras.target[1] = refreshed
fire("UNIT_AURA", "target", {updatedAuraInstanceIDs={8643}})
assert(#view.rows == 4 and view.rows[1].spellID == 8643 and view.rows[1].duration == 3)
assert(view.rows[1].expirationTime == refreshed.expirationTime)
local previousExpiry = meter.expiryTimer
advance(.25)
assert(clock < refreshed.expirationTime)
table.remove(auras.target, 1)
fire("UNIT_AURA", "target", {removedAuraInstanceIDs={8643}})
assert(#view.rows == 3 and view.rows[1].spellID == 6666 and view.rows[3].unit == "focus")
assert(previousExpiry.canceled and pending() == 1, "An early break left the removed stun's expiry scheduled")
combat = false
fire("PLAYER_REGEN_ENABLED")

-- Source and per-family filters apply to all aliases. Focus aliases deduplicate by real unit.
auras.target = {aura(8643, 3, true), aura(118, 8, false)}
config.onlyMine = true
callbacks.refresh()
assert(#view.rows == 2 and view.rows[1].spellID == 8643)
config.spells["408"] = false
callbacks.refresh()
assert(#view.rows == 1 and view.rows[1].unit == "focus")
config.spells["408"] = nil
callbacks.refresh()
units.focus.guid = units.target.guid
fire("PLAYER_FOCUS_CHANGED")
assert(#view.rows == 1 and view.rows[1].spellID == 8643)
units.focus.guid = "focus-2"
fire("PLAYER_FOCUS_CHANGED")
units.target.guid, auras.target = "target-2", {}
fire("PLAYER_TARGET_CHANGED")
assert(#view.rows == 1 and view.rows[1].unit == "focus")
units.focus.hostile = false
fire("UNIT_FACTION", "focus")
assert(#view.rows == 1 and view.rows[1].unit == "focus", "Friendly focus did not show its active crowd control")
config.enemiesOnly = true
callbacks.refresh()
assert(#view.rows == 0 and pending() == 0)

-- Restricted timing, identity and accessor failures never produce guessed bars.
local unreadableTime, unknownSpell = aura(1833, 4, true), aura(1833, 4, true)
unreadableTime.expirationTime, unknownSpell.spellId = secretValue, secretValue
auras.target = {unreadableTime, unknownSpell}
fire("UNIT_AURA", "target")
assert(#view.rows == 0 and pending() == 0)
auraAccessDenied = true
fire("PLAYER_TARGET_CHANGED")
assert(#view.rows == 0)
auraAccessDenied = false

-- Real readable changes during a sample stay separate and appear when it closes.
meter:SetPreview(true)
auras.target = {aura(8643, 1, true)}
fire("UNIT_AURA", "target")
assert(view.mode == "preview" and view.rows[1].key:find("preview:", 1, true) == 1)
meter:SetPreview(false)
assert(view.mode == "live" and #view.rows == 1 and view.rows[1].spellID == 8643)

-- The supported native route delegates the spell identity, effective time, and removal to
-- Blizzard. Sunder never asks for an aura record while this route is active.
AuraContainerInbound, AuraContainerSortMethod = {}, {}
C_AuraContainerUtil = {ProcessCustomAuraButtonDurationBarOptions=function() end}
AuraUtil = {AuraFilters={CrowdControl="CROWD_CONTROL"}}
local beforeNativeReads = reads
config.spells["408"] = false
config.categories.slow = false
units.focus.hostile = true
meter:RefreshSettings()
assert(meter.backend == "native" and not meter.events.registrations.UNIT_AURA and pending() == 0)
assert(#view.rows == 0 and view.specs.target.filter == "HARMFUL|CROWD_CONTROL|PLAYER")
assert(view.specs.target.reject[408] and view.specs.target.reject[8643] and view.specs.target.reject[3409])
assert(not view.specs.target.reject[118] and view.specs.focus.unit == "focus")
local targetSerial = view.specs.target.serial
fire("PLAYER_TARGET_CHANGED")
assert(view.specs.target.serial == targetSerial + 1 and beforeNativeReads == reads)
units.target.guid, units.focus.guid = secretValue, secretValue
unitAlias = true
fire("PLAYER_FOCUS_CHANGED")
assert(not view.specs.focus)
unitAlias = false
units.target.guid, units.focus.guid = "target-2", "focus-2"
config.onlyMine = false
callbacks.refresh()
assert(view.specs.target.filter == "HARMFUL|CROWD_CONTROL" and view.specs.focus)
meter:SetPreview(true)
assert(view.mode == "preview" and not view.specs and meter.backend == "native")
fire("PLAYER_TARGET_CHANGED")
meter:SetPreview(false)
assert(view.mode == "live" and view.specs.target and beforeNativeReads == reads)

-- Missing frame API demotes safely; unloading retires all observers and timers.
rejectNative = true
meter:RefreshSettings()
assert(meter.backend == "readable" and meter.events.registrations.UNIT_AURA and not view.specs)
meter:SetPreview(true)
meter:OnDisable()
assert(not view.mode and not next(meter.events.registrations) and pending() == 0 and not next(callbacks))
'''
)
print("PASS Stun Meters native filters, aura lifetime and source, target changes, preview, and scoped cleanup")
