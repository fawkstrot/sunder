local Core = unpack(select(2, ...))
local Model = {}
Core.AuctionModel = Model

Model.VERSION = 2
-- Supply useful names even before the item cache has been populated.
Model.DefaultWatchlist, Model.DefaultNames = {}, {}
for i, item in ipairs({
  {2592, "Wool Cloth"}, {4306, "Silk Cloth"}, {4338, "Mageweave Cloth"},
  {2772, "Iron Ore"}, {3575, "Iron Bar"}, {3858, "Mithril Ore"}, {3860, "Mithril Bar"},
  {4234, "Heavy Leather"}, {2452, "Swiftthistle"}, {3355, "Wild Steelbloom"}, {15992, "Dense Blasting Powder"},
}) do
  Model.DefaultWatchlist[i], Model.DefaultNames[item[1]] = item[1], item[2]
end

local BASIS_POINTS = 10000
local MAX_TRADE_UNITS = 40
local COLD_START_UNITS = 5
local MAX_PRICE_LEVELS = 1000
local MAX_BOOK_AGE = 90
Model.BookAge = MAX_BOOK_AGE
local HISTORY_DEPTH = 10
local OBSERVATION_INTERVAL = 20 * 60
local HISTORY_AGE = 14 * 24 * 60 * 60
local HISTORY_LIMIT = 48
local MIN_SAMPLES = 3
local MIN_COMPLETED_TRIALS = 3
local MIN_PROFIT = 100

local function integer(value, minimum)
  return type(value) == "number" and value < math.huge and value >= minimum and value % 1 == 0
end

local function usableBook(book, now)
  return type(book) == "table" and book.complete == true and integer(now, 0)
    and integer(book.observedAt, 0) and book.observedAt <= now and now - book.observedAt <= MAX_BOOK_AGE
end

