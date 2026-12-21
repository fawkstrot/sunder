local Core = unpack(select(2, ...))
local Ledger = {}
Core.AuctionLedger = Ledger

local MAX_LOTS = 100
local MAX_QUANTITY = 100000
local MAX_COPPER = 9000000000000
local FAST_WINDOW = 8 * 60 * 60
local HISTORY_WINDOW = 14 * 24 * 60 * 60
local DURATIONS = {[2] = true, [8] = true, [24] = true}

local function integer(value, lower, upper)
  return type(value) == "number" and value >= lower and value <= upper and value == math.floor(value)
end

local function copper(value, minimum)
  return integer(value, minimum or 0, MAX_COPPER)
end

local function validTime(now)
  return integer(now, 0, 9000000000)
end

local function savedLots(store)
  return type(store) == "table" and type(store.lots) == "table" and store.lots or nil
end

local function findLot(store, id, now)
  if validTime(now) then
    for _, lot in ipairs(savedLots(store) or {}) do
      if lot.id == id and now >= lot.updatedAt then return lot end
    end
  end
end

local function apportionedCost(lot, quantity)
  local whole = math.floor(lot.cost / lot.quantity)
  local remainder = lot.cost - whole * lot.quantity
  return whole * quantity + math.floor(remainder * quantity / lot.quantity)
end

local function updateTotals(lot, now)
  lot.updatedAt = now
  lot.costBasis = lot.cost - apportionedCost(lot, lot.quantity - lot.remaining)
  lot.realized = lot.net + lot.liquidation - (lot.cost - lot.costBasis) - lot.lostDeposit
  lot.cash = lot.net + lot.liquidation + lot.returnedDeposit - lot.cost - lot.depositPaid
end

local function finishListing(lot, now)
  local listing = lot.listing
  lot.lostDeposit = lot.lostDeposit + listing.deposit - listing.returned
  if not lot.firstListing then
    lot.firstListing = {
      quantity = listing.quantity,
      sold = listing.sold,
      fastSold = listing.fastSold,
      unitPrice = listing.unitPrice,
      durationHours = listing.durationHours,
      postedAt = listing.postedAt,
      closedAt = now,
    }
  end
  lot.listing = nil
  lot.state = lot.remaining > 0 and "held" or "closed"
end

function Ledger.Lots(store)
  return savedLots(store) or {}
end

function Ledger.Open(store, itemID, quantity, costCopper, now)
  if type(store) ~= "table" or not integer(itemID, 1, 2147483647) or
    not integer(quantity, 1, MAX_QUANTITY) or not copper(costCopper, 1) or not validTime(now) then
    return nil, "Enter the item, quantity and total you paid."
  end

  local lots = savedLots(store) or {}
  local nextID, discard = 1, nil
  for index, lot in ipairs(lots) do
    if lot.itemID == itemID and lot.state ~= "closed" then
      return nil, "Finish recording the existing lot for this item first."
    end
    nextID = math.max(nextID, lot.id + 1)
    if lot.state == "closed" then discard = index end
  end
  if #lots >= MAX_LOTS then
    if not discard then return nil, "Close an open lot before recording another purchase." end
    table.remove(lots, discard)
  end

  if integer(store.nextLotID, 1, 9000000000) then
    nextID = math.max(nextID, store.nextLotID)
  end
  local lot = {
    id = nextID,
    itemID = itemID,
    quantity = quantity,
    cost = costCopper,
    openedAt = now,
    state = "held",
    remaining = quantity,
    sold = 0,
    net = 0,
    liquidation = 0,
    depositPaid = 0,
    returnedDeposit = 0,
    lostDeposit = 0,
  }
  updateTotals(lot, now)
  table.insert(lots, 1, lot)
  store.lots = lots
  store.nextLotID = nextID + 1
  return lot
end

function Ledger.Post(store, id, quantity, unitPrice, depositCopper, durationHours, now)
  local lot = findLot(store, id, now)
  if not lot or lot.state ~= "held" then return nil, "Choose a lot you still hold." end
  if quantity ~= lot.remaining then return nil, "Record a listing for all remaining units in this lot." end
  if not copper(unitPrice, 1) or unitPrice > math.floor(MAX_COPPER / quantity) or
    not copper(depositCopper) or lot.depositPaid > MAX_COPPER - depositCopper or not DURATIONS[durationHours] then
    return nil, "Enter the posted unit price, total deposit and listing duration."
  end
  lot.listing = {
    quantity = quantity,
    unitPrice = unitPrice,
    deposit = depositCopper,
    durationHours = durationHours,
    postedAt = now,
    sold = 0,
    net = 0,
    returned = 0,
    fastSold = 0,
  }
  lot.state = "listed"
  lot.depositPaid = lot.depositPaid + depositCopper
  updateTotals(lot, now)
  return lot
