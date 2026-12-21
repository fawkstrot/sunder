"""Keep a single paced refresh alive only while the auction watchlist is active."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


lua = LuaRuntime(unpack_returned_tuples=True)
source = (Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder/Modules/AuctionRefresh.lua").read_text(encoding="utf-8-sig")
lua.execute('Core = {}; assert(loadstring(...))("Sunder", {Core})', source)
lua.execute('''
local refresh = Core.AuctionRefresh
local clock, timers = 0, {}
C_Timer = {NewTimer = function(delay, callback)
  local timer = {at = clock + delay, callback = callback}
  function timer:Cancel() self.cancelled = true end
  timers[#timers + 1] = timer
  return timer
end}

local function advance(seconds)
  local limit = clock + seconds
  while true do
    local due
    for i, timer in ipairs(timers) do
      if not timer.cancelled and timer.at <= limit and (not due or timer.at < timers[due].at) then due = i end
    end
    if not due then break end
    local timer = table.remove(timers, due)
    clock = timer.at
    timer.callback()
  end
  clock = limit
end

local owner = {active = false, starts = 0}
function owner:CanAutoScan()
  return self.active and not self.busy, self.active and self.busy
end
function owner:Scan(itemID, automatic)
  assert(itemID == nil and automatic and not self.scanning and self.active and not self.busy)
  self.starts = self.starts + 1
  if self.failure then return false end
  self.scanning = true
  return true
end
function owner:Finish(success)
  self.scanning = false
  refresh:AfterScan(self, success)
end

refresh:Sync(owner)
assert(not refresh.timer and owner.starts == 0)

owner.active = true
refresh:Sync(owner)
local first = refresh.timer
refresh:Sync(owner)
assert(refresh.timer == first)
advance(0)
assert(owner.starts == 1 and owner.scanning and not refresh.timer)
refresh:Sync(owner)
advance(6)
assert(not refresh.timer and owner.starts == 1)
owner:Finish(true)
assert(refresh.timer.at == 66)
advance(59)
assert(owner.starts == 1)

owner.busy = true
advance(1)
assert(refresh.timer.at == 78 and owner.starts == 1)
advance(12)
assert(refresh.timer.at == 90 and owner.starts == 1)
owner.busy = false
advance(12)
assert(owner.starts == 2 and owner.scanning)
owner:Finish(false)
assert(refresh.timer.at == 150)

owner.failure = true
advance(60)
assert(owner.starts == 3 and refresh.timer.at == 270)
advance(120)
assert(owner.starts == 4 and refresh.timer.at == 510)
advance(240)
assert(owner.starts == 5 and refresh.timer.at == 810)

owner.active = false
local stale = refresh.timer
refresh:Sync(owner)
assert(stale.cancelled and not refresh.timer)
owner.active = true
owner.failure = false
refresh:Sync(owner)
stale.callback()
assert(owner.starts == 5 and refresh.timer and not refresh.timer.cancelled)
advance(0)
assert(owner.starts == 6)
owner:Finish(true)
refresh:Stop()
advance(3600)
assert(not refresh.timer and owner.starts == 6)

assert(not refresh:IsFactionCity())
local map, faction
C_Map = {GetBestMapForUnit = function(unit) assert(unit == "player"); return map end}
function UnitFactionGroup(unit) assert(unit == "player"); return faction end
map, faction = 1454, "Horde"
assert(refresh:IsFactionCity())
map, faction = 87, "Alliance"
assert(refresh:IsFactionCity())
map, faction = 1454, "Alliance"
assert(not refresh:IsFactionCity())
map, faction = 1434, "Horde" -- Stranglethorn Vale, where the neutral AH may be open.
assert(not refresh:IsFactionCity())
map, faction = 1453, nil
assert(not refresh:IsFactionCity())
map, faction = nil, "Alliance"
assert(not refresh:IsFactionCity())
print("Auctions refresh passed: singleton timers, minute cadence, busy/backoff, stale work and faction maps.")
''')
