"""Search native and saved messages through the production batched index."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder" / "Modules"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
Search={}; Processing={}
Core={Libs={},db={char={}}}
function Core:GetModule(name)
  if name=="ChatCopy" then return Search end
  if name=="TextProcessing" then return Processing end
end
function Processing:IsMessageBlacklisted(text) return text=="blocked needle" end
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
    return line[1],line[2],line[3],line[4]
  end
  return frame
end
""")
for name in ("ChatCopy.lua", "MessageSearch.lua"):
    lua.execute((root / name).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local view, count, page
local function result(lines,total,current) view,count,page=lines,total,current end
local function search(request)
  view=nil
  Search:SearchMessages(request,result)
  assert(view==nil,"search completed synchronously inside the input event")
end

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
""")
print("Message search passed scoped matching, markup safety, chronological cross-source pages, bounded scan, and stale-work cancellation.")