end

function Ledger.Sale(store, id, quantity, netSaleCopper, returnedDepositCopper, now, paidAt)
  local lot = findLot(store, id, now)
  local listing = lot and lot.listing
  if not listing then return nil, "Choose an active listing for this lot." end
  local sellable = listing.quantity - (listing.returnedUnits or 0)
  if not integer(quantity, listing.sold, sellable) or
    not copper(netSaleCopper, listing.net) or not integer(returnedDepositCopper, listing.returned, listing.deposit) then
    return nil, "Enter cumulative paid sales and the deposit returned for this listing."
  end

  local addedUnits = quantity - listing.sold
  local addedNet = netSaleCopper - listing.net
  local addedDeposit = returnedDepositCopper - listing.returned
  if addedUnits == 0 and addedNet == 0 and addedDeposit == 0 then return lot end
  if addedUnits == 0 or addedNet <= 0 or addedNet > listing.unitPrice * addedUnits or lot.net > MAX_COPPER - addedNet then
    return nil, "The sale totals must match the new units sold and the posted unit price."
  end

  listing.sold, listing.net, listing.returned = quantity, netSaleCopper, returnedDepositCopper
  local availableAt = validTime(paidAt) and paidAt >= listing.postedAt and paidAt <= now and paidAt or now
  if availableAt - listing.postedAt <= FAST_WINDOW then listing.fastSold = listing.fastSold + addedUnits end
  lot.sold = lot.sold + addedUnits
  lot.remaining = lot.remaining - addedUnits
  lot.net = lot.net + addedNet
  lot.returnedDeposit = lot.returnedDeposit + addedDeposit
  if lot.remaining == 0 then finishListing(lot, now) end
  updateTotals(lot, now)
  return lot
end

function Ledger.Close(store, id, lostDepositCopper, now)
  local lot = findLot(store, id, now)
  local listing = lot and lot.listing
  if not listing then return nil, "Choose the listing that expired or was cancelled." end
  if listing.returnedUnits and listing.returnedUnits ~= lot.remaining then
    return nil, "Record the remaining paid sales before closing the returned listing."
  end
  if lostDepositCopper ~= nil and lostDepositCopper ~= listing.deposit - listing.returned then
    return nil, "The lost deposit must match the portion that has not been returned."
  end
  finishListing(lot, now)
  updateTotals(lot, now)
  return lot
end

function Ledger.Settle(store, id, proceedsCopper, now)
  local lot = findLot(store, id, now)
  if not lot or lot.state ~= "held" then return nil, "Choose a held lot after its listing has closed." end
  if not copper(proceedsCopper) then return nil, "Enter the total actually received for the remainder." end
  lot.liquidation = proceedsCopper
  lot.remaining = 0
  lot.state = "closed"
  updateTotals(lot, now)
  return lot
end

function Ledger.Exposure(store, itemID)
  local committed, itemUnits = 0, 0
  for _, lot in ipairs(Ledger.Lots(store)) do
    if lot.state ~= "closed" then
      committed = committed + lot.costBasis
      if lot.listing then committed = committed + lot.listing.deposit - lot.listing.returned end
      if lot.itemID == itemID then itemUnits = itemUnits + lot.remaining end
    end
  end
  return committed, itemUnits
end

function Ledger.Summary(store, itemID, now, durationHours)
  local summary = {completed = 0, sold = 0, purchased = 0, fastSold = 0, fastUnits = 0,
    settled = 0, profitable = 0, realized = 0}
  if not validTime(now) then return summary end
  for _, lot in ipairs(Ledger.Lots(store)) do
    local listing = lot.firstListing
    if lot.itemID == itemID and listing and (durationHours == nil or listing.durationHours == durationHours) and
      now >= listing.closedAt and now - listing.postedAt <= HISTORY_WINDOW then
      summary.completed = summary.completed + 1
      summary.sold = summary.sold + listing.sold
      summary.purchased = summary.purchased + listing.quantity
      summary.fastSold = summary.fastSold + listing.fastSold
      summary.fastUnits = summary.fastUnits + listing.quantity
      if listing.fastSold > 0 then
        summary.minPrice = math.min(summary.minPrice or listing.unitPrice, listing.unitPrice)
      end
      if lot.state == "closed" then
        summary.settled = summary.settled + 1
        summary.realized = summary.realized + lot.realized
        if lot.realized > 0 then summary.profitable = summary.profitable + 1 end
      end
    end
  end
  return summary
end
