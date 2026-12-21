local Core = unpack(select(2, ...))
local Auctions = Core:GetModule("Auctions")
local Ledger = Core.AuctionLedger

local Trades = {}
Core.AuctionTrades = Trades

local DURATIONS = {2, 8, 24}
local BUY_WINDOW = 30
local ARM_WINDOW = 120
local POST_WINDOW = 20
local OWNED_LIMIT = 500
local MONEY_WAIT = 2

local function integer(value, minimum)
  return type(value) == "number" and value >= minimum and value < math.huge and value % 1 == 0
end

local function after(delay, callback)
  C_Timer.After(delay, callback)
end

local function ownedAuctions()
  if not (C_AuctionHouse.GetOwnedAuctions and C_AuctionHouse.HasFullOwnedAuctionResults) then return end
  local rows = C_AuctionHouse.GetOwnedAuctions()
  if type(rows) == "table" and #rows <= OWNED_LIMIT then
    return rows, C_AuctionHouse.HasFullOwnedAuctionResults()
  end
end

local function itemName(itemID)
  if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(itemID) end
end

local function uniqueOwnedItem(rows, itemID, auctionID)
  local name = itemName(itemID)
  if not name then return false end
  for _, row in ipairs(rows) do
    if row.auctionID ~= auctionID then
      local otherID = row.itemKey and row.itemKey.itemID
      local otherName = otherID and itemName(otherID)
      if not otherName or otherID == itemID or otherName == name then return false end
    end
  end
  return true
end

function Trades:IsBusy()
  local now = GetTime and GetTime() or 0
  return now < (self.buyBusyUntil or 0) or now < (self.postBusyUntil or 0)
end

function Trades:ForgetBuy()
  self.armed, self.quote = nil, nil
end

function Trades:OnHouseClosed(disabling)
  local now = GetTime and GetTime() or 0
  self.epoch = (self.epoch or 0) + 1
  self.armed, self.buyBusyUntil, self.postBusyUntil = nil, nil, nil
  local quote, post = self.quote, self.post
  if not disabling and quote and quote.confirmedAt and now <= quote.expires then
    quote.houseClosed = true
  else
    self.quote = nil
  end
  if not disabling and post and now <= post.expires then
    post.houseClosed = true
  else
    self.post = nil
  end
end

function Trades:ArmBuy(itemID, market)
  self:ForgetBuy()
  if self.enabled and market and integer(itemID, 1) then
    self.armed = {itemID = itemID, market = market, expires = GetTime() + ARM_WINDOW}
  end
end

function Trades:StartBuy(itemID, quantity)
  local now = GetTime()
  self.buyBusyUntil = now + BUY_WINDOW
  self.quote = nil
  local armed = self.armed
  if armed and armed.itemID == itemID and now <= armed.expires and integer(quantity, 1)
      and Auctions:TrackedMarket() == armed.market then
    self.quote = {armed = armed, quantity = quantity, startedAt = now, expires = now + BUY_WINDOW}
  else
    self.armed = nil
  end
end

function Trades:OnPrice(total)
  if not integer(total, 1) or not self.armed then return end
  local eventTime, moneyBefore = GetTime(), GetMoney()
  local quote, armed = self.quote, self.armed
  -- A native result can arrive before the Start post-hook returns.
  after(0, function()
    local current = self.quote
    if not current or current.armed ~= armed or eventTime > current.expires
        or (current.confirmedAt and current.confirmedAt < eventTime) then return end
    if current == quote or (current.startedAt >= eventTime and current.startedAt - eventTime <= 0.05) then
      current.total, current.moneyBefore = total, moneyBefore
    end
  end)
end

function Trades:ConfirmBuy(itemID, quantity)
  local quote = self.quote
  local now = GetTime()
  if quote and not quote.confirmedAt and quote.armed.itemID == itemID and quote.quantity == quantity
      and now <= quote.expires then
    quote.confirmedAt = now
    quote.expires = now + BUY_WINDOW
    self.buyBusyUntil = quote.expires
  end
end

