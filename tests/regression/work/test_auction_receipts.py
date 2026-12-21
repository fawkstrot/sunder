"""Observe real mailbox actions through the Auctions receipt adapter contract."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

modules = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
server, clock, balance, bagWool = 10000000, 100, 50000, 10
market, messages, review = {ledger={}}, {}, {}
Auctions = {}
function Auctions:Market() return market end
function Auctions:OnJournalChanged(text) messages[#messages+1] = text end
function Auctions:KeepReceiptForReview(scope, receipt, time)
  assert(scope==market and time==server)
  review[#review+1] = receipt
end
Core = {GetModule=function(_, name) assert(name=="Auctions"); return Auctions end}
vars = {Core}

visible, inbox = false, {}
function GetServerTime() return server end
function GetTime() return clock end
function GetMoney() return balance end
C_Item = {
  GetItemNameByID=function(id) return id==2592 and "Wool Cloth" or "Silk Cloth" end,
  GetItemCount=function(id, includeBank) assert(id==2592 and includeBank==false); return bagWool end,
}
AUCTION_HOUSE = "Auction House"
AUCTION_EXPIRED_MAIL_SUBJECT = "Auction expired: %s"
AUCTION_REMOVED_MAIL_SUBJECT = "Auction cancelled: %s"
MailFrame = {IsShown=function() return visible end}
function GetInboxNumItems() return #inbox end
function GetInboxInvoiceInfo(index)
  local row = inbox[index]
  if not row then return end
  return row.kind, row.name, nil, row.gross, nil, row.refund, row.fee, nil, nil, nil, row.count
end
function GetInboxHeaderInfo(index)
  local row = inbox[index]
  if not row then return end
  return nil, nil, row.sender, row.subject, row.money, row.cod or 0, 30-(server-row.delivered)/86400,
    row.attachments or 0, nil, row.wasReturned, nil, row.canReply, row.isGM
end
function GetInboxItem(index, attachment)
  local row = inbox[index]
  if row and attachment==1 then return row.name, row.id, nil, row.count end
end
function GetInboxItemLink(index, attachment)
  local row = inbox[index]
  if row and attachment==1 then return row.link end
end
function CreateFrame()
  local frame = {events={}}
  function frame:SetScript(_, handler) self.handler = handler end
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterEvent(event) self.events[event] = nil end
  function frame:UnregisterAllEvents() self.events = {} end
  return frame
end
C_Timer = {NewTimer=function(_, callback)
  return {callback=callback, Cancel=function(self) self.cancelled=true end}
end}
hooks, nativeCalls = {}, 0
function hooksecurefunc(name, callback) assert(not hooks[name]); hooks[name] = callback end
function TakeInboxMoney() nativeCalls = nativeCalls + 1 end
function AutoLootMailItem() nativeCalls = nativeCalls + 1 end
function TakeInboxItem() nativeCalls = nativeCalls + 1 end
function fire(event, ...)
  local frame = Core.AuctionReceipts.frame
  if frame.events[event] then frame.handler(frame,event,...) end
end
function invoice(kind, name, quantity, delivered)
  return {kind=kind, name=name, count=quantity, gross=quantity*1000, fee=quantity*50,
    refund=quantity*5, money=quantity*955, delivered=delivered or server}
end
function expired(quantity, delivered)
  return {sender=AUCTION_HOUSE, subject=AUCTION_EXPIRED_MAIL_SUBJECT:format("Wool Cloth"),
    id=2592, link="|Hitem:2592:0|h[Wool Cloth]|h", name="Wool Cloth", count=quantity, canReply=false,
    money=0, attachments=1, delivered=delivered or server}
end
""")
for file in ("AuctionReader.lua", "AuctionLedger.lua", "AuctionReceipts.lua"):
    lua.execute((modules / file).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local ledger, receipts = Core.AuctionLedger, Core.AuctionReceipts
local lot = assert(ledger.Open(market.ledger,2592,4,2000,server-3600))
assert(ledger.Post(market.ledger,lot.id,4,1000,20,8,server-1800))
lot.listing.auctionID, lot.listing.autoReceipt = 42, true
receipts:SetEnabled(true)
assert(receipts.frame.events.MAIL_SHOW and not receipts.frame.events.PLAYER_MONEY)

local identical = invoice("seller","Wool Cloth",1)
local old = invoice("seller","Wool Cloth",1,server-2400)
local delayed = invoice("seller_temp_invoice","Wool Cloth",3)
inbox = {identical, old, delayed, identical}
hooks.TakeInboxMoney(1)
assert(not receipts.pending, "auction receipts were read while the mailbox was closed")
visible = true
fire("MAIL_SHOW")
hooks.TakeInboxMoney(2)
hooks.TakeInboxMoney(3)
assert(not receipts.pending, "old or pending invoice was accepted")

hooks.AutoLootMailItem(1)
assert(receipts.pending and receipts.pending.count==2)
hooks.TakeInboxMoney(1)
assert(receipts.pending, "the same collected row could not be coalesced")
fire("MAIL_SUCCESS")
assert(lot.sold==0, "success without a removed invoice or currency change created a sale")
table.remove(inbox,1)
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==0, "removed mail alone created a sale")
balance = balance + identical.money
fire("PLAYER_MONEY")
assert(lot.sold==1 and lot.net==950 and lot.returnedDeposit==5 and #messages==1)
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==1, "a repeated event entered the first payment again")

