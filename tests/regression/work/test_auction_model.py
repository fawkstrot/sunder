"""Exercise production auction scoring using complete and partial price ladders."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

module = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules" / "AuctionModel.lua"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("Core={}; vars={Core}")
lua.execute(module.read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local model = assert(Core.AuctionModel)
assert(model.VERSION==2)
local now = 100000
local function level(price, quantity)
  return {unitPrice=price, quantity=quantity}
end
local function book(levels, age, complete)
  return {itemID=2592, levels=levels, observedAt=now-(age or 0), complete=complete~=false}
end

local history = {}
local ordinary = book({level(1, 1), level(1000, 20)}, 3600)
assert(model.Observe(history, ordinary, ordinary.observedAt))
assert(history[1].price==1000, "a single low offer skewed the sampled depth price")
ordinary.observedAt = now-3599
assert(not model.Observe(history, ordinary, ordinary.observedAt))
ordinary.observedAt = now-2400
assert(model.Observe(history, ordinary, ordinary.observedAt))
ordinary.observedAt = now-1200
assert(model.Observe(history, ordinary, ordinary.observedAt))

local quote = book({level(1000, 20), level(500, 2), level(700, 1), level(500, 1)})
local context = {
  now=now, budget=10000, trialUnits=20, feeBps=500, vendor=100,
  deposit=function(quantity) return quantity*5 end,
}
local result = model.Score(quote, history, context)
assert(result.decision=="buy" and result.samples==3)
assert(result.lowestPrice==500 and result.lowestQuantity==3 and result.nextPrice==700 and result.nextQuantity==1)
assert(result.depthPrice==1000 and result.savedSamples==4 and result.sampleGoal==3 and not result.nextSampleAt)
assert(result.quantity==4 and result.cost==2200 and result.maxUnitPrice==700 and result.target==1000)
assert(result.deposit==20 and result.net==1600 and result.stress==-320 and result.vendorStress==-1820)
assert(result.cashBreakEven==3)
assert(quote.levels[1].unitPrice==1000 and quote.levels[2].quantity==2, "score changed the native ladder")

context.budget = 2219
assert(model.Score(quote, history, context).quantity==3, "the held deposit was omitted from the budget")
context.budget = 10000
context.maxLoss = 319
assert(model.Score(quote, history, context).quantity==3, "the larger lot bypassed the loss limit")
context.maxLoss = 89
assert(model.Score(quote, history, context).decision=="pass")
context.maxLoss = nil
context.heldUnits = 4
assert(model.Score(quote, history, context).decision=="watch", "open inventory did not reduce lot size")
context.heldUnits = nil
context.alreadyTracked = true
assert(model.Score(quote, history, context).decision=="pass", "a second trial could be opened for the same item")
context.alreadyTracked = nil

local partial = book(quote.levels, 0, false)
assert(model.Score(partial, history, context).decision=="watch")
assert(not model.Observe(history, partial, now))
assert(model.Score(book(quote.levels, 91), history, context).decision=="watch")
quote.hasOwn = true
assert(model.Score(quote, history, context).decision=="pass")
assert(not model.Observe(history, quote, now))
quote.hasOwn = nil
quote.ownQuantity = 1
assert(model.Score(quote, history, context).decision=="pass", "an owned price level supported an exit")
quote.ownQuantity = nil
local quoteDeposit = context.deposit
context.deposit = nil
assert(model.Score(quote, history, context).decision=="watch")
context.deposit = quoteDeposit

assert(model.Observe(history, quote, now))
assert(model.Score(quote, history, context).samples==3, "the current quote leaked into its historical baseline")
local thin = book({level(500, 4), level(1000, 1), level(10000, 20)})
assert(model.Score(thin, history, context).decision=="watch", "a thin high ask was treated as a supported exit")
local lowMargin = book({level(949, 1), level(1000, 20)})
assert(model.Score(lowMargin, history, context).decision=="pass")
context.minProfit = 0
local smallEdge = model.Score(lowMargin, history, context)
assert(smallEdge.net==1 and smallEdge.cashBreakEven==1, "the deposit is refunded on a complete sale")
lowMargin.levels[1].unitPrice = 950
assert(model.Score(lowMargin, history, context).decision=="pass", "zero net qualified as a positive trade")
context.minProfit = nil
local wide = book({level(500, 6), level(1000, 25)})
assert(model.Score(wide, history, context).decision=="watch")
context.experience = {completed=3, fastSold=18, fastUnits=18, minPrice=1000, settled=3, profitable=3, realized=1200}
assert(model.Score(wide, history, context).quantity==6)
context.experience.minPrice = 999
assert(model.Score(wide, history, context).decision=="watch", "cheap sales increased a higher-priced test size")
context.experience = {completed=3, fastSold=18, fastUnits=18, minPrice=1000, settled=3, profitable=1, realized=-120}
local loss = model.Score(book({level(500, 2), level(1000, 25)}), history, context)
assert(loss.quantity==2 and loss.reason:find("recorded losses",1,true), "recent losses did not shrink sizing")
assert(model.Score(quote, history, context).decision=="watch", "losses still allowed a wider lot")
context.experience = {completed=3, fastSold=2, fastUnits=15, minPrice=1000}
assert(model.Score(quote, history, context).decision=="watch", "slow fills did not reduce test size")

local bounded = {}
for index=1,60 do
  local observedAt = now+index*1200
  local snapshot = {levels={level(1000,10)}, observedAt=observedAt, complete=true}
  assert(model.Observe(bounded, snapshot, observedAt))
end
assert(#bounded==48 and bounded[1].time==now+13*1200, "price observations grew beyond the history limit")
local unproven = model.Score(quote, {{time=now, price=1000}}, context)
assert(unproven.decision=="watch" and unproven.samples==0)
assert(unproven.savedSamples==1 and unproven.nextSampleAt==now+1200 and not unproven.baseline)
local first = model.Score(quote, {}, context)
assert(first.decision=="watch" and first.samples==0 and first.savedSamples==1 and first.sampleGoal==3)
assert(first.lowestPrice==500 and first.nextPrice==700 and first.depthPrice==1000 and first.nextSampleAt==now+1200)
local waiting = model.Score(quote, {{time=now-600, price=1000}}, context)
assert(waiting.samples==1 and waiting.savedSamples==1 and waiting.nextSampleAt==now+600)
local scarce = model.Score(book({level(500,2)}), {}, context)
assert(scarce.decision=="watch" and scarce.savedSamples==0 and scarce.lowestQuantity==2 and not scarce.nextSampleAt)
assert(scarce.reason:find("ten listed units",1,true))
local empty = model.Score(book({}), {}, context)
assert(empty.decision=="pass" and not empty.lowestPrice and empty.savedSamples==0)
assert(empty.reason:find("No buyouts",1,true))

local vendorContext = {now=now, budget=10000, trialUnits=20, vendor=100, minProfit=100,
  deposit=function() error("vendor plan tried to quote a listing deposit") end}
local cheap = book({level(30,2), level(60,2), level(90,1), level(100,20)})
local vendor = model.Score(cheap, {}, vendorContext)
assert(vendor.decision=="vendor" and vendor.samples==0 and vendor.savedSamples==1)
assert(vendor.quantity==5 and vendor.cost==270 and vendor.maxUnitPrice==90)
assert(vendor.vendorPrice==100 and vendor.vendorProceeds==500 and vendor.net==230)
assert(not vendor.deposit and not vendor.target and vendor.observedAt==now)
vendorContext.budget = 220
vendor = model.Score(cheap, {}, vendorContext)
assert(vendor.decision=="vendor" and vendor.quantity==4 and vendor.cost==180 and vendor.net==220)
vendorContext.budget, vendorContext.trialUnits = 10000, 2
vendor = model.Score(cheap, {}, vendorContext)
assert(vendor.quantity==2 and vendor.net==140)
vendorContext.heldUnits = 1
assert(model.Score(cheap, {}, vendorContext).decision=="watch")
vendorContext.heldUnits = nil
vendorContext.alreadyTracked = true
assert(model.Score(cheap, {}, vendorContext).decision=="pass")
vendorContext.alreadyTracked = nil
cheap.hasOwn = true
assert(model.Score(cheap, {}, vendorContext).decision=="pass")
cheap.hasOwn = nil
vendorContext.vendor = nil
assert(model.Score(cheap, {}, vendorContext).decision=="watch")
vendorContext.vendor = 100
assert(model.Score(book(cheap.levels, 91), {}, vendorContext).decision=="watch")
assert(model.Score(book(cheap.levels, 0, false), {}, vendorContext).decision=="watch")
assert(model.Score(book({level(100,20)}), {}, vendorContext).decision=="watch")
vendorContext.deposit = function() return 5 end
local moving = book({level(30,2), level(1000,20)})
assert(model.Score(moving, history, vendorContext).decision=="buy", "vendor line hid the better resale plan")
vendorContext.vendor = 1000
assert(model.Score(moving, history, vendorContext).decision=="vendor", "higher merchant net did not win")
""")
print("Auction model evidence, exposure, depth cost, and trial sizing passed.")
