local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local Auctions = Core:GetModule("Auctions")
local Ledger, Model, Reader = Core.AuctionLedger, Core.AuctionModel, Core.AuctionReader
local Refresh, Trades, Receipts = Core.AuctionRefresh, Core.AuctionTrades, Core.AuctionReceipts

local MAX_WATCHED = 16
local MAX_HISTORIES = 48
local MAX_PAPER_SIGNALS = 80
local MAX_RECEIPT_REVIEWS = 24
local MAX_MARKETS = 8
local QUOTE_AGE = 45
local FACTION_FEE_BPS = 500
local HANDOFF_GRACE = 12
local MARKET_CHANGED = "Auction market changed. Recheck this item before opening a quote."
local DURATIONS = {[2] = 1, [8] = 2, [24] = 3}
Auctions.QuoteAge = QUOTE_AGE
Auctions.ResultAge = Model.BookAge

local function settings()
  return Core.db.profile.auctions
end

local now = Reader.ServerTime

local function marketKey()
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  local region = GetCurrentRegion and GetCurrentRegion()
  if not faction or not region then return end
  local scope
  if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
    local rule = Enum and Enum.GameRule
    local active = C_GameRules and C_GameRules.IsGameRuleActive
    if not (rule and rule.PvPRuleset and rule.RPRuleset and rule.HardcoreRuleset and active) then return end
    local pvp, rp, hardcore = active(rule.PvPRuleset), active(rule.RPRuleset), active(rule.HardcoreRuleset)
    scope = ("ruleset.%d.%d.%d"):format(pvp and 1 or 0, rp and 1 or 0, hardcore and 1 or 0)
  else
    scope = GetNormalizedRealmName and GetNormalizedRealmName()
    if not scope or scope == "" then scope = GetRealmName and GetRealmName() end
    if not scope or scope == "" then return end
  end
  return tostring(region) .. ":" .. scope .. ":" .. faction
end

local function trim(text)
  return (text:match("^%s*(.-)%s*$"))
end

