local Core = unpack(select(2, ...))

local Reader = {}
Core.AuctionReader = Reader

-- The server clock may include fractional seconds. Quotes, history and the
-- ledger use whole epoch seconds. Keep GetTime() precise for query throttling.
function Reader.ServerTime()
  return math.floor(GetServerTime and GetServerTime() or time())
end

local MAX_ITEMS = 20
local MAX_PAGES = 8
local MAX_ROWS = 1500
local MIN_QUERY_INTERVAL = 0.75
local READY_RETRY_DELAY = 0.25
local RESPONSE_TIMEOUT = 5
local ITEM_TIMEOUT = 20
local SCAN_TIMEOUT = 75

local REQUIRED_METHODS = {
  "MakeItemKey", "GetItemKeyInfo", "SendSearchQuery", "HasSearchResults",
  "GetNumCommoditySearchResults", "GetCommoditySearchResultInfo",
  "HasFullCommoditySearchResults", "RequestMoreCommoditySearchResults",
  "IsThrottledMessageSystemReady",
}

local function IsInteger(value, minimum)
  return type(value) == "number" and value >= minimum and value < math.huge and value % 1 == 0
end

function Reader:Available()
  local interface = GetBuildInfo and select(4, GetBuildInfo())
  if not IsInteger(interface, 16000) or interface >= 17000 then
    return false, "Commodity scans are available on WoW Forever."
  end
  local api = C_AuctionHouse
  local sort = Enum and Enum.AuctionHouseSortOrder
  if not api or not sort or sort.Price == nil or not (C_Timer and C_Timer.NewTimer)
      or not GetTime or not GetServerTime or not CreateFrame then
    return false, "Commodity scans are unavailable on this client."
  end
  for _, name in ipairs(REQUIRED_METHODS) do
    if type(api[name]) ~= "function" then
      return false, "Commodity scans are unavailable on this client."
    end
  end
  return true
end

function Reader:IsOpen()
  return AuctionHouseFrame ~= nil and AuctionHouseFrame:IsShown()
end

local function NativeTradeInProgress(frame)
  if frame.DialogOverlay and frame.DialogOverlay:IsShown() then return true end
  if frame.BuyDialog and frame.BuyDialog:IsShown() then return true end
  if AuctionHouseMultisellProgressFrame and AuctionHouseMultisellProgressFrame:IsShown() then return true end
  if StaticPopup_Visible then
    for _, popup in ipairs(AUCTION_HOUSE_STATIC_POPUPS or {}) do
      if StaticPopup_Visible(popup) then return true end
    end
  end
  return false
end

local function NativeTradeBlocksScan(frame)
  if (InCombatLockdown and InCombatLockdown()) or NativeTradeInProgress(frame) then return true end
  for _, key in ipairs({"CommoditiesSellFrame", "ItemSellFrame", "WoWTokenSellFrame"}) do
    local sell = frame[key]
    if sell and sell.IsShown and sell:IsShown() and sell.GetItem and sell:GetItem() then return true end
  end
end

function Reader:CanRefresh()
  return self:IsOpen() and self:Available() and not NativeTradeBlocksScan(AuctionHouseFrame)
    and C_AuctionHouse.IsThrottledMessageSystemReady()
end

function Reader:Cancel()
  local scan = self.scan
  self.scan = nil
  if scan and scan.target and scan.target.responseDeadline then
    -- Native commodity results identify the item, but have no request ID.
    self.drainUntil = math.max(self.drainUntil or 0, scan.target.responseDeadline)
  end
  if self.timer then
    self.timer:Cancel()
    self.timer = nil
  end
  if self.frame then self.frame:UnregisterAllEvents() end
end

function Reader:Schedule(delay)
  local scan = self.scan
  if not scan then return end
  if self.timer then self.timer:Cancel() end
  self.timer = C_Timer.NewTimer(delay, function()
    if self.scan ~= scan then return end
    self.timer = nil
    self:Advance()
  end)
end

function Reader:Finish(reason)
  local scan = self.scan
  self:Cancel()
  if scan then scan.onDone(reason) end
end

