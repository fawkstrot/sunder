assert(A_Admin, "This scenario must run in wow-ui-sim")
local core = assert(LibStub("AceAddon-3.0"):GetAddon("Sunder"))
local auctions, config = core:GetModule("Auctions"), core:GetModule("Config")
assert(core.features.auctions and core.db.profile.auctions.enabled)
core.Libs.AceConfigRegistry:ValidateOptionsTable(config.options, "Sunder")
config:OpenSettings("auctions")
auctions:Open()
assert(auctions.window.frame:IsShown() and auctions.watchView)
assert(not auctions.scanning, "Opening the pilot started a scan")
local tabs = auctions.window.children[1]
tabs:SelectTab("ledger")
assert(auctions.ledgerView and not auctions.watchView)
tabs:SelectTab("watch")
assert(auctions.watchView and not auctions.ledgerView)
auctions.window:Hide()
assert(not auctions.watchView and not auctions.ledgerView)

-- Feed a deterministic warm opportunity alongside first-scan price rows.
-- The simulator has no live auction book.
local scenarioPrices = {
  [2592] = {name = "Wool Cloth", price = 160, quantity = 4, nextPrice = 350},
  [4306] = {name = "Silk Cloth", price = 85},
  [4338] = {name = "Mageweave Cloth", price = 212},
  [2772] = {name = "Iron Ore", price = 180},
  [3575] = {name = "Iron Bar", price = 301},
  [3858] = {name = "Mithril Ore", price = 225},
  [3860] = {name = "Mithril Bar", price = 270},
  [4234] = {name = "Heavy Leather", price = 114},
  [2452] = {name = "Swiftthistle", price = 160},
  [3355] = {name = "Wild Steelbloom", price = 98},
  [15992] = {name = "Dense Blasting Powder", price = 590},
}
core.Libs.AceConfigDialog:Close("Sunder")
core:GetModule("Whispers"):CloseMessages()

-- Supply only the market and game inputs. Scan owns the cached books and
-- snapshots the prior samples used when the view scores them again.
local reader = core.AuctionReader
local market = {history = {}, paper = {}, ledger = {}}
local now = reader.ServerTime()
local available, isOpen, start = reader.Available, reader.IsOpen, reader.Start
local getMarket, getMoney, house = auctions.Market, GetMoney, C_AuctionHouse
local itemCount, itemInfo = C_Item.GetItemCount, C_Item.GetItemInfo
local itemName = C_Item.GetItemNameByID
C_Item.GetItemNameByID = function(id)
  return scenarioPrices[id] and scenarioPrices[id].name or itemName(id)
end
C_Item.GetItemCount = function() return 0 end
C_Item.GetItemInfo = function() return nil end
GetMoney = function() return 200000 end
C_AuctionHouse = {CalculateCommodityDeposit = function(_, _, quantity) return quantity * 5 end}
auctions.Market = function() return market end
reader.Available = function() return true end
reader.IsOpen = function() return true end
function reader:Start(ids, onBook, onDone)
  for _, id in ipairs(ids) do
    local item = assert(scenarioPrices[id])
    local levels = {{unitPrice = item.price, quantity = item.quantity or 25}}
    if item.nextPrice then
      levels[2] = {unitPrice = item.nextPrice, quantity = 30}
      market.history[id] = {
        {price = item.nextPrice, time = now - 3600},
        {price = item.nextPrice, time = now - 2400},
        {price = item.nextPrice, time = now - 1200},
      }
    end
    onBook(id, {itemID = id, complete = true, observedAt = now, levels = levels})
  end
  onDone()
  return true
end
local ok, failure = pcall(function()
  assert(auctions:Scan(), auctions.status)
  -- The synthetic auction house closes before the results open. No live
  -- request or automatic refresh should run in this scenario.
  reader.IsOpen = function() return false end
  auctions.status = "Example scan · Synthetic prices"
  auctions:Open()
  local view = auctions.watchView
  assert(view.rows[1].itemID == 2592, "The estimated flip did not lead the results")
  assert(#view.rows == 11, "Some scan results are hidden")
  assert(view.rows[1].sunderAuctionText:find("Buy 4", 1, true), "The first row lost its lot size")
  assert(view.detail.sunderAuctionText:find("3 earlier price samples", 1, true), "The scan counted its own quote")
  assert(view.overview.sunderAuctionText:find("1 relist candidate", 1, true), "The overview lost the relist estimate")
  assert(view.rows[2].sunderAuctionText:find("Price history 1 of 3", 1, true), "Missing first-scan sample progress")
end)
reader.Available, reader.IsOpen, reader.Start = available, isOpen, start
auctions.Market, GetMoney, C_AuctionHouse = getMarket, getMoney, house
C_Item.GetItemCount, C_Item.GetItemInfo, C_Item.GetItemNameByID = itemCount, itemInfo, itemName
assert(ok, failure)
print("SUNDER_SIM_PASS: Auctions settings, trade log and ranked scan results opened")