-- A fractional native timestamp must not invalidate subsequent ledger writes.
function GetServerTime() return server + .875 end
local number = #inbox
hooks.TakeInboxMoney(number)
balance = balance + identical.money
fire("PLAYER_MONEY")
table.remove(inbox,number)
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==1, "unconfirmed mail consumption was counted")
fire("MAIL_SUCCESS")
assert(lot.sold==2 and lot.net==1900 and #messages==2,
  "second identical genuine receipt was not credited after inbox reordering")

inbox = {invoice("seller","Wool Cloth",2)}
hooks.TakeInboxMoney(1)
fire("MAIL_FAILED")
assert(not receipts.pending and lot.sold==2)
hooks.TakeInboxMoney(1)
assert(receipts.pending)
lot.listing.autoReceipt = false
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==2 and #review==1 and review[1].count==2 and review[1].gross==2000,
  "auction ownership changed after capture without preserving the verified proceeds")
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(#review==1, "an unmatched payment was queued twice")

inbox = {invoice("seller","Wool Cloth",2)}
hooks.TakeInboxMoney(1)
assert(receipts.pending and not receipts.pending.lotID and #review==1, "preserved mail before proving collection")
fire("MAIL_SUCCESS")
assert(#review==1, "a success event without removed mail and increased gold was queued")
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==2 and #review==2 and review[2].amount==1910, "known ambiguous proceeds were lost or assigned")

inbox = {invoice("seller","Silk Cloth",1)}
hooks.TakeInboxMoney(1)
assert(not receipts.pending, "an unrelated sale was tracked")
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(#review==2, "an unrelated sale was saved for review")

lot.listing.autoReceipt = true
inbox = {invoice("seller","Wool Cloth",2)}
hooks.TakeInboxMoney(1)
fire("MAIL_CLOSED")
visible = false
assert(not receipts.pending and not receipts.frame.events.PLAYER_MONEY)
visible = true
fire("MAIL_SHOW")
hooks.TakeInboxMoney(1)
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(lot.sold==4 and lot.state=="closed" and lot.net==3800 and lot.realized==1800 and #messages==3)
fire("MAIL_SUCCESS")
fire("MAIL_INBOX_UPDATE")
assert(#messages==3, "a fully settled auction was recorded twice")

local split = assert(ledger.Open(market.ledger,2592,4,2000,server))
assert(ledger.Post(market.ledger,split.id,4,1000,20,2,server))
split.listing.auctionID, split.listing.autoReceipt = 43, true
server = server + 7200
inbox = {expired(3)}
hooks.TakeInboxItem(1,1)
assert(not receipts.pending, "a return got linked without native removal evidence")
split.listing.removedAt, split.listing.removedKind = server, "expired"
inbox[1].canReply = true
hooks.TakeInboxItem(1,1)
assert(not receipts.pending, "a player-created mail subject was accepted as returned stock")
inbox[1].canReply = false
inbox[1].link = "|Hitem:4306:0|h[Silk Cloth]|h"
hooks.TakeInboxItem(1,1)
assert(not receipts.pending, "an unrelated attachment link was accepted")
inbox[1].link = "|Hitem:2592:0|h[Wool Cloth]|h"
hooks.TakeInboxItem(1,1)
assert(receipts.pending)
fire("MAIL_SUCCESS", 4306)
inbox = {}
bagWool = bagWool + 3
fire("BAG_UPDATE_DELAYED")
assert(not split.listing.returnedUnits, "wrong MAIL_SUCCESS item verified a return")
fire("MAIL_SUCCESS", 2592)
assert(split.listing.returnedUnits==3 and split.state=="listed", "returned stock closed before a partial payout was collected")

local finalPayout = invoice("seller","Wool Cloth",1)
inbox = {finalPayout}
hooks.AutoLootMailItem(1)
inbox = {}
balance = balance + finalPayout.money
fire("MAIL_SUCCESS")
assert(split.state=="held" and split.remaining==3 and split.sold==1 and split.lostDeposit==15,
  "a verified return and the final partial payout failed to close the listing")

local later = assert(ledger.Open(market.ledger,4306,1,500,server))
assert(ledger.Post(market.ledger,later.id,1,1000,5,24,server))
later.listing.auctionID, later.listing.autoReceipt = 44, true
local paidAt = server + 3600
server = server + 9*3600
inbox = {invoice("seller","Silk Cloth",1,paidAt)}
hooks.TakeInboxMoney(1)
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_SUCCESS")
assert(later.state=="closed" and later.firstListing.fastSold==1, "receipt arrival was replaced by late inbox collection")

local rejected = assert(ledger.Open(market.ledger,4306,1,500,server))
assert(ledger.Post(market.ledger,rejected.id,1,1000,5,2,server))
rejected.listing.auctionID, rejected.listing.autoReceipt = 45, true
local recordSale = ledger.Sale
ledger.Sale = function() return nil, "Fixture rejected the ledger update" end
inbox = {invoice("seller","Silk Cloth",1)}
hooks.TakeInboxMoney(1)
balance = balance + inbox[1].money
inbox = {}
fire("MAIL_SUCCESS")
ledger.Sale = recordSale
assert(rejected.sold==0 and #review==3 and review[3].name=="Silk Cloth", "ledger rejection discarded verified mail")

receipts:SetEnabled(false)
assert(not next(receipts.frame.events) and nativeCalls==0, "mail adapter caused a native collection or left live events")
receipts:SetEnabled(true)
assert(receipts.frame.events.MAIL_SHOW)
""")
print("Auctions mailbox observer verifies collectible payments, partials, and duplicate safety.")
