"""Session signals and character-local Trade watch list against the real board."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
T={}
Core={Components={WindowManager={}},db={char={}},RegisterFeature=function() end}
local text={}
function Core:GetModule(name)
  if name=="TradeChat" then return T end
  assert(name=="TextProcessing");return text
end
function RegionalUniqueNamesEnabled() return true end
function canaccessvalue(v) return v~="restricted" end
function issecretvalue(v) return v=="secret" end
now=0
function GetTime() return now end
""")
for module in ("Whitelist", "Modules/TextProcessing", "Modules/TradeBoard", "Modules/TradeTools"):
    path = root / (module + ".lua")
    assert path.is_file(), f"missing {module}"
    lua.execute(path.read_text(encoding="utf-8"), "Sunder", lua.eval("{Core}"))

lua.execute("""
local board=Core.Components.NewTradeBoard()
T.tradeBoard=board
local offer="|Hitem:21|h[Other]|h |Hitem:12|h[Ore]|h"
local function receive(name,msg)
  local seller,post,kind=board:Observe(name,nil,msg,now)
  assert(post)
  T:ObserveTradeWatch(seller,post,kind)
  return seller,post
end
local seller,original=receive("Rin",offer)
for _,bad in ipairs({0,-1,1.1,"12",false,math.huge,2147483648,"secret","restricted"}) do
  assert(not T:ToggleWatchedItem(bad))
end
assert(#T:WatchedTradeItems()==0)
assert(T:ToggleWatchedItem(12,"[Fake]"))
local char=Core.db.char
assert(char.tradeWatchedItems[12]==true)
assert(T:TradeItemMatches(original) and not T:HasTradeMatches())
receive("Rin",offer)
receive("Uma","|Hspell:12|h[Ore]|h |Hitem:122|h[Ore]|h")
assert(not T:HasTradeMatches())
local other,two=receive("Vic",offer)
receive("Reader","Where does |Hitem:12|h[Ore]|h drop?")
receive("Reader","Price check: is |Hitem:12|h[Ore]|h worth 15g?")
assert(not T:HasTradeMatches() and not T.watchSignal,"chat or an unqualified link set a watch signal")
local _,one=receive("Rin","WTB "..offer)
other,two=receive("Vic","WTS "..offer)
assert(T:HasTradeMatches())
T:AcknowledgeTradeMatches(one)
assert(T:HasTradeMatches())
board:Remove(other.key)
assert(not T:HasTradeMatches())
board:SetHidden(seller.key,true)
receive("Rin","WTS "..offer)
board:SetHidden(seller.key,false)
assert(not T:HasTradeMatches())
receive("Rin","WTS 1g "..offer)
assert(T:HasTradeMatches())
assert(not T:ToggleWatchedItem(12))
T:ToggleWatchedItem(12)
assert(not T:HasTradeMatches())
receive("Rin","WTS 2g "..offer)
T:AcknowledgeTradeMatches()
receive("Rin","WTS 2g "..offer)
assert(not T:HasTradeMatches())
receive("Rin","WTS 3g "..offer)
T:ClearTradeMatches()
assert(not T:HasTradeMatches() and T:IsWatchedItem(12))
receive("Rin","WTS 4g "..offer)
now=900
assert(not T:HasTradeMatches())
board:Prune(now)
local watches=T:WatchedTradeItems()
assert(#watches==1 and watches[1].id==12 and watches[1].label=="Item 12")
C_Item={GetItemNameByID=function(id) assert(id==12);return "Ore" end}
assert(T:WatchedTradeItems()[1].label=="Ore")
Core.db.char={}
assert(not T:IsWatchedItem(12))
Core.db.char=char
assert(T:IsWatchedItem(12))

assert(T:TradeAgeLimit()==900)
T:ToggleTradeAge()
assert(T:TradeAgeLimit()==300 and board:Lifetime()==900)
local layouts=0
T.room={hub={IsShown=function()return true end}}
function T:LayoutTradeBoard() layouts=layouts+1 end
T:ToggleTradeAge()
assert(T:TradeAgeLimit()==900 and layouts==1)
T:ToggleWatchedItem(12)
assert(layouts==2 and #T:WatchedTradeItems()==0)

local color={r=.2,g=.3,b=.4}
function Core.Components.WindowManager:PersonColor(name,person)
  assert(person.classFile=="MAGE")
  return color
end
local player={name="Rin",guid="Player-1-123"}
assert(not T:TradeSenderColor(player))
function GetPlayerInfoByGUID(guid)
  assert(guid==player.guid)
  return "Mage","MAGE"
end
assert(T:TradeSenderColor(player)==color)
assert(not T:TradeSenderColor({name="Rin"}))
function GetPlayerInfoByGUID()return "Mage","secret" end
assert(not T:TradeSenderColor(player))
function GetPlayerInfoByGUID()error("unavailable") end
assert(not T:TradeSenderColor(player))
""")
