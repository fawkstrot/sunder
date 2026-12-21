local Core = unpack(select(2, ...))
local Auctions = Core:GetModule("Auctions")
local Ledger = Core.AuctionLedger
local serverTime = Core.AuctionReader.ServerTime
local Receipts = {}
Core.AuctionReceipts = Receipts

local SECONDS_PER_DAY = 24 * 60 * 60
local AUCTION_MAIL_LIFETIME = 30 * SECONDS_PER_DAY
local MAX_INBOX_ROWS = 100
local PAYOUT_DELAY_LIMIT = 2 * 60 * 60
local COLLECTION_TIMEOUT = 6
local RETURN_TIME_SKEW = 5 * 60

local function accessible(value)
  return not canaccessvalue or canaccessvalue(value)
end

local function integer(value)
  return accessible(value) and type(value) == "number" and value >= 0 and value < math.huge and value % 1 == 0
end

local function mailVisible()
  return MailFrame and MailFrame:IsShown()
end

local function expiration(daysLeft, time)
  if accessible(daysLeft) and type(daysLeft) == "number" and daysLeft > 0 and daysLeft <= 30 then
    return math.floor(time + daysLeft * SECONDS_PER_DAY + 0.5)
  end
end

local function readSeller(index, time)
  local invoiceType, name, _, gross, _, refund, fee, _, _, _, count = GetInboxInvoiceInfo(index)
  if not accessible(invoiceType) or invoiceType ~= "seller" or not accessible(name)
    or type(name) ~= "string" or name == "" or not integer(gross)
    or not integer(refund) or not integer(fee) or fee >= gross then return end
  count = count or 1
  if not integer(count) or count == 0 then return end

  local _, _, _, _, money, cod, daysLeft, attachments = GetInboxHeaderInfo(index)
  local expiresAt = expiration(daysLeft, time)
  if not integer(money) or money ~= gross - fee + refund or cod ~= 0
    or (attachments or 0) ~= 0 or not expiresAt then return end
  return { kind = "sale", name = name, gross = gross, refund = refund, fee = fee, count = count,
    amount = money, expiresAt = expiresAt }
end

local function carried(itemID)
  local getCount = C_Item and C_Item.GetItemCount or GetItemCount
  return getCount and getCount(itemID, false)
end

local function readReturn(index, time)
  if not GetInboxItem or not GetInboxItemLink then return end
  local _, _, sender, subject, money, cod, daysLeft, attachments, _, returned, _, canReply, isGM = GetInboxHeaderInfo(index)
  if not accessible(sender) or type(sender) ~= "string" or sender == ""
    or (sender ~= AUCTION_HOUSE and sender ~= AUCTION_HOUSE_MAIL) or not accessible(subject)
    or type(subject) ~= "string" or not integer(money) or money ~= 0 or cod ~= 0
    or attachments ~= 1 or returned or canReply ~= false or isGM then return end
  local name, itemID, _, count = GetInboxItem(index, 1)
  if not accessible(name) or type(name) ~= "string" or name == "" or not integer(itemID) or itemID == 0
    or not integer(count) or count == 0 then return end
  local kind
  if AUCTION_EXPIRED_MAIL_SUBJECT and subject == AUCTION_EXPIRED_MAIL_SUBJECT:format(name) then kind = "expired" end
  if AUCTION_REMOVED_MAIL_SUBJECT and subject == AUCTION_REMOVED_MAIL_SUBJECT:format(name) then kind = "cancelled" end
  if not kind then return end
  local link, expiresAt = GetInboxItemLink(index, 1), expiration(daysLeft, time)
  if not accessible(link) or type(link) ~= "string" or tonumber(link:match("|Hitem:(%d+)")) ~= itemID or not expiresAt then return end
  return { kind = kind, name = name, itemID = itemID, count = count, amount = count, expiresAt = expiresAt }
end

local function sameReceipt(first, second)
  return second and first.kind == second.kind and first.name == second.name and first.gross == second.gross
    and first.itemID == second.itemID
    and first.refund == second.refund and first.fee == second.fee and first.count == second.count
    and math.abs(first.expiresAt - second.expiresAt) <= 2
end

local function receiptCount(receipt, time, read)
  local rows = GetInboxNumItems()
  if not integer(rows) or rows > MAX_INBOX_ROWS then return end
  local count = 0
  for index = 1, rows do
    if sameReceipt(receipt, read(index, time)) then count = count + 1 end
  end
  return count
