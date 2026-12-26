"""Exercise the real Trade filter with native argument order and the real session board."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(os.environ['SUNDER_ADDON_ROOT']) / 'Sunder'

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
T,ChatFrame1,other={},{},{}
-- Model an aggressively byte-oriented global case conversion. Never let
-- casing destroy a UTF-8 separator before testing the action next to it.
strlower=string.lower
TP={}
cfg={enabled=true,moveToTrade=true}
Core={db={profile={tradeChat=cfg,messageBlacklistEnabled=true,messageBlacklist="blocked"}},Components={WindowManager={}}}
function Core.Components.WindowManager:RefreshMinimizedTabs() refreshes=(refreshes or 0)+1 end
function Core:GetModule(name)
 if name=="TradeChat" then return T end
 if name=="GuildChat" then return {MemberActivityChanged=function(_,key)activity=key end} end
 assert(name=="TextProcessing")
 return TP
end
now=32
function GetTime()return now end
C_Timer={After=function(delay,fn)
 assert(not pending)
 pending,wait=fn,delay
end}
function T:IsTradeOpen()return self.open or self.minimized end
function T:TradeBoardChanged(s,p,k)
 if broken then error("layout failed") end
 if s then assert(p and k) end
 updates=(updates or 0)+1
end
function RegionalUniqueNamesEnabled()return true end
function Core:RegisterFeature()end
secret={}
function canaccessvalue(v)return v~=secret end
C_FriendList={IsIgnored=function(name)return ignored==name end,
 IsIgnoredByGuid=function(guid)return ignored==guid end}
C_ChatInfo={IsChatLineCensored=function(id)return id==12 end,
 GetChannelInfoFromIdentifier=function(id)
  assert(type(id)=="string")
  if id=="7" then return nil end
  return {zoneChannelID=id=="Handel" and 2 or 1,localID=id=="Handel" and 7 or 2}
 end}
function GetChannelList()return 2,"General",false,7,"Handel",false end
C_EventUtils={IsEventValid=function()return true end}
events={}
function CreateFrame()
 return {RegisterEvent=function(_,event)assert(event~="CHAT_MSG_CHANNEL");events[event]=true end,
 SetScript=function(_,kind,fn)assert(kind=="OnEvent");dispatch=fn end}
end
ChatFrameUtil={AddMessageEventFilter=function(event,fn)
 assert(event=="CHAT_MSG_CHANNEL" and not filter);filter=fn
end}
function send(id,text,zone,slot,frame,name,guid)
 return filter(frame or ChatFrame1,"CHAT_MSG_CHANNEL",text or "WTS",name or "Eve Vale-Else",
 "Common","7. Handel","","",zone or 2,slot or 7,"Handel",1,id,guid or "Player-1",0,false)
end
""")
for module in ("Whitelist","Modules/TextProcessing","Modules/TradeBoard","Modules/TradeChannel"):
    lua.execute((root / (module+".lua")).read_text(encoding="utf-8-sig"), "Sunder", lua.eval("{Core}"))
