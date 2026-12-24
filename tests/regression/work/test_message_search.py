"""Search native and saved messages through the production batched index."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
Search={}; Processing={}
Core={Libs={},db={char={},profile={messageBlacklistEnabled=true,messageBlacklist="blocked needle",scrollbackLines=500}}}
function Core:GetModule(name)
  if name=="ChatCopy" then return Search end
  if name=="TextProcessing" then return Processing end
end
Utils={}
function Utils.frameReceipt(frame,index) return frame.lines[index].receivedAt end
function Utils.framePerson(frame,index) return frame.lines[index] end
vars={Core,{},Utils}
function canaccessvalue(value) return value~="secret needle" end
date=os.date
timers={}
C_Timer={After=function(_,callback) timers[#timers+1]=callback end}
function runOne() table.remove(timers,1)() end
function drain() while #timers>0 do runOne() end end
function native(lines)
  local frame={lines=lines,reads=0}
  function frame:GetNumMessages() return #self.lines end
  function frame:GetMessageInfo(index)
    self.reads=self.reads+1
    local line=self.lines[index]
    return line[1],line[2],line[3],line[4],line.typeID,line.accessID,line.lineID
  end
  return frame
end
""")
for name in ("ChatCopy.lua", "MessageSearch.lua", "TextProcessing.lua"):
    lua.execute((root / name).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local view, count, page
local function result(lines,total,current) view,count,page=lines,total,current end
local function search(request)
  view=nil
  Search:SearchMessages(request,result)
  assert(view==nil,"search completed synchronously inside the input event")
end

local mixed={{"WTS ||cnblocked needle: item"},{"||Tblocked needle||t"},{"||Hblocked needle||h[x]||h"},
  {"|cnIQ2:|Hitem:7|h[Ore]|h|r"},{"Keep ||Tliteral||t in text"}}
local sample=native(mixed)
for _,request in ipairs({{scope="window",frame=sample},{scope="archive",archive={lines=mixed}}}) do
  search(request);drain()
  assert(count==2,"a hidden line appeared in search")
  assert(view[1].text=="Keep |Tliteral|t in text" and view[2].text=="[Ore]","search changed plain text")
end
local copied
function Core:Localize(s) return s end
function Search.GetFrameLabel() return "Guild" end
function Search:ShowText(_,text) copied=text end
Search:Show(sample)
assert(copied=="[Ore]"..string.char(10).."Keep |Tliteral|t in text",copied)
Search:Show(native({mixed[1],mixed[2],mixed[3]}))
assert(copied=="This chat tab has no messages to copy.","all-filtered chat reported a length error")
Search:Show(native({{string.rep("a",60001)}}))
assert(copied:find("60,000",1,true),"oversized line lost its warning")
assert(Search.PlainMessageText("|Kprivate|k")=="<protected>" and Search.PlainMessageText("secret needle")=="<protected>")
function issecretvalue(value) return value=="classified" end
assert(Search.PlainMessageText("classified")=="<protected>")
Search:Show(native({{"classified"}}))
assert(copied=="<protected>")
search({scope="window",frame=native({{"classified"}})});drain()
assert(count==0 and #view==0,"unreadable value was indexed for search")
issecretvalue=nil
assert(Search.PlainMessageText("a||||b "..string.char(1,2).."||x")=="a||b "..string.char(1,2).."|x")
assert(mixed[1][1]=="WTS ||cnblocked needle: item")

local lines={}
for index=1,451 do lines[index]={"needle "..index,receivedAt=index} end
lines[452]={"secret needle",receivedAt=900}
lines[453]={"needle |Kprotected|k",receivedAt=901}
lines[454]={"blocked needle",receivedAt=902}
lines[455]={"|cffffffffNEEDLE|r |Hitem:1|h[Strange Thing]|h 50%",.8,.6,.2,
  receivedAt=800,sender="Test",classFile="WARRIOR"}
local frame=native(lines)
search({scope="window",frame=frame,label="General",query="needle",pageSize=25})
runOne()
assert(view==nil and frame.reads<=200 and #timers>0,"native search did not yield with a bounded row budget")
drain()
assert(count==452 and page==1 and #view==25 and view[1].text=="NEEDLE [Strange Thing] 50%")
assert(view[1].receivedAt==800 and view[1].red==.8 and view[1].classFile=="WARRIOR")
local cache, reads=Search.messageSearch,frame.reads
search({scope="window",frame=frame,label="General",query="needle",page=19,pageSize=25})
drain()
assert(cache==Search.messageSearch and frame.reads==reads,"paging rescanned the native transcript")
assert(count==452 and page==19 and #view==2 and view[2].text=="needle 1")

search({scope="window",frame=frame,label="General",query='  "strange thing"  50%  '})
drain()
assert(count==1 and #view[1].matches==2,"phrase and literal metacharacter did not match the visible text")
local first=view[1].matches[1]
assert(view[1].text:sub(first[1],first[2])=="Strange Thing","match ranges included nonvisible markup")

local archive={lines={{"undated"},{"newer",receivedAt=900},{"older",receivedAt=120}}}
Core.db.char.whisperArchive={z={target="Zed",lines={{"same legacy line"}}},
  a={target="Ada",lines={{"same legacy line"}}}}
Core.db.char.guildRoomHistory=archive
SunderConversationLog={lines={{"journal",receivedAt=500}}}
ChatFrame2=native({{"combat",receivedAt=800}})
search({scope="all",query="",pageSize=2})
drain()
assert(count==7 and view[1].text=="newer" and view[2].text=="combat","all-saved recency did not cross sources")
search({scope="all",query="",pageSize=2,page=9})
drain()
assert(page==4 and #view==1 and view[1].text=="undated","page did not clamp to the available matches")
search({scope="all",query="same legacy"})
drain()
assert(count==2 and view[1].label=="Whisper: Ada" and view[2].label=="Whisper: Zed",
  "equal undated messages in distinct conversations were lost or unstable")
assert(#archive.lines==3 and archive.lines[2][1]=="newer","search mutated the archive")

local mirror={lines={{"same whisper",receivedAt=100},{"same whisper",receivedAt=100},
  {"same whisper",receivedAt=100},{"same whisper"},{"aged out of the window",receivedAt=99}}}
local whisperWindow=native({{"same whisper",receivedAt=100},{"same whisper",receivedAt=100},{"same whisper"}})
search({scope="window",frame=whisperWindow,archive=mirror,label="Whisper: Ada",query="same whisper"})
drain()
assert(count==5,"mirror dedupe lost genuine repeats or merged undated lines")
search({scope="window",frame=whisperWindow,archive=mirror,label="Whisper: Ada",query="aged out"})
drain()
assert(count==1 and view[1].label=="Whisper: Ada","window scope could not find saved messages beyond live scrollback")

Core.db.char.whisperArchive={
  ["WHISPER:ada-forever"]={target="Ada",lines={{"peer mirror",receivedAt=100}}},
  ["WHISPER:zed-forever"]={target="Zed",lines={{"peer mirror",receivedAt=100}}},
}
SunderConversationLog.lines={
  {"peer mirror",receivedAt=100,peer="WHISPER:ada-forever"},
  {"[Guild] An incoming guild line",receivedAt=105},
}
search({scope="all",query="peer mirror"})
drain()
assert(count==2 and view[2].label=="Whisper: Zed","dated mirror lost a different peer or kept the copied peer")
search({scope="all",query="incoming guild line"})
drain()
assert(count==1 and view[1].label=="Guild","journal result lost its native channel heading")

local stale=false
GetRealmName=function() return "Home Realm" end
SunderConversationLog.lines={
  {"[Party] Test Person: mirror [ok]",receivedAt=500},
  {"[Whisper] Test Person: mirror [ok]",receivedAt=500,peer="WHISPER:test person-"},
  {"[Whisper to Test Person] mirror [ok]",receivedAt=500,peer="WHISPER:test person-homerealm"},
}
local nativeParty={"[Party] |Hplayer:Test Person|h[Test Person]|h: mirror [ok]",receivedAt=500}
Core.db.char.partyRoomArchive={{key="first",lines={nativeParty,nativeParty,
  {"[Party] [Someone Else]: mirror [ok]",receivedAt=500},
  {"[Party] [Test Person]: mirror [ok]",receivedAt=501}}}}
Core.db.char.whisperArchive={
  ["WHISPER:test person"]={lines={{"[Test Person] whispers: mirror [ok]",receivedAt=500},
    {"To [Test Person]: mirror [ok]",receivedAt=500}}},
  ["WHISPER:test person-otherrealm"]={lines={{"[Test Person] whispers: mirror [ok]",receivedAt=500}}},
}
search({scope="all",query="mirror [ok]"})
drain()
assert(count==7,"journal/room formatting preserved duplicates or merged distinct messages")
search({scope="all",query="whispers:"})
drain()
assert(count==2,"archive-only wording should still find both matching whispers")

Search:SearchMessages({scope="all",query="combat"},function() stale=true end)
Search:SearchMessages({scope="archive",archive=archive,label="Guild",query="older"},result)
drain()
assert(not stale and count==1 and view[1].text=="older","scope change published stale results")
Search:SearchMessages({scope="archive",archive=archive,label="Guild",query="older"},function() stale=true end)
Search:CancelSearch();drain()
assert(not stale and not Search.messageSearch,"closing kept a pending result or search index")

local recycled=native({{"original person"}})
recycled.isTemporary=true;recycled.inUse=true
recycled.chatType="WHISPER";recycled.chatTarget="Original"
search({scope="window",frame=recycled,label="Original",query=""})
recycled.chatTarget="Replacement"
recycled.lines={{"a different conversation"}}
drain()
assert(count==0 and #view==0,"a recycled native whisper slot leaked into the prior conversation")

local entry={lines={{"zero"},{"one"},{"same"},{"same"},{"blocked needle"},{"four"},{"five"},{"six"}}}
search({scope="archive",archive=entry,query="same"})
drain()
local context=Search:MessageContext(view[1])
assert(#context==5 and context[1].text=="one" and context[2].text=="same"
  and context[3].selected and #context[3].matches==1 and #context[2].matches==0
  and context[4].text=="four" and context[5].text=="five","lost duplicate or wrong highlighted occurrence")
table.remove(entry.lines,1)
assert(not Search:MessageContext(view[2]),"shifted duplicate substituted another match")
entry.lines={}
assert(not Search:MessageContext(view[1]),"cleared history still produced context")

local peer="WHISPER:ada-forever"
SunderConversationLog.lines={{"before",peer=peer},{"[Guild] unrelated"},{"[Whisper] exact",peer=peer},
  {"[Whisper] different",peer="WHISPER:zed-forever"},{"after",peer=peer}}
search({scope="all",query="exact"})
drain()
context=Search:MessageContext(view[1])
assert(#context==3 and context[1].text=="before" and context[2].selected and context[3].text=="after")

recycled.lines={{"same"},{"same"},{"next"}}
search({scope="window",frame=recycled,query="same"})
drain()
context=Search:MessageContext(view[1])
assert(#context==3 and context[2].selected)
table.remove(recycled.lines,1)
assert(not Search:MessageContext(view[2]),"shifted native duplicate was trusted")
recycled.chatTarget="Third"
assert(not Search:MessageContext(view[1]),"stale slot exposed replacement context")

local mixed=native({{"before",typeID=1,accessID=5},{"other peer",typeID=1,accessID=4},
  {"target",typeID=1,accessID=5},{"other chat",typeID=2,accessID=5}})
search({scope="window",frame=mixed,query="target"})
drain()
context=Search:MessageContext(view[1])
assert(#context==2 and context[1].text=="before" and context[2].selected)
ChatTypeInfo={WHISPER={id=1}}
mixed.lines[1].accessID=nil
mixed.lines[3].accessID=nil
search({scope="window",frame=mixed,query="target"})
drain()
assert(#Search:MessageContext(view[1])==1,"unkeyed whispers were mixed in General")

SunderConversationLog.lines={{"[Say] peerless first"},{"[Party] group note"},{"[Say] peerless second"}}
search({scope="all",query="peerless second"})
drain()
context=Search:MessageContext(view[1])
assert(#context==2 and context[1].text=="[Say] peerless first")
SunderConversationLog.lines={{"[Whisper] peerless first"},{"[Whisper] peerless second"}}
search({scope="all",query="peerless second"})
drain()
assert(#Search:MessageContext(view[1])==1,"unkeyed private journal entries crossed contacts")
SunderConversationLog.lines={{"[Party] old party"},{"[Party] replacement party"}}
search({scope="all",query="replacement party"})
drain()
assert(#Search:MessageContext(view[1])==1,"journal heading alone joined different group sessions")

local failures={}
local function check(ok,name) if not ok then failures[#failures+1]=name end end
for id,heading in ipairs({"Afk","Dnd"}) do
  local kind=heading:upper()
  ChatTypeInfo[kind]={id=id+10}
  local prefix="["..heading.."] "
  local general=native({{prefix.."Ada: earlier",typeID=id+10},{prefix.."Zed: reply",typeID=id+10}})
  local journal={{prefix.."Ada: earlier"},{prefix.."Zed: reply"}}
  SunderConversationLog.lines=journal
  local function replies(expected)
    for _,request in ipairs({{scope="window",frame=general},{scope="all"}}) do
      request.query="Zed: reply"
      search(request);drain()
      local rows=Search:MessageContext(view[1])
      check(#rows==expected and rows[1].selected and (expected==1 or rows[2].text==prefix.."Zed: later"),
        request.scope.." "..kind.." expected "..expected)
    end
  end
  replies(1)
  general.lines[1].accessID=4
  general.lines[2].accessID=5
  general.lines[3]={prefix.."Zed: later",typeID=id+10,accessID=5}
  journal[1].peer=peer
  journal[2].peer="WHISPER:zed-forever"
  journal[3]={prefix.."Zed: later",peer=journal[2].peer}
  replies(2)
end
local originalModule=Core.GetModule
local room={currentGuild="party:1",frame=native({{"old",typeID=21},{"current",typeID=21}})}
function Core:GetModule(name,...)
  if name=="PartyChat" then return room end
  return originalModule(self,name,...)
end
for _,bucket in ipairs({"Communities channel","Guild","Officer","Channel","Bn conversation"}) do
  SunderConversationLog.lines={{"["..bucket.."] earlier"},{"["..bucket.."] different owner"}}
  search({scope="all",query="different owner"});drain()
  check(#Search:MessageContext(view[1])==1,"journal "..bucket)
end
for id,kind in ipairs({"PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT",
  "INSTANCE_CHAT_LEADER","BATTLEGROUND","BATTLEGROUND_LEADER","GUILD","OFFICER","COMMUNITIES_CHANNEL"}) do
  ChatTypeInfo[kind]={id=id+20}
  local general=native({{"earlier",typeID=id+20},{"later",typeID=id+20}})
  search({scope="window",frame=general,query="later"});drain()
  check(#Search:MessageContext(view[1])==1,"native "..kind)
end
search({scope="window",frame=room.frame,query="current"});drain()
check(#Search:MessageContext(view[1])==2,"active dedicated party")
room.currentGuild="party:2"
check(not Search:MessageContext(view[1]),"retired party session")
Core.GetModule=originalModule
for _,store in ipairs({"partyRoomArchive","partyRoomHistory","guildRoomHistory"}) do
  local record={key="abc",lines={{"before"},{"lost hit"},{"after"}}}
  Core.db.char[store]=store=="partyRoomArchive" and {record} or record
  search({scope="all",query="lost hit"});drain()
  check(#Search:MessageContext(view[1])==3,"active "..store)
  if store=="partyRoomArchive" then
    table.insert(Core.db.char[store],1,{key="another",lines={}})
    check(#Search:MessageContext(view[1])==3,"recent party shifted archive")
  end
  Core.db.char[store]=nil
  check(not Search:MessageContext(view[1]),"cleared "..store)
end
local party={key="abc",lines={}}
Core.db.char.partyRoomArchive={party}
SunderConversationLog.lines={}
for i,body in ipairs({"before","lost hit","after"}) do
  SunderConversationLog.lines[i]={"[Party] Ada: "..body,receivedAt=i}
  party.lines[i]={"[Party] [Ada]: "..body,receivedAt=i}
end
search({scope="all",query="lost hit"});drain()
context=Search:MessageContext(view[1])
check(count==1 and #context==3 and context[2].selected and context[2].text==view[1].text,"unique mirror")
Core.db.char.partyRoomArchive=nil
check(#Search:MessageContext(view[1])==1,"retired room mirror")
Core.db.char.partyRoomArchive={party}
table.insert(Core.db.char.partyRoomArchive,1,{key="second",lines={{"[Party] [Ada]: lost hit",receivedAt=2}}})
search({scope="all",query="lost hit"});drain()
check(count==2 and #Search:MessageContext(view[1])==1,"ambiguous room mirror")
Core.db.char.partyRoomArchive={party}
table.insert(SunderConversationLog.lines,{"[Party] Ada: lost hit",receivedAt=2})
search({scope="all",query="lost hit"});drain()
check(count==2 and #Search:MessageContext(view[1])==1 and #Search:MessageContext(view[2])==1,"ambiguous journal")
assert(#failures==0,table.concat(failures,", "))

local key="WHISPER:ada-forever"
local archived={lines={{"before"},{"archived occurrence"},{"after"}}}
Core.db.char.whisperArchive[key]=archived
search({scope="archive",archive=archived,archiveKey=key,query="occurrence"})
drain()
Core.db.char.whisperArchive[key]={lines=archived.lines}
assert(#Search:MessageContext(view[1])==3,"refreshing metadata expired the same transcript")
Core.db.char.whisperArchive[key]=nil
assert(not Search:MessageContext(view[1]),"deleted archive still provided context")
Core.db.char.whisperArchive[key]=archived
search({scope="window",frame=mixed,archive=archived,archiveKey=key,query="occurrence"});drain()
assert(#Search:MessageContext(view[1])==3,"window archive unavailable")
Core.db.char.whisperArchive[key]={lines={{"archived occurrence"}}}
assert(not Search:MessageContext(view[1]),"replacement archive supplied context")

local sparse=native({})
for i=1,501 do sparse.lines[i]={"blocked needle"} end
sparse.lines[251]={"only hit"}
search({scope="window",frame=sparse,query="only hit"})
drain()
sparse.reads=0
assert(#Search:MessageContext(view[1])==1 and sparse.reads<=200,"context exceeded the search budget")
Search:CancelSearch()
assert(not Search:MessageContext(view[1]),"canceled search served stale context")
""")
print("Message search passed scoped matching, markup safety, chronological cross-source pages, bounded scan, and stale-work cancellation.")
