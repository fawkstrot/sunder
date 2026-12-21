local Core = unpack(select(2, ...))
local Refresh = {}
Core.AuctionRefresh = Refresh

local REFRESH_INTERVAL = 60
local BUSY_RETRY = 12
local MAX_BACKOFF = 300

-- AUCTION_HOUSE_SHOW has no market identity. Recognize the exact capital maps
-- with matching player faction. Other venues need explicit confirmation.
local CAPITAL_FACTIONS = {
  [84] = "Alliance", [1453] = "Alliance", -- Stormwind City
  [85] = "Horde", [1454] = "Horde", -- Orgrimmar
  [87] = "Alliance", [1455] = "Alliance", -- Ironforge
  [88] = "Horde", [1456] = "Horde", -- Thunder Bluff
  [89] = "Alliance", [1457] = "Alliance", -- Darnassus
  [90] = "Horde", [1458] = "Horde", -- Undercity
}

function Refresh:IsFactionCity()
  if not (C_Map and C_Map.GetBestMapForUnit and UnitFactionGroup) then return false end
  local map = C_Map.GetBestMapForUnit("player")
  local faction = CAPITAL_FACTIONS[map]
  return faction ~= nil and UnitFactionGroup("player") == faction
end

function Refresh:Stop()
  if self.timer then
    self.timer:Cancel()
    self.timer = nil
  end
end

function Refresh:Schedule(owner, delay)
  self:Stop()
  if not (C_Timer and C_Timer.NewTimer) then return end
  local ready, busy = owner:CanAutoScan()
  if not ready and not busy then return end
  if busy then delay = math.max(delay, BUSY_RETRY) end

  local timer
  timer = C_Timer.NewTimer(delay, function()
    if self.timer ~= timer then return end
    self.timer = nil
    local canScan, retry = owner:CanAutoScan()
    if owner.scanning then return end -- The active scan's completion owns the next refresh.
    if canScan then
      if not owner:Scan(nil, true) and not self.timer then self:AfterScan(owner, false) end
    elseif retry then
      self:Schedule(owner, BUSY_RETRY)
    end
  end)
  self.timer = timer
end

function Refresh:AfterScan(owner, complete)
  local failures = complete and 0 or math.min(4, (self.failures or 0) + 1)
  self.failures = failures
  local delay = failures == 0 and REFRESH_INTERVAL or math.min(MAX_BACKOFF, REFRESH_INTERVAL * 2 ^ (failures - 1))
  self:Schedule(owner, delay)
end

function Refresh:Sync(owner)
  local ready, busy = owner:CanAutoScan()
  if not ready and not busy then
    self.failures = nil
    self:Stop()
  elseif not self.timer and not owner.scanning then
    self:Schedule(owner, 0)
  end
end