lua.execute("""
assert(T.InitTradeChannel,"Trade has no channel filter")
T:InitTradeChannel()
T:InitTradeChannel()
local board=T:GetBoard()
local observe=board.Observe
observed=0
function board:Observe(name,guid,text,time)
 assert(name=="Eve Vale-Else" and type(guid)=="string" and time==now)
 observed=observed+1
 if text=="throws" then error("model failed") end
 return observe(self,name,guid,text,time)
end
assert(filter and events.IGNORELIST_UPDATE and events.PLAYER_REPORT_SUBMITTED and events.CHANNEL_UI_UPDATE)
assert(T:TradeChannelStatus()=="joined")
assert(not send(1,nil,1,2) and not send(2,nil,2,7,other) and observed==0)
assert(not send(3) and observed==1 and not updates and refreshes and activity)
T.open=true
assert(send(4) and send(4) and observed==2 and updates==1)
assert(not send(4,nil,2,7,other))
T.open=false;T.minimized=true
assert(send(5) and observed==3)
cfg.moveToTrade=false;assert(not send(6) and observed==4)
local rows=board:Rows("","all",nil,32)
assert(#rows==1 and rows[1].post.count==4)
cfg.moveToTrade=true;cfg.enabled=false;assert(not send(7) and observed==4)
cfg.enabled=true
assert(not send(8,secret) and not send(9,nil,nil,nil,nil,secret))
assert(not send(10,nil,nil,nil,nil,nil,secret) and not send(11,"blocked") and not send(12))
ignored="Eve Vale-Else";assert(not send(13))
dispatch(nil,"IGNORELIST_UPDATE")
assert(not T:GetBoard():HasOffers(32))
ignored="Player-1";assert(not send(14) and observed==4)
ignored=nil
assert(not send(15,"|Ksecret|k") and not send(16,"throws"))
broken=true;assert(not send(17));broken=false
assert(send(18))
dispatch(nil,"PLAYER_REPORT_SUBMITTED","Player-1")
assert(not T:GetBoard():HasOffers(32))
assert(not send(19))
now=42
assert(send(20,nil,nil,nil,nil,nil,"Player-2") and observed==9)
assert(pending and wait==900,"first offer needs one idle expiry check")
local tick=pending;pending=nil;now=932;tick()
assert(pending and wait==10)
local previous=refreshes
tick=pending;pending=nil;now=942;tick()
assert(not pending and refreshes>previous and not board:HasOffers(now))
assert(not send(nil,nil,nil,nil,nil,nil,"Player-2"))
assert(send(20,nil,nil,nil,nil,nil,"Player-2") and observed==10)
-- Both posts leave General. The new address must be independently readable.
assert(send(60,"WTS crafting orders https://example.org/offer/ABC",nil,nil,nil,nil,"Player-2"))
assert(send(61,"WTS crafting orders https://example.org/offer/AbC",nil,nil,nil,nil,"Player-2"))
assert(send(62,"wts  CRAFTING orders https://example.org/offer/ABC",nil,nil,nil,nil,"Player-2"))
local offers=board:Rows("crafting","all",nil,now)
assert(#offers==1 and #offers[1].seller.posts==3 and offers[1].post.raw=="WTS crafting orders https://example.org/offer/AbC"
 and offers[1].seller.posts[2].count==2,"suppressed the corrected destination as a repeat")
T:ResetTradeChannel()
T.disabled=true
dispatch(nil,"PLAYER_REPORT_SUBMITTED","Player-2")
assert(not send(20,nil,nil,nil,nil,nil,"Player-2") and not T.tradeBoard and not activity)
T.disabled=false
assert(not T:GetBoard():HasOffers(now))
assert(send(20,nil,nil,nil,nil,nil,"Player-2") and T:GetBoard():HasOffers(now))
misses={}
function check(ok,desc) if not ok then misses[#misses+1]=desc end end
check(not send(31),"report forgotten on reset")
local beforeBlocked=T:GetBoard():Rows("","all",nil,now)[1].seller
local beforeCount=#beforeBlocked.posts
local literals={"WTS ||Tblocked||t","WTS ||Kblocked||k","WTS ||Ablocked||a","WTS ||Hblocked||h[Test]||h"}
for i,line in ipairs(literals) do
 local moved=send(40+i,line,nil,nil,nil,nil,"Player-2")
 check(not moved and TP:IsMessageBlacklisted(line),"escaped markup bypass "..i)
end
check(#beforeBlocked.posts==beforeCount,"blocked literals reached the board")
check(not TP:IsMessageBlacklisted("|Tblocked|t |Kblocked|k |Ablocked|a |Hblocked|h[Test]|h"),
 "hidden native payload matched")
check(TP:IsMessageBlacklisted("|||cffff0000blo|rcked") and not TP:IsMessageBlacklisted(secret),
 "adjacent color or restricted text")
Core.db.profile.messageBlacklist="a||b"
check(TP:IsMessageBlacklisted("a||b") and not TP:IsMessageBlacklisted("a"..string.char(1,2).."b ||"),
 "literal pipe collided with control bytes")
local offer="WTS |cnIQ2:|Hitem:1|h[Ore]|h|r"
Core.db.profile.messageBlacklist="wts [ore]"
check(TP:IsMessageBlacklisted(offer) and not send(32,offer,nil,nil,nil,nil,"Player-2"),"named color bypass")
Core.db.profile.messageBlacklist=""
assert(send(33,nil,nil,nil,nil,nil,"Player-2"))
assert(send(34,nil,nil,nil,nil,"Anne Vale","Player-3"))
assert(send(35,nil,nil,nil,nil,"Bob Vale","Player-4"))
local saved=C_FriendList.IsIgnoredByGuid
ignored="Eve Vale-Else"
local queried=false
C_FriendList.IsIgnoredByGuid=function(g)
 if g=="Player-2" then queried=true end
 if g~="Player-4" then error("guid error") end
 return false
end
dispatch(nil,"IGNORELIST_UPDATE")
local remaining=T:GetBoard():Rows("","all",nil,now)
check(not queried and #remaining==1 and remaining[1].seller.guid=="Player-4","ignore exception")
ignored=nil;C_FriendList.IsIgnoredByGuid=saved
T:ResetTradeChannel()
local statusUpdates=updates
dispatch(nil,"CHANNEL_UI_UPDATE")
C_ChatInfo.IsChannelRegional=function(id)return id==7 end
C_ChatInfo.IsRegionalServiceAvailable=function()return false end
dispatch(nil,"CHAT_REGIONAL_STATUS_CHANGED")
check(events.CHAT_REGIONAL_STATUS_CHANGED and updates==statusUpdates+2,"regional status")
C_ChatInfo.IsChannelRegional=nil
T.minimized=false
do -- Drive the actual channel timer. Inspect raw storage before any lazy reader can prune it.
 local b=T:GetBoard()
 local function wake(time)
  local tick=pending
  pending=nil
  now=time
  tick()
 end
 local start=now
 assert(not send(910,"WTS ore",nil,nil,nil,nil,"Player-2"))
 now=start+1
 assert(not send(911,"WTS stone",nil,nil,nil,nil,"Player-2"))
 now=start+899
 assert(not send(912,"WTB linen",nil,nil,nil,"Second Seller","Player-5"))
 local previous=updates
 T.open=true
 wake(start+900)
 assert(not activity,"guild expiry fallback without a card timer")
 assert(wait==1 and pending,"earliest remaining expiry in "..tostring(wait).." seconds, expected 1")
 assert(updates>previous and #b.sellers["eve vale-else"].posts==1,"visible partial expiry")
 T.open=false
 dispatch(nil,"PLAYER_REPORT_SUBMITTED","Player-5")
 previous=refreshes
 wake(start+901)
 assert(not pending and not next(b.sellers) and refreshes>previous,"idle expiry after report")
 previous=refreshes
 now=start+1000
 assert(not send(913,"WTS anvil",nil,nil,nil,nil,"Player-2") and refreshes>previous,"fresh shortcut")
 now=start+1010
 assert(not send(914,"WTS anvil",nil,nil,nil,nil,"Player-2"))
 local sender=activity
 C_Timer.NewTimer=function()error("GuildActivity owns the card timer")end
 wake(start+1900)
 assert(sender and activity==sender,"unrelated guild card invalidation")
 C_Timer.NewTimer=nil
 assert(wait==10 and b.size==1,"repeat extends lifetime")
 now=start+1910
 assert(not b:HasOffers(now))
 previous=refreshes
 assert(not send(915,"WTS cloth",nil,nil,nil,nil,"Player-2") and refreshes>previous,"lazy prune before wake")
 wake(now)
 assert(wait==900 and b.size==1)
 T:ResetTradeChannel()
 T.disabled=true
 wake(now+900)
 assert(not pending and not T.tradeBoard)
 T.disabled=false
end
assert(not send(36,offer,nil,nil,nil,nil,"Player-2"))
assert(not send(37,"WTS wood",nil,nil,nil,nil,"Player-2"))
assert(not send(38,offer,nil,nil,nil,"Anne Vale","Player-3"))
for i,line in ipairs(literals) do
 assert(not send(50+i,line,nil,nil,nil,nil,"Player-2"))
end
local posts=T:GetBoard():Rows("","all",nil,now)
local count=0
for _,row in ipairs(posts) do count=count+#row.seller.posts end
assert(count==7,"literal posts should be stored before blacklist edit")
Core.defaults={profile={}}
Core.db.char={}
Core.db.RegisterCallback=function()end
Core.Components.InstallRoomShell=function()end
function Core:Subscribe(event,cb)if event=="update" then update=cb end end
Constants={EVENTS={UPDATE_CONFIG="update"}}
""")
lua.execute((root/"Modules/TradeChat.lua").read_text(encoding="utf-8-sig"),"Sunder",lua.eval("{Core,Constants}"))
lua.execute("""
T:OnEnable()
local previous=refreshes
Core.db.profile.messageBlacklist="wts [ore]"..string.char(10).."blocked"
update("messageBlacklist")
local remaining=T:GetBoard():Rows("","all",nil,now)
check(#remaining==1 and #remaining[1].seller.posts==1 and remaining[1].post.raw=="WTS wood"
 and not activity and refreshes==previous+1,"closed board retained blocked posts")
assert(#misses==0,table.concat(misses,", "))
local censor=C_ChatInfo.IsChatLineCensored
C_ChatInfo.IsChatLineCensored=nil
assert(not send(21,nil,nil,nil,nil,nil,"Player-2") and remaining[1].seller.posts[2]==nil)
C_ChatInfo.IsChatLineCensored=censor
do
 T:ResetTradeChannel()
 T.room={tabMinimized=true}
 local link="|Hitem:4567::::::::60:1::::1:28:114::::Player-9999-0123ABCD:|h[Travel Bag]|h"
 local sale="WTS "..string.rep("fine ",30).."|cnIQ3"..link.."|r 90g"
 local function regional(id,zone,slot,text)
  return filter(ChatFrame1,"CHAT_MSG_CHANNEL",text or sale,"Sam Vale","Common",
   slot..". Trade - English 44","","",zone,slot,"Trade - English 44",1,id,"Player-8",0,false)
 end
 local seen={}
 function T:ObserveTradeWatch(s,p,k) seen[#seen+1]={s,p,k} end
 function T:ClearTradeMatches() seen={} end
 assert(not regional(101,nil,2) and not regional(102,1,2) and not regional(103,secret,2))
 assert(not regional(12,2,2) and not regional(104,2,2,sale:gsub("Player","Unknown")))
 ignored="Player-8";assert(not regional(105,2,2));ignored=nil
 Core.db.profile.messageBlacklist="fine [travel bag]"
 assert(not regional(106,2,2) and TP:IsMessageBlacklisted(sale),"colonless item blacklist")
 assert(TP:PlainMessageText("||cnIQ3"..link.."|r")=="|cnIQ3[Travel Bag]")
 assert(TP:PlainMessageText("|cnIQ3|Hitem:bad")=="|cnIQ3|Hitem:bad")
 assert(TP:PlainMessageText("|cnIQ3word|r")=="|cnIQ3word")
 Core.db.profile.messageBlacklist=""
 assert(#seen==0 and not T:GetBoard():HasOffers(now))
 assert(regional(107,2,2) and regional(107,2,2) and regional(108,2,7,sale:gsub("nIQ3","ff0070dd")))
 local row=T:GetBoard():Rows("bag","sell",4567,now)[1]
 assert(row and row.post.raw==sale and row.post.count==2)
 assert(#seen==2 and seen[1][1]==row.seller and seen[1][2]==row.post and seen[1][3]=="new" and seen[2][3]=="repeat")
 local lookup=C_ChatInfo.GetChannelInfoFromIdentifier
 local base="Trade - English 44"
 Enum={PermanentChatChannelType={Zone=1}}
 local function count(key)
  local report=T:TradeChannelDebug()
  assert(not report:find("Sam") and not report:find("Bag") and not report:find("Player")
    and not report:find("English") and not report:find("unavailable"))
  return assert(tonumber(report:match("%f[%a]"..key.."=(%d+)")),key)
 end
 local sales,requests=count("selling"),count("buying")
 assert(regional(921,2,2,"WTS ore") and regional(922,2,2,"WTB🌿cloth"))
 assert(count("selling")==sales+1 and count("buying")==requests+1,"misclassified decorated receipts")
 assert(regional(922,2,2,"WTB🌿cloth") and count("buying")==requests+1,"duplicate delivery diagnostics")
 local accepted,moved,closed,errors=count("accepted"),count("moved"),count("closed"),count("errors")
 local otherZones,unsafe,unresolved=count("other"),count("unsafe"),count("unknown")
 local info={name=base,localID=2,zoneChannelID=2,channelType=1}
 local byName=false
 C_ChatInfo.GetChannelInfoFromIdentifier=function(key)
  if key==base or (not byName and key==tostring(info.localID)) then return info end
 end
 assert(regional(110,0,2),"native Trade metadata did not resolve an unnumbered zone")
 info.localID,byName=9,true
 assert(regional(111,0,9),"base name lookup after channel reorder")
 assert(not regional(112,0,2) and not regional(113,1,9) and not regional(114,secret,9))
 info.channelType=3
 assert(not regional(115,0,9),"private channel")
 info.channelType,info.zoneChannelID=1,26
 assert(not regional(116,0,9) and not regional(117,26,9),"other zone channel")
 info.zoneChannelID,info.name=2,"Trade - English 45"
 assert(not regional(118,0,9),"stale channel name")
 info.name=secret
 assert(not regional(119,0,9))
 info.name=base
 ignored="Player-8";assert(not regional(120,0,9));ignored=nil
 assert(not regional(12,0,9) and row.post.count==4)
 T.room={hub={IsShown=function()return false end}}
 assert(not regional(121,0,9) and row.post.count==5,"closed board")
 T.room={tabMinimized=true}
 C_ChatInfo.GetChannelInfoFromIdentifier=function()error("unavailable")end
 assert(not regional(122,0,9) and row.post.count==5)
 assert(count("accepted")==accepted+3 and count("moved")==moved+2 and count("closed")==closed+1)
 assert(count("errors")==errors+1 and count("other")>otherZones and count("unknown")>unresolved)
 assert(count("unsafe")==unsafe+2 and count("resolved")==3)
 C_ChatInfo.GetChannelInfoFromIdentifier=function()return info end
 T:GetBoard():SetHidden(row.seller.key,true)
 assert(regional(123,0,9) and #T:GetBoard():Rows("","all",nil,now)==0)
 assert(#T:GetBoard():Rows("","all",nil,now,true)==1)
 info.name=base:upper()
 assert(regional(124,0,9),"native case-insensitive channel name match")
 assert(count("resolved")==5 and row.post.count==7)
 C_ChatInfo.GetChannelInfoFromIdentifier=lookup
 C_ChatInfo.IsChatLineCensored=nil
 assert(not regional(109,2,2) and row.post.count==7 and count("errors")==errors+2)
 C_ChatInfo.IsChatLineCensored=censor
 T:ResetTradeChannel()
 assert(#seen==0)
 T.room=nil
end
-- Regional channels carry a different zone ID from their local slot.
do
 T:ResetTradeChannel()
 T.room={tabMinimized=true}
 local lookup=C_ChatInfo.GetChannelInfoFromIdentifier
 local trade,service="Trade - English 44","Trade (Services) - English 44"
 local info={localID=4,name=service,zoneChannelID=42,channelType=1}
 C_ChatInfo.GetChannelInfoFromIdentifier=function(key)
  if key==tostring(info.localID) then return info end
  if key=="2" then return {localID=2,name=trade,zoneChannelID=2,channelType=1} end
 end
 local function post(line,zone,slot,channel,msg,frame)
  return filter(frame or ChatFrame1,"CHAT_MSG_CHANNEL",msg or "WTB supplies","Sera Lake","Common",
   slot..". "..channel,"","",zone,slot,channel,1,line,"Player-8-00ABC123",0,false)
 end
 assert(post(200,42,4,service),"Services in local slot 4 was left in General")
 assert(post(201,42,8,service) and post(202,0,4,service),"Services missing after reorder or on zone-zero receipt")
 assert(not post(203,1,4,service) and not post(204,0,4,"Trade (Services) - English 45"))
 assert(not post(205,42,4,service,nil,other),"another chat tab was filtered")
 info.channelType=0;assert(not post(206,0,4,service));info.channelType=1
 info.name="Trade (Services)"
 assert(not post(207,0,4,service),"unverified regional label")
 C_ChatInfo.IsChannelRegional=function(id)return id==4 or id==9 end
 assert(post(208,0,4,service),"verified regional Services suffix")
 info.localID,info.name,info.zoneChannelID=9,"Trade",2
 local job="LFW |cffffd000|Htrade:Player-8-00ABC123:7411:333|h[Enchanting]|h|r"
 assert(post(209,0,9,trade,job),"verified regional Trade with profession")
 assert(post(210,2,9,trade,job) and post(211,2,9,trade,"WTB |cff71d5ff|Hspell:20017:0|h[Enchant Shield]|h|r"))
 local rows=T:GetBoard():Rows("enchanting","all",nil,now)
 assert(#rows==1 and rows[1].post.count==2 and rows[1].post.raw==job)
 assert(not post(212,0,9,"Traders - English 44") and not post(213,0,9,"Trade (Services) - English 44"))
 info.localID,info.name,info.zoneChannelID=4,service,42
 GetChannelList=function()return 2,trade,true,4,service,false end
 C_ChatInfo.IsRegionalServiceAvailable=function()return true end
 assert(T:TradeChannelStatus()=="joined","an unavailable first channel hid a joined channel")
 C_ChatInfo.IsChannelRegional=nil
 cfg.moveToTrade=false;assert(not post(214,42,4,service));cfg.moveToTrade=true
 T.room={hub={IsShown=function()return false end}}
 assert(not post(215,42,4,service) and not post(216,2,9,trade,job),"closed Trade changed General")
 T.room=nil
 C_ChatInfo.GetChannelInfoFromIdentifier=lookup
 T:ResetTradeChannel()
end
do -- Synthetic zone ID. The screenshot establishes only the English channel label.
 local zone,base=9901,"Trade (Local)"
 local city=base.." - Ironforge"
 local info={localID=5,name=city,zoneChannelID=zone,channelType=1}
 local lookup=C_ChatInfo.GetChannelInfoFromIdentifier
 C_ChatInfo.GetChannelInfoFromIdentifier=function()return info end
 GetChannelList=function()return info.localID,city,false end
 T.room={tabMinimized=true}
 local function post(line,z,slot,label,event)
  return filter(ChatFrame1,event or "CHAT_MSG_CHANNEL","WTB Trade (Local) supplies","Sera Lake",
   "Common",slot..". "..city,"","",z,slot,label,1,line,"Player-8-00ABC123",0,false)
 end
 assert(not post(301,1,5,"General") and not post(302,22,5,"LocalDefense"))
 assert(not post(303,zone,5,city,"CHAT_MSG_YELL") and not post(304,zone+1,5,city))
 assert(not post(305,zone,4,city) and not post(306,zone,5,base.." - Stormwind"))
 info.channelType=3;assert(not post(307,zone,5,city));info.channelType=1
 info.name="Trade (Local) Club";assert(not post(308,zone,5,info.name))
 info.name=city;info.zoneChannelID=0;assert(not post(309,0,5,city));info.zoneChannelID=zone
 C_ChatInfo.GetGeneralChannelID=function()return zone end
 assert(not post(316,zone,5,city) and T:TradeChannelStatus()=="away")
 C_ChatInfo.GetGeneralChannelID=nil
 ignored="Player-8-00ABC123";assert(not post(310,zone,5,city));ignored=nil
 assert(not T:GetBoard():HasOffers(now))
 assert(post(311,zone,5,city),"verified local Trade was left in General")
 assert(T:TradeChannelStatus()=="joined")
 info.localID=8
 assert(post(312,0,8,base),"native base name after reorder")
 info.name=base
 assert(post(313,zone,8,city),"city suffix on the event")
 cfg.moveToTrade=false;assert(not post(314,zone,8,base));cfg.moveToTrade=true
 T.room=nil
 assert(not post(315,zone,8,base))
 assert(T:GetBoard():Rows("","all",nil,now)[1].post.count==5)
 T.room={tabMinimized=true}
 local shard=base.." - English 44"
 C_ChatInfo.IsChannelRegional=function()return false end
 local unverified=post(317,0,8,shard)
 info.name=shard
 local reversed=post(318,zone,8,base)
 C_ChatInfo.IsChannelRegional=function(id)return id==8 end
 local confirmed=post(319,zone,8,base)
 assert(not post(320,zone,8,base.." - English 43"),"different regional shard")
 info.name=base
 C_ChatInfo.IsChannelRegional=nil
 info.zoneChannelID=2
 local knownTrade=post(321,0,8,city)
 info.zoneChannelID=42
 info.name=city
 local knownService=post(322,0,8,base)
 assert(knownTrade and knownService and not unverified and not reversed and confirmed,
  ("Trade local aliases by ID and regional confirmation: %s %s %s %s %s"):format(
   tostring(knownTrade),tostring(knownService),tostring(unverified),tostring(reversed),tostring(confirmed)))
 T.room=nil
 C_ChatInfo.GetChannelInfoFromIdentifier=lookup
 T:ResetTradeChannel()
end
GetChannelList=function()return 2,"General",false end
dispatch(nil,"CHANNEL_UI_UPDATE")
assert(T:TradeChannelStatus()=="away")
GetChannelList=nil;assert(T:TradeChannelStatus()=="unknown")
local previous=filter
ChatFrame_AddMessageEventFilter=ChatFrameUtil.AddMessageEventFilter
ChatFrameUtil,filter,T.tradeEvents=nil,nil,nil
events={}
C_EventUtils.IsEventValid=function()return false end
T:InitTradeChannel()
assert(filter==previous and not events.CHAT_REGIONAL_STATUS_CHANGED)
""")

