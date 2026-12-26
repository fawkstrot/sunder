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
do
  local b=new()
  local creator="Player-9999-0123ABCD"
  local prefix="|Hitem:4567:::::::-2147483648:60:1:::"
  local tail="2:12:13:1:28:114:1:45::2:47:48:"
  local link=prefix..tail..creator..":42|h[Travel Bag]|h"
  local raw="WTS |cnIQ3"..link.."|r 90g"
  local seller,p,kind=b:Observe("Rin","a",raw,1)
  assert(p and kind=="new" and p.raw==raw and p.tags.sell,"crafted bag not retained")
  assert(p.items[1].id==4567 and p.items[1].link==link and p.display=="WTS "..link.." 90g")
  local _,same,again=b:Observe("Rin","a",raw:gsub("IQ3","IQ3:"):gsub("-2147483648:60:1","123:40:2"),2)
  assert(same==p and again=="repeat" and p.count==2)
  for _,changed in ipairs({raw:gsub("90g","91g"),raw:gsub(":13:",":14:"),(raw:gsub("ABCD","ABCE"))}) do
    local _,post,mode=b:Observe("Rin","a",changed,3)
    assert(mode=="distinct" and post~=p)
  end
  local picked=b:Rows("bag","sell",4567,4,false,function(s,post)
    return s==seller and post.count>1
  end)
  assert(#picked==1 and picked[1].post==p,"predicate must see older offers")
  assert(#b:Rows("bag","sell",4567,4,false,function()return false end)==0)
  assert(b:Rows("bag","sell",4567,4)[1].post==seller.posts[1])
  for _,bad in ipairs({raw:gsub("ABCD","ABC"),raw:gsub("ABCD","ABCG"),raw:gsub("Player","Pet"),
      raw:gsub(":28:114:",":28:"),raw:gsub(":47:48:",":47:"),raw:gsub(":42|",":42:1|"),
      raw:gsub("IQ3","IQ3x"),raw:gsub("|r",""),raw:gsub("|r","oops|r"),"|cnIQ3|Hspell:1|h[Spell]|h|r",
      "|Hitem:123:"..creator.."|h[Bad]|h","|cnIQ3word|r"}) do
    assert(not b:Observe("Rin","a",bad,4),bad)
  end
end
do
  local b=new()
  for _,payload in ipairs({"trade:Player-1234-00000001:7411:333","trade:7411:290:300:ABCDEF1234:aQ+/3",
      "spell:20017:0","enchant:20017:0","enchant:20017"}) do
    local msg="LFW |cffffd000|H"..payload.."|h[Enchanting]|h|r"
    local _,post,kind=b:Observe("Sera Vale","a",msg,2)
    assert(post and post.raw==msg and post.tags.service and #post.items==0 and kind~="repeat",payload)
  end
  local _,changed,kind=b:Observe("Sera Vale","a","LFW |Htrade:7411:290:300:ABCDEF1234:AQ+/3|h[Enchanting]|h",2)
  assert(changed and kind=="distinct","case-sensitive recipes were combined")
  for _,payload in ipairs({"trade:0","trade:Player-wrong:7411:333","trade:1:2:3:4:@","spell:123:bad","enchant:123:-3",
      "trade:Player-1234-00000001:0:333","trade:7411:400:300:ABC:xxx"}) do
    assert(not b:Observe("Sera Vale","a","LFW |H"..payload.."|h[Bad]|h",2),payload)
  end
end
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
-- Only actual action markers can supply a direction. Test the filtered
-- row itself with native markup and nearby punctuation in both directions.
do
  local item="|cnIQ3:|Hitem:42::::::::60:::::|h[Ore]|h|r"
  local function check(raw,sell,buy)
    local b=new()
    local _,p=b:Observe("Mina",nil,raw,1)
    assert(p and p.raw==raw,raw)
    assert(p.tags.sell==sell and p.tags.buy==buy,raw)
    assert(#b:Rows("","sell",nil,1)==(sell and 1 or 0),raw)
    assert(#b:Rows("","buy",nil,1)==(buy and 1 or 0),raw)
  end
  for _,pair in ipairs({
    {"Selling","Buying"},{"WTS","WTB"},{"W.T.S.","W.T.B."},
    {"W T S","W T B"},{"WTSell","WTBuy"},
  }) do
    for i,word in ipairs(pair) do
      for _,action in ipairs({"["..word.."]","[ "..word..": ]","★"..word.."★",
          word.."—",word.." ",word.." ",word.."•",word.."：",word.."→",word.."…",
          "⚔️"..word.."⚔️","❤️"..word,"［"..word.."］","🌿"..word.."🌿",
          "{rt1}"..word.."{rt2}","|cff33ff55"..word.."|r"}) do
        check(action..item.." 16g",i==1,i==2)
      end
    end
  end
  for _,qty in ipairs({"x2","X10","x 5","×20","12x","3 stacks of "}) do
    check("WTS"..qty.." "..item,true,false)
    check("WTB"..qty.." "..item,false,true)
  end
  -- A decorative wrapper can be an action marker, or a plain item label.
  for _,pair in ipairs({"[]","［］","【】","「」","『』","〔〕","〖〗","〘〙","〚〛","⟦⟧","❲❳","〈〉","《》","｢｣"}) do
    local left,right=pair:sub(1,#pair/2),pair:sub(1+#pair/2)
    check(left.."WTB"..right.." "..item,false,true)
    check(left.."WTS"..right.." "..item,true,false)
    check(left.."Buying Time"..right,false,false)
    check(left.."For sale by owner"..right,false,false)
  end
  for _,mark in ipairs({"?","？","❓","❔","⁉","⁈","⁇","‽","❓️","﹖"}) do
    for _,label in ipairs({"[Ore]",item}) do
      local b=new()
      local raw=label.." 15g"..mark
      local _,q=b:Observe("Lira",nil,raw,1)
      assert(q and not q.offer and #b:Rows("","other",nil,1)==1,raw)
    end
  end
  check("[WTS / WTB] "..item,true,true)
  check("[WTS/WTT] "..item,true,false)
  check("[WTT / WTB] "..item,false,true)
  check("Anyone selling "..item.." for 15g?",false,true)
  check("Anybody buying "..item.."?",true,false)
  check("WTB "..item..", anyone selling?",false,true)
  check("WTS "..item..", anyone buying?",true,false)
  check("WTS "..item.." 10g buy now",true,false)
  -- A call to action on a sale cannot mask a separate purchase.
  check("WTS ore, also paying for cloth",true,true)
  check("WTS ore, paying for cloth if nobody wants to trade",true,true)
  check("Paying for cloth, no one else?",false,true)
  check("Will pay 10g for cloth if nobody wants to trade",false,true)
  check("Nobody is paying for delivery",false,false)
  check("No one is paying for delivery",false,false)
  check("No one will pay 10g for cloth",false,false)
  check("Nobody is paying for that, but I am paying for linen",false,true)
  check("LF buyers for ore 10g buy now",true,false)
  check("Looking for buyers, buy now 5g",true,false)
  check("WTS ore / I will buy now too",true,true)
  check("WTS ore 10g buy now, also looking to buy herbs",true,true)
  check("W.T.S. ore 10g buy now",true,false)
  check("WTS ore, looking to buy now",true,true)
  check("WTS ore 10g buy now, will buy flowers",true,true)
  check("WTS ore, also buying cloth",true,true)
  check("WTS ore, not paying for delivery",true,false)
  check("WTT wool, also paying for linen",false,true)
  check("WTB cloth and selling ore",true,true)
  check("[For sale] cloth 10g buy now!",true,false)
  check("LF someone selling "..item,false,true)
  check("Looking for buyers for "..item,true,false)
  check("LF seller for "..item,false,true)
  check("WTS "..item.." [WTB:] cloth",true,true)
  check("[For Sale] "..item,true,false)
  check("Paying 15g for "..item,false,true)
  check("Will pay 5 gold for "..item,false,true)
  check("Also paying for "..item,false,true)
  check("Want to buy now "..item,false,true)
  check(item.." 20g OBO",true,false)
  check("WTB "..item.." 15g or best offer",false,true)
  for _,raw in ipairs({
    "WTBxylophone","wtsx","Dewtsx3","[WTS 15g]","[Buying Time]","[Switch to Selling]",
    "[WTS Cloth]","[For Sale by Owner]","|Hitem:42|h[Buying]|h 1g","|Hspell:10|h[WTS]|h",
    "|Hitem:42|h[Selling]|h","discord.gg/WTB","https://example.org/WTB/ore",
    "Price check: "..item.." 12g?","Thanks for the portal","OBO","WTT "..item.." 15g",
    "I am not paying 10g for "..item,"Nobody is paying 15g for that",
    "Trading "..item.." 15g OBO","Want to trade "..item.." paying 10g",
  }) do check(raw,false,false) end
end
local corpus={
 sell={"WTS [Ore] 15g anyone?","[WTS] [Ore]","WTS[Ore]","WTS2 stacks","WTS：石","Wanting to sell","Taking offers on 5 stacks","FS: [Ore]","W.T.S. wool","selling 5 stacks","want to sell","cloth for sale","I'll sell you bolts",
       "vendo botas","verkaufe Stoff","vends potions","продам камень","出售矿石","판매합니다"},
 buy={"WTB [Ore] 15g?","[wtb] |Hitem:11|h[Ore]|h","WTB: herbs","WTB10 bolts","WTB/ WTS wool","Looking to purchase","paying for ore","w t b ore","buying all ore","want to buy","looking to buy ore","will buy 20",
      "compro","kaufe Erz","achète","куплю меч","收购草药","삽니다"},
 service={"LFW enchanting, 5g per craft. Interested?","[LFW] pst","LF enchanter","Offering free enchants","I can make bags","L.F.W.","opening lockboxes","LF tailor","LFW","can craft","crafting your mats","portal service","selling summons",
          "WTS boost","|Hspell:123|h[Enchanting]|h tips welcome","LF crafter","busco encantador",
          "free portals","need enchanter","can open lockboxes","max level enchanter available"},
 other={"Price check: is |Hitem:42|h[Ore]|h worth 15g?","is [Ore] worth 20 gold","Price check: [Ore] 2g50s",
        "PC [Ore] 15g?","[PC] [Ore] 15g","[Price Check] 3g","Pricecheck [Ore] 3g","[Ore] 15g price check","[Ore] worth 1g?", "How much is [Ore] selling for? 15g?", "Is 5g a fair price for a portal?",
        "15g for that?", "LF price check [Ore] 15g","What is [Ore] worth? 2g?","[Ore] 15g?", "[Ore] 15g？", "|Hitem:42|h[Ore]|h 15g？", "trade?","that's newsworthy","outbuy","wtsomething","portions","battlecraft","unknown 你好","|Hitem:5|h[Service Medal]|h",
        "thanks for the portal","thanks for the 15g","what is enchanting?","where does [Ore] drop?","[Ore]","[WTS 15g]",
        "|Hitem:42|h[WTT 15g]|h","https://example.org/wts/15g","discordapp.com/invite/WTS",
        "15games","abc15g","shelf","wttoday","lfworld"},
}
for scope,examples in pairs(corpus) do
  for _,example in ipairs(examples) do
    local test=new()
    local _,post=test:Observe("Mina",nil,example,1)
    assert(post and post.offer==(scope~="other"),example)
    assert(#test:Rows("",scope,nil,1)==1,example)
    if scope=="other" then assert(#test:Rows("","service",nil,1)==0,example) end
  end
end
do
  local ore="|Hitem:42|h[Ore]|h"
  for _,example in ipairs({"WTT ore","[WTT] ore","[LF] help","W.T.T. ore","LF ore","L F ore","trading ore for cloth",
      "[Ore] 15g",ore.." 2g50s",ore.." 15g",ore.." 15 gold"}) do
    local test=new()
    local _,p=test:Observe("Mina",nil,example,1)
    assert(p.offer and not p.tags.buy and not p.tags.sell and not p.tags.service,example)
    assert(#test:Rows("","other",nil,1)==0,example)
  end
  local pc=new()
  local _,sale=pc:Observe("Rin",nil,"WTS "..ore.." 16g",1)
  local _,question=pc:Observe("Sam",nil,"Price check: is "..ore.." worth 15g?",2)
  local _,followUp=pc:Observe("Rin",nil,"Is "..ore.." worth 15g?",3)
  local all=pc:Rows("","all",nil,3)
  assert(#all==2 and all[1].post==sale and all[2].post==question and not question.offer)
  assert(pc:Rows("","other",nil,3)[1].post==followUp and not followUp.offer)
  local test=new()
  local seller,older=test:Observe("Mina",nil,"WTB cloth",0)
  local _,ad=test:Observe("Mina",nil,ore.." 15g",1)
  local _,second=test:Observe("Rin",nil,"WTT ore",2)
  local _,chat=test:Observe("Yan",nil,"hello",3)
  local _,reply=test:Observe("Mina",nil,"where does "..ore.." drop?",4)
  local _,last=test:Observe("Tim",nil,"thanks",5)
  test:Observe("Mina",nil,ad.raw,6)
  local rows=test:Rows("","all",nil,6)
  assert(#rows==4 and rows[1].post==second and rows[2].post==ad and rows[3].post==last and rows[4].post==chat)
  assert(seller.posts[1]==reply and seller.posts[2]==ad and seller.posts[3]==older)
  assert(test:Rows("","other",nil,6)[2].post==reply)
  assert(test:Rows("where","all",42,6)[1].post==reply)
  assert(test:Rows("","buy",nil,6)[1].post==older)
  assert(test:Rows("","all",42,6,false,function(_,p)return p.first>2 end)[1].post==reply)
  assert(test:Rows("","all",42,904)[1].post==ad)
  assert(#test:Rows("","all",42,906)==0)
  test=new()
  test:Observe("Mina",nil,"WTS cloth",0)
  local _,recent=test:Observe("Mina",nil,"thanks",1)
  assert(test:Rows("","all",nil,900)[1].post==recent)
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
