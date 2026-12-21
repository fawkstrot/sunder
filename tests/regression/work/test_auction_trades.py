"""Confirm that native auction events drive the journal without submitting game actions."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

modules = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
Core = {}
Auctions = {}
function Core:GetModule(name) assert(name == "Auctions"); return Auctions end
args = {Core}
clock, copper = 100, 100000
function GetTime() return clock end
function GetMoney() return copper end
local callbacks = {}
C_Timer = {After = function(delay, callback)
  callbacks[#callbacks + 1] = {at = clock + delay, run = callback}
end}
function advance(seconds)
  local untilTime = clock + seconds
  while #callbacks > 0 do
    local best = 1
    for i = 2, #callbacks do
      if callbacks[i].at < callbacks[best].at then best = i end
    end
    if callbacks[best].at > untilTime then break end
    local timer = table.remove(callbacks, best)
    clock = timer.at
    timer.run()
  end
  clock = untilTime
end
function CreateFrame()
  local frame = {events = {}}
  function frame:SetScript(_, callback) self.onEvent = callback end
  function frame:RegisterEvent(name) self.events[name] = true end
  function frame:UnregisterAllEvents() self.events = {} end
  return frame
end
function event(name, ...)
  local frame = Core.AuctionTrades.frame
  if frame.events[name] then frame.onEvent(frame, name, ...) end
end
local hooks = {}
local function forbidden() error("Sunder submitted a protected auction action") end
function hooksecurefunc(target, method, observer)
  assert(target == C_AuctionHouse and target[method] == forbidden and hooks[method] == nil)
  hooks[method] = observer
end
function player(method, ...) assert(hooks[method], method)(...) end
Enum = {AuctionHouseNotification = {AuctionExpired = 5, AuctionRemoved = 1},
  AuctionHouseSortOrder = {Name = 1}}
names = {[2592] = "Wool", [4306] = "Silk", [9999] = "Wool"}
C_Item = {GetItemID = function(location) return location.id end, GetItemNameByID = function(id) return names[id] end}
owned, full, ready, queries = {}, true, true, 0
C_AuctionHouse = {
  StartCommoditiesPurchase = forbidden, ConfirmCommoditiesPurchase = forbidden,
  CancelCommoditiesPurchase = forbidden, PostCommodity = forbidden, ConfirmPostCommodity = forbidden,
  GetOwnedAuctions = function() return owned end,
  HasFullOwnedAuctionResults = function() return full end,
  CalculateCommodityDeposit = function(itemID, duration, quantity)
    assert(itemID == 2592 and duration == 2)
    return quantity * 3
  end,
  IsThrottledMessageSystemReady = function() return ready end,
  QueryOwnedAuctions = function(sorts)
    assert(sorts[1].sortOrder == 1)
    queries = queries + 1
  end,
}
market = {ledger = {}}
scope = market
function Auctions:TrackedMarket() return scope end
function Auctions:RecordObservedPurchase(actualMarket, itemID, quantity, total)
  assert(actualMarket == market)
  self.purchaseCalls = (self.purchaseCalls or 0) + 1
  self.lastBuy = {itemID, quantity, total}
  return assert(Core.AuctionLedger.Open(market.ledger, itemID, quantity, total, math.floor(clock)))
end
function Auctions:RecordObservedListing(actualMarket, lotID, quantity, unitPrice, deposit, hours, id, autoReceipt)
  assert(actualMarket == market)
  self.postCalls = (self.postCalls or 0) + 1
  local lot = assert(Core.AuctionLedger.Post(market.ledger, lotID, quantity, unitPrice, deposit, hours, math.floor(clock)))
  lot.listing.auctionID, lot.listing.autoReceipt = id, autoReceipt
  return lot
end
function Auctions:ObserveAuctionRemoved(id, reason)
  self.lastRemoved = {id, reason}
end
""")
for module in ("AuctionLedger.lua", "AuctionTrades.lua"):
    lua.execute((modules / module).read_text(encoding="utf-8"), "Sunder", lua.globals().args)