lua.execute("""
-- Outgoing Trade needs stronger evidence than the board's joined indicator.
local record={localID=7,zoneChannelID=2,name="Handel",channelType=1}
local channels={2,"Club",false,4,"Trade (Services)",false,7,"Handel",false}
local native={7,"Handel",0,false}
function GetChannelList()return unpack(channels)end
function GetChannelName(slot)
 if slot==9 then return 9,"Handel",0,false end
 assert(slot==7);return unpack(native)
end
local regional,available=false,true
function C_ChatInfo.IsChannelRegional()return regional end
function C_ChatInfo.IsRegionalServiceAvailable()return available end
function C_ChatInfo.GetChannelInfoFromIdentifier(key)
 if key=="2" then return {localID=2,name="Club",channelType=0,zoneChannelID=0} end
 if key=="4" then return {localID=4,name="Trade (Services)",channelType=1,zoneChannelID=42} end
 if key=="9" then return {localID=9,name="Handel",channelType=1,zoneChannelID=2} end
 if key=="7" or key=="Handel" then return record end
end
local function joined()
 local post=assert(T:TradePostTarget(),"expected a verified channel")
 assert(post.instance==native[3],"regional Trade instance lost")
 assert(post.slot==7 and post.joined==channels[8],"expected current localized Trade slot and raw name")
 assert(post.header==native[2] and post.name==record.name and post.regional==regional,"incomplete post target")
 assert(T:MatchesPostTarget(post,7) and not T:MatchesPostTarget(post,2),"unstable post destination")
 return post
end
local function blocked()assert(T:TradePostTarget()==nil,"unverified outgoing channel")end
joined()
for _,case in ipairs({
 {record,"localID",2},{record,"zoneChannelID",42},{record,"zoneChannelID",0},
 {record,"name","Others"},{record,"name",secret},{record,"channelType",0},
 {channels,7,2},{channels,7,secret},{channels,8,secret},{channels,9,true},{channels,9,secret},
 {native,1,2},{native,2,"Others"},{native,2,secret},{native,4,true},{native,4,secret},
}) do
 local obj,key,value=unpack(case)
 local old=obj[key];obj[key]=value;blocked();obj[key]=old
end
channels[10],channels[11],channels[12]=9,"Handel",false
blocked()
channels[10],channels[11],channels[12]=nil,nil,nil
for _,label in ipairs({"Trade (Local) - Ironforge","Trade (Services)"}) do
 channels[8],record.name,native[2]=label,label,label
 blocked()
end
channels[8],record.name,native[2]="Trade - English 44","Trade","Trade"
blocked()
regional=true;joined()
-- Exercise the same source alone, the other two still using the base.
-- Reuse the same native record table so storing it by reference cannot pass.
for _,source in ipairs({{channels,8},{record,"name"},{native,2}}) do
 channels[8],record.name,native[2]="Trade","Trade","Trade"
 local data,key=unpack(source)
 data[key]="Trade - English 44"
 local post=joined()
 local manual=assert(T:TradePostTarget(7))
 assert(T:MatchesPostTarget(manual,7))
 data[key]="Trade - English 45"
 joined()
 assert(not T:MatchesPostTarget(post,7) and not T:MatchesPostTarget(manual,7),"shard changed")
 data[key]="Trade"
 assert(not T:MatchesPostTarget(post,7),"shard evidence disappeared")
end
local post=joined()
regional=false
assert(not T:MatchesPostTarget(post,7),"regional status changed")
regional=true
record.instanceID=0
assert(not T:MatchesPostTarget(post,7),"new record instance was ignored")
record.instanceID=nil
channels[8]="Trade - English 44"
native[2]="Trade - English 43";blocked()
native[2],native[3]="Trade - English",44;joined()
record.instanceID=43;blocked()
record.instanceID=secret;blocked()
record.instanceID=44;joined()
record.name,channels[8]="Trade - English","Trade - English";joined()
record.name,channels[8],native[2]="Trade - English 43","Trade - English 43","Trade - English 43"
blocked()
record.name,channels[8],native[2]="Trade","Trade - English 44","Trade - English"
record.instanceID=nil
native[3]=43;blocked()
native[2],native[3]="Trade",0
available=false;blocked()
available=secret;blocked()
available=true
local rechecks=0
function T:RecheckTradeInput()
 rechecks=rechecks+1
end
dispatch(nil,"PLAYER_ENTERING_WORLD")
assert(T.lastTradeStatus=="joined")
record.zoneChannelID=1
dispatch(nil,"CHANNEL_UI_UPDATE")
assert(T.lastTradeStatus=="joined" and rechecks==2,"Services concealed regular Trade slot reuse")
blocked()
dispatch(nil,"CHAT_REGIONAL_STATUS_CHANGED")
assert(rechecks==3)
record.zoneChannelID=2
GetChannelName=function()error("unavailable")end
blocked()
GetChannelList=nil
blocked()
""")
