local Core = unpack(select(2, ...))
local Auctions = Core:GetModule("Auctions")
local GUI, Ledger, Reader = Core.Libs.AceGUI, Core.AuctionLedger, Core.AuctionReader
local Refresh, Receipts = Core.AuctionRefresh, Core.AuctionReceipts
local money, parseMoney, name = Auctions.Money, Auctions.ParseMoney, Auctions.ItemName
local decisionText = {buy = "Relist candidate", vendor = "Vendor deal", watch = "Watch", pass = "Pass"}
local decisionOrder = {buy = 1, vendor = 1, watch = 2, pass = 3}
local lotStates = {held = "Held", listed = "Listed", closed = "Closed"}
local durations = {[2] = "2 hours", [8] = "8 hours", [24] = "24 hours"}

-- AceGUI resets pooled labels to the small caption font. Restore the role
-- before measuring text so the whole row wraps at its actual display size.
local function styleLabel(widget, face)
  widget:SetFullWidth(true)
  widget:SetFontObject(face or GameFontHighlight)
  widget:SetJustifyH("LEFT")
  if widget.label then Core:GetModule("Fonts"):ApplyLabel(widget.label) end
end

local function label(parent, text, face)
  local widget = GUI:Create("Label")
  styleLabel(widget, face)
  widget.sunderAuctionText = text
  widget:SetText(text)
  parent:AddChild(widget)
  return widget
end

local function button(parent, text, width, click)
  local widget = GUI:Create("SunderAction")
  widget.sunderAuctionText = text
  widget:SetText(text)
  widget:SetWidth(width)
  widget:SetCallback("OnClick", click)
  parent:AddChild(widget)
  return widget
end

local function dropdown(parent, title)
  local widget = GUI:Create(Core.OptionDropdown)
  widget:SetFullWidth(true)
  widget:SetLabel(title)
  parent:AddChild(widget)
  return widget
end

local function markLedgerDirty()
  Auctions.ledgerDirty = true
end

local function field(parent, title, default)
  local widget = GUI:Create(Core.OptionInput)
  widget:SetLabel(title)
  widget:SetFullWidth(true)
  widget:SetMaxLetters(35)
  widget:DisableButton(true)
  widget:SetText(default or "")
  widget:SetCallback("OnTextChanged", markLedgerDirty)
  parent:AddChild(widget)
  return widget
end

local function group(parent, layout)
  local widget = GUI:Create("SimpleGroup")
  widget:SetFullWidth(true)
  widget:SetLayout(layout)
  parent:AddChild(widget)
  return widget
end

local function watchedItems()
  local items, labels = Auctions:Watchlist(), {}
  for _, id in ipairs(items) do labels[id] = name(id) end
  return labels, items
end

local function sampleProgress(result, time)
  if not result or result.decision ~= "watch" or not result.sampleGoal or result.baseline or not result.depthPrice then return end
  local samples = result.savedSamples or result.samples or 0
  local remaining = result.nextSampleAt and math.ceil((result.nextSampleAt - time) / 60)
  local text = ("Price history %d of %d"):format(math.min(samples, result.sampleGoal), result.sampleGoal)
  if remaining and remaining > 0 then return text .. (" · Next sample in %d min"):format(remaining) end
  if samples >= result.sampleGoal then return text .. " · Checked against the next quote" end
  return text
end

local function decision(result, book)
  if not book then return "Unavailable" end
  return decisionText[result.decision] or "Watch"
end

