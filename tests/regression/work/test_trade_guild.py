"""Guild seller evidence across live Trade rows, guild changes and roster yields."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
T,G={},{}
local text={}
Core={Components={}, RegisterFeature=function() end}
function Core:GetModule(name)
  return ({TradeChat=T, GuildChat=G, TextProcessing=text})[name]
end
function RegionalUniqueNamesEnabled() return true end
function canaccessvalue(v) return v~="restricted" end
function issecretvalue(v) return v=="secret" end
now=0
function GetTime() return now end
function InCombatLockdown() return combat end
function T:IsRoomEnabled() return not self.disabled end
function T:IsTradeOpen() return true end
function T:Open(passive) assert(passive==false);self.opened=true;return true end
function T:ShowGuildTradeFilter() assert(self.opened);self.filtered=true end
function T:TradeBoardChanged() self.changed=true end
function G:MemberActivityChanged() self.changed=true end
guild="Current@Home"
G.currentGuild=guild
function G:GuildKey() return guild end
function IsInGuild() return guild~=nil end
pending={}
C_Timer={After=function(_,cb) table.insert(pending,cb) end}
function drain() for i=1,50 do if not pending[1] then return end;table.remove(pending,1)() end;error("idle timer") end
reads=0
function GetNumGuildMembers() return #roster end
function GetGuildRosterInfo(i)
  reads=reads+1
  local row=roster[i]
  return row[1],"Rank",0,10,"Class","Zone","","",true,0,nil,nil,nil,nil,nil,nil,row[2]
end
""")
for module in ("Whitelist", "Modules/TextProcessing", "Modules/TradeBoard", "Modules/TradeGuild"):
    path = root / (module + ".lua")
    assert path.is_file(), f"missing {module}"
    lua.execute(path.read_text(encoding="utf-8"), "Sunder", lua.eval("{Core}"))