lua.execute("""
local trades = Core.AuctionTrades
trades:SetEnabled(true)
player("StartCommoditiesPurchase", 4306, 1)
assert(trades:IsBusy(), "refresh did not pause for an ordinary native quote")
event("COMMODITY_PURCHASE_FAILED")
assert(not trades:IsBusy())
trades:ArmBuy(2592, market)
player("StartCommoditiesPurchase", 4306, 1)
event("COMMODITY_PRICE_UPDATED", 100, 100)
player("ConfirmCommoditiesPurchase", 4306, 1)
event("COMMODITY_PURCHASED", 4306, 1)
advance(0)
assert(not Auctions.purchaseCalls, "an unrelated quote reached the journal")

trades:ArmBuy(2592, market)
player("StartCommoditiesPurchase", 2592, 5)
event("COMMODITY_PRICE_UPDATED", 350, 1750)
advance(0)
player("ConfirmCommoditiesPurchase", 2592, 5)
event("COMMODITY_PURCHASED", 2592, 4)
advance(0)
assert(not Auctions.purchaseCalls, "a mismatched purchase quantity was journaled")
event("COMMODITY_PURCHASE_FAILED")
event("COMMODITY_PURCHASED", 2592, 5)
advance(0)
assert(not Auctions.purchaseCalls, "a failed attempt was journaled")

trades:ArmBuy(2592, market)
-- Simulate an event arriving before the post-hook for the request.
event("COMMODITY_PRICE_UPDATED", 360, 1800)
player("StartCommoditiesPurchase", 2592, 5)
advance(0)
event("COMMODITY_PRICE_UPDATED", 350, 1750)
advance(0)
player("ConfirmCommoditiesPurchase", 2592, 5)
-- The native Buy dialog's successful OnHide clears its quote.
player("CancelCommoditiesPurchase")
scope = nil
event("AUCTION_HOUSE_CLOSED")
event("COMMODITY_PURCHASED", 2592, 5)
advance(0)
assert(not Auctions.purchaseCalls, "quote total was accepted before wallet reconciliation")
copper = copper - 1750
advance(0.25)
local lot = Core.AuctionLedger.Lots(market.ledger)[1]
assert(lot.itemID == 2592 and lot.quantity == 5 and lot.cost == 1750)
event("COMMODITY_PURCHASED", 2592, 5)
advance(0)
assert(Auctions.purchaseCalls == 1, "duplicate purchase was journaled")

scope = market
local location = {id = 2592}
player("PostCommodity", location, 2, 5, 430)
advance(0)
assert(not Auctions.postCalls, "post attempt became a listing without a creation event")
event("AUCTION_HOUSE_POST_ERROR")
event("AUCTION_HOUSE_AUCTION_CREATED", 123)
advance(0)
assert(not Auctions.postCalls, "failed post attempt became a listing")

owned = {{auctionID = 124, itemKey = {itemID = 4306}, quantity = 5, buyoutAmount = 2150}}
player("PostCommodity", location, 2, 5, 430)
event("AUCTION_HOUSE_AUCTION_CREATED", 124)
advance(0)
assert(not Auctions.postCalls, "owned item metadata failed to guard the post")

-- A positive post signal may precede the owned-list refresh.
owned, full = {}, false
event("AUCTION_HOUSE_AUCTION_CREATED", 125)
player("ConfirmPostCommodity", location, 2, 5, 430)
advance(0)
assert(queries == 1 and not Auctions.postCalls)
owned, full = {{auctionID = 125, itemKey = {itemID = 2592}, quantity = 5, buyoutAmount = 2150}}, true
event("OWNED_AUCTIONS_UPDATED")
assert(Auctions.postCalls == 1 and lot.listing.auctionID == 125 and lot.listing.deposit == 15)
assert(lot.listing.durationHours == 8 and lot.listing.autoReceipt)
event("AUCTION_HOUSE_AUCTION_CREATED", 125)
advance(0)
assert(Auctions.postCalls == 1)

owned[2] = {auctionID = 500, itemKey = {itemID = 9999}}
event("OWNED_AUCTIONS_UPDATED")
assert(not lot.listing.autoReceipt, "matching display-name overlap did not retire automatic receipts")

event("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "Wool")
assert(not Auctions.lastRemoved, "unkeyed expiry was assigned to a specific auction")
event("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "Wool", 125)
assert(Auctions.lastRemoved[1] == 125 and Auctions.lastRemoved[2] == "expired")
event("AUCTION_CANCELED", 125)
assert(Auctions.lastRemoved[1] == 125 and Auctions.lastRemoved[2] == "cancelled")

assert(Core.AuctionLedger.Close(market.ledger, lot.id, nil, math.floor(clock)))
assert(Core.AuctionLedger.Settle(market.ledger, lot.id, 0, math.floor(clock)))
local second = assert(Core.AuctionLedger.Open(market.ledger, 2592, 2, 800, math.floor(clock)))
owned, full = {{auctionID = 600, itemKey = {itemID = 2592}, quantity = 2, buyoutAmount = 900}}, false
player("PostCommodity", location, 2, 2, 450)
event("AUCTION_HOUSE_AUCTION_CREATED", 600)
advance(0)
assert(Auctions.postCalls == 2 and second.listing.auctionID == 600)
assert(not second.listing.autoReceipt, "partial owned view established unique receipt attribution")

trades:SetEnabled(false)
player("StartCommoditiesPurchase", 2592, 5)
assert(not trades:IsBusy())
trades:SetEnabled(true)
player("StartCommoditiesPurchase", 2592, 5)
assert(trades:IsBusy(), "reenabling did not reactivate the single installed observer")
""")
print("Auction trade capture passed.")