function Reader:FinishItem(book, reason)
  local scan = self.scan
  local target = scan.target
  scan.target = nil
  scan.index = scan.index + 1
  scan.onBook(target.itemID, book, reason)
  if self.scan == scan then self:Schedule(0) end
end

function Reader:Advance()
  local scan = self.scan
  if not scan then return end
  if not self:IsOpen() then
    self:Finish("The auction house closed.")
    return
  end
  local now = GetTime()
  if now >= scan.deadline then
    self:Finish("Scan timed out. Captured results are still available.")
    return
  end
  if scan.index > #scan.itemIDs then
    self:Finish()
    return
  end

  local api = C_AuctionHouse
  local target = scan.target
  if not target then
    local itemID = scan.itemIDs[scan.index]
    target = {itemID = itemID, key = api.MakeItemKey(itemID), deadline = now + ITEM_TIMEOUT,
      phase = "search", searches = 0, pages = 0}
    scan.target = target
  end
  if now >= target.deadline then
    self:FinishItem(nil, "Timed out waiting for complete commodity results.")
    return
  end
  if target.responseDeadline and now >= target.responseDeadline then
    target.responseDeadline = nil
    if target.phase == "search" and target.searches < 2 then
      self:Schedule(MIN_QUERY_INTERVAL)
    else
      self:FinishItem(nil, "The auction house did not return complete commodity results.")
    end
    return
  end
  if target.responseDeadline then
    self:Schedule(target.responseDeadline - now)
    return
  end

  local readyAt = math.max(self.nextQueryAt or 0, self.drainUntil or 0)
  if now < readyAt or not api.IsThrottledMessageSystemReady() then
    self:Schedule(READY_RETRY_DELAY)
    return
  end
  if NativeTradeBlocksScan(AuctionHouseFrame) then
    self:Finish("Scan paused for the native auction window.")
    return
  end
  local itemInfo = api.GetItemKeyInfo(target.key)
  if not itemInfo then
    self:Schedule(READY_RETRY_DELAY)
    return
  end
  if not itemInfo.isCommodity then
    self:FinishItem(nil, "This item is not a commodity.")
    return
  end

  self.nextQueryAt = now + MIN_QUERY_INTERVAL
  target.responseDeadline = now + RESPONSE_TIMEOUT
  local sent, complete
  if target.phase == "search" then
    target.searches = target.searches + 1
    local sorts = {{sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false}}
    sent = pcall(api.SendSearchQuery, target.key, sorts, false)
  else
    target.pages = target.pages + 1
    sent, complete = pcall(api.RequestMoreCommoditySearchResults, target.itemID)
  end
  if self.scan ~= scan or scan.target ~= target or not target.responseDeadline then return end
  if not sent then
    self:FinishItem(nil, "The commodity query was unavailable.")
  elseif complete and api.HasFullCommoditySearchResults(target.itemID) then
    self:OnResults(target.itemID, true)
  else
    self:Schedule(RESPONSE_TIMEOUT)
  end
end

