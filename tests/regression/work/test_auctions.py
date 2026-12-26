"""Exercise the optional Auctions controller and both player-facing AceGUI tabs."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

modules = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute('Core = {}; assert(loadstring(...))("Sunder", {Core})',
            (modules / "AuctionReader.lua").read_text(encoding="utf-8"))
lua.execute("""
Auctions = {}
Reader = Core.AuctionReader
Reader.open, Reader.starts, Reader.handoffs = false, 0, 0
function Reader:Available() return true end
function Reader:IsOpen() return self.open end
function Reader:CanRefresh() return self.open end
function Reader:Start(ids, item, done)
  assert(self.open)
  self.starts = self.starts + 1
  self.request = {ids=ids, item=item, done=done}
  return true
end
function Reader:Cancel() self.request = nil end
function Reader:OpenItem(id, quantity)
  assert(self.open and not self.request)
  if self.busy then return nil, "Native AH busy.", "busy" end
  self.handoffs = self.handoffs + 1
  self.lastItem, self.lastQuantity = id, quantity
  return true
end
function Reader:OpenSale(id, quantity, price)
  assert(self.open and not self.request)
  self.staged = {id, quantity, price}
  return true
end

local defaults = {
  enabled=true, watchlist="", duration=8, minimumProfit=100,
  maxTradePercent=5, maxExposurePercent=15, maxSessionPercent=10, maxUnits=20,
}
local profile = {}
for key, value in pairs(defaults) do profile[key] = value end
setmetatable(profile, {__index=defaults})
local callbacks = {}
Core = {
  defaults={profile={auctions=defaults}}, AuctionReader=Reader, Libs={},
  db={profile={auctions=profile}, char={}, RegisterCallback=function(owner, event, method)
    callbacks[event] = function() owner[method](owner) end
  end},
}
Trades = {}
function Trades:SetEnabled(enabled) self.enabled=enabled end
function Trades:IsBusy() return false end
function Trades:ArmBuy(id, market) self.armed={id=id, market=market} end
Receipts = {}
function Receipts:SetEnabled(enabled) self.enabled=enabled end
function Receipts:CloseReturned(store, lot) end
Core.AuctionTrades, Core.AuctionReceipts = Trades, Receipts
setmetatable(Core.db.profile, {__index=function(_, key)
  if key=="auctions" then
    local values = setmetatable({}, {__index=defaults})
    Core.db.profile.auctions = values
    return values
  end
end})
Config = {}
function Config:OpenSettings(key) self.opened = key end
Ellesmere = {}
function Ellesmere:SkinWindow(window) window.skinned = true end
function Core:GetModule(name)
  return assert(({Auctions=Auctions, Config=Config, Ellesmere=Ellesmere})[name], name)
end
function fireProfile(event) callbacks[event]() end