lua.execute("""
local b=Core.Components.NewTradeBoard()
T.tradeBoard=b
local rin=b:Observe("Rin Sun-Forever","A","WTS ore",now)
b:Observe("Rin Sun","A","WTS herbs",now)
local foreign=b:Observe("Rin Sun-Other","A","WTS ore",now)
local short=b:Observe("Rin","A","WTS ore",now)
local changed=b:Observe("Vale","B","WTS ore",now)
assert(rin and foreign and short and changed)
roster={{"RIN Sun","A"},{"Vale","C"}}
assert(T:GuildOfferCount()==0 and not T:OpenGuildOffers())
T:RefreshGuildSellers("GUILD_ROSTER_UPDATE")
T:GuildOfferCount()
drain()
assert(T:IsGuildSeller(rin) and not T:IsGuildSeller(short) and not T:IsGuildSeller(foreign))
assert(not T:IsGuildSeller(changed) and T:GuildOfferCount()==1)
assert(T.changed and G.changed and reads==2)
for i=1,50 do assert(T:IsGuildSeller(rin)) end
assert(reads==2)
G.room={tabMinimized=true}
assert(not T:IsGuildSeller(rin)) -- wait for a complete room scan
G.completeRoster={{name="Rin Sun",guid="A",guildKey=guild}}
T:RefreshGuildSellers()
assert(T:GuildOfferCount()==1) -- small complete snapshots are immediate
T:RefreshGuildSellers() -- no demand between roster refresh and closing Guild
G.completeRoster=nil
assert(not T:IsGuildSeller(rin))
G.room=nil
T:GuildOfferCount()
drain()
local closedCount=T:GuildOfferCount()
T:RefreshGuildSellers("GUILD_ROSTER_UPDATE")
T:GuildOfferCount()
drain()
combat=true
assert(not T:OpenGuildOffers() and not T.opened)
combat=false
assert(T:OpenGuildOffers() and T.filtered)
local open,wasOpen=T.Open,T.IsTradeOpen
G.room={inMain=true,hub={IsVisible=function()return true end}}
G.completeRoster={{name="Rin Sun",guid="A",guildKey=guild}}
function T:IsTradeOpen() return self.room and self.room.open end
function T:Open(passive)
  self.usedMain,self.openInMain=self.openInMain,nil
  return open(self,passive)
end
assert(T:OpenGuildOffers() and T.usedMain,"new Trade did not follow docked Guild")
T.room={open=false}
assert(T:OpenGuildOffers() and T.usedMain,"closed Trade did not follow docked Guild")
T.room.open=true
assert(T:OpenGuildOffers() and not T.usedMain,"floating Trade forced into main")
T.room.open=false
G.room.inMain=nil
assert(T:OpenGuildOffers() and not T.usedMain,"floating Guild forced Trade into main")
T.Open,T.IsTradeOpen,T.room=open,wasOpen,nil
G.room,G.completeRoster=nil,nil
assert(closedCount==1,"closing Guild lost validated seller evidence")
T:RefreshGuildSellers("PLAYER_ENTERING_WORLD")
T:GuildOfferCount()
drain()
assert(T:IsGuildSeller(rin),"same-guild zone change discarded roster evidence")
b:SetHidden(rin.key,true)
assert(not T:IsGuildSeller(rin) and T:GuildOfferCount()==0)
b:SetHidden(rin.key,false)
guild=nil
assert(not T:IsGuildSeller(rin))
guild="Next@Home"
G.currentGuild=guild
T:RefreshGuildSellers("PLAYER_GUILD_UPDATE")
drain()
assert(T:GuildOfferCount()==0)
local function refresh()
  T:RefreshGuildSellers("GUILD_ROSTER_UPDATE")
  T:GuildOfferCount()
  drain()
end
for _,invalid in ipairs({{"secret","A"},{"Rin Sun","restricted"},{"Rin Sun-Forever","A"},{}}) do
  roster={{"Rin Sun","A"},invalid}
  refresh()
  assert(not T:IsGuildSeller(rin))
end
local function letters(i) return string.char(65+math.floor(i/26),65+i%26) end
roster={{"Rin Sun","A"}}
for i=2,201 do roster[i]={"Person "..letters(i),"G"..i} end
G.completeRoster={}
for i,r in ipairs(roster) do G.completeRoster[i]={name=r[1],guid=r[2],guildKey=guild} end
T:RefreshGuildSellers()
T:GuildOfferCount()
table.remove(pending,1)()
G.completeRoster=nil
drain()
T:GuildOfferCount();drain()
assert(T:IsGuildSeller(rin),"closing mid-index left Trade waiting for the next roster update")
reads=0
T:RefreshGuildSellers("GUILD_ROSTER_UPDATE")
T:GuildOfferCount()
while reads==0 and pending[1] do table.remove(pending,1)() end
assert(reads==100 and not T:IsGuildSeller(rin))
guild=nil
T:RefreshGuildSellers("PLAYER_GUILD_UPDATE")
drain()
assert(reads==100 and T:GuildOfferCount()==0)
guild=G.currentGuild
G.completeRoster={{name="Rin Sun",guid="A",guildKey=guild}}
T:RefreshGuildSellers()
T:GuildOfferCount()
drain()
assert(T:IsGuildSeller(rin) and reads==100)
T.disabled=true
assert(T:GuildOfferCount()==0 and not T:OpenGuildOffers())
T.disabled=nil
now=60
assert(b:Observe("Rin Sun","A","Thanks for the reply",now)==rin)
assert(b:Observe("Rin Sun","A","Price check: |Hitem:12|h[Ore]|h 5g?",now)==rin)
assert(T:GuildOfferCount()==1,"reply displaced the remaining offers")
now=900
assert(T:IsGuildSeller(rin),"chatter lost its guild crest")
assert(T:GuildOfferCount()==0 and not T:OpenGuildOffers(),"chatter counted as a guild offer")
now=960
assert(T:GuildOfferCount()==0 and not T:IsGuildSeller(rin))
""")