function Trades:OnPurchased(itemID, quantity)
  local quote = self.quote
  if not quote or quote.purchasedAt or itemID ~= quote.armed.itemID or quantity ~= quote.quantity then return end
  quote.purchasedAt = GetTime()
  after(0, function() self:VerifyPurchase(quote) end)
end

function Trades:VerifyPurchase(quote)
  if self.quote ~= quote or not quote.confirmedAt or not quote.total or GetTime() > quote.expires then return end
  local market = Auctions:TrackedMarket()
  if market ~= quote.armed.market and not (quote.houseClosed and not market) then return end
  if integer(quote.moneyBefore, quote.total) and quote.moneyBefore - GetMoney() == quote.total then
    self:ForgetBuy()
    self.buyBusyUntil = nil
    Auctions:RecordObservedPurchase(quote.armed.market, quote.armed.itemID, quote.quantity, quote.total)
  elseif GetTime() <= quote.purchasedAt + MONEY_WAIT then
    after(0.25, function() self:VerifyPurchase(quote) end)
  else
    self:ForgetBuy()
  end
end

function Trades:CancelBuy()
  self.buyBusyUntil = nil
  local quote = self.quote
  if not quote then return end
  -- Blizzard also cancels its quote when hiding a dialog after a successful buy.
  after(0, function()
    if self.quote == quote and not quote.confirmedAt then self.quote = nil end
  end)
end

local function trackedLot(market, itemID, quantity)
  for _, lot in ipairs(Ledger.Lots(market.ledger)) do
    if lot.state == "held" and lot.itemID == itemID and lot.remaining == quantity then return lot end
  end
end

function Trades:ObservePost(location, duration, quantity, unitPrice)
  local now = GetTime()
  self.postBusyUntil = now + POST_WINDOW
  self.post = nil
  local market = Auctions:TrackedMarket()
  if not market or not location or not DURATIONS[duration] or not integer(quantity, 1)
      or not integer(unitPrice, 1) or not (C_Item and C_Item.GetItemID and C_AuctionHouse.CalculateCommodityDeposit) then return end
  local known, itemID = pcall(C_Item.GetItemID, location)
  if not known or not integer(itemID, 1) then return end
  local lot = trackedLot(market, itemID, quantity)
  local deposit
  if lot then
    local ok, quoted = pcall(C_AuctionHouse.CalculateCommodityDeposit, itemID, duration, quantity)
    if ok and integer(quoted, 0) then deposit = quoted end
  end
  self.post = {market = market, lotID = lot and lot.id, itemID = itemID, quantity = quantity,
    unitPrice = unitPrice, deposit = deposit, hours = DURATIONS[duration], time = now, expires = now + POST_WINDOW}
end

function Trades:VerifyPost()
  local post = self.post
  if not post or not post.auctionID then return end
  local market = Auctions:TrackedMarket()
  if GetTime() > post.expires or (market ~= post.market and not (post.houseClosed and not market)) then
    self.post = nil
    return
  end
  local rows, complete = ownedAuctions()
  if rows then
    for _, row in ipairs(rows) do
      if row.auctionID == post.auctionID then
        if row.itemKey and row.itemKey.itemID == post.itemID and row.quantity == post.quantity
            and (row.buyoutAmount == post.unitPrice * post.quantity or row.buyoutAmount == post.unitPrice) then
          self.post, self.postBusyUntil = nil, nil
          if post.lotID and post.deposit then
            Auctions:RecordObservedListing(post.market, post.lotID, post.quantity, post.unitPrice,
              post.deposit, post.hours, post.auctionID, complete and uniqueOwnedItem(rows, post.itemID, post.auctionID))
          end
          return
        end
        self.post, self.postBusyUntil = nil, nil
        return
      end
    end
  end
  if not post.houseClosed and not post.queried and C_AuctionHouse.QueryOwnedAuctions and C_AuctionHouse.IsThrottledMessageSystemReady
      and C_AuctionHouse.IsThrottledMessageSystemReady() then
    post.queried = true
    local sort = Enum and Enum.AuctionHouseSortOrder
    local sorts = sort and sort.Name and {{sortOrder = sort.Name, reverseSort = false}} or {}
    pcall(C_AuctionHouse.QueryOwnedAuctions, sorts)
  end
end