clock = 100000
local elapsed, timers = 0, {}
date = os.date
function GetServerTime() return clock end
function GetTime() return elapsed end
function newTimer(delay, callback)
  local timer = {at=elapsed+delay, callback=callback}
  function timer:Cancel() self.cancelled=true end
  timers[#timers+1] = timer
  return timer
end
C_Timer = {After=newTimer, NewTimer=newTimer}
function advance(delta)
  local endAt=elapsed+delta
  while true do
    local nextIndex
    for index,timer in ipairs(timers) do
      if not timer.cancelled and timer.at<=endAt and (not nextIndex or timer.at<timers[nextIndex].at) then nextIndex=index end
    end
    if not nextIndex then break end
    local timer=table.remove(timers,nextIndex)
    elapsed=timer.at
    timer.callback()
  end
  elapsed=endAt
end
function GetMoney() return 100000 end
function UnitFactionGroup() return "Alliance" end
function GetNormalizedRealmName() return "FixtureRealm" end
function GetCurrentRegion() return 1 end
C_Item = {
  GetItemCount=function() return 0 end,
  GetItemNameByID=function(itemID) return itemID==2592 and "Wool Cloth" or "Silk Cloth" end,
  GetItemInfo=function() return nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,100 end,
}
C_AuctionHouse = {
  CalculateCommodityDeposit=function(itemID, duration, count)
    assert(itemID==2592 and duration==2)
    return count*5
  end,
  StartCommoditiesPurchase=function() error("Sunder tried to buy an item") end,
  ConfirmCommoditiesPurchase=function() error("Sunder tried to confirm a purchase") end,
  PostCommodity=function() error("Sunder tried to post an item") end,
}
function CreateFrame()
  local frame = {events={}}
  function frame:SetScript(script, handler) self[script]=handler end
  function frame:RegisterEvent(event) self.events[event]=true end
  function frame:UnregisterAllEvents() self.events={} end
  return frame
end
function fireAuction(event)
  local frame = Auctions.events
  if frame and frame.events[event] then frame:OnEvent(event) end
end
UIParent = {GetWidth=function() return 1280 end, GetHeight=function() return 720 end}

GameFontHighlight, GameFontNormal = {}, {}
function Core:Localize(text) return text end
function Core:GetThemeColor(key)
  assert(key=="tabHighlightTextColor")
  return {r=.92,g=.73,b=.4}
end
Core.OptionChoice="SunderChoice"
Core.OptionInput,Core.OptionDropdown="SunderInput","SunderDropdown"
local methods = {}
function methods:SetWidth(width) self.width,self.measured=width,self.text end
function methods:DoLayout() self.layouts=(self.layouts or 0)+1 end
function methods:SetColor(r,g,b,a) self.tint={r,g,b,a} end
function methods:SetImage(path) self.imagePath=path end
function methods:SetImageSize(w,h) self.imageWidth,self.imageHeight=w,h end
function methods:SetFontObject(font) self.font=font end
function methods:SetJustifyH(value) self.justify=value end
for _, name in ipairs({"SetHeight", "SetLayout", "SetMaxLetters", "DisableButton"}) do
  methods[name] = function() end
end
function methods:SetFullWidth(value) self.fills=value end
function methods:SetTitle(title) self.title=title end
function methods:SetLabel(label) self.label=label end
function methods:SetText(text) self.text=text end
function methods:GetText() return self.text end
function methods:SetValue(value) self.value=value end
function methods:GetValue() return self.value end
function methods:SetList(list, order, choice)
  assert(choice==Core.OptionChoice,"Auction dropdown must use the shared choice font")
  self.list,self.order=list,order
end
function methods:SetTabs(tabs) self.tabs=tabs end
function methods:SetCallback(event, handler) self.callbacks[event]=handler end
function methods:SetDisabled(disabled) self.disabled=disabled end
function methods:Fire(event, ...)
  local callback = self.callbacks[event]
  if callback then callback(self,event,...) end
end
function methods:SelectTab(key) self:Fire("OnGroupSelected",key) end
function methods:Press()
  if self.kind=="InteractiveLabel" then self:Fire("OnClick","LeftButton"); return end
  if self.frame.OnMouseDown then self.frame:OnMouseDown("LeftButton") end
end
function methods:Release()
  if self.frame.OnMouseUp then self.frame:OnMouseUp("LeftButton") end
end
function methods:Click()
  assert(not self.disabled,"Clicked disabled widget: "..tostring(self.text))
  self:Press()
  if self.kind=="InteractiveLabel" then self:Release(); return end
  self:Fire("OnClick","LeftButton")
end
function methods:AddChild(child) self.children[#self.children+1]=child end
function methods:ReleaseChildren()
  for _,child in ipairs(self.children) do Core.Libs.AceGUI:Release(child) end
  self.children={}
end
function methods:Show() self.frame:Show() end
function methods:Hide()
  if self.frame.shown then
    self.frame.shown=false
    self:Fire("OnClose")
  end
end
Core.Libs.AceGUI = {Create=function(_, kind)
  local frame = {shown=false, SetClampedToScreen=function() end}
  function frame:IsShown() return self.shown end
  function frame:IsMouseOver() return true end
  function frame:GetTop() return self.top end
  function frame:Show() self.shown=true end
  function frame:HookScript(event,fn) assert(not self[event]); self[event]=fn end
  frame.obj=setmetatable({kind=kind, frame=frame, children={}, callbacks={}}, {__index=methods})
  if kind=="InteractiveLabel" then
    local function setPoint(self,point,parent,relative,x) self.point,self.relative,self.x=point,relative,x end
    frame.obj.image={SetVertexColor=methods.SetColor,ClearAllPoints=function() end,SetPoint=setPoint}
    frame.obj.OnWidthSet=function(self,width)
      self.frame.height=self.measuredHeight or 45
      self.image:SetPoint("TOPLEFT",self.frame,"TOPLEFT")
      self.label={ClearAllPoints=function() end,SetPoint=setPoint}
    end
    function frame.obj:SetHeight(height) self.frame.height=height end
    frame.obj.highlight={SetVertexColor=methods.SetColor}
    function frame.obj:SetHighlight(path) self.highlightPath=path end
  end
  if kind=="ScrollFrame" then
    local widget=frame.obj
    widget.offset=0
    widget.scrollframe={GetHeight=function()return 400 end, GetTop=function()return 600 end}
    widget.content={GetHeight=function()return 1200 end, GetTop=function()return 600+widget.offset end}
    widget.scrollbar={SetValue=function(_,value) widget.offset=math.floor(.8*value) end}
  end
  return frame.obj
end}
function Core.Libs.AceGUI:Release(widget)
  widget:Fire("OnRelease")
  widget:ReleaseChildren()
  widget.callbacks={}
end
function findWidget(root, kind, caption)
  if root.kind==kind and (root.label==caption or root.text==caption) then return root end
  for _, child in ipairs(root.children) do
    local match = findWidget(child,kind,caption)
    if match then return match end
  end
end
function tabs() return Auctions.window.children[1] end
function field(caption, value)
  local widget = assert(findWidget(tabs(), Core.OptionInput, caption), caption)
  widget:SetText(value)
end
function click(caption)
  assert(findWidget(tabs(), "SunderAction", caption),caption):Click()
end
function deliver(levels)
  local request = assert(Reader.request)
  Reader.request = nil
  for _, id in ipairs(request.ids) do
    request.item(id,{itemID=id, complete=true, observedAt=clock, levels=levels})
  end
  request.done()
end
vars = {Core}
""")
for name in ("../Features.lua", "AuctionLedger.lua", "AuctionModel.lua", "AuctionRefresh.lua", "Auctions.lua", "AuctionView.lua"):
    lua.execute((modules / name).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
Auctions:OnEnable()
assert(Trades.enabled and Receipts.enabled and Auctions.events)
local options = Core.features.auctions.buildOptions().args
assert(options.open.name=="Open results and trade log" and options.open.order < options.watchlist.order)
assert(options.watchlist.order < options.advanced.order and options.advanced.arg=="disclosure")
assert(options.watchlist.width=="full" and (options.watchlist.multiline or 0)>=3,
  "A populated list needs enough editor space to review the IDs")
local many="2770, 2771, 2772, 3858, 10620, 2589, 2592, 4306,\\n4338, 14047, 2318, 2319, 4234, 4304, 8170, 765"
assert(options.watchlist.validate(nil,many)==true and #Auctions.ParseWatchlist(many)==16)
assert(options.watchSummary.name():find("Default watchlist",1,true) and options.watchSummary.name():find("Wool Cloth",1,true),
  "A blank watchlist must show the actual default items without scanning")
local itemName=C_Item.GetItemNameByID
C_Item.GetItemNameByID=function()return "Unknown"end
assert(not options.watchSummary.name():find("Unknown",1,true) and options.watchSummary.name():find("Wool Cloth",1,true),
  "Missing item data must not fill the watchlist with Unknown")
assert(Auctions.ItemName(202123):find("202123",1,true),"Use the ID for an unknown custom commodity")
C_Item.GetItemNameByID=itemName
local config = Core.db.profile.auctions
local function checkLimits(hidden)
  for _,key in ipairs({"limits","maxTradePercent","maxExposurePercent","maxSessionPercent","maxUnits",
                       "estimates","duration","profitHelp","minimumProfit"}) do
    assert(options[key].hidden()==hidden,key)
  end
end
checkLimits(true)
options.advanced.func()
checkLimits(false)
assert(not Reader.request and Reader.starts==0 and not Auctions.window and not Trades.armed)
local profit, path = options.minimumProfit, {"auctions","minimumProfit"}
assert(profit.type=="input" and profit.get()=="1s")
for _,value in ipairs({"", "2", "0.25", "1g 1c", "1c 1s", "-1c"}) do
  assert(type(profit.validate(nil,value))=="string",value)
  profit.set(path,value)
  assert(config.minimumProfit==100)
end
for value,copper in pairs({["0c"]=0,["1g"]=10000,["2s 5c"]=205}) do
  assert(profit.validate(nil,value)==true)
  profit.set(path,value)
  assert(config.minimumProfit==copper and profit.get()==value)
end
config.minimumProfit=37
options.advanced.func()
checkLimits(true)
assert(profit.get()=="37c" and config.minimumProfit==37)
profit.set(path,"1s")
assert(type(options.watchlist.validate(nil,"1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17"))=="string")
options.enabled.set({"enabled"},false)
Auctions:Scan()
assert(not options.open.func(),"disabled Auctions reported a successful launch")
assert(Reader.starts==0 and not next(Auctions.events.events) and not Auctions.window)
assert(not Trades.enabled and not Receipts.enabled)
assert(Config.opened=="auctions" and not Auctions:Market())

local links = "2592, |cffffffff|Hitem:2592:0|h[Wool Cloth]|h|r"
assert(options.watchlist.validate(nil,links)==true)
assert(type(options.watchlist.validate(nil,"2592 Broken"))=="string")
options.watchlist.set({"watchlist"},links)
assert(#Auctions:Watchlist()==1 and Auctions:Watchlist()[1]==2592)
assert(options.watchSummary.name()=="Watching (1): Wool Cloth", "Show the effective, deduplicated list")
options.enabled.set({"enabled"},true)
assert(options.open.func(),"visible Auctions failed to report launch success")
assert(Auctions.window.frame:IsShown() and Auctions.window.skinned)
assert(Auctions.watchView.scan.disabled and Reader.starts==0)
assert(tabs().tabs[1].value=="watch" and tabs().tabs[2].value=="ledger")
assert(tabs().tabs[1].text=="Scan results" and Auctions.watchView.rows[1].itemID==2592)

do
  local closed=Auctions.watchView
  local result=closed.rows[1]
  result.measuredHeight=15
  result:OnWidthSet(410)
  assert(result.frame.height>=24 and result.label.point=="LEFT","Single-line auction target is cramped")
  result.measuredHeight=45
  result:OnWidthSet(260)
  assert(result.frame.height==45 and result.label.point=="TOPLEFT","Wrapped quote lost measured height")
  assert(closed.selection.text:find("Wool Cloth",1,true) and closed.detail.text:find("No scan",1,true)
    and not closed.detail.text:find("Select an item",1,true),"Selected item has no quote while closed")
  assert(not closed.rows[1].text:find("Waiting",1,true) and closed.rows[1].text:find("|c",1,true))
  assert(closed.scan.kind=="SunderAction" and closed.scan.width==155 and closed.scan.measured==closed.scan.text)
  assert(closed.open.disabled and closed.refresh.disabled and closed.recheck.disabled)
  assert(not closed.overview.text:find("0 deals",1,true),"No scan is not a negative result")
  tabs():SelectTab("ledger")
  assert(findWidget(tabs(),"Label","Sunder records verified purchases started with Open in AH and matched auction mail. Check for an existing record before entering a purchase."))
  click("Enter manually")
  assert(findWidget(tabs(),"Label","Use g, s or c for money. A number without a unit means gold."))
  local item=assert(findWidget(tabs(),Core.OptionDropdown,"Purchased item"))
  item:SetValue(2592)
  item:Fire("OnValueChanged",2592)
  Auctions:OnJournalChanged("Review mail.")
  assert(findWidget(tabs(),Core.OptionDropdown,"Purchased item")==item and item:GetValue()==2592,
    "Passive refresh discarded selected purchase item")
  click("Hide manual entry")
  click("Enter manually")
  local paid=assert(findWidget(tabs(),Core.OptionInput,"Total paid, such as 97s 60c"))
  assert(not Auctions.ledgerDirty)
  paid:SetText("02s 00c")
  paid:Fire("OnTextChanged",paid:GetText())
  assert(Auctions.ledgerDirty and paid.fills)
  local ledger, notice=Auctions.ledgerView, Auctions.ledgerNotice
  notice.frame.GetTop=function()return ledger.content:GetTop()-75 end
  ledger.scrollbar:SetValue(900)
  Auctions:OnJournalChanged("Pending review.")
  assert(ledger.offset==720 and paid:GetText()=="02s 00c","Passive refresh disturbed manual purchase")
  click("Record purchase")
  assert(notice.text:find("quantity",1,true) and ledger.offset==0,"Rejected purchase notice hidden above form")
  assert(findWidget(tabs(),Core.OptionInput,"Total paid, such as 97s 60c")==paid and paid:GetText()=="02s 00c",
    "Failed purchase rebuilt or reformatted draft")
  ledger.scrollbar:SetValue(50)
  click("Record purchase")
  assert(ledger.offset==40,"Visible rejection moved the form")
  assert(notice.text:match("^|cffff8080.+|r$"),"Manual entry rejection blends into the instructions")
  Auctions:OnJournalChanged("Pending review.")
  assert(ledger.offset==40 and notice.text:match("^Pending review%."),"Warning color leaked into a later update")
  local oldAccess,secret=canaccessvalue,{}
  canaccessvalue=function(value)return value~=secret end
  for _,unreadable in ipairs({false,secret}) do
    ledger.scrollbar:SetValue(900)
    notice.frame.GetTop=function()return unreadable or nil end
    click("Record purchase")
    assert(ledger.offset==0,"Missing geometry hid the rejection")
  end
  local oldSecret=issecretvalue
  issecretvalue=function(value)return value==secret end
  canaccessvalue=nil
  ledger.scrollbar:SetValue(900)
  notice.frame.GetTop=function()return secret end
  click("Record purchase")
  assert(ledger.offset==0,"Secret geometry hid the rejection")
  canaccessvalue,issecretvalue=oldAccess,oldSecret
  assert(Auctions.ParseMoney("2")==20000 and Auctions.ParseMoney("2s")==200)
  click("Hide manual entry")
  tabs():SelectTab("watch")
end
Reader.open = true
fireAuction("AUCTION_HOUSE_SHOW")
assert(not Auctions.watchView.scan.disabled)
Auctions.watchView.scan:Click()
local staleRequest = Reader.request
Reader.open = false
fireAuction("AUCTION_HOUSE_CLOSED")
assert(not Auctions.scanning and not Reader.request)
staleRequest.item(2592,{itemID=2592, complete=true, observedAt=clock, levels={{unitPrice=1000,quantity=20}}})
staleRequest.done()
assert(not next(Auctions.results) and not Auctions:CanOpenQuote(2592))

Reader.open = true
fireAuction("AUCTION_HOUSE_SHOW")
for index=1,3 do
  if index==1 then Auctions.watchView.scan:Click()
  else Auctions.watchView.refresh:Click() end
  assert(Reader.request.ids[1]==2592 and #Reader.request.ids==1)
  deliver({{unitPrice=1000,quantity=25}})
  local progress=Auctions:ResultsStatus()
  assert(progress.done==1 and progress.total==1 and progress.scannedAt==clock and not progress.checking)
  if index==1 then
    assert(Auctions.watchView.rows[1].text:find("10s each",1,true))
    assert(Auctions.watchView.rows[1].text:find("1 of 3",1,true))
    assert(Auctions.watchView.overview.text:find("0",1,true))
  end
  clock = clock + 1200
end
-- The simulator returns fractional epoch seconds. Model and ledger inputs
-- still use the same whole second as the native book and saved samples.
function GetServerTime() return clock + .875 end
assert(select(2,Auctions:TradingSettings())==clock, "fractional clock reached the trading model")
Auctions.watchView.recheck:Click()
deliver({{unitPrice=500,quantity=4},{unitPrice=1000,quantity=25}})
assert(Auctions.status=="Scan complete. Price ladders found · 1 of 1","single item grammar")
assert(Auctions.watchView.detail.text:find("4 units for 20s total",1,true))
assert(Auctions.watchView.detail.text:find("3 earlier price samples",1,true))
assert(Auctions.watchView.rows[1].itemID==2592 and Auctions.watchView.rows[1].text:find("Relist candidate",1,true))
assert(Auctions.watchView.paper.text:find("Paper observation",1,true))
assert(Auctions:CanOpenQuote(2592))
do
  local open=Auctions.watchView.open
  open:Press()
  Auctions:Scan(nil,true)
  deliver({{unitPrice=510,quantity=4},{unitPrice=1000,quantity=25}})
  open:Fire("OnClick","LeftButton")
  assert(Auctions.watchView.status.text:find("Prices changed",1,true))
  assert(Reader.handoffs==0 and not Trades.armed and not Auctions.pendingQuote,
    "a held click handed off a replacement book for the same item")
end
clock = clock + 46
Reader.busy = true
Auctions:OpenQuote(2592)
assert(Reader.handoffs==0 and Auctions.pendingQuote)
Reader.busy = false
advance(0.25)
assert(Reader.handoffs==1 and Reader.lastItem==2592 and not Reader.lastQuantity)
clock = clock + 45
Auctions:RefreshView()
assert(Auctions.watchView.overview.text:find("fresh quote",1,true) and not Auctions.watchView.rows[1].text:find("Buy 4",1,true)
  and not Auctions.watchView.detail.text:find("Relist candidate",1,true), "expired prices should request a fresh quote")
Auctions.watchView.recheck:Click()
deliver({{unitPrice=500,quantity=4},{unitPrice=1000,quantity=25}})
Auctions.watchView.open:Click()
assert(Reader.handoffs==2 and Reader.lastItem==2592 and Reader.lastQuantity==4 and Auctions.window.frame:IsShown())
assert(Trades.armed.id==2592 and Trades.armed.market==Auctions:Market())

local currentMarket = Trades.armed.market
local samples, signals = #currentMarket.history[2592], #currentMarket.paper
local recorded = assert(Auctions:RecordObservedPurchase(Trades.armed.market,2592,4,2000))
local view = Auctions.watchView
assert(view.detail.text:find("Pass",1,true))
assert(view.rows[1].text:find("Pass",1,true) and not view.rows[1].text:find("Buy 4",1,true),
       "a purchased lot is still recommended in scan results")
assert(view.overview.text:find("0 deals",1,true) and not view.overview.text:find("relist candidate",1,true))
assert(#currentMarket.history[2592]==samples and #currentMarket.paper==signals)
tabs():SelectTab("ledger")
assert(Auctions.ledgerView and not Auctions.watchView)
assert(recorded.target==1000 and Auctions.selectedLotID==recorded.id)
do
  click("Enter manually")
  local ledger,notice=Auctions.ledgerView,Auctions.ledgerNotice
  local draft=assert(findWidget(tabs(),Core.OptionInput,"Total deposit paid"))
  local duration=assert(findWidget(tabs(),Core.OptionDropdown,"Listing duration"))
  duration:SetValue(24)
  duration:Fire("OnValueChanged",24)
  Auctions:OnJournalChanged("Review mail.")
  assert(findWidget(tabs(),Core.OptionDropdown,"Listing duration")==duration and duration:GetValue()==24,
    "Passive refresh discarded selected listing duration")
  draft:SetText("7z")
  draft:Fire("OnTextChanged",draft:GetText())
  notice.frame.GetTop=function()return ledger.content:GetTop()-75 end
  ledger.scrollbar:SetValue(900)
  click("Record listing")
  assert(notice.text:find("deposit",1,true) and ledger.offset==0,"Rejected listing notice hidden above form")
  assert(not recorded.listing and draft:GetText()=="7z" and findWidget(tabs(),Core.OptionInput,"Total deposit paid")==draft)
  ledger.scrollbar:SetValue(500)
  Auctions:OnJournalChanged("Review mail.")
  assert(ledger.offset==400 and draft:GetText()=="7z" and findWidget(tabs(),Core.OptionInput,"Total deposit paid")==draft)
  click("Hide manual entry")
end
field("Price per unit","10s")
click("Prepare in Sell tab")
assert(Reader.staged[1]==2592 and Reader.staged[2]==4 and Reader.staged[3]==1000)
assert(Auctions.window.frame:IsShown() and Auctions.ledgerView)
assert(Auctions:RecordObservedListing(Trades.armed.market,recorded.id,4,1000,20,8,531,true))
assert(recorded.listing.auctionID==531 and recorded.listing.autoReceipt and recorded.listing.itemName=="Wool Cloth")
Auctions:ObserveAuctionRemoved(531,"expired")
assert(recorded.listing.removedAt==clock and recorded.listing.removedKind=="expired" and recorded.state=="listed")
click("Enter manually")
assert(findWidget(tabs(),"Label","Use g, s or c for money. A number without a unit means gold."))
field("Units sold on this listing","3")
field("Net sale proceeds, excluding deposit","28s 50c")
field("Deposit returned","15c")
click("Record paid sales")
click("Record returned stock")
field("Total recovered for the remainder, if liquidated","1s")
click("Record liquidation")

local market = Auctions:Market()
local lot = Core.AuctionLedger.Lots(market.ledger)[1]
assert(lot.state=="closed" and lot.sold==3 and lot.lostDeposit==5 and lot.realized==945)
assert(Auctions.sessionSpend==2000, "the paid amount was not counted toward the session budget")
local summary = Core.AuctionLedger.Summary(market.ledger,2592,clock)
assert(summary.completed==1 and summary.fastSold==3 and summary.minPrice==1000)
Auctions:KeepReceiptForReview(market,{kind="sale",name="Wool Cloth",count=1,gross=1000,fee=50,refund=5},clock)
assert(#market.receiptReview==1 and lot.realized==945)
assert(findWidget(tabs(),Core.OptionDropdown,"Collected receipts to review"))
click("Mark reviewed")
assert(market.receiptReview[1].reviewed and lot.realized==945)
tabs():SelectTab("watch")
assert(Auctions.watchView and not Auctions.ledgerView)

-- A second quote stays actionable when the first item fills the inventory cap.
Core.db.profile.auctions.watchlist="2592,4306"
Auctions.watchView.refresh:Click()
local request=assert(Reader.request)
Reader.request=nil
for _,id in ipairs(request.ids) do
  local levels = id==2592 and {{unitPrice=500,quantity=4},{unitPrice=1000,quantity=25}}
    or {{unitPrice=40,quantity=3}}
  request.item(id,{itemID=id, complete=true, observedAt=clock, levels=levels})
end
request.done()
view=Auctions.watchView
assert(view.rows[1].itemID==2592 and view.rows[2].itemID==4306)
assert(findWidget(tabs(),"Heading","Watchlist").fills,"The heading needs the whole row to fit")
assert(view.rows[1].font==GameFontHighlight and view.rows[1].justify=="LEFT")
assert(view.rows[1].text:find("Selected",1,true) and view.rows[1].tint[1]==.92)
assert(not view.rows[2].text:find("Selected",1,true),"Only mark the active row")
do
  local theme, dark = Core.GetThemeColor, {r=.06,g=.06,b=.06,a=.5}
  local selected, other = view.rows[1], view.rows[2]
  local original, status = selected.text, view.status.text
  Core.GetThemeColor=function() return dark end
  Auctions:RefreshView()
  assert(selected.tint[1]>=.62 and other.image.tint[1]>=.62,"dark accent hid auction text or navigation")
  assert(selected.text:find("Relist candidate",1,true) and view.status.text==status)
  assert(dark.r==.06 and dark.g==.06 and dark.b==.06 and dark.a==.5,"modified shared theme")
  dark.r,dark.g,dark.b=.03,.08,.3
  Auctions:RefreshView()
  local r,g,b=unpack(selected.tint)
  assert(b>g and g>r and .2126*r+.7152*g+.0722*b>=.62,"dark blue lost its tint or contrast")
  assert(selected.text:find(("|cff%02x%02x%02xSelected"):format(
    math.floor(r*255),math.floor(g*255),math.floor(b*255)),1,true),"inline selection color diverged")
  assert(other.tint[1]==1 and other.image.tint[3]==b and selected.image.tint[1]==r)
  Core.GetThemeColor=theme
  Auctions:RefreshView()
  assert(selected.text==original and other.image.tint[1]==.92,"normal accent was altered")
end
view.rows[2]:Fire("OnClick","RightButton")
assert(view.rows[1].selected and not view.rows[2].selected)
do
  local handoffs, armed=Reader.handoffs, Trades.armed
  view.rows[2]:Press()
  assert(not Auctions.manualWatchItemID,"row activated before release")
  local starts=Reader.starts
  view.recheck:Press()
  view.open:Press()
  local count=C_Item.GetItemCount
  C_Item.GetItemCount=function(id) return id==2592 and 5 or 0 end
  Auctions:RefreshView()
  assert(Auctions.watchItemID==4306)
  view.recheck:Fire("OnClick","LeftButton")
  assert(Reader.starts==starts and not Reader.request,"Recheck scanned a different item")
  view.rows[2]:Release()
  assert(not Auctions.manualWatchItemID,"held result selected its replacement")
  view.open:Fire("OnClick","LeftButton")
  assert(Reader.handoffs==handoffs and Trades.armed==armed and not Auctions.pendingQuote,
    "a held click opened a new highest-ranked item")
  C_Item.GetItemCount=count
  Auctions:RefreshView()
end
local layouts=view.results.layouts
do
  local list=view.content
  assert(not findWidget(list,"SunderAction","Back to results"),"Back before first selection")
  local row=view.rows[2]
  assert(row.imagePath and row.imagePath:find("right.tga",1,true) and row.imageWidth==12 and row.imageHeight==12,
    "missing detail chevron")
  assert(row.image.tint[1]==.92 and not row.text:find("Details",1,true))
  assert(row.highlightPath and row.highlight.tint[1]==.8)
  row:OnWidthSet(410)
  assert(row.image.point=="LEFT" and row.image.relative=="LEFT","chevron does not center on reflow")
  assert(row.label.point=="TOPLEFT" and row.label.x==16,"label followed the centered image")
  view.rows[2]:Press()
  view.rows[2]:Fire("OnLeave")
  view.rows[2]:Release()
  assert(not Auctions.manualWatchItemID,"released outside result")
  list.scrollbar:SetValue(500)
  view.rows[2].frame.top=525
  view.rows[2]:Click()
  assert(Auctions.watchItemID==4306 and list.offset==0)
  assert(list.children[#list.children]==view.watchlist)
  local count=C_Item.GetItemCount
  C_Item.GetItemCount=function(id) return id==2592 and 5 or 0 end
  Auctions:RefreshView()
  assert(view.rows[1].selected and view.rows[1].itemID==4306)
  view.rows[1].frame.GetTop=function()return list.content:GetTop()-375 end
  click("Back to results")
  assert(not findWidget(list,"SunderAction","Back to results"),"Back still present after return")
  assert(list.children[#list.children]==view.details)
  assert(list.offset==300 and view.rows[1].frame:GetTop()==525,"lost selected row's viewport position")
  local savedTop,savedHeight=view.rows[1].frame.GetTop,list.content.GetHeight
  local oldAccess,secret=canaccessvalue,{}
  canaccessvalue=function(value)return value~=secret end
  view.rows[1].frame.GetTop=function()return secret end
  view.rows[1]:Click()
  assert(view.back and view.returnInset==nil,"Reused stale row position")
  click("Back to results")
  assert(list.offset==0 and not view.back,"Unavailable position prevented returning to results")
  view.rows[1].frame.GetTop=savedTop
  view.rows[1]:Click()
  list.content.GetHeight=function()return secret end
  click("Back to results")
  assert(list.offset==0 and not view.back,"Unreadable scroll range prevented returning to results")
  list.content.GetHeight,canaccessvalue=savedHeight,oldAccess
  C_Item.GetItemCount=count
  Auctions:RefreshView()
end
view.rows[1]:Click()
local counts={}
C_Item.GetItemCount=function(id)
  counts[id]=(counts[id] or 0)+1
  return id==2592 and 5 or 0
end
Auctions:RefreshView()
assert(counts[2592]==1 and counts[4306]==1, "resolve each quoted item once per refresh")
assert(view.rows[1].itemID==4306 and view.rows[2].itemID==2592 and view.rows[2].selected)
assert(view.rows[2].text:find("Selected",1,true) and view.rows[2].tint[1]==.92)
assert(view.results.layouts>layouts and view.rows[1].text:find("|cffffffff",1,true))
assert(not view.rows[1].text:find("Selected",1,true) and view.rows[1].tint[1]==1,"Reordered selection leaked")
assert(view.rows[2].text:find("Pass",1,true) and view.detail.text:find("Pass",1,true))
assert(view.overview.text:find("1 vendor deal",1,true) and not view.overview.text:find("relist",1,true))
C_Item.GetItemCount=function() return 99 end
Auctions:RefreshView()
local sharedReason=Auctions:CurrentResult(2592).reason
assert(view.detail.text:find(sharedReason,1,true) and view.detail.text:find("All 2",1,true))
assert(view.rows[1].selected or view.rows[2].selected)
local chosen=view.rows[1].selected and view.rows[1] or view.rows[2]
assert(chosen.itemID==2592 and chosen.text:find("4 at 5s each",1,true) and chosen.text:find("Next 25 at 10s each",1,true))
for _,row in ipairs(view.rows) do
  assert(view.detail.text:find("Pass",1,true) and not row.text:find("Pass",1,true)
    and not row.text:find(sharedReason,1,true))
end
local region=GetCurrentRegion
GetCurrentRegion=function() end
Auctions:RefreshView()
assert(view.overview.text:find("2 unavailable",1,true) and view.open.disabled)
local reason=Auctions:CurrentResult(2592).reason
assert(view.detail.text:find(reason,1,true) and view.detail.text:find("All 2",1,true))
for _,row in ipairs(view.rows) do
  assert(row.text:find("Unavailable",1,true) and not row.text:find(reason,1,true))
end
assert(not view.rows[1].text:find("Buy",1,true) and not view.detail.text:find("Relist candidate",1,true),
  "losing the current market revived stale guidance")
GetCurrentRegion=region
C_Item.GetItemCount=function() return 0 end
local recycled=view.rows[2]
Core.db.profile.auctions.watchlist="2592"
Auctions:RefreshView()
assert(recycled.image.tint[1]==1 and recycled.highlight.tint[4]==1 and not recycled.imagePath and not recycled.itemID,
  "pooled label retained the result cue")
recycled:OnWidthSet(320)
assert(recycled.image.point=="TOPLEFT","recycled label retained custom image layout")
Auctions.watchView.recheck:Click()
deliver({{unitPrice=40,quantity=3}})
assert(Auctions:CurrentResult(2592).decision=="vendor")
assert(Auctions.watchView.rows[1].text:find("Vendor",1,true))
Auctions.watchView.open:Press()
Auctions:RefreshView()
Auctions.watchView.open:Fire("OnClick","LeftButton")
assert(Reader.lastQuantity==3,"An unchanged refresh cancelled a valid quote press")
-- A purchase can arrive while another request waits for the native Buy tab.
-- Keep the existing reviewed offer until the purchase uses it.
local handoffs=Reader.handoffs
Reader.busy=true
Auctions:OpenQuote(2592)
assert(Auctions.pendingQuote and Reader.handoffs==handoffs)
local vendor = assert(Auctions:RecordObservedPurchase(market,2592,3,120))
assert(vendor.exit=="vendor" and vendor.vendorPrice==100 and not vendor.target)
Reader.busy=false
advance(.25)
assert(Auctions.watchView.rows[1].text:find("Pass",1,true))
assert(Reader.handoffs==handoffs+1 and not Reader.lastQuantity and not Auctions.reviewedOffer,
  "a pending quote prefilled or reviewed a purchased vendor lot")
tabs():SelectTab("ledger")
do
  -- AceGUI clears callbacks on release. The same frame can now belong to a settings action.
  local open=view.open
  open.callbacks={}
  open:Press()
  assert(not view.openPressed,"A recycled action still captured a trade")
end
assert(not findWidget(tabs(),"SunderAction","Prepare in Sell tab"))
click("Record vendor sale")
assert(vendor.state=="closed" and vendor.realized==180 and not vendor.firstListing)
tabs():SelectTab("watch")

-- The original market must still own the request when the throttle lifts.
local armed=Trades.armed
handoffs=Reader.handoffs
Reader.busy=true
Auctions:OpenQuote(2592)
assert(Auctions.pendingQuote)
Auctions:Scan()
local oldScan=assert(Reader.request)
GetCurrentRegion=function() return 2 end
local secondMarket=assert(Auctions:Market(true))
assert(secondMarket~=market)
Reader.busy=false
advance(.25)
assert(not Auctions.pendingQuote and Reader.handoffs==handoffs and Trades.armed==armed
  and not Auctions.reviewedOffer, "a pending quote followed the player into another market")
view=Auctions.watchView
assert(view.open.disabled and not view.rows[1].text:find("Buy",1,true)
  and view.overview.text:find("0 deals",1,true), "old market prices still offered after canceling a quote")
assert(view.status.text:find("Recheck",1,true) and not Auctions.scanning and not Reader.request
  and not next(Auctions.results) and not next(Auctions:ResultsStatus()))
oldScan.item(2592,{itemID=2592,complete=true,observedAt=clock,levels={{unitPrice=40,quantity=2}}})
oldScan.done()
assert(view.open.disabled and not next(Auctions.results) and not secondMarket.history[2592])

C_Map = {GetBestMapForUnit=function() return 84 end}
Auctions:OpenQuote(2592)
assert(Reader.handoffs==handoffs, "a faction city allowed a quote without a current-market book")
Auctions:Scan()
deliver({{unitPrice=40,quantity=2},{unitPrice=1000,quantity=25}})
assert(not view.open.disabled and view.rows[1].text:find("Buy 2",1,true))
assert(#secondMarket.history[2592]==1)
-- The market can also change between seeing a result and clicking Open.
GetCurrentRegion=region
Auctions:RefreshView()
assert(view.open.disabled and not view.rows[1].text:find("Buy",1,true) and not Auctions:ResultsStatus().scannedAt,
  "a redraw reused another market's prices or scan progress")
Auctions:OpenQuote(2592)
assert(Reader.handoffs==handoffs and not next(Auctions.results) and view.status.text:find("Recheck",1,true))
-- A changed market must reject late replies even without a pending quote.
clock=clock+1200
Auctions:Scan()
local historySize=#market.history[2592]
GetCurrentRegion=function() return 2 end
deliver({{unitPrice=1000,quantity=25}})
assert(#market.history[2592]==historySize and #secondMarket.history[2592]==1
  and not Auctions.scanning and not next(Auctions.results) and view.open.disabled,
  "a stale scan updated price history after a market change")
GetCurrentRegion=region
fireAuction("AUCTION_HOUSE_SHOW")
Auctions.resumeScanAfter=nil
Core.AuctionRefresh:Stop()
Core.AuctionRefresh:Sync(Auctions)
local starts=Reader.starts
advance(0)
assert(Reader.starts==starts+1 and Auctions.scanning)
deliver({{unitPrice=1000,quantity=25}})
advance(59)
assert(Reader.starts==starts+1)
advance(1)
assert(Reader.starts==starts+2 and Auctions.scanning)
Auctions.watchView.scan:Click()
assert(Auctions.watchView.scan.measured=="Resume refreshing")
assert(Auctions.autoPaused and not Auctions.scanning and not Core.AuctionRefresh.timer)
Auctions.watchView.scan:Click()
advance(0)
assert(not Auctions.autoPaused and Reader.starts==starts+3)
Reader.open=false
fireAuction("AUCTION_HOUSE_CLOSED")
assert(not Auctions.scanning and not Core.AuctionRefresh.timer)

-- An interrupted watchlist scan must not replace the last full scan clock.
C_Map=nil
options.watchlist.set({"watchlist"},"2592,4306")
Reader.open=true
fireAuction("AUCTION_HOUSE_SHOW")
local function firstResult()
  Auctions:Scan()
  local request=assert(Reader.request)
  Reader.request=nil
  assert(#request.ids==2 and request.ids[1]==2592)
  request.item(2592,{itemID=2592,complete=true,observedAt=clock,levels={{unitPrice=1000,quantity=25}}})
  return request
end
fireAuction("AUCTION_HOUSE_DISABLED")
assert(Auctions.watchView.status.text:find("unavailable",1,true) and Auctions.watchView.scan.disabled)
fireAuction("AUCTION_HOUSE_SHOW")
local partial=firstResult()
assert(Auctions.watchView.rows[2].text:find("Pending",1,true))
partial.done("Scan timed out.")
assert(not Auctions:ResultsStatus().scannedAt and not Auctions.watchView.overview.text:find("Last full scan",1,true),
  "first partial scan was presented as a complete watchlist")
local full=firstResult()
full.item(4306,nil,"No quote available.")
full.done()
local lastComplete=clock
assert(Auctions:ResultsStatus().scannedAt==lastComplete)
clock=clock+120
firstResult().done("The auction house closed.")
assert(Auctions:ResultsStatus().scannedAt==lastComplete
  and Auctions.watchView.overview.text:find(date("%H:%M:%S", lastComplete),1,true),
  "an interrupted scan advanced the last full scan clock")
Reader.open=false
fireAuction("AUCTION_HOUSE_CLOSED")

Core.db.profile.auctions.enabled = false
fireProfile("OnProfileReset")
assert(not next(Auctions.events.events) and not Auctions.window.frame:IsShown())
assert(Auctions:Market()==market and #Core.AuctionLedger.Lots(market.ledger)==2)
""")
print("Optional Auctions settings, scan lifecycle, handoff, and trade forms passed.")

# Replay the simulator's synthetic auction scenario against the same real
# modules so it cannot silently drift from the controller's scan contract.
lua.execute("""
Core.db.profile.auctions=nil
Core.db.char={}
C_Map=nil
fireProfile("OnProfileReset")
A_Admin=true
function LibStub() return {GetAddon=function(_,name) assert(name=="Sunder"); return Core end} end
Core.Libs.AceConfigRegistry={ValidateOptionsTable=function() end}
Core.Libs.AceConfigDialog={Close=function() end}
local getModule=Core.GetModule
function Core:GetModule(name)
  if name=="Whispers" then return {CloseMessages=function() end} end
  return getModule(self,name)
end
""")
lua.execute((Path(__file__).resolve().parents[2] / "simulator/auctions.lua").read_text(encoding="utf-8"))