end

local function matchesListing(lot, receipt)
  local listing = lot.listing
  if not listing then return false end
  local deliveredAt = receipt.expiresAt - AUCTION_MAIL_LIFETIME
  if receipt.kind ~= "sale" then
    return lot.itemID == receipt.itemID and receipt.count <= lot.remaining and not listing.returnedUnits
      and listing.removedAt and listing.removedKind == receipt.kind
      and deliveredAt >= listing.removedAt - RETURN_TIME_SKEW and deliveredAt <= listing.removedAt + PAYOUT_DELAY_LIMIT
  end
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(lot.itemID) or listing.itemName
  if name ~= receipt.name or receipt.gross ~= receipt.count * listing.unitPrice
    or receipt.count > lot.remaining - (listing.returnedUnits or 0)
    or receipt.refund > listing.deposit - listing.returned then return false end
  -- Inbox indexes can shift, and old payouts can have the same price. The native
  -- expiry lets us exclude receipts outside this listing's possible payout window.
  local latest = listing.removedAt or listing.postedAt + listing.durationHours * 3600
  return deliveredAt >= listing.postedAt and deliveredAt <= latest + PAYOUT_DELAY_LIMIT
end

local function findListing(store, receipt)
  local matched, known
  for _, lot in ipairs(Ledger.Lots(store)) do
    if matchesListing(lot, receipt) then
      if known then return nil, true end
      known = true
      local listing = lot.listing
      if listing.autoReceipt == true and integer(listing.auctionID) and listing.auctionID > 0 then matched = lot end
    end
  end
  return matched, known
end

function Receipts:Clear()
  self.pending = nil
  if self.timer then
    self.timer:Cancel()
    self.timer = nil
  end
end

function Receipts:CloseReturned(store, lot, time)
  local listing = lot.listing
  if listing and listing.returnedUnits == lot.remaining then
    return Ledger.Close(store, lot.id, nil, time or serverTime())
  end
end

local function keepForReview(pending, time)
  Auctions:KeepReceiptForReview(pending.market, pending.receipt, time)
end

function Receipts:Verify()
  local pending = self.pending
  if not pending or not self.mailOpen or not mailVisible() then return end
  if GetTime() >= pending.deadline then
    self:Clear()
    return
  end
  if not pending.success then return end

  local receipt, time = pending.receipt, serverTime()
  local balance = receipt.kind == "sale" and GetMoney() or carried(receipt.itemID)
  local count = receiptCount(receipt, time, pending.read)
  -- An attempted click is not a receipt. Require native success, the exact gold
  -- increase and one fewer payable copy of this invoice in the loaded inbox.
  if not integer(balance) or balance - pending.balance ~= receipt.amount
    or not count or count ~= pending.count - 1 then return end
  self:Clear()
  local market = Auctions:Market()
  local store = pending.market.ledger
  local lot = pending.lotID and market == pending.market and findListing(store, receipt)
  if not lot or lot.id ~= pending.lotID or lot.listing.auctionID ~= pending.auctionID
    or lot.listing.sold ~= pending.previousSold or lot.listing.net ~= pending.previousNet
    or lot.listing.returned ~= pending.previousRefund then
    keepForReview(pending, time)
    return
  end
  local listing = lot.listing
  if receipt.kind ~= "sale" then
    listing.returnedUnits = receipt.count
    local closed = self:CloseReturned(store, lot, time)
    if not closed and receipt.count == lot.remaining then
      listing.returnedUnits = nil
      keepForReview(pending, time)
      return
    end
    if Auctions.OnJournalChanged then
      Auctions:OnJournalChanged(closed and ("Recorded %d returned units of %s."):format(receipt.count, receipt.name)
        or ("Recorded returned %s. Remaining payouts are pending."):format(receipt.name))
    end
  else
    local updated = Ledger.Sale(store, lot.id, listing.sold + receipt.count,
      listing.net + receipt.gross - receipt.fee, listing.returned + receipt.refund, time,
      receipt.expiresAt - AUCTION_MAIL_LIFETIME)
    if updated then
      self:CloseReturned(store, lot, time)
      if Auctions.OnJournalChanged then
        Auctions:OnJournalChanged(("Recorded a paid sale for %s (%d units)."):format(receipt.name, receipt.count))
      end
    else
      keepForReview(pending, time)
    end
  end