function Trades:OnCreated(auctionID)
  if not integer(auctionID, 1) or (not self.post and not Auctions:TrackedMarket()) then return end
  local epoch, eventTime = self.epoch, GetTime()
  local candidate = self.post
  after(0, function()
    local post = self.post
    if not self.enabled or not post or eventTime > post.expires then return end
    if epoch ~= self.epoch and (post ~= candidate or not post.houseClosed) then return end
    if post ~= candidate and (post.time < eventTime or post.time - eventTime > 0.05) then return end
    if post.auctionID and post.auctionID ~= auctionID then
      self.post = nil
      return
    end
    post.auctionID = auctionID
    self:VerifyPost()
  end)
end

function Trades:ValidateOwned()
  local market = Auctions:TrackedMarket()
  if not market then return end
  local rows, complete
  for _, lot in ipairs(Ledger.Lots(market.ledger)) do
    local listing = lot.listing
    if listing and listing.autoReceipt then
      if not rows then rows, complete = ownedAuctions() end
      if not complete then return end
      if not uniqueOwnedItem(rows, lot.itemID, listing.auctionID) then
        listing.autoReceipt = false
      end
    end
  end
end

local events = {
  COMMODITY_PRICE_UPDATED = function(self, _, total) self:OnPrice(total) end,
  COMMODITY_PRICE_UNAVAILABLE = function(self) self.quote, self.buyBusyUntil = nil, nil end,
  COMMODITY_PURCHASE_FAILED = function(self) self.quote, self.buyBusyUntil = nil, nil end,
  COMMODITY_PURCHASED = function(self, itemID, quantity) self:OnPurchased(itemID, quantity) end,
  COMMODITY_PURCHASE_SUCCEEDED = function(self) self.buyBusyUntil = nil end,
  AUCTION_HOUSE_AUCTION_CREATED = function(self, auctionID) self:OnCreated(auctionID) end,
  AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function(self) self:VerifyPost() end,
  OWNED_AUCTIONS_UPDATED = function(self) self:VerifyPost(); self:ValidateOwned() end,
  AUCTION_HOUSE_POST_ERROR = function(self) self.post, self.postBusyUntil = nil, nil end,
  AUCTION_CANCELED = function(_, auctionID)
    if integer(auctionID, 1) then Auctions:ObserveAuctionRemoved(auctionID, "cancelled") end
  end,
  AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION = function(_, notification, _, auctionID)
    local kind = Enum and Enum.AuctionHouseNotification
    if not kind or not integer(auctionID, 1) then return end
    if notification == kind.AuctionExpired then Auctions:ObserveAuctionRemoved(auctionID, "expired")
    elseif notification == kind.AuctionRemoved then Auctions:ObserveAuctionRemoved(auctionID, "cancelled") end
  end,
  AUCTION_HOUSE_CLOSED = function(self) self:OnHouseClosed() end,
  AUCTION_HOUSE_DISABLED = function(self) self:OnHouseClosed() end,
}

local hooks = {
  StartCommoditiesPurchase = Trades.StartBuy,
  ConfirmCommoditiesPurchase = Trades.ConfirmBuy,
  CancelCommoditiesPurchase = Trades.CancelBuy,
  PostCommodity = Trades.ObservePost,
  ConfirmPostCommodity = Trades.ObservePost,
}

function Trades:SetEnabled(enabled)
  if not enabled then
    self.enabled = false
    self:OnHouseClosed(true)
    if self.frame then self.frame:UnregisterAllEvents() end
    return
  end
  if self.enabled or not (C_AuctionHouse and hooksecurefunc and GetTime and GetMoney and C_Timer and C_Timer.After) then return end
  if not self.frame then
    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, ...) events[event](self, ...) end)
  end
  self.hooked = self.hooked or {}
  for name, observer in pairs(hooks) do
    if not self.hooked[name] and type(C_AuctionHouse[name]) == "function" then
      hooksecurefunc(C_AuctionHouse, name, function(...)
        if self.enabled then observer(self, ...) end
      end)
      self.hooked[name] = true
    end
  end
  for event in pairs(events) do self.frame:RegisterEvent(event) end
  self.enabled = true
end