local function quoteDetails(result, book, config, time, sharedCount, canOpen)
  local scope = sharedCount and ("All %d items · "):format(sharedCount) or ""
  local lines = {scope .. decision(result, book) .. " · " .. result.reason}
  if book and time - book.observedAt > Auctions.QuoteAge then
    lines[#lines + 1] = canOpen and "Open in AH for a fresh native quote." or "Recheck at a faction Auction House for a fresh quote."
  end
  if book and book.levels[1] then
    local tier = book.levels[1]
    lines[#lines + 1] = ("%d available at %s each · Checked %s"):format(
      tier.quantity, money(tier.unitPrice), date("%H:%M:%S", book.observedAt))
  end
  local progress = sampleProgress(result, time)
  if progress then
    lines[#lines + 1] = progress
  elseif result.samples then
    lines[#lines + 1] = ("%d earlier price samples%s"):format(result.samples,
      result.baseline and (" · Reference " .. money(result.baseline) .. " each") or "")
  end
  if result.decision == "vendor" then
    lines[#lines + 1] = ("Buy %d for %s total · Highest quoted unit price %s"):format(
      result.quantity, money(result.cost), money(result.maxUnitPrice))
    lines[#lines + 1] = ("Sell to an NPC vendor for %s each · %s total · %s gain"):format(
      money(result.vendorPrice), money(result.vendorProceeds), money(result.net))
  elseif result.decision == "buy" then
    lines[#lines + 1] = ("%d units for %s total · Highest quoted unit price %s"):format(
      result.quantity, money(result.cost), money(result.maxUnitPrice))
    lines[#lines + 1] = ("List at %s each for %dh · %s deposit"):format(
      money(result.target), config.duration, money(result.deposit))
    lines[#lines + 1] = ("If all sell · %s gain after estimated fees"):format(money(result.net))
    lines[#lines + 1] = ("If resale falls to %s and one deposit is lost · %s"):format(
      money(result.stressPrice), money(result.stress))
    if result.vendorStress then
      lines[#lines + 1] = ("If the lot goes to a vendor after an expiry · %s"):format(money(result.vendorStress))
    end
    lines[#lines + 1] = ("%d sales to recover the outlay · Includes deposit return on full sale"):format(result.cashBreakEven)
  end
  return table.concat(lines, "\n")
end

local function setText(widget, value)
  if widget.sunderAuctionText == value then return end
  widget.sunderAuctionText = value
  widget:SetText(value)
  return true
end

local function rowText(title, result, book, time, shared, waiting)
  if not result then return waiting and (title .. " · " .. waiting) or title end
  local lowest, nextLevel = book and book.levels[1], book and book.levels[2]
  local price = result.lowestPrice or lowest and lowest.unitPrice
  local quantity = result.lowestQuantity or lowest and lowest.quantity
  local nextPrice = result.nextPrice or nextLevel and nextLevel.unitPrice
  local nextQuantity = result.nextQuantity or nextLevel and nextLevel.quantity
  local state = decision(result, book)
  local line = shared and result.decision == "pass" and title or (title .. " · " .. state)
  if price then
    line = line .. ("\n%d at %s each"):format(quantity, money(price))
    if nextPrice then line = line .. (" · Next %d at %s each"):format(nextQuantity, money(nextPrice)) end
  end
  if result.decision == "vendor" then
    return line .. ("\nBuy %d · Sell to a vendor · %s gain"):format(result.quantity, money(result.net))
  elseif result.decision == "buy" then
    return line .. ("\nBuy %d · %s estimated gain if all sell"):format(result.quantity, money(result.net))
  end
  local detail = sampleProgress(result, time) or (not shared and result.reason)
  return detail and line .. "\n" .. detail or line
end

-- The visible geometry may be unavailable while AceGUI reflows a pane.
local function distance(a, b)
  if issecretvalue and (issecretvalue(a) or issecretvalue(b)) then return end
  if canaccessvalue and (not canaccessvalue(a) or not canaccessvalue(b)) then return end
  if type(a) == "number" and type(b) == "number" and math.abs(a) < math.huge and math.abs(b) < math.huge then
    return a - b
  end
end

-- Keep the same AceGUI controls and quote guards as the two sections trade places.
local function showDetails(self, view, row)
  if self.watchView ~= view then return end
  local list = view.content
  if row then
    self.manualWatchItemID = row.itemID
    view.returnInset = distance(list.scrollframe:GetTop(), row.frame:GetTop())
  end
  local children = list.children
  local last = #children
  if row then
    children[last - 1], children[last] = view.details, view.watchlist
    if not view.back then
      view.back = button(view.actions, Core:Localize("Back to results"), 155, function()
        showDetails(self, view)
      end)
    end
  else
    children[last - 1], children[last] = view.watchlist, view.details
    -- Back is the final action and only belongs to an explicit detail visit.
    GUI:Release(table.remove(view.actions.children))
    view.back = nil
  end
  self:RefreshView()
  local value = 0
  if not row then
    local range = distance(list.content:GetHeight(), list.scrollframe:GetHeight()) or 0
    for _, result in ipairs(view.rows) do
      if result.selected and range > 0 then
        local position = distance(list.content:GetTop(), result.frame:GetTop())
        if position then
          local offset = position - (view.returnInset or 0)
          value = math.max(0, math.min(1000, 1000 * offset / range))
        end
        break
      end
    end
  end
  list.scrollbar:SetValue(value)
end

-- The watchlist stays dark independently of tab colors. Mix only enough
-- white into a dark foreground to keep its hue and lift the small glyphs.
local function resultAccent()
  local accent = Core:GetThemeColor("tabHighlightTextColor")
  local r, g, b = accent.r, accent.g, accent.b
  local luma = .2126 * r + .7152 * g + .0722 * b
  if luma >= .64 then return r, g, b end
  local lift = (.64 - luma) / (1 - luma)
  return r + (1 - r) * lift, g + (1 - g) * lift, b + (1 - b) * lift
end

local function refreshRows(self, view, labels, order, scores, books, time, shared, waiting)
  local changed = #view.rows ~= #order
  if changed then
    view.pressedRow = nil
    view.results:ReleaseChildren()
    view.rows = {}
    for index = 1, #order do
      local row = GUI:Create("InteractiveLabel")
      styleLabel(row)
      row.sunderAuctionText = nil
      row.selected = nil
      row:SetImage("Interface\\AddOns\\Sunder\\Media\\Icons\\right.tga")
      row:SetImageSize(12, 12)
      -- AceGUI measures text against the image, then anchors both at the top.
      -- Keep its measured width and height but center the cue independently.
      local measure = row.OnWidthSet
      row.OnWidthSet = function(widget, width)
        measure(widget, width)
        if width < 216 then return end
        widget.image:ClearAllPoints()
        widget.image:SetPoint("LEFT", widget.frame, "LEFT")
        widget.label:ClearAllPoints()
        -- A single unpriced line still needs a usable click target.
        local compact = widget.frame.height < 24
        if compact then widget:SetHeight(24) end
        local anchor = compact and "LEFT" or "TOPLEFT"
        widget.label:SetPoint(anchor, widget.frame, anchor, 16, 0)
      end
      row:SetHighlight("Interface\\Buttons\\WHITE8X8")
      row.highlight:SetVertexColor(.8, .8, .8, .09)
      row:SetCallback("OnRelease", function(widget)
        widget.OnWidthSet = measure
        widget:SetImage(nil)
        widget.image:SetVertexColor(1, 1, 1, 1)
        widget.highlight:SetVertexColor(1, 1, 1, 1)
        widget.itemID, widget.selected, widget.sunderAuctionText = nil, nil, nil
      end)
      -- InteractiveLabel fires OnClick on mouse-down. Only a matching release
      -- inside the unchanged row can navigate. The pooled hook owns no view.
      if not row.frame.sunderResultHook then
        row.frame:HookScript("OnMouseUp", function(frame, key)
          frame.obj:Fire("OnResultRelease", key)
        end)
        row.frame.sunderResultHook = true
      end
      row:SetCallback("OnClick", function(widget, _, key)
        view.pressedRow = key == "LeftButton" and widget or nil
      end)
      row:SetCallback("OnLeave", function(widget)
        if view.pressedRow == widget then view.pressedRow = nil end
      end)
      row:SetCallback("OnResultRelease", function(widget, _, key)
        local pressed = view.pressedRow
        view.pressedRow = nil
        if pressed == widget and key == "LeftButton" and widget.frame:IsMouseOver() then
          showDetails(self, view, widget)
        end
      end)
      view.rows[index] = row
      view.results:AddChild(row)
    end
  end
  local r, g, b = resultAccent()
  local tint = ("|cff%02x%02x%02x"):format(
    math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
  for index, id in ipairs(order) do
    local row = view.rows[index]
    if view.pressedRow == row and row.itemID ~= id then view.pressedRow = nil end
    row.itemID = id
    local selected = id == self.watchItemID
    row.image:SetVertexColor(r, g, b)
    local text = rowText(labels[id], scores[id], books[id], time, shared, waiting)
    -- Keep selection understandable without color and across a live re-sort.
    if selected then
      text = tint .. "Selected · " .. text .. "|r"
      row:SetColor(r, g, b)
    else
      -- Explicit text color keeps a previous selection from looking active on hover.
      text = "|cffffffff" .. text .. "|r"
      if row.selected ~= false then row:SetColor(1, 1, 1) end
    end
    changed = setText(row, text) or changed
    row.selected = selected
  end
  if changed then view.results:DoLayout() end
end

function Auctions:RefreshView()
  if not self.window or not self.window.frame:IsShown() or not self.watchView then return end
  local view = self.watchView
  local available, issue = Reader:Available()
  local opened, faction = Reader:IsOpen(), self:HasFactionHouse()
  local status = self.status
  if not available then
    status = issue
  elseif self.houseDisabled then
    status = "The Auction House is unavailable."
  elseif not opened then
    status = "Open a faction Auction House to check prices."
  elseif not status then
    status = faction and "Waiting for the next auction check." or "Confirm this is your faction's Auction House to begin refreshing."
  end
  view.status:SetText(status)
  local scanText = faction and (self.autoPaused and "Resume refreshing" or "Pause refreshing") or "Scan faction AH"
  if setText(view.scan, scanText) then view.scan:SetWidth(155) end
  view.scan:SetDisabled(not available or not opened or not not self.houseDisabled)
  view.refresh:SetDisabled(not (available and faction) or not not self.scanning)
  view.autoStatus:SetText(faction and not self.autoPaused and "Automatic refresh on while the watchlist is open." or "")

  local config, time = self:TradingSettings()
  local labels, ids = watchedItems()
  local order, summaries, books, freshDeals = {}, {}, {}, {}
  local checked, priced, relists, vendors, building, unavailable, aging = 0, 0, 0, 0, 0, 0, 0
  local shared = #ids > 1
  for _, id in ipairs(ids) do
    -- Holdings and budgets can change between scans. Share this evaluation across the entire view.
    local score, book = self:CurrentResult(id)
    summaries[id], books[id] = score, book
    local first = summaries[ids[1]]
    shared = shared and score and not score.net and score.reason == first.reason
      and decision(score, book) == decision(first, books[ids[1]])
    if book then
      checked = checked + 1
      if book.levels[1] then priced = priced + 1 end
      if time - book.observedAt > self.ResultAge then
        aging = aging + 1
      elseif score and score.net then
        freshDeals[id] = true
        if score.decision == "vendor" then vendors = vendors + 1 else relists = relists + 1 end
      elseif score and sampleProgress(score, time) then
        building = building + 1
      end
    elseif score then
      checked = checked + 1
      unavailable = unavailable + 1
    end
    order[#order + 1] = id
  end
  table.sort(order, function(first, second)
    local a, b = summaries[first], summaries[second]
    local rankA = a and (freshDeals[first] and 1 or math.max(2, decisionOrder[a.decision] or 4)) or 4
    local rankB = b and (freshDeals[second] and 1 or math.max(2, decisionOrder[b.decision] or 4)) or 4
    if rankA ~= rankB then return rankA < rankB end
    local netA, netB = freshDeals[first] and a.net or 0, freshDeals[second] and b.net or 0
    if netA ~= netB then return netA > netB end
    if labels[first] ~= labels[second] then return labels[first] < labels[second] end
    return first < second
  end)
  local id = labels[self.manualWatchItemID] and self.manualWatchItemID or order[1]
  self.watchItemID = id
  local summary = ("%d of %d checked · %d priced"):format(checked, #ids, priced)
  local deals = relists + vendors
  if (opened or checked > 0) and deals == 0 then summary = summary .. " · 0 deals" end
  if relists > 0 then summary = summary .. (" · %d relist %s"):format(relists, relists == 1 and "candidate" or "candidates") end
  if vendors > 0 then summary = summary .. (" · %d vendor %s"):format(vendors, vendors == 1 and "deal" or "deals") end
  if unavailable > 0 then summary = summary .. (" · %d unavailable"):format(unavailable) end
  local scan = self.ResultsStatus and self:ResultsStatus()
  if scan and scan.scannedAt then summary = summary .. ("\nLast full scan %s"):format(date("%H:%M:%S", scan.scannedAt)) end
  if deals == 0 and building > 0 then
    summary = summary .. "\nLearning normal prices. Relist estimates use three usable price checks at least 20 minutes apart."
  elseif deals == 0 and aging > 0 then
    summary = summary .. "\nOlder results need a fresh quote."
  elseif deals == 0 and priced > 0 and not self.scanning then
    summary = summary .. "\nNo deals meet the current limits."
  elseif priced == 0 and checked > unavailable and not self.scanning then
    summary = summary .. "\nThis scan returned no buyout prices."
  end
  if shared and view.content.children[#view.content.children] == view.details then
    summary = summary .. ("\nAll %d items · %s · %s"):format(#ids, decision(summaries[id], books[id]), summaries[id].reason)
  end
  setText(view.overview, summary)
  local waiting = checked > 0 and (scan and scan.checking and "Pending" or "Unchecked")
  refreshRows(self, view, labels, order, summaries, books, time, shared, waiting)
  local score, book = summaries[id], books[id]
  setText(view.selection, id and (name(id) .. " · Details") or "Item details")
  local canOpen = book and id and self:CanOpenQuote(id)
  local detail
  if score then
    detail = quoteDetails(score, book, config, time, shared and #ids, canOpen)
  elseif not id then
    detail = "Add an item to your watchlist in Settings."
  elseif self.scanning then
    detail = "Waiting for a scan result."
  else
    detail = available and faction and "No scan result yet. Choose Recheck item for a quote." or "No scan result yet."
  end
  setText(view.detail, detail)
  local canRecheck = available and faction and id and not self.scanning
  if not canRecheck or view.recheckPressed ~= id then view.recheckPressed = nil end
  view.recheck:SetDisabled(not canRecheck)
  -- A new book for the same item also replaces the quote under the pointer.
  if not canOpen or view.openBook ~= book then view.openPressed = nil end
  view.openBook = canOpen and book or nil
  view.open:SetDisabled(not canOpen)
  local signal = id and self.LatestSignal(self:Market(), id)
  local paper = ""
  if signal then
    local samples = {}
    for _, measurement in ipairs({signal.quarter or false, signal.hour or false}) do
      if measurement then
        samples[#samples + 1] = ("%d after %dm"):format(
          measurement.units, math.floor((measurement.time - signal.time) / 60))
      end
    end
    paper = ("Paper observation from %s · %d units offered at or below %s"):format(
      date("%m/%d %H:%M", signal.time), signal.quantity, money(signal.maxUnitPrice))
    if #samples > 0 then
      paper = paper .. "\nUnits still offered at that ceiling · " .. table.concat(samples, ", ")
    elseif time - signal.time <= 4 * 60 * 60 then
      paper = paper .. "\nRefreshes check this price again after 15 minutes and an hour."
    end
  end
  view.paper:SetText(paper)
  view.content:DoLayout()
end

-- Only the dispatcher survives recycling. AceGUI clears the view callback on release.
local function onQuotePress(widget, callback)
  local frame = widget.frame
  if not frame.sunderQuoteHook then
    frame:HookScript("OnMouseDown", function(row, key)
      if key == "LeftButton" then row.obj:Fire("OnQuotePress") end
    end)
    frame.sunderQuoteHook = true
  end
  widget:SetCallback("OnQuotePress", callback)
end

function Auctions:BuildWatchView(content)
  local view = {content = content, rows = {}}
  self.watchView = view
  view.status = label(content, "")
  local bar = group(content, "Flow")
  view.scan = button(bar, "Scan faction AH", 155, function()
    if self:HasFactionHouse() then self:ToggleRefresh() else self:Scan() end
  end)
  view.refresh = button(bar, "Refresh now", 125, function() self:Scan() end)
  button(bar, "Settings", 105, function() Core:GetModule("Config"):OpenSettings("auctions") end)
  view.autoStatus = label(content, "")
  view.overview = label(content, "")
  view.watchlist = group(content, "List")
  local heading = GUI:Create("Heading")
  heading:SetFullWidth(true)
  heading:SetText("Watchlist")
  view.watchlist:AddChild(heading)
  view.results = group(view.watchlist, "List")
  view.details = group(content, "List")
  local separator = GUI:Create("Heading")
  separator:SetFullWidth(true)
  view.details:AddChild(separator)
  view.selection = label(view.details, "", GameFontNormal)
  view.detail = label(view.details, "")
  local actions = group(view.details, "Flow")
  view.actions = actions
  view.recheck = button(actions, "Recheck item", 140, function()
    local id = view.recheckPressed
    view.recheckPressed = nil
    if self.watchView == view and id and id == self.watchItemID then self:Scan(id) end
  end)
  onQuotePress(view.recheck, function() view.recheckPressed = self.watchItemID end)
  view.open = button(actions, "Open in AH", 130, function()
    local itemID = view.openPressed
    view.openPressed = nil
    if self.watchView ~= view then return end
    if itemID and itemID == self.watchItemID then
      self:OpenQuote(itemID)
    else
      view.status:SetText("Prices changed. Review the item and choose Open in AH again.")
      view.content:DoLayout()
    end
  end)
  onQuotePress(view.open, function()
    view.openPressed = view.openBook and self.watchItemID
  end)
  view.paper = label(view.details, "", GameFontHighlightSmall)
  self:RefreshView()
end

local coinHelp = "Use g, s or c for money. A number without a unit means gold."

local function purchaseForm(self, content, store, apply)
  label(content, "Record the quantity and total you actually paid on the faction Auction House.")
  local labels, keys = watchedItems()
  local item = dropdown(content, "Purchased item")
  item:SetList(labels, keys, Core.OptionChoice)
  item:SetValue(labels[self.tradeItemID] and self.tradeItemID or nil)
  item:SetCallback("OnValueChanged", markLedgerDirty)
  local quantity = field(content, "Units purchased")
  label(content, coinHelp)
  local cost = field(content, "Total paid, such as 97s 60c")
  button(content, "Record purchase", 155, function()
    local lot, problem = self:RecordPurchase(store, item:GetValue(), tonumber(quantity:GetText()), parseMoney(cost:GetText()))
    if lot then self.selectedLotID = lot.id end
    apply("Purchase recorded.", lot, problem)
  end)
end

local function manualControls(self, content)
  button(content, self.manualLedger and "Hide manual entry" or "Enter manually", 165, function()
    self.manualLedger = not self.manualLedger
    self:RefreshLedger()
  end)
  return self.manualLedger
end

local function listingForm(self, content, store, lot, apply)
  label(content, ("Prepare a listing for all %d remaining units."):format(lot.remaining))
  local draft = self.saleDraft
  local price = draft and draft.lotID == lot.id and draft.price or lot.target
  label(content, coinHelp)
  local unitPrice = field(content, "Price per unit", price and money(price))
  if lot.target then label(content, "The saved target comes from the buy-time scan. Check the live asking prices before posting.") end
  button(content, "Prepare in Sell tab", 165, function()
    local ok, reason = self:StageSale(lot, parseMoney(unitPrice:GetText()))
    if not ok then apply(nil, nil, reason) end
  end)
  label(content, "Confirm the duration, quantity and deposit in the native Sell tab. The confirmed listing is tracked when it can be matched to this lot.")
  if not manualControls(self, content) then return end
  local deposit = field(content, "Total deposit paid")
  local duration = dropdown(content, "Listing duration")
  duration:SetList(durations, {2, 8, 24}, Core.OptionChoice)
  local config = self:TradingSettings()
  duration:SetValue(config.duration)
  duration:SetCallback("OnValueChanged", markLedgerDirty)
  button(content, "Record listing", 155, function()
    local _, time = self:TradingSettings()
    local recorded, reason = Ledger.Post(store, lot.id, lot.remaining, parseMoney(unitPrice:GetText()),
      parseMoney(deposit:GetText()), duration:GetValue(), time)
    if recorded then self.saleDraft = nil end
    apply("Listing recorded.", recorded, reason)
  end)
  local settlement = field(content, "Total recovered for the remainder, if liquidated")
  button(content, "Record liquidation", 165, function()
    local _, time = self:TradingSettings()
    apply("Liquidation recorded.", Ledger.Settle(store, lot.id, parseMoney(settlement:GetText()), time))
  end)
end

local function vendorForm(self, content, store, lot, apply)
  local expected = lot.remaining * lot.vendorPrice
  label(content, ("Sell these %d units to an NPC vendor. Expected proceeds %s at %s each."):format(
    lot.remaining, money(expected), money(lot.vendorPrice)))
  label(content, coinHelp)
  local proceeds = field(content, "Actual total received", money(expected))
  button(content, "Record vendor sale", 165, function()
    local _, time = self:TradingSettings()
    apply("Vendor sale recorded.", Ledger.Settle(store, lot.id, parseMoney(proceeds:GetText()), time))
  end)
end

local function salesForm(self, content, store, lot, apply)
  local listing = lot.listing
  label(content, ("%d units listed · %s each · %dh · %s deposit"):format(
    listing.quantity, money(listing.unitPrice), listing.durationHours, money(listing.deposit)))
  label(content, listing.autoReceipt
    and "Matched auction mail is recorded when you collect it."
    or "This listing needs manual receipt entry.")
  if not manualControls(self, content) then return end
  label(content, "Use running totals from paid receipts only. Enter returned deposits separately. Leave uncertain sales for review.")
  local quantity = field(content, "Units sold on this listing", tostring(listing.sold))
  label(content, coinHelp)
  local net = field(content, "Net sale proceeds, excluding deposit", money(listing.net))
  local returned = field(content, "Deposit returned", money(listing.returned))
  button(content, "Record paid sales", 155, function()
    local _, time = self:TradingSettings()
    local updated, failure = Ledger.Sale(store, lot.id, tonumber(quantity:GetText()), parseMoney(net:GetText()),
      parseMoney(returned:GetText()), time)
    if updated then Receipts:CloseReturned(store, updated) end
    apply("Paid sales recorded.", updated, failure)
  end)
  label(content, "When the listing expires or is cancelled, record all paid sales first, then record the returned stock.")
  button(content, "Record returned stock", 185, function()
    local _, time = self:TradingSettings()
    if tonumber(quantity:GetText()) ~= listing.sold or parseMoney(net:GetText()) ~= listing.net
      or parseMoney(returned:GetText()) ~= listing.returned then
      apply(nil, nil, "Record the paid sales above before recording the returned stock.")
      return
    end
    apply("Returned stock recorded.", Ledger.Close(store, lot.id, nil, time))
  end)
end

local function reviewReceipts(content, queue)
  if not queue then return end
  local labels, order, entries = {}, {}, {}
  for index = #queue, 1, -1 do
    local receipt = queue[index]
    if not receipt.reviewed then
      entries[index] = receipt
      order[#order + 1] = index
      labels[index] = ("%s · %d × %s"):format(date("%m/%d %H:%M", receipt.time), receipt.quantity, receipt.name)
    end
  end
  if #order == 0 then return end
  local chooser = dropdown(content, "Collected receipts to review")
  chooser:SetList(labels, order, Core.OptionChoice)
  chooser:SetValue(order[1])
  local detail = label(content, "")
  local function showReceipt()
    local entry = entries[chooser:GetValue()]
    if not entry then detail:SetText(""); return end
    local details = entry.kind == "sale"
      and ("Net proceeds %s · Returned deposit %s"):format(money(entry.net), money(entry.deposit))
      or ("%d units returned in mail."):format(entry.quantity)
    detail:SetText(entry.reviewed and "Reviewed." or details)
    content:DoLayout()
  end
  chooser:SetCallback("OnValueChanged", showReceipt)
  button(content, "Mark reviewed", 155, function()
    local receipt = entries[chooser:GetValue()]
    if receipt then receipt.reviewed = true; showReceipt() end
  end)
  showReceipt()
end

function Auctions:RefreshLedger(message)
  local content = self.ledgerView
  if not content then return end
  self.ledgerDirty = nil
  content:ReleaseChildren()
  local market, problem = self:Market(true)
  if not market then
    label(content, problem)
    return
  end
  local store = market.ledger
  local options, order = {[0] = "New purchase"}, {0}
  local selected, total = nil, 0
  for _, lot in ipairs(Ledger.Lots(store)) do
    options[lot.id] = ("#%d · %s · %s"):format(lot.id, name(lot.itemID), lotStates[lot.state])
    order[#order + 1] = lot.id
    if lot.id == self.selectedLotID or (not self.selectedLotID and not selected) then selected = lot end
    total = total + lot.realized
  end
  local exposure = Ledger.Exposure(store)
  label(content, ("Recorded net %s · Inventory and deposits at risk %s"):format(money(total), money(exposure)))
  local chooser = dropdown(content, "Trade lot")
  chooser:SetList(options, order, Core.OptionChoice)
  chooser:SetValue(selected and selected.id or 0)
  chooser:SetCallback("OnValueChanged", function(_, _, id)
    self.selectedLotID = id
    self.manualLedger = nil
    self:RefreshLedger()
  end)
  local notice = label(content, message or self.journalStatus or "")
  self.ledgerNotice = notice
  local function apply(success, lot, failure)
    if lot then
      self:RefreshLedger(success)
    else
      notice:SetText(failure and ("|cffff8080" .. failure .. "|r"))
      content:DoLayout()
      -- Reveal a clipped rejection without rebuilding the draft. Passive updates keep their offset.
      local inset = distance(content.scrollframe:GetTop(), notice.frame:GetTop())
      if not inset or inset < 0 then content.scrollbar:SetValue(0) end
    end
  end
  if not selected then
    label(content, "Sunder records verified purchases started with Open in AH and matched auction mail. Check for an existing record before entering a purchase.")
    if manualControls(self, content) then purchaseForm(self, content, store, apply) end
  else
    label(content, ("%d bought for %s · %d sold · %d remaining"):format(
      selected.quantity, money(selected.cost), selected.sold, selected.remaining))
    label(content, ("Realized net %s · Cash difference %s · Deposits lost %s"):format(
      money(selected.realized), money(selected.cash), money(selected.lostDeposit)))
    if selected.state == "listed" then
      salesForm(self, content, store, selected, apply)
    elseif selected.state == "held" and selected.exit == "vendor" and type(selected.vendorPrice) == "number" then
      vendorForm(self, content, store, selected, apply)
    elseif selected.state == "held" then
      listingForm(self, content, store, selected, apply)
    end
  end
  reviewReceipts(content, market.receiptReview)
  content:DoLayout()
end

function Auctions:BuildViewTab(tabs, key)
  self.viewTab = key
  self.watchView, self.ledgerView, self.ledgerNotice, self.ledgerDirty = nil, nil, nil, nil
  tabs:ReleaseChildren()
  local content = GUI:Create("ScrollFrame")
  content:SetLayout("List")
  tabs:AddChild(content)
  if key == "ledger" then
    Refresh:Stop()
    if self.scanning then self:CancelScan() end
    self.ledgerView = content
    self:RefreshLedger()
  else
    self:BuildWatchView(content)
    Refresh:Sync(self)
  end
end

local function rect(frame)
  if not (frame and frame.GetRect and frame.GetEffectiveScale) then return end
  local x, y, width, height = frame:GetRect()
  if not x then return end
  local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return x * scale, y * scale, (x + width) * scale, (y + height) * scale
end

function Auctions:RestoreViewLayer()
  if self.tradeLayer and self.window then
    self.window.frame:SetFrameStrata("FULLSCREEN_DIALOG")
    self.tradeLayer = nil
  end
end

function Auctions:KeepViewBesideTrade()
  local frame = self.window and self.window.frame
  if not (frame and frame.SetFrameStrata and Reader:IsOpen()) then return end
  local left, bottom, right, top = rect(AuctionHouseFrame)
  local x, y, x2, y2 = rect(frame)
  if not left or not x then return end
  if x >= right or x2 <= left or y >= top or y2 <= bottom then
    self:RestoreViewLayer()
    return
  end
  local leftSpace = left - 22
  local rightSpace = UIParent:GetWidth() - right - 22
  local space = math.max(leftSpace, rightSpace)
  if space >= 370 then
    local width = math.min(frame:GetWidth(), space)
    self.window:SetWidth(width)
    frame:ClearAllPoints()
    local side = rightSpace >= leftSpace and right + 12 or (left - width - 12)
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", side, top)
    self:RestoreViewLayer()
  else
    frame:SetFrameStrata("LOW")
    self.tradeLayer = true
  end
end

function Auctions:ShowView()
  if not self.window then
    local window = GUI:Create("Frame")
    self.window = window
    window:SetTitle("Sunder Auctions")
    window:SetWidth(math.min(620, UIParent:GetWidth() - 32))
    window:SetHeight(math.min(570, UIParent:GetHeight() - 48))
    window:SetLayout("Fill")
    window.frame:SetClampedToScreen(true)
    window:SetCallback("OnClose", function()
      self.pendingQuote = nil
      Refresh:Stop()
      self:CancelScan(self.scanning and "Scan stopped." or nil)
      self.watchView, self.ledgerView, self.ledgerNotice, self.ledgerDirty = nil, nil, nil, nil
      window:ReleaseChildren()
    end)
    Core:GetModule("Ellesmere"):SkinWindow(window)
  end
  self:RestoreViewLayer()
  if not self.watchView and not self.ledgerView then
    local tabs = GUI:Create("TabGroup")
    tabs:SetTabs({{text = "Scan results", value = "watch"}, {text = "Trade log", value = "ledger"}})
    tabs:SetLayout("Fill")
    tabs:SetCallback("OnGroupSelected", function(widget, _, key) self:BuildViewTab(widget, key) end)
    self.window:AddChild(tabs)
    self.window:Show()
    tabs:SelectTab(self.viewTab or "watch")
  else
    self.window:Show()
    self:RefreshView()
    Refresh:Sync(self)
  end
end