local function ReadBook(itemID, count)
  local book = {itemID = itemID, levels = {}, complete = true, observedAt = Reader.ServerTime(),
    ownQuantity = 0, hasOwn = false}
  local quantityByPrice = {}
  for index = 1, count do
    local row = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, index)
    if not row or row.itemID ~= itemID or not IsInteger(row.unitPrice, 1) or not IsInteger(row.quantity, 1)
        or not IsInteger(row.numOwnerItems, 0) or row.numOwnerItems > row.quantity then
      return nil, "A commodity result was incomplete. Try scanning again."
    end
    local ownerItems = row.numOwnerItems
    if row.containsAccountItem then
      -- The account flag has no quantity. Exclude the affected tier's row.
      ownerItems = row.quantity
    end
    book.ownQuantity = book.ownQuantity + row.numOwnerItems
    book.hasOwn = book.hasOwn or ownerItems > 0 or row.containsOwnerItem == true
    local available = row.quantity - ownerItems
    if available > 0 then
      quantityByPrice[row.unitPrice] = (quantityByPrice[row.unitPrice] or 0) + available
    end
  end
  for price, quantity in pairs(quantityByPrice) do
    book.levels[#book.levels + 1] = {unitPrice = price, quantity = quantity}
  end
  table.sort(book.levels, function(first, second) return first.unitPrice < second.unitPrice end)
  return book
end

function Reader:OnResults(itemID, isPage)
  local target = self.scan and self.scan.target
  if not target or target.itemID ~= itemID or not target.responseDeadline or not self:IsOpen()
      or (isPage and target.phase ~= "page") then return end
  local api = C_AuctionHouse
  if not api.HasSearchResults(target.key) then return end
  local count = api.GetNumCommoditySearchResults(itemID)
  if not IsInteger(count, 0) or count > MAX_ROWS then
    self:FinishItem(nil, "The commodity book exceeds the scan limit.")
  elseif api.HasFullCommoditySearchResults(itemID) then
    self:FinishItem(ReadBook(itemID, count))
  elseif target.phase == "page" and count <= target.previousCount then
    return
  elseif target.pages >= MAX_PAGES then
    self:FinishItem(nil, "The commodity book exceeds the page limit.")
  else
    target.previousCount = count
    target.phase = "page"
    target.responseDeadline = nil
    self:Schedule(0)
  end
end

function Reader:Start(itemIDs, onBook, onDone)
  local available, reason = self:Available()
  if not available then return nil, reason end
  if not self:IsOpen() then return nil, "Open the auction house first." end
  if self.scan then return nil, "A commodity scan is already running." end
  if NativeTradeBlocksScan(AuctionHouseFrame) then
    return nil, "Finish the current auction before scanning."
  end

  local unique, seen = {}, {}
  for _, itemID in ipairs(itemIDs) do
    if IsInteger(itemID, 1) and not seen[itemID] then
      unique[#unique + 1] = itemID
      seen[itemID] = true
      if #unique >= MAX_ITEMS then break end
    end
  end
  if #unique == 0 then return nil, "Add a commodity to the watchlist first." end

  if not self.frame then
    self.frame = CreateFrame("Frame")
    self.frame:SetScript("OnEvent", function(_, event, itemID)
      if event == "AUCTION_HOUSE_CLOSED" or event == "AUCTION_HOUSE_DISABLED" then
        self:Finish("The auction house closed.")
      else
        self:OnResults(itemID, event == "COMMODITY_SEARCH_RESULTS_ADDED")
      end
    end)
  end
  self.scan = {itemIDs = unique, index = 1, onBook = onBook, onDone = onDone,
    deadline = GetTime() + SCAN_TIMEOUT}
  self.frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
  self.frame:RegisterEvent("AUCTION_HOUSE_DISABLED")
  self.frame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
  self.frame:RegisterEvent("COMMODITY_SEARCH_RESULTS_ADDED")
  self:Schedule(0)
  return true
end

function Reader:OpenItem(itemID, quantity)
  local available, reason = self:Available()
  if not available then return nil, reason end
  if not self:IsOpen() then return nil, "Open the auction house first." end
  if not IsInteger(itemID, 1) then return nil, "Select a commodity first." end
  if NativeTradeInProgress(AuctionHouseFrame) then
    return nil, "Finish the current auction before opening another item."
  end
  self:Cancel()

  local api, frame = C_AuctionHouse, AuctionHouseFrame
  local searchContext = AuctionHouseSearchContext and AuctionHouseSearchContext.BuyCommodities
  if not (searchContext and frame.SelectBrowseResult and frame.QueryItem)
      or (InCombatLockdown and InCombatLockdown()) then
    return nil, "Find the item in the native Buy tab."
  end
  if not api.IsThrottledMessageSystemReady() then
    return nil, "The auction house is busy. Try again in a moment.", "busy"
  end
  local itemKey = api.MakeItemKey(itemID)
  local info = api.GetItemKeyInfo(itemKey)
  if not (info and info.isCommodity) then return nil, "Find the item in the native Buy tab." end

  local ok = pcall(function()
    local first = api.HasSearchResults(itemKey) and api.GetCommoditySearchResultInfo(itemID, 1)
    local displayPrice = first and first.itemID == itemID and first.unitPrice or 0
    frame:SelectBrowseResult({itemKey = itemKey, minPrice = displayPrice})
    frame:QueryItem(searchContext, itemKey)
  end)
  if not ok then return nil, "Find the item in the native Buy tab." end
  local panel = frame.CommoditiesBuyFrame
  local display = panel and panel.BuyDisplay
  if IsInteger(quantity, 1) and display and panel.IsShown and panel:IsShown()
    and display.GetItemID and display:GetItemID() == itemID and display.SetQuantitySelected then
    pcall(display.SetQuantitySelected, display, quantity)
  end
  return true
end

local function FindSellableCommodity(itemID, quantity)
  local api = C_AuctionHouse
  local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  for bag = 0, lastBag do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local entry = C_Container.GetContainerItemInfo(bag, slot)
      if entry and not entry.isLocked and entry.itemID == itemID then
        local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
        if location:IsValid() and C_Item.GetItemID(location) == itemID
            and not (C_Item.IsLocked and C_Item.IsLocked(location))
            and api.IsSellItemValid(location, false)
            and api.GetItemCommodityStatus(location) == Enum.ItemCommodityStatus.Commodity
            and api.GetAvailablePostCount(location) >= quantity then
          return location
        end
      end
    end
  end
end

function Reader:OpenSale(itemID, quantity, unitPrice)
  local available, reason = self:Available()
  if not available then return nil, reason end
  if not self:IsOpen() then return nil, "Open the auction house first." end
  if not IsInteger(itemID, 1) or not IsInteger(quantity, 1) or not IsInteger(unitPrice, 1) then
    return nil, "Enter a quantity and a price per unit first."
  end

  local frame, api = AuctionHouseFrame, C_AuctionHouse
  local sell = frame.CommoditiesSellFrame
  local other = frame.ItemSellFrame
  local token = frame.WoWTokenSellFrame
  if not (frame.SetPostItem and sell and sell.IsShown and sell.GetItem and sell.GetMaxQuantity and sell.GetQuantity
      and sell.GetUnitPrice and sell.QuantityInput and sell.QuantityInput.SetQuantity
      and sell.PriceInput and sell.PriceInput.SetAmount and sell.UpdatePostState
      and other and other.GetItem and token and token.GetItem and api.GetAvailablePostCount
      and api.IsSellItemValid and api.GetItemCommodityStatus and Enum.ItemCommodityStatus
      and Enum.ItemCommodityStatus.Commodity ~= nil and ItemLocation and ItemLocation.CreateFromBagAndSlot
      and C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemInfo
      and C_Item and C_Item.GetItemID) or (InCombatLockdown and InCombatLockdown()) then
    return nil, "Prepare this item in the native Sell tab."
  end
  if NativeTradeInProgress(frame) or sell:GetItem() or other:GetItem() or token:GetItem() then
    return nil, "Finish or clear the current auction draft first."
  end
  if not api.IsThrottledMessageSystemReady() then
    return nil, "The auction house is busy. Try again in a moment."
  end

  local found, location = pcall(FindSellableCommodity, itemID, quantity)
  if not found then return nil, "Prepare this item in the native Sell tab." end
  if not location then return nil, ("Put %d sellable units in your bags first."):format(quantity) end
  self:Cancel()

  local ok, prepared = pcall(function()
    frame:SetPostItem(location)
    local selected = sell:GetItem()
    if not (self:IsOpen() and frame == AuctionHouseFrame and sell == frame.CommoditiesSellFrame
        and sell:IsShown() and selected and selected:IsValid() and C_Item.GetItemID(selected) == itemID
        and quantity <= sell:GetMaxQuantity()) then return false end
    sell.QuantityInput:SetQuantity(quantity)
    sell.PriceInput:SetAmount(unitPrice)
    sell:UpdatePostState()
    return sell:GetItem() == selected and selected:IsValid() and C_Item.GetItemID(selected) == itemID
      and sell:GetQuantity() == quantity and sell:GetUnitPrice() == unitPrice
  end)
  if not ok or not prepared then
    return nil, "Check the item, quantity, and price in the native Sell tab."
  end
  return true
end