function Auctions.ParseWatchlist(text)
  local items, seen = {}, {}
  text = trim(tostring(text or ""))
  local invalid = false
  text = text:gsub("|c%x%x%x%x%x%x%x%x(|Hitem:.-|h.-|h)|r", "%1")
  text = text:gsub("|Hitem:(%d+)[^|]*|h.-|h", "%1")
  for token in text:gmatch("[^,%s]+") do
    local id = token:match("^%d+$") and tonumber(token)
    if not id or id < 1 or id > 2147483647 then
      invalid = true
    elseif not seen[id] then
      seen[id] = true
      items[#items + 1] = id
    end
  end
  if invalid or #items > MAX_WATCHED then
    return nil, "Enter up to 16 item IDs or item links, separated by spaces or commas."
  end
  return items
end

function Auctions.ParseMoney(text)
  text = trim(tostring(text or "")):lower()
  if #text == 0 or #text > 35 then return end
  local whole, fraction = text:match("^(%d+)%.(%d+)$")
  if whole and #fraction <= 4 and #whole <= 7 then
    return tonumber(whole) * 10000 + tonumber(fraction .. string.rep("0", 4 - #fraction))
  end
  if text:match("^%d+$") and #text <= 7 then return tonumber(text) * 10000 end
  local coins, previous = 0, 10001
  local scale = {g = 10000, s = 100, c = 1}
  while text ~= "" do
    local digits, unit, remaining = text:match("^(%d+)%s*([gsc])%s*(.*)$")
    if not digits or #digits > 7 or scale[unit] >= previous then return end
    coins, previous = coins + tonumber(digits) * scale[unit], scale[unit]
    text = remaining
  end
  return coins
end

function Auctions.Money(copper)
  if copper == nil then return "—" end
  local amount = math.floor(math.abs(copper))
  local parts = {}
  local gold, silver, change = math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100
  if gold > 0 then parts[#parts + 1] = gold .. "g" end
  if silver > 0 then parts[#parts + 1] = silver .. "s" end
  if change > 0 or #parts == 0 then parts[#parts + 1] = change .. "c" end
  return (copper < 0 and "-" or "") .. table.concat(parts, " ")
end

function Auctions.ItemName(itemID)
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
  if name and name ~= "" and name ~= "Unknown" and name ~= _G.UNKNOWN and name ~= _G.UNKNOWNOBJECT then return name end
  local fallback = Model.DefaultNames[itemID]
  return fallback and L(fallback) or L("Item %d", itemID)
end

function Auctions:Watchlist()
  local items = self.ParseWatchlist(settings().watchlist)
  return items and #items > 0 and items or Model.DefaultWatchlist
end

function Auctions:Market(create)
  local key = marketKey()
  if not key then return nil, "The character's auction market could not be identified." end
  local char = Core.db.char
  local markets = char.auctionPilot
  if not markets then
    if not create then return end
    markets = {}
    char.auctionPilot = markets
  end
  if not markets[key] and create then
    local count = 0
    for _ in pairs(markets) do count = count + 1 end
    if count >= MAX_MARKETS then return nil, "This character's auction journal has reached its market limit." end
    markets[key] = {history = {}, paper = {}, ledger = {}}
  end
  return markets[key]
end

local function historyFor(market, itemID)
  local history = market.history
  if history[itemID] then return history[itemID] end
  local count, oldestID, oldestTime = 0, nil, math.huge
  for id, observations in pairs(history) do
    count = count + 1
    local last = observations[#observations]
    if (last and last.time or 0) < oldestTime then
      oldestID, oldestTime = id, last and last.time or 0
    end
  end
  if count >= MAX_HISTORIES then history[oldestID] = nil end
  history[itemID] = {}
  return history[itemID]
end

local function observePaper(market, book, result)
  if book.hasOwn or (book.ownQuantity or 0) > 0 then return end
  local time = book.observedAt
  local duplicate = false
  for _, signal in ipairs(market.paper) do
    if signal.itemID == book.itemID then
      local elapsed = time - signal.time
      if elapsed >= 0 and elapsed < 15 * 60 then duplicate = true end
      local field
      if elapsed >= 60 * 60 and elapsed <= 4 * 60 * 60 and not signal.hour then
        field = "hour"
      elseif elapsed >= 15 * 60 and elapsed < 60 * 60 and not signal.quarter then
        field = "quarter"
      end
      if field then
        duplicate = true
        local available = 0
        for _, level in ipairs(book.levels) do
          if level.unitPrice <= signal.maxUnitPrice then available = available + level.quantity end
        end
        signal[field] = {time = time, units = available}
      end
    end
  end
  if not duplicate and result.decision == "buy" then
    if #market.paper >= MAX_PAPER_SIGNALS then table.remove(market.paper, 1) end
    market.paper[#market.paper + 1] = {
      time = time, itemID = book.itemID, quantity = result.quantity, cost = result.cost,
      target = result.target, maxUnitPrice = result.maxUnitPrice, rule = Model.VERSION or 1,
    }
  end
end

function Auctions.LatestSignal(market, itemID)
  if not market then return end
  for index = #market.paper, 1, -1 do
    local signal = market.paper[index]
    if signal.itemID == itemID then return signal end
  end
end

local function commodityDeposit(itemID, quantity)
  local estimate = C_AuctionHouse and C_AuctionHouse.CalculateCommodityDeposit
  if estimate then
    local ok, value = pcall(estimate, itemID, DURATIONS[settings().duration], quantity)
    if ok then return value end
  end
end

local function ownedItems(itemID)
  return C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID, true) or 0
end

function Auctions:Evaluate(market, book, history)
  local config = settings()
  local cash = GetMoney()
  local openingCash = self.openingCash or cash
  local exposure, units = Ledger.Exposure(market.ledger, book.itemID)
  local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  local vendor = itemInfo and select(11, itemInfo(book.itemID))
  return Model.Score(book, history, {
    now = now(),
    budget = math.max(0, math.min(
      math.floor(cash * config.maxTradePercent / 100),
      math.floor((cash + exposure) * config.maxExposurePercent / 100) - exposure,
      math.floor(openingCash * config.maxSessionPercent / 100) - (self.sessionSpend or 0)
    )),
    trialUnits = config.maxUnits,
    duration = config.duration,
    feeBps = FACTION_FEE_BPS,
    minProfit = config.minimumProfit,
    maxLoss = math.floor(cash / 100),
    heldUnits = math.max(units, ownedItems(book.itemID)),
    alreadyTracked = units > 0,
    experience = Ledger.Summary(market.ledger, book.itemID, now(), config.duration),
    deposit = function(quantity) return commodityDeposit(book.itemID, quantity) end,
    vendor = vendor,
  })
end

function Auctions:RecordPurchase(store, itemID, quantity, paid)
  local lot, problem = Ledger.Open(store, itemID, quantity, paid, now())
  if lot then
    self.openingCash = self.openingCash or GetMoney() + paid
    self.sessionSpend = (self.sessionSpend or 0) + paid
    local offer = self.reviewedOffer
    if offer and now() - offer.time <= 60 * 60 and offer.itemID == itemID and quantity <= offer.quantity
      and paid <= quantity * offer.maxUnitPrice then
      if offer.vendorPrice and paid < quantity * offer.vendorPrice then
        lot.exit, lot.vendorPrice = "vendor", offer.vendorPrice
      else
        lot.target = offer.target
      end
      self.reviewedOffer = nil
    end
  end
  return lot, problem
end

function Auctions:HasFactionHouse()
  return not self.houseDisabled and Reader:IsOpen() and (self.factionConfirmed or Refresh:IsFactionCity())
end

function Auctions:TrackedMarket()
  if settings().enabled and self:HasFactionHouse() then return self:Market() end
end

function Auctions:OnJournalChanged(message, lot)
  self.journalStatus = message
  if lot and not self.ledgerDirty then self.selectedLotID = lot.id end
  if self.ledgerView and not self.ledgerDirty then
    self:RefreshLedger(message)
  elseif self.ledgerNotice then
    self.ledgerNotice:SetText(message .. " Reopen this lot to update the form after editing.")
  end
  self:NotifyView()
end

function Auctions:ReceiptNotice(message)
  self:OnJournalChanged(message)
end

function Auctions:KeepReceiptForReview(market, receipt, time)
  if market ~= self:Market() then return end
  local queue = market.receiptReview or {}
  market.receiptReview = queue
  if #queue >= MAX_RECEIPT_REVIEWS then table.remove(queue, 1) end
  queue[#queue + 1] = {
    kind = receipt.kind, name = receipt.name, quantity = receipt.count, time = time,
    net = receipt.gross and receipt.gross - receipt.fee, deposit = receipt.refund,
  }
  self:OnJournalChanged("A collected auction receipt is ready for manual review.")
end

function Auctions:RecordObservedPurchase(market, itemID, quantity, paid)
  if market ~= self:Market() then return end
  local lot, problem = self:RecordPurchase(market.ledger, itemID, quantity, paid)
  if lot then
    self:OnJournalChanged(("%d × %s purchased for %s."):format(quantity, self.ItemName(itemID), self.Money(paid)), lot)
  elseif problem then
    self:OnJournalChanged(problem)
  end
  return lot
end

function Auctions:RecordObservedListing(market, lotID, quantity, price, deposit, duration, auctionID, safeReceipt)
  if market ~= self:Market() then return end
  local lot, problem = Ledger.Post(market.ledger, lotID, quantity, price, deposit, duration, now())
  if lot then
    lot.listing.auctionID = auctionID
    lot.listing.autoReceipt = safeReceipt == true
    lot.listing.itemName = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(lot.itemID)
    self.saleDraft = nil
    self:OnJournalChanged(("%d × %s listed for %s each."):format(quantity, self.ItemName(lot.itemID), self.Money(price)), lot)
  elseif problem then
    self:OnJournalChanged(problem)
  end
  return lot
end

function Auctions:ObserveAuctionRemoved(auctionID, reason)
  local market = self:Market()
  if not market then return end
  for _, lot in ipairs(Ledger.Lots(market.ledger)) do
    local listing = lot.listing
    if listing and listing.auctionID == auctionID and not listing.removedAt then
      listing.removedAt, listing.removedKind = now(), reason
      self:OnJournalChanged("The auction ended. Waiting for the sale or returned items in mail.", lot)
      return
    end
  end
end

function Auctions:CurrentResult(itemID)
  local row = self.results and self.results[itemID]
  if row and row.book then
    local market, problem = self:Market()
    if market and market == self.resultsMarket then return self:Evaluate(market, row.book, row.history), row.book end
    return {decision = "watch", reason = problem or MARKET_CHANGED}
  end
  return row and row.result
end

function Auctions:ResultsStatus()
  return self.scanProgress and self.resultsMarket == self:Market() and self.scanProgress or {}
end

function Auctions:CanOpenQuote(itemID)
  local row = self.results and self.results[itemID]
  if not (row and row.book and self.resultsMarket) then return false end
  return settings().enabled and type(itemID) == "number" and self.resultsMarket == self:Market()
    and self:HasFactionHouse() and Reader:Available()
end

function Auctions:CanAutoScan()
  if not settings().enabled or self.autoPaused or not self.window or not self.window.frame:IsShown()
    or not self.watchView or not self:HasFactionHouse() or not Reader:Available() then return false end
  if self.scanning or Trades:IsBusy() or not Reader:CanRefresh()
    or self.resumeScanAfter and GetTime() < self.resumeScanAfter then return false, true end
  return true
end

function Auctions:ToggleRefresh()
  self.autoPaused = not self.autoPaused
  if self.autoPaused then
    Refresh:Stop()
    self:CancelScan("Automatic refresh paused.")
  else
    self.status = nil
    Refresh:Sync(self)
  end
  self:NotifyView()
end

function Auctions:NotifyView()
  if self.RefreshView then self:RefreshView() end
end

function Auctions:CancelScan(message)
  self.scanSerial = (self.scanSerial or 0) + 1
  Reader:Cancel()
  self.scanning = nil
  if self.scanProgress then self.scanProgress.checking = false end
  if message then self.status = message end
end

function Auctions:ResetMarket(message)
  self.pendingQuote = nil
  Refresh:Stop()
  self:CancelScan()
  self.results, self.resultsMarket, self.factionConfirmed = {}, nil, nil
  self.scanProgress = nil
  self.status = message
  self:NotifyView()
  Refresh:Sync(self)
end

-- A scan, its cached books and any pending quote all belong to one market.
-- Reset before notifying so a redraw cannot score the old books elsewhere.
local function resetChangedMarket(self)
  if self.resultsMarket and self.resultsMarket ~= self:Market() then
    self.reviewedOffer = nil
    self:ResetMarket(MARKET_CHANGED)
    return true
  end
end

function Auctions:Scan(itemID, automatic)
  if not settings().enabled then return end
  resetChangedMarket(self)
  if self.scanning or (automatic and not self:CanAutoScan()) then return end
  local available, reason = Reader:Available()
  if not available or self.houseDisabled or not Reader:IsOpen() or (itemID and not self:HasFactionHouse()) then
    self.status = reason or "Open the faction Auction House and scan the watchlist first."
    self:NotifyView()
    return
  end
  local market, problem = self:Market(true)
  if not market then
    self.status = problem
    self:NotifyView()
    return
  end
  local items = itemID and {itemID} or self:Watchlist()
  self.openingCash = self.openingCash or GetMoney()
  local serial = (self.scanSerial or 0) + 1
  self.scanSerial, self.scanning = serial, true
  self.results = self.results or {}
  self.resultsMarket = market
  self.factionConfirmed = true
  self.status = "Checking auction prices…"
  local progress
  if not itemID then
    progress = {done = 0, total = #items, failed = 0, checking = true,
      scannedAt = self.scanProgress and self.scanProgress.scannedAt}
    self.scanProgress = progress
  end
  local found, completed = 0, 0
  local started, failure = Reader:Start(items, function(id, book, errorMessage)
    if self.scanSerial ~= serial or resetChangedMarket(self) then return end
    completed = completed + 1
    if progress then
      progress.done = completed
      if not book then progress.failed = progress.failed + 1 end
    end
    if book then
      found = found + 1
      local history = historyFor(market, id)
      -- Score against prior observations even when rechecking the same item.
      local previous = {}
      for index, entry in ipairs(history) do previous[index] = entry end
      local score = self:Evaluate(market, book, previous)
      self.results[id] = {book = book, history = previous, result = score}
      observePaper(market, book, score)
      Model.Observe(history, book, book.observedAt)
    else
      self.results[id] = {result = {decision = "watch", reason = errorMessage or "A complete quote was unavailable."}}
    end
    self.status = ("Checked %d of %d watched items."):format(completed, #items)
    self:NotifyView()
  end, function(errorMessage)
    if self.scanSerial ~= serial or resetChangedMarket(self) then return end
    self.scanning = nil
    if progress then
      progress.checking = false
      if not errorMessage and completed == progress.total then progress.scannedAt = now() end
    end
    self.status = errorMessage or ("Scan complete. %d of %d items have a price ladder."):format(found, #items)
    self:NotifyView()
    Refresh:AfterScan(self, not errorMessage and found > 0)
  end)
  if not started then
    self.scanning = nil
    if progress then progress.checking = false end
    self.status = failure or "The scan could not start."
  end
  self:NotifyView()
  return started
end

function Auctions:OpenQuote(itemID)
  if resetChangedMarket(self) then return end
  if not self:CanOpenQuote(itemID) then
    self.status = self:HasFactionHouse() and "Recheck this item before opening a quote."
      or "Open your faction's Auction House before opening a buy quote."
    self:NotifyView()
    return
  end
  local market = self.resultsMarket
  local request = {deadline = GetTime() + 5}
  self.pendingQuote = request
  self:CancelScan()
  self.resumeScanAfter = GetTime() + HANDOFF_GRACE
  local function openWhenReady()
    if self.pendingQuote ~= request or resetChangedMarket(self) then return end
    if not self:CanOpenQuote(itemID) then self.pendingQuote = nil; return end
    -- A purchase, inventory change or new scan can invalidate a queued offer.
    local offer, book = self:CurrentResult(itemID)
    local candidate = offer and (offer.decision == "buy" or offer.decision == "vendor")
      and book and now() - book.observedAt <= QUOTE_AGE
    local opened, reason, status = Reader:OpenItem(itemID, candidate and offer.quantity)
    if not opened and status == "busy" and GetTime() < request.deadline then
      self.status = "Waiting for the auction house to open the native quote…"
      self:NotifyView()
      C_Timer.After(0.25, openWhenReady)
      return
    end
    self.pendingQuote = nil
    if opened then
      self.tradeItemID = itemID
      self.reviewedOffer = nil
      if candidate then
        self.reviewedOffer = {itemID = itemID, quantity = offer.quantity, time = now(),
          maxUnitPrice = offer.maxUnitPrice, target = offer.target,
          vendorPrice = offer.decision == "vendor" and offer.vendorPrice or nil}
      end
      Trades:ArmBuy(itemID, market)
      self.status = "Review the fresh native quote. Confirmed pilot purchases are recorded."
      self:KeepViewBesideTrade()
    else
      self.status = reason or "Search for this item in the Auction House Buy tab."
    end
    self:NotifyView()
  end
  openWhenReady()
  Refresh:Sync(self)
end

function Auctions:StageSale(lot, price)
  if lot.exit == "vendor" then return nil, "Sell this lot to an NPC vendor." end
  if not self:HasFactionHouse() then
    return nil, "Open a faction Auction House before preparing a sale."
  end
  if not price or price <= 0 then return nil, "Enter the unit price for the native Sell tab." end
  self:CancelScan()
  self.resumeScanAfter = GetTime() + HANDOFF_GRACE
  local opened, reason = Reader:OpenSale(lot.itemID, lot.remaining, price)
  Refresh:Sync(self)
  if not opened then return nil, reason end
  self.saleDraft = {lotID = lot.id, price = price}
  self.ledgerDirty = nil
  self:KeepViewBesideTrade()
  return true
end

function Auctions:RefreshPreferences()
  local enabled = settings().enabled
  local supported = enabled and Reader:Available()
  Trades:SetEnabled(supported)
  Receipts:SetEnabled(supported)
  if enabled and not self.events then
    local frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event)
      self.houseDisabled = event == "AUCTION_HOUSE_DISABLED" or nil
      if event ~= "AUCTION_HOUSE_SHOW" then
        self.resumeScanAfter = nil
        if self.RestoreViewLayer then self:RestoreViewLayer() end
      end
      self:ResetMarket()
      if event == "AUCTION_HOUSE_SHOW" and C_Timer and C_Timer.After then
        local serial = self.scanSerial
        C_Timer.After(0, function()
          if self.scanSerial == serial then
            self:NotifyView()
            Refresh:Sync(self)
          end
        end)
      end
    end)
    self.events = frame
  end
  if self.events then
    if enabled then
      self.events:RegisterEvent("AUCTION_HOUSE_SHOW")
      self.events:RegisterEvent("AUCTION_HOUSE_CLOSED")
      self.events:RegisterEvent("AUCTION_HOUSE_DISABLED")
    else
      self.events:UnregisterAllEvents()
    end
  end
  if not enabled and self.window then self.window:Hide() end
  self:ResetMarket()
end

function Auctions:OnEnable()
  for _, event in ipairs({"OnProfileChanged", "OnProfileCopied", "OnProfileReset"}) do
    Core.db.RegisterCallback(self, event, "RefreshPreferences")
  end
  self:RefreshPreferences()
end

function Auctions:Open()
  if not settings().enabled then
    Core:GetModule("Config"):OpenSettings("auctions")
    return
  end
  self:ShowView()
  return self.window and self.window.frame:IsShown()
end

function Auctions:TradingSettings()
  return settings(), now()
end

local function getSetting(info) return settings()[info[#info]] end

local function setSetting(info, value)
  settings()[info[#info]] = value
  Auctions:RefreshPreferences()
end

local function parseProfit(value)
  -- A bare number means gold in the trade log. Require explicit coins here.
  if type(value) ~= "string" or not value:find("[gGsScC]%s*$") then return end
  local copper = Auctions.ParseMoney(value)
  if copper and copper <= 10000 then return copper end
end

local function range(name, order, min, max, step, desc)
  return {
    type = "range", name = name, order = order, min = min, max = max, step = step, desc = desc,
    get = getSetting, set = setSetting,
  }
end

Core:RegisterFeature("auctions", {
  name = "Auctions", order = 55,
  resetPrompt = "Reset Auctions settings, including your watchlist and spending limits? Price history and trade records will be kept.",
  resetOptions = function()
    local config = settings()
    for key, value in pairs(Core.defaults.profile.auctions) do
      config[key] = value
    end
    Auctions:RefreshPreferences()
  end,
  buildOptions = function()
    local args = {
      enabled = {type = "toggle", name = "Enable Auctions", order = 1, width = "full", get = getSetting, set = setSetting},
      open = {type = "execute", name = "Open results and trade log", order = 2, width = "full", arg = "openWindow", func = function() return Auctions:Open() end,
        disabled = function() return not settings().enabled end},
      watchSummary = {type = "description", order = 2.25, name = function()
        local items, names = Auctions:Watchlist(), {}
        for i, id in ipairs(items) do names[i] = Auctions.ItemName(id) end
        local title = items == Model.DefaultWatchlist and "Default watchlist (%d): %s" or "Watching (%d): %s"
        return L(title, #items, table.concat(names, ", "))
      end},
      watchHelp = {type = "description", order = 2.5,
        name = "Enter up to 16 item IDs or links separated by spaces or commas. Clear the field to restore the default list."},
      watchlist = {type = "input", name = "Custom watchlist", order = 3, width = "full", multiline = 3, get = getSetting, set = setSetting,
        validate = function(_, value) local items, failure = Auctions.ParseWatchlist(value); return items and true or failure end},
      limits = {type = "header", name = "Purchase limits", order = 3.5},
      maxTradePercent = range("Spend per trade (%)", 4, 1, 10, 1, "Maximum share of available gold to spend on one trade."),
      maxExposurePercent = range("Open trades (%)", 5, 1, 30, 1, "Maximum share of your gold and recorded inventory value committed to open trades and deposits."),
      maxSessionPercent = range("Spend per login (%)", 6, 1, 30, 1, "Limit recorded purchases to this share of your starting gold. Resets on reload or logout."),
      maxUnits = range("Max units per trade", 7, 1, 40, 1, "New markets start with at most five units. Completed trades can change the suggested quantity."),
      estimates = {type = "header", name = "Listing and profit estimates", order = 7.5},
      duration = {type = "select", name = "Listing duration", order = 8, values = {[2] = "2 hours", [8] = "8 hours", [24] = "24 hours"},
        get = getSetting, set = setSetting},
      profitHelp = {type = "description", order = 8.5,
        name = "Set the minimum estimated profit for the whole lot, from 0c to 1g. Use g for gold, s for silver and c for copper, such as 2s 5c."},
      minimumProfit = {type = "input", name = "Minimum profit per lot", order = 9, width = "full",
        get = function() return Auctions.Money(settings().minimumProfit) end,
        validate = function(_, value)
          return parseProfit(value) and true or "Enter an amount from 0c to 1g, such as 2s 5c."
        end,
        set = function(info, value)
          local copper = parseProfit(value)
          if copper then setSetting(info, copper) end
        end},
    }
    Core:AddDisclosure(args, "advanced", 3.25, "Show limits and listing settings", "Hide limits and listing settings",
      {"limits", "maxTradePercent", "maxExposurePercent", "maxSessionPercent", "maxUnits",
       "estimates", "duration", "profitHelp", "minimumProfit"})
    return {type = "group", args = args}
  end,
})
