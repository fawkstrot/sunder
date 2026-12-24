"""Synthetic Trade channel traffic. No game, database or native frames required."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
Core={Components={},RegisterFeature=function() end}
local text={}
function Core:GetModule(name) assert(name=="TextProcessing");return text end
function RegionalUniqueNamesEnabled() return true end
function canaccessvalue(v) return v~="restricted" end
""")
for module in ("Whitelist", "Modules/TextProcessing", "Modules/TradeBoard"):
    lua.execute((root / (module + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.eval("{Core}"))

lua.execute(r"""
local new=assert(Core.Components.NewTradeBoard,"missing session board")
-- A changed invite or web path must survive even if ordinary text folds to
-- the same words. Use the same escape boundaries as the detail view.
for _,offer in ipairs({
  "https://example.org/offer/ABC", "www.example.org/?ref=ABC", "(discord.gg/ABC).",
  "discord.com/invite/ABC", "discordapp.com/invite/ABC", "http://example.org/#ABC",
  "https://example.org/one discord.gg/ABC", "|cff112233discord.gg/ABC|r",
  "prefix||discord.gg/ABC", "|Hspell:12|h[X]|h(https://example.org/ABC)",
  "https://example.org/A|cff112233BC|r", "|cff112233prices|rhttps://example.org/ABC",
}) do
  local links=new()
  local seller,original=links:Observe("Rin","a","WTS "..offer,1)
  local nextOffer="WTS "..offer:gsub("BC","Bc")
  local _,changed,how=links:Observe("Rin","a",nextOffer,2)
  assert(how=="distinct" and original.count==1 and seller.posts[1]==changed and changed.raw==nextOffer,offer)
  local _,same,again=links:Observe("Rin","a","  wts   "..offer.." ",3)
  assert(again=="repeat" and same==original and original.count==2 and seller.posts[1]==changed)
end
local links=new()
local _,first=links:Observe("Rin","a","WTB |cff112233discord.gg/AbC|r",1)
local _,again,how=links:Observe("Rin","a","wtb discord.gg/AbC",2)
assert(first==again and how=="repeat","cosmetic color changed destination identity")
local _,_,changed=links:Observe("Rin","a","wtb discord.gg/aBC",3)
assert(changed=="distinct")
local board=new()
local a,ore,kind=board:Observe("Ella Lake","a","WTS ore 10g",0)
assert(kind=="new")
for i=1,99 do
  local s,p,k=board:Observe("Ella Lake-Forever","a"," wts   |cff99ddffOre|r 10G ",i)
  assert(s==a and p==ore and k=="repeat")
end
local b=board:Observe("Ella Lake-Other","b","WTS ore 10g",100)
local _,cloth,k=board:Observe("Ella Lake-","a","selling cloth",101)
assert(k=="distinct" and b~=a)
board:Observe("Ella Lake","a","WTS ore 10g",102)
local rows=board:Rows("", "all",nil,102)
assert(#rows==2 and rows[1].post==cloth and #a.posts==2 and ore.count==101 and ore.first==0 and ore.last==102)
rows=board:Rows("ore lake", "sell",nil,102)
assert(#rows==2 and rows[1].seller==b and rows[2].post==ore)
assert(#board:Rows("other ore Ella","all",nil,102)==1)
assert(#board:Rows("cloth 10g","all",nil,102)==0)
for _,msg in ipairs({"WTS ore 12g","WTS ore x2 10g","WTB ore 10g","WTS ore 1.0g","WTS ore 1,0g"}) do
  local _,_,k=board:Observe("Ella Lake","a",msg,103)
  assert(k=="distinct",msg)
end
board:SetHidden(a.key,true)
assert(#board:Rows("",nil,nil,103)==1 and board:HiddenCount(103)==1)
assert(#board:Rows("",nil,nil,103,true)==2)
assert(#board:Rows("cloth",nil,nil,1001,true)==0 and board:Seller(a.key,1001)==a)
assert(not board:HasOffers(1003) and not next(board.sellers))
assert(board:Observe("Ella Lake","a","again",1004).hidden)
board:SetHidden(a.key,false)
assert(#board:Rows("",nil,nil,1004)==1)
board:Remove(a.key)
assert(not board:Seller(a.key,1004))

local _,clean=board:Observe("Mina Rose",nil,"|cff000000test||link|r",1004)
assert(clean.display=="test||link" and clean.text=="test|link")
board:Remove("mina rose")
local link="|Hitem:12345:0:0:0:0:0:-1:987:60:1:0:0:1:42|h[Ámber]|h"
local pitch="WTB "..link.." + |Hitem:123:0|h[爪]|h 100% .*"
local _,p=board:Observe("Mina Rose",nil,pitch,1005)
assert(p.raw==pitch and p.display==pitch and p.text=="WTB [Ámber] + [爪] 100% .*")
local _,styled,mode=board:Observe("Mina Rose",nil,"WTB |cnIQ4:"..link.."|r + |Hitem:123:0|h[爪]|h 100% .*",1005)
assert(styled==p and mode=="repeat")
assert(#p.items==2 and p.items[1].id==12345 and p.items[1].link==link and p.items[2].label=="[爪]")
for _,q in ipairs({"100% [Ámber] 爪",".* + [","rose 爪 mina"}) do assert(#board:Rows(q,"buy",nil,1005)==1,q) end
for _,q in ipairs({"987","12345","%a","[.*]"}) do assert(#board:Rows(q,nil,nil,1005)==0,q) end
assert(#board:Rows("",nil,123,1005)==1 and #board:Rows("",nil,12,1005)==0)
for _,case in ipairs({{":987:60:1:",":567:61:2:","repeat"},{":42|",":43|","distinct"},
                     {":12345:",":12346:","distinct"},{":0:0:0:0:0:",":5:0:0:0:0:","distinct"}}) do
  local _,_,result=board:Observe("Mina Rose",nil,(pitch:gsub(case[1],case[2])),1006)
  assert(result==case[3],case[2])
end

local collision=new()
local seller=collision:Observe("Rin","first",link,0)
local _,_,plain=collision:Observe("Rin","first","[Ámber]",0)
assert(plain=="distinct")
local replacement,post,status=collision:Observe("Rin","second","[Ámber]",1)
assert(replacement~=seller and status=="new" and post.count==1 and #replacement.posts==1)
assert(#collision:Rows("restricted","all",nil,1)==0)
assert(#collision:Rows("","all","restricted",1)==0)
collision:SetHidden(replacement.key,"restricted")
assert(not replacement.hidden)
collision:SetHidden(replacement.key,true)
assert(#collision:Rows("","all",nil,1,"restricted")==0)
assert(collision:Lifetime()==900)
local corpus={
 sell={"WTS[Ore]","WTS2 stacks","WTS：石","Wanting to sell","Taking offers on 5 stacks","FS: [Ore]","W.T.S. wool","selling 5 stacks","want to sell","cloth for sale","I'll sell you bolts",
       "vendo botas","verkaufe Stoff","vends potions","продам камень","出售矿石","판매합니다"},
 buy={"WTB: herbs","WTB10 bolts","WTB/ WTS wool","Looking to purchase","paying for ore","w t b ore","buying all ore","want to buy","looking to buy ore","will buy 20",
      "compro","kaufe Erz","achète","куплю меч","收购草药","삽니다"},
 service={"LF enchanter","Offering free enchants","I can make bags","L.F.W.","opening lockboxes","LF tailor","LFW","can craft","crafting your mats","portal service","selling summons",
          "WTS boost","|Hspell:123|h[Enchanting]|h tips welcome","LF crafter","busco encantador"},
 other={"trade?","that's newsworthy","outbuy","wtsomething","portions","battlecraft","unknown 你好","|Hitem:5|h[Service Medal]|h"},
}
for scope,examples in pairs(corpus) do
  for _,example in ipairs(examples) do
    local test=new()
    assert(test:Observe("Mina",nil,example,1),example)
    assert(#test:Rows("",scope,nil,1)==1,example)
  end
end
local _,mixed=board:Observe("Mina",nil,"WTS cloth / WTB ore + crafting services",1006)
assert(mixed.tags.sell and mixed.tags.buy and mixed.tags.service)
for _,bad in ipairs({"","   ","restricted","|Kprivate|k","|Hitem:1:9999999999999999999999999|h[x]|h","|Hitem:2147483648|h[x]|h","|Hitem:0|h[x]|h","|Hitem:abc|h[x]|h",
  "|Hitem:123|h[bad]","|Hitem:123:xx|h[x]|h","|Hitem:123|h[|Tbad|t]|h","|Hplayer:test|h[x]|h",
  "|cff123456","|r","|cffabcdefbad","|A:bad|a","line\nbreak","|Hitem:1|h[]|h",string.rep("x",5000)}) do
  assert(not board:Observe("Bad",nil,bad,1007),bad)
end
assert(not board:Observe("restricted",nil,"line",1007))
assert(not board:Observe("Bad","restricted","line",1007))
assert(not board:Observe("Bad",nil,"line","restricted"))
assert(not board:Observe("Bad",nil,"line",0/0))
assert(not board:Observe("Bad",nil,{},1007))
assert(not board:Observe("Bad|r",nil,"line",1007))

board=new()
for i=1,250 do assert(board:Observe("Test-Realm"..i,nil,"ore",1)) end
for i=1,1000 do board:Observe("Test-Realm1",nil,"offer "..i,2) end
rows=board:Rows("",nil,nil,2)
assert(#rows==250 and #rows[1].seller.posts==8 and rows[1].post.raw=="offer 1000")
assert(#board:Rows("ore",nil,nil,2)==249)
board:Observe("Another",nil,"ore",3)
local n=0
for key,s in pairs(board.sellers) do n=n+1;assert(#s.posts<=8) end
assert(n==250 and #board:Rows("",nil,nil,3)==250)
board:Prune(902)
assert(#board:Rows("",nil,nil,902)==1)
""")