local function orderedLevels(book)
  local levels = book.levels
  if type(levels) ~= "table" or #levels > MAX_PRICE_LEVELS then return end

  local byPrice, ordered = {}, {}
  for _, level in ipairs(levels) do
    if type(level) ~= "table" or not integer(level.unitPrice, 1) or not integer(level.quantity, 1) then return end
    local price = level.unitPrice
    if not byPrice[price] then
      byPrice[price] = {unitPrice=price, quantity=0}
      ordered[#ordered + 1] = byPrice[price]
    end
    byPrice[price].quantity = byPrice[price].quantity + level.quantity
  end
  table.sort(ordered, function(a, b) return a.unitPrice < b.unitPrice end)
  return ordered
end

local function depthPrice(levels, quantity, start)
  for index = start or 1, #levels do
    local level = levels[index]
    quantity = quantity - level.quantity
    if quantity <= 0 then return level.unitPrice end
  end
end

local function sampleInRange(sample, from, before)
  return type(sample) == "table" and integer(sample.time, from) and sample.time < before and integer(sample.price, 1)
end

function Model.Observe(history, book, now)
  if type(history) ~= "table" or not usableBook(book, now) or book.hasOwn
    or (integer(book.ownQuantity, 1)) then return false end

  local levels = orderedLevels(book)
  local price = levels and depthPrice(levels, HISTORY_DEPTH)
  if not price then return false end

  local observedAt = book.observedAt
  local last = history[#history]
  if sampleInRange(last, observedAt - HISTORY_AGE, observedAt + 1)
    and observedAt - last.time < OBSERVATION_INTERVAL then return false end
  while #history > 0
    and (#history >= HISTORY_LIMIT or not sampleInRange(history[1], observedAt - HISTORY_AGE, observedAt)) do
    table.remove(history, 1)
  end
  history[#history + 1] = {time=observedAt, price=price}
  return true
end

local function priorPrices(history, observedAt)
  local prices, latest = {}, nil
  if type(history) == "table" then
    for index = math.max(1, #history - HISTORY_LIMIT + 1), #history do
      local sample = history[index]
      if sampleInRange(sample, observedAt - HISTORY_AGE, observedAt + 1) then
        latest = math.max(latest or sample.time, sample.time)
        if sample.time < observedAt then prices[#prices + 1] = sample.price end
      end
    end
  end
  table.sort(prices)
  return prices, latest
end

local function unitLimit(context)
  local configured = integer(context.trialUnits, 1) and math.min(MAX_TRADE_UNITS, context.trialUnits) or COLD_START_UNITS
  local experience = context.experience or {}
  local confirmed = experience.completed
  local cap = COLD_START_UNITS
  if integer(confirmed, MIN_COMPLETED_TRIALS) and integer(experience.fastSold, 0) then
    cap = math.floor(experience.fastSold / confirmed)
    if integer(experience.fastUnits, 1) and experience.fastSold * 100 >= experience.fastUnits * 85 then cap = cap + 1 end
    cap = math.max(1, cap)
  end
  local recentLosses = integer(experience.settled, MIN_COMPLETED_TRIALS)
    and type(experience.realized) == "number" and experience.realized <= 0
  if recentLosses then
    cap = math.min(cap, 2)
  elseif not integer(experience.profitable, MIN_COMPLETED_TRIALS) then
    cap = math.min(cap, COLD_START_UNITS)
  end
  local held = integer(context.heldUnits, 0) and context.heldUnits or 0
  return math.max(0, math.min(cap, configured) - held), math.max(0, COLD_START_UNITS - held), recentLosses
end

local function proceeds(unitPrice, feeBps)
  return math.floor(unitPrice * (BASIS_POINTS - feeBps) / BASIS_POINTS)
end

local function estimate(levels, options)
  local best, cost, levelIndex, used = nil, 0, 1, 0
  local sawExit, sawEdge, sawDeposit = false, false, false
  local stressPrice = math.min(levels[1].unitPrice, options.lowerReference)
  for units = 1, options.cap do
    local level = levels[levelIndex]
    if not level then break end
    cost = cost + level.unitPrice
    if cost > options.budget then break end
    used = used + 1
    if used == level.quantity then
      levelIndex = levelIndex + 1
      used = 0
    end

    -- Matching the cheapest remaining price keeps the plan useful without assuming other listings disappear.
    local nextLevel = levels[levelIndex]
    local target = nextLevel and math.min(nextLevel.unitPrice, options.reference)
    local supportedSize = units <= options.unprovenCap or options.observedPrice and target and target <= options.observedPrice
    if target and target > level.unitPrice and supportedSize then
      local support = depthPrice(levels, used + HISTORY_DEPTH, levelIndex)
      if support and support * 100 <= options.reference * 120 then
        sawExit = true
        local netPerUnit = proceeds(target, options.feeBps)
        local net = units * netPerUnit - cost
        if net >= options.minProfit then
          sawEdge = true
          local deposit = type(options.deposit) == "function" and options.deposit(units)
          if integer(deposit, 0) then
            sawDeposit = true
            if cost + deposit <= options.budget and (not best or net > best.net) then
              local stress = units * proceeds(stressPrice, options.feeBps) - cost - deposit
              local maxLoss = options.maxLoss
              if not maxLoss or stress >= -maxLoss then
                best = {
                  decision="buy", reason=options.reason,
                  quantity=units, cost=cost, target=target, maxUnitPrice=level.unitPrice, net=net,
                  deposit=deposit, stress=stress, stressPrice=stressPrice,
                  -- Until the entire lot sells, budget for the deposit to remain outstanding.
                  cashBreakEven=math.min(units, math.ceil((cost + deposit) / netPerUnit)),
                  vendorStress=options.vendor and units * options.vendor - cost - deposit or nil,
                }
              end
            end
          end
        end
      end
    end
  end
  return best, sawExit, sawEdge, sawDeposit
end

local function vendorPlan(levels, cap, budget, price, minProfit)
  if not price or levels[1].unitPrice >= price then return end
  local quantity, cost, ceiling = 0, 0, nil
  for _, level in ipairs(levels) do
    if level.unitPrice >= price or quantity >= cap then break end
    local units = math.min(level.quantity, cap - quantity, math.floor((budget - cost) / level.unitPrice))
    if units <= 0 then break end
    quantity = quantity + units
    cost = cost + units * level.unitPrice
    ceiling = level.unitPrice
    if units < level.quantity then break end
  end
  local payout = quantity * price
  if payout - cost < minProfit then return end
  return {
    decision="vendor", reason="A merchant pays more than this lot costs.",
    quantity=quantity, cost=cost, maxUnitPrice=ceiling, vendorPrice=price, vendorProceeds=payout, net=payout-cost,
  }
end

local function withPlan(result, plan)
  for field, value in pairs(plan) do result[field] = value end
  return result
end

function Model.Score(book, history, context)
  if not usableBook(book, context.now) then
    return {decision="watch", reason="Waiting for a fresh, complete price search."}
  end
  local levels = orderedLevels(book)
  if not levels then return {decision="watch", reason="The price search was incomplete."} end
  local prices, latest = priorPrices(history, book.observedAt)
  local samples = #prices
  local lowest, following = levels[1], levels[2]
  local currentDepthPrice = depthPrice(levels, HISTORY_DEPTH)
  local own = book.hasOwn or integer(book.ownQuantity, 1)
  local sampleNow = currentDepthPrice and not own and (not latest or book.observedAt - latest >= OBSERVATION_INTERVAL)
  local savedSamples = math.min(HISTORY_LIMIT, samples + ((latest == book.observedAt or sampleNow) and 1 or 0))
  local baseline = samples >= MIN_SAMPLES and prices[math.ceil(samples * 0.35)] or nil
  local result = {
    decision="pass", reason="The discount is too small after fees.", observedAt=book.observedAt,
    samples=samples, savedSamples=savedSamples, sampleGoal=MIN_SAMPLES, baseline=baseline,
    lowestPrice=lowest and lowest.unitPrice, lowestQuantity=lowest and lowest.quantity,
    nextPrice=following and following.unitPrice, nextQuantity=following and following.quantity,
    depthPrice=currentDepthPrice,
  }
  if savedSamples < MIN_SAMPLES and currentDepthPrice and not own then
    result.nextSampleAt = (sampleNow and book.observedAt or latest) + OBSERVATION_INTERVAL
  end
  if own then
    result.reason = "You already have this item listed."
    return result
  end
  if context.alreadyTracked then
    result.reason = "Finish the existing trial before buying more of this item."
    return result
  end
  if not lowest then
    result.reason = "No buyouts are available."
    return result
  end
  local cap, unprovenCap, recentLosses = unitLimit(context)
  if cap == 0 then
    result.reason = "Your current inventory fills the suggested lot."
    return result
  end
  if not integer(context.budget, lowest.unitPrice) then
    result.reason = "The cheapest unit exceeds the remaining budget."
    return result
  end
  local vendor = integer(context.vendor, 1) and context.vendor or nil
  local minProfit = integer(context.minProfit, 0) and math.max(1, context.minProfit) or MIN_PROFIT
  local merchant = vendorPlan(levels, cap, context.budget, vendor, minProfit)
  if not baseline then
    if merchant then return withPlan(result, merchant) end
    result.decision = "watch"
    result.reason = currentDepthPrice and "Learning the usual asking price." or "Need at least ten listed units to sample a price."
    return result
  elseif lowest.unitPrice >= baseline then
    if merchant then return withPlan(result, merchant) end
    result.reason = "The cheapest unit is at or above the tracked price."
    return result
  end

  local feeBps = integer(context.feeBps, 0) and math.min(context.feeBps, BASIS_POINTS) or 500
  local experience = context.experience or {}
  local reason = integer(experience.completed, MIN_COMPLETED_TRIALS)
    and "Lot size follows your completed trials." or "Small trial based on observed asking prices."
  if recentLosses then reason = "Smaller trial after recent recorded losses." end
  local best, sawExit, sawEdge, sawDeposit = estimate(levels, {
    reference=baseline, lowerReference=prices[math.ceil(samples * 0.20)],
    reason=reason, cap=cap, budget=context.budget, feeBps=feeBps, deposit=context.deposit,
    unprovenCap=unprovenCap, observedPrice=integer(experience.minPrice, 1) and experience.minPrice or nil,
    minProfit=minProfit,
    maxLoss=integer(context.maxLoss, 0) and context.maxLoss or nil,
    vendor=vendor,
  })
  if merchant and (not best or merchant.net >= best.net) then best = merchant end
  if best then return withPlan(result, best) end
  if not sawExit then
    result.decision, result.reason = "watch", "A small purchase leaves cheaper stock or too little price support."
  elseif sawEdge and not sawDeposit then
    result.decision, result.reason = "watch", "Waiting for the game's listing deposit quote."
  elseif sawEdge then
    result.reason = "The purchase and deposit exceed the budget or loss limit."
  end
  return result
end
