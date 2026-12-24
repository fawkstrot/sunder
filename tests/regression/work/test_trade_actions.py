"""Trade actions bind a live row and exact seller, including delayed menu selections."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
Core={Components={},db={char={},profile={tradeChat={enabled=true}}},RegisterFeature=function()end}
local function visible(self)return not self.hidden end
T={room={},tradeView={IsVisible=visible}}
function T:IsTradeOpen()return Core.db.profile.tradeChat.enabled end
function T:GetBoard()return self.tradeBoard end
function T:AfterTradeHide(s,p)assert(s==row.seller and p==row.post);updates=updates+1 end
local fonts,copy,guild={},{},{}
W={records={}}
local modules={TradeChat=T,Fonts=fonts,ChatCopy=copy,GuildChat=guild,Whispers=W,TextProcessing={}}
function Core:GetModule(name)return modules[name]end
function fonts:CreateContextMenu(owner,build)
 assert(owner==row)
 menu={}
 build(owner,{CreateTitle=function(_,text)menu.title=text end,
 CreateButton=function(_,name,run)menu[name]=run end})
end
function copy:ShowText(_,text)copied=text end
function guild:MemberActivityChanged()changes=changes+1 end
function W:OpenSavedFavorite(contact)opened=contact end
function W:Key(frame)return frame.chatTarget:lower()end
function RegionalUniqueNamesEnabled()return true end
function GetTime()return now end
function InCombatLockdown()return combat end
function GetUnitName()return "Other Player" end
function UnitGUID()return "Player-1" end
C_PartyInfo={CanInvite=function()return allowed end,IsPartyFull=function()return full end,
 InviteUnit=function(name)invited=name end}
row={IsVisible=visible}
now,updates,changes,allowed,full=1,0,0,true,false
""")
for module in ("Whitelist", "Modules/TextProcessing", "Modules/TradeBoard", "Modules/TradeTools", "Modules/TradeActions"):
    path = root / (module + ".lua")
    assert path.is_file(), f"missing {module}"
    lua.execute(path.read_text(encoding="utf-8"), "Sunder", lua.eval("{Core}"))

lua.execute("""
local b=Core.Components.NewTradeBoard()
T.tradeBoard=b
local name="Seller Person-Elsewhere"
local s,p=b:Observe(name,"Player-2","WTS ore",now)
local _,other=b:Observe(name,"Player-2","WTB herbs",now)
row.seller,row.post=s,p
local function show()
 menu=nil
 T:TradePlayerMenu(row,s,p)
 return menu
end
local m=show()
assert(m.title==name and not m.Ignore and not invited and not opened and not copied)
m.Whisper()
assert(opened.key==name:lower() and opened.target==name and not opened.text)
m.Invite()
assert(invited==name)
m["Copy player name"]()
assert(copied==name)
invited,opened,copied=nil,nil,nil
local function inert()
 m.Invite();m.Whisper();m["Copy player name"]();m["Hide from Trade"]()
 assert(not invited and not opened and not copied and updates==0)
end
combat=true;m.Invite();m.Whisper();combat=false
allowed=false;m.Invite();assert(not show().Invite);allowed=true
full=true;m.Invite();assert(not show().Invite);full=false
local frame={inUse=true,chatTarget="Unrelated",draft="keep"}
W.records[frame]={key=name:lower()}
m.Whisper()
assert(not invited and not opened and frame.draft=="keep")
W.records={}
row.post=other;inert();row.post=p
row.hidden=true;inert();row.hidden=false
T.tradeView.scope="buy";inert();T.tradeView.scope=nil
T.room.minimized=true;inert();T.room.minimized=false
T.shortTradeAge=true;inert();T.shortTradeAge=nil
T.tradeView.match=other;inert();T.tradeView.match=nil
function UnitInParty()return true end
assert(not show().Invite);UnitInParty=nil
function GetDisplayedInviteType()return "SUGGEST_INVITE" end
assert(not show().Invite)
function GetDisplayedInviteType()error("Unavailable during a group transition") end
local restricted=show()
assert(not restricted.Invite and restricted.Whisper and restricted["Copy player name"] and restricted["Hide from Trade"])
GetDisplayedInviteType=nil
local profile=Core.db.profile;Core.db.profile={tradeChat=profile.tradeChat};inert();Core.db.profile=profile
s.guid="Player-3";inert();s.guid="Player-2"
s.guid="Player-1";assert(not show().Invite);s.guid="Player-2"
p.pendingWatches,other.pendingWatches={},{}
show()["Hide from Trade"]()
assert(s.hidden and not p.pendingWatches and not other.pendingWatches and changes==1 and updates==1)
m["Hide from Trade"]()
assert(s.hidden and changes==1)
show().Restore()
assert(not s.hidden and updates==2 and changes==2)
m=show()
b:Observe(name,"Player-4","WTS ore",now)
m.Invite();assert(not invited)
s,p=b:Observe(name,"Player-4","WTS ore",now)
row.seller,row.post=s,p
m=show()
now=now+900
m.Invite();m.Whisper()
assert(not invited and not opened and not T:HideTradeSeller(s,p))
""")

# Exercise the actual deferred whisper handoff against a recycled native frame.
lua.execute('Core.defaults={profile={whispers={}}}')
lua.execute((root / "Modules/WhisperUnified.lua").read_text(encoding="utf-8"), "Sunder", lua.eval("{Core}"))
lua.execute("""
local s,p=T.tradeBoard:Observe("Seller Person","Player-3","WTB herbs",now)
local frame={inUse=true,draft="keep"}
function FCF_OpenTemporaryWindow(kind,target,text,focus)
 assert(kind=="WHISPER" and target==s.name and text==nil and focus==false)
 frame.chatTarget=target
 return frame
end
local pending,moved
C_Timer={After=function(delay,run)pending=run end}
function W:MoveToWorkspace(target,host)assert(host=="messages");moved=target end
assert(T:WhisperTradeSeller(s,p))
frame.chatTarget="Other Person"
pending()
assert(not moved and frame.draft=="keep")
assert(T:WhisperTradeSeller(s,p))
pending()
assert(moved==frame and frame.draft=="keep")
""")