end

function Receipts:ObserveCollection(index, mode, attachment)
  if not self.enabled or not self.mailOpen or not mailVisible() or not integer(index)
    or index < 1 or index > MAX_INBOX_ROWS then return end
  -- Native Open All waits for the inbox update before handling another row. The
  -- synchronous check also handles its next collection starting in that event.
  self:Verify()
  local time = serverTime()
  local read = readSeller
  local receipt = mode ~= "item" and read(index, time)
  if not receipt and (mode == "all" or (mode == "item" and attachment == 1)) then
    read = readReturn
    receipt = read(index, time)
  end
  if self.pending then
    if index == self.pending.index and sameReceipt(self.pending.receipt, receipt)
      and (receipt.kind == "sale" and GetMoney() or carried(receipt.itemID)) == self.pending.balance then return end
    self:Clear()
    return
  end
  if not receipt then return end
  local market = Auctions:Market()
  if not market then return end
  local lot, known = findListing(market.ledger, receipt)
  if not known then return end
  local count = receiptCount(receipt, time, read)
  local balance = receipt.kind == "sale" and GetMoney() or carried(receipt.itemID)
  if not count or count < 1 or not integer(balance) then return end
  local listing = lot and lot.listing
  self.pending = {
    index = index, receipt = receipt, read = read, count = count, balance = balance, deadline = GetTime() + COLLECTION_TIMEOUT,
    market = market, lotID = lot and lot.id, auctionID = listing and listing.auctionID,
    previousSold = listing and listing.sold, previousNet = listing and listing.net, previousRefund = listing and listing.returned,
  }
  self.timer = C_Timer.NewTimer(COLLECTION_TIMEOUT, function() self:Clear() end)
end

function Receipts:SetMailOpen(open)
  self.mailOpen = open
  if open then
    self.frame:RegisterEvent("MAIL_INBOX_UPDATE")
    self.frame:RegisterEvent("MAIL_SUCCESS")
    self.frame:RegisterEvent("MAIL_FAILED")
    self.frame:RegisterEvent("PLAYER_MONEY")
    self.frame:RegisterEvent("BAG_UPDATE_DELAYED")
  else
    self:Clear()
    self.frame:UnregisterEvent("MAIL_INBOX_UPDATE")
    self.frame:UnregisterEvent("MAIL_SUCCESS")
    self.frame:UnregisterEvent("MAIL_FAILED")
    self.frame:UnregisterEvent("PLAYER_MONEY")
    self.frame:UnregisterEvent("BAG_UPDATE_DELAYED")
  end
end

function Receipts:SetEnabled(enabled)
  if enabled and self.enabled then return end
  self.enabled = false
  if self.frame then
    self:SetMailOpen(false)
    self.frame:UnregisterAllEvents()
  end
  if not enabled or not (CreateFrame and hooksecurefunc and C_Timer and C_Timer.NewTimer and GetMoney
    and GetTime and GetServerTime and GetInboxInvoiceInfo and GetInboxHeaderInfo and GetInboxNumItems
    and (TakeInboxMoney or AutoLootMailItem)) then return end

  if not self.frame then
    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, itemID)
      if event == "MAIL_SHOW" then
        self:SetMailOpen(true)
      elseif event == "MAIL_CLOSED" then
        self:SetMailOpen(false)
      elseif event == "MAIL_FAILED" then
        self:Clear()
      else
        if event == "MAIL_SUCCESS" and self.pending then
          local receipt = self.pending.receipt
          if (itemID == nil or itemID == 0) or (receipt.kind ~= "sale" and itemID == receipt.itemID) then
            self.pending.success = true
          end
        end
        self:Verify()
      end
    end)
    if TakeInboxMoney then
      hooksecurefunc("TakeInboxMoney", function(index) self:ObserveCollection(index, "money") end)
    end
    if AutoLootMailItem then
      hooksecurefunc("AutoLootMailItem", function(index) self:ObserveCollection(index, "all") end)
    end
    if TakeInboxItem then
      hooksecurefunc("TakeInboxItem", function(index, attachment) self:ObserveCollection(index, "item", attachment) end)
    end
  end
  self.enabled = true
  self.frame:RegisterEvent("MAIL_SHOW")
  self.frame:RegisterEvent("MAIL_CLOSED")
  if mailVisible() then self:SetMailOpen(true) end
end
