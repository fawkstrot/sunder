"""Forever commodity reader contract against asynchronous native-event fixtures."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


lua = LuaRuntime(unpack_returned_tuples=True)
source = (Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder/Modules/AuctionReader.lua").read_text(encoding="utf-8-sig")
lua.execute('Core = {}; assert(loadstring(...))("Sunder", {Core})', source)
lua.execute('''
local reader = Core.AuctionReader
assert(not reader:Available())

local clock, timers = 0, {}
local build = 16001
function GetBuildInfo() return "1.60.1", "71037", "Nov 2026", build end
function GetTime() return clock end
function GetServerTime() return 1000 + math.floor(clock) end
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

function CreateFrame()
  local frame = {events = {}}
  function frame:SetScript(script, callback) self[script] = callback end
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterAllEvents() self.events = {} end
  return frame
end

local function fire(event, ...)
  local frame = reader.frame
  if frame.events[event] then frame:OnEvent(event, ...) end
end

local shown, ready, dialog = false, false, false
local calls, books, completed = {}, {}, {}
local sourceBooks, full, cache = {}, {}, {[17] = true, [22] = true, [23] = false}
Enum = {AuctionHouseSortOrder = {Price = 0}}
AuctionHouseSearchContext = {BuyCommodities = 2}
AuctionHouseFrame = {
  IsShown = function() return shown end,
  DialogOverlay = {IsShown = function() return dialog end},
}
function AuctionHouseFrame:SelectBrowseResult(result)
  calls[#calls + 1] = {"select", result.itemKey.itemID, result.minPrice}
end
function AuctionHouseFrame:QueryItem(context, itemKey)
  assert(context == AuctionHouseSearchContext.BuyCommodities)
  calls[#calls + 1] = {"native query", itemKey.itemID}
end

local function protected() error("Scan or handoff attempted to mutate a trade") end
C_AuctionHouse = {
  MakeItemKey = function(id) return {itemID = id} end,
  GetItemKeyInfo = function(key)
    if cache[key.itemID] then return {isCommodity = key.itemID ~= 22} end
  end,
  IsThrottledMessageSystemReady = function() return ready end,
  SendSearchQuery = function(key, sorts, separateOwned)
    assert(ready and sorts[1].sortOrder == 0 and not separateOwned)
    calls[#calls + 1] = {"search", key.itemID}
  end,
  RequestMoreCommoditySearchResults = function(id)
    assert(ready and not full[id])
    calls[#calls + 1] = {"page", id}
  end,
  HasSearchResults = function(key) return sourceBooks[key.itemID] ~= nil end,
  HasFullCommoditySearchResults = function(id) return full[id] end,
  GetNumCommoditySearchResults = function(id) return #sourceBooks[id] end,
  GetCommoditySearchResultInfo = function(id, index) return sourceBooks[id][index] end,
  StartCommoditiesPurchase = protected, ConfirmCommoditiesPurchase = protected,
  PlaceBid = protected, PostCommodity = protected, PostItem = protected, CancelAuction = protected,
}

local function onBook(id, book, reason) books[#books + 1] = {id = id, book = book, reason = reason} end
local function onDone(reason) completed[#completed + 1] = reason or "complete" end
local function row(id, price, quantity, ownerItems, accountOwned)
  return {itemID = id, unitPrice = price, quantity = quantity, numOwnerItems = ownerItems or 0,
    containsAccountItem = accountOwned}
end

assert(reader:Available())
build = 120001
assert(not reader:Available())
build = 16001
assert(not reader:Start({17}, onBook, onDone))
shown = true
assert(reader:Start({17, 17, 22}, onBook, onDone))
assert(not reader:Start({17}, onBook, onDone))
advance(1)
assert(#calls == 0)
ready = true
advance(0.25)
assert(#calls == 1 and calls[1][1] == "search" and calls[1][2] == 17)

sourceBooks[17] = {row(17, 75, 10, 2)}
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 22)
fire("COMMODITY_SEARCH_RESULTS_ADDED", 17)
assert(#books == 0 and #calls == 1)
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 17)
-- Native readiness alone cannot authorize a second query inside 750 ms.
advance(0.5)
assert(#calls == 1 and #books == 0, "reader paged before the query interval")
ready = false
advance(1)
assert(#calls == 1 and #books == 0)
ready = true
advance(0.25)
assert(#calls == 2 and calls[2][1] == "page")
fire("COMMODITY_SEARCH_RESULTS_ADDED", 17)
assert(#books == 0)

sourceBooks[17][2] = row(17, 75, 7)
sourceBooks[17][3] = row(17, 80, 6, 0, true)
sourceBooks[17][4] = row(17, 100, 3)
full[17] = true
fire("COMMODITY_SEARCH_RESULTS_ADDED", 17)
assert(#books == 1 and books[1].id == 17 and books[1].reason == nil)
local book = books[1].book
assert(book.complete and book.observedAt == GetServerTime() and book.hasOwn and book.ownQuantity == 2)
assert(#book.levels == 2 and book.levels[1].unitPrice == 75 and book.levels[1].quantity == 15)
assert(book.levels[2].unitPrice == 100 and book.levels[2].quantity == 3)
advance(1)
assert(#books == 2 and books[2].id == 22 and not books[2].book and #calls == 2)
assert(completed[1] == "complete" and not next(reader.frame.events))

assert(reader:Start({23}, onBook, onDone))
advance(0.5)
assert(#calls == 2)
cache[23] = true
advance(0.5)
assert(#calls == 3 and calls[3][2] == 23)
reader:Cancel()
sourceBooks[23], full[23] = {row(23, 20, 5)}, true
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 23)
assert(#books == 2 and #completed == 1 and not next(reader.frame.events))

-- GetServerTime can include a fractional part. Books use whole epoch seconds.
function GetServerTime() return 1000 + math.floor(clock) + .875 end
assert(reader:Start({23}, onBook, onDone))
advance(1)
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 23)
assert(#calls == 3 and #books == 2)
advance(5)
assert(#calls == 4 and calls[4][2] == 23)
fire("COMMODITY_SEARCH_RESULTS_UPDATED", 23)
advance(0)
assert(books[3].book.levels[1].quantity == 5 and completed[2] == "complete")
assert(books[3].book.observedAt==math.floor(GetServerTime()), "reader stored a fractional observation")

dialog = true
assert(not reader:OpenItem(23) and not reader:Start({23}, onBook, onDone) and #calls == 4)
dialog = false
local quantity
AuctionHouseFrame.CommoditiesBuyFrame = {IsShown = function() return true end,
  BuyDisplay = {GetItemID = function() return 23 end,
    SetQuantitySelected = function(_, count) quantity = count end}}
assert(reader:OpenItem(23, 3))
assert(calls[5][1] == "select" and calls[5][2] == 23 and calls[5][3] == 20)
assert(calls[6][1] == "native query" and calls[6][2] == 23)
assert(quantity == 3)
assert(not reader:OpenItem(22) and not reader:OpenItem(-1) and #calls == 6)

assert(reader:Start({17}, onBook, onDone))
shown = false
fire("AUCTION_HOUSE_CLOSED")
advance(1)
assert(#completed == 3 and completed[3]:match("closed") and #calls == 6)
assert(not reader:OpenItem(23) and not next(reader.frame.events))

shown = true
assert(reader:Start({17}, onBook, onDone))
dialog = true
advance(1)
assert(#completed == 4 and completed[4]:match("native auction") and #calls == 6)

dialog = false
assert(not reader:OpenSale(23, 3, 100) and #calls == 6)
local carried = {[1] = {itemID = 23, isLocked = true}, [2] = {itemID = 22}, [3] = {itemID = 23}}
local selected, draftedQuantity, draftedPrice
local availableUnits, liveMaximum = 5, 5
local allowExactPrice, userCommodityDraft, userItemDraft, userTokenDraft = true
C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
  GetContainerItemInfo = function(bag, slot) if bag == 0 then return carried[slot] end end,
}
ItemLocation = {CreateFromBagAndSlot = function(_, bag, slot)
  return {bag = bag, slot = slot, IsValid = function() return carried[slot] ~= nil end}
end}
C_Item = {GetItemID = function(location) return carried[location.slot].itemID end}
Enum.ItemCommodityStatus = {Commodity = 2}
C_AuctionHouse.IsSellItemValid = function(location, showError)
  assert(location.slot ~= 1 and showError == false)
  return true
end
C_AuctionHouse.GetItemCommodityStatus = function(location)
  return C_Item.GetItemID(location) == 23 and Enum.ItemCommodityStatus.Commodity or 1
end
C_AuctionHouse.GetAvailablePostCount = function() return availableUnits end
AuctionHouseFrame.CommoditiesSellFrame = {
  IsShown = function() return selected ~= nil end,
  GetItem = function() return userCommodityDraft or selected end,
  GetMaxQuantity = function() return liveMaximum end,
  GetQuantity = function() return draftedQuantity end,
  GetUnitPrice = function() return draftedPrice end,
  QuantityInput = {SetQuantity = function(_, n) draftedQuantity = n end},
  PriceInput = {SetAmount = function(_, n) draftedPrice = allowExactPrice and n or 100 end},
  UpdatePostState = function() calls[#calls + 1] = {"update sale"} end,
  SetDuration = protected, StartPost = protected, ConfirmPost = protected,
}
AuctionHouseFrame.ItemSellFrame = {GetItem = function() return userItemDraft end}
AuctionHouseFrame.WoWTokenSellFrame = {GetItem = function() return userTokenDraft end}
function AuctionHouseFrame:SetPostItem(location)
  assert(location.slot == 3)
  selected = location
  calls[#calls + 1] = {"stage sale", C_Item.GetItemID(location)}
end

userCommodityDraft = {}
assert(not reader:OpenSale(23, 3, 99))
userCommodityDraft, userItemDraft = nil, {}
assert(not reader:OpenSale(23, 3, 99))
userItemDraft, userTokenDraft = nil, {}
assert(not reader:OpenSale(23, 3, 99))
userTokenDraft = nil
assert(not reader:OpenSale(23, 0, 99) and not reader:OpenSale(23, 6, 99) and #calls == 6)
assert(not reader:OpenSale(22, 1, 99) and #calls == 6)

liveMaximum = 2
assert(not reader:OpenSale(23, 3, 99) and #calls == 7 and not draftedQuantity and not draftedPrice)
selected, liveMaximum = nil, 5
allowExactPrice = false
assert(not reader:OpenSale(23, 3, 99) and draftedPrice == 100 and #calls == 9)
selected, allowExactPrice = nil, true
assert(reader:OpenSale(23, 3, 99) and draftedQuantity == 3 and draftedPrice == 99 and #calls == 11)
''')
