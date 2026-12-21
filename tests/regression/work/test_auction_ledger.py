"""Confirm the manual auction ledger accounts for copper and learns from paid sales."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("Core = {}")
lua.execute((root / "AuctionLedger.lua").read_text(encoding="utf-8"), "Sunder", lua.table(lua.globals().Core))
lua.execute("""
local ledger = Core.AuctionLedger
local store = {}
local item = 2592
local start = 1000
local hour = 3600

assert(not ledger.Open(store, item, 5.5, 503, start))
assert(not ledger.Open(store, item, 5, 503.5, start))
local lot = assert(ledger.Open(store, item, 5, 503, start))
assert(lot.cash == -503 and lot.realized == 0 and lot.costBasis == 503)
assert(not ledger.Open(store, item, 20, 2000, start))
assert(not ledger.Post(store, lot.id, 4, 150, 20, 8, start + 1))
assert(not ledger.Post(store, lot.id, 5, 150, 20, 48, start + 1))
assert(ledger.Post(store, lot.id, 5, 150, 20, 8, start + 1))
assert(not ledger.Post(store, lot.id, 5, 150, 20, 8, start + 1))
assert(not ledger.Sale(store, lot.id, 1, 151, 0, start + 2))
assert(not ledger.Sale(store, lot.id, 1, 0, 0, start + 2))
assert(not ledger.Sale(store, lot.id, 1, 120, 21, start + 2))
assert(not ledger.Sale(store, lot.id, 1, 120, 4, start))

local committed, units = ledger.Exposure(store, item)
assert(committed == 523 and units == 5)
assert(ledger.Sale(store, lot.id, 2, 285, 6, start + 2))
assert(ledger.Sale(store, lot.id, 2, 285, 6, start + 3))
assert(not ledger.Sale(store, lot.id, 1, 140, 3, start + 3))
assert(not ledger.Sale(store, lot.id, 2, 286, 6, start + 3))
assert(lot.sold == 2 and lot.remaining == 3 and lot.costBasis == 302)
assert(lot.cash == -232 and lot.realized == 84)
committed, units = ledger.Exposure(store, item)
assert(committed == 316 and units == 3)

local closedAt = start + 9 * hour
assert(ledger.Summary(store, item, closedAt).completed == 0)
assert(not ledger.Close(store, lot.id, 20, closedAt))
assert(ledger.Close(store, lot.id, nil, closedAt))
assert(lot.state == "held" and lot.lostDeposit == 14 and lot.realized == 70)
assert(lot.cash == -232 and lot.remaining == 3)
local sample = ledger.Summary(store, item, closedAt)
assert(sample.completed == 1 and sample.sold == 2 and sample.purchased == 5)
assert(sample.fastSold == 2 and sample.fastUnits == 5 and sample.minPrice == 150)
assert(sample.settled == 0 and sample.realized == 0, "held remainder was treated as a settled outcome")

assert(ledger.Post(store, lot.id, 3, 100, 8, 2, closedAt + 1))
assert(ledger.Sale(store, lot.id, 3, 285, 8, closedAt + 2))
assert(lot.state == "closed" and lot.remaining == 0 and lot.lostDeposit == 14)
assert(lot.net == 570 and lot.realized == 53 and lot.cash == 53)
assert(not ledger.Sale(store, lot.id, 3, 285, 8, closedAt + 3))
sample = ledger.Summary(store, item, closedAt + 3)
assert(sample.completed == 1 and sample.fastSold == 2 and sample.minPrice == 150)
assert(sample.settled == 1 and sample.profitable == 1 and sample.realized == 53)
assert(ledger.Exposure(store, item) == 0)

local slow = assert(ledger.Open(store, item, 5, 500, closedAt + 4))
assert(ledger.Post(store, slow.id, 5, 200, 10, 24, closedAt + 5))
local later = closedAt + 5 + 10 * hour
assert(ledger.Sale(store, slow.id, 2, 380, 4, later))
assert(ledger.Close(store, slow.id, 6, later + 1))
assert(ledger.Settle(store, slow.id, 100, later + 2))
assert(slow.state == "closed" and slow.realized == -26 and slow.cash == -26)
sample = ledger.Summary(store, item, later + 2)
assert(sample.completed == 2 and sample.sold == 4 and sample.purchased == 10)
assert(sample.fastSold == 2 and sample.fastUnits == 10 and sample.minPrice == 150)
assert(sample.settled == 2 and sample.profitable == 1 and sample.realized == 27)
local eightHours = ledger.Summary(store, item, later + 2, 8)
assert(eightHours.completed == 1 and eightHours.fastUnits == 5 and eightHours.fastSold == 2 and eightHours.minPrice == 150)
local day = ledger.Summary(store, item, later + 2, 24)
assert(day.completed == 1 and day.fastUnits == 5 and day.fastSold == 0 and day.minPrice == nil)
assert(ledger.Summary(store, item, later + 2, 2).completed == 0)
assert(ledger.Summary(store, item, later + 20 * 24 * hour).completed == 0)

local oneCharacter, anotherCharacter = {}, {}
local held = assert(ledger.Open(oneCharacter, item, 1, 100, start))
assert(ledger.Open(anotherCharacter, item, 2, 200, start))
local otherBalance, otherUnits = ledger.Exposure(anotherCharacter, item)
assert(otherBalance == 200 and otherUnits == 2)
for _ = 1, 104 do
  local old = assert(ledger.Open(oneCharacter, item + 1, 1, 100, start))
  assert(ledger.Settle(oneCharacter, old.id, 100, start))
end
local rows = ledger.Lots(oneCharacter)
assert(#rows == 100 and rows[#rows] == held)
assert(rows[1].id == 105 and rows[2].id == 104)
assert(held.state == "held" and ledger.Exposure(oneCharacter, item) == 100)
""")

print("auction ledger: partial sales, deposits, paid-only learning, bounded history and scopes passed")
