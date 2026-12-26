"""Native chat observers may focus an editor, but only for a still-current command."""
import os
from pathlib import Path

from lupa.lua51 import LuaRuntime


def check_channel_commands():
    src = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("""
UI, WM, W, G, P = {}, {}, {}, {}, {}
Core = {Components={WindowManager=WM}, db={char={}},defaults={profile={}}}
local mods={UIManager=UI,Whispers=W,GuildChat=G,PartyChat=P}
function Core:GetModule(id) return mods[id] end
function Core:RegisterFeature() end
function RegionalUniqueNamesEnabled() return true end
function InCombatLockdown() return combat end
function IsInGuild() return joined end
function GetTime() return 30 end
function GetCurrentKeyBoardFocus() return focus end
function GetChannelName(id) return channelID, channelName end
function canaccessvalue(v) return v~=blocked end
function issecretvalue(v) return v==secret end
blocked,secret={},{}
local function noSend() error("routing must not send messages") end
C_ChatInfo={SendChatMessage=noSend,InChatMessagingLockdown=function() return restricted end}
C_BattleNet={SendWhisper=noSend}
SendChatMessage=noSend
ChatFrameUtil={}
function ChatFrameUtil.GetActiveWindow() return active end
function ChatFrameUtil.GetChatFocusOverride() return override end
function ChatFrameUtil.ActivateChat(b)
  assert(not focus or focus==b,"stole focus")
  assert(not b.disableActivate,"disabled editor")
  focus,active,b.shown=b,b,true
  opens=opens+1
end
function ChatFrameUtil.DeactivateChat(b)
  assert(active==b)
  focus,active,b.text=nil,nil,""
end
C_Timer={After=function(delay,fn) assert(delay==0) queue[#queue+1]=fn end}
hash_ChatTypeInfoList={
  ["/G"]="GUILD", ["/GUILD"]="GUILD", ["/P"]="PARTY", ["/RAID"]="RAID",
  ["/W"]="SMART_WHISPER", ["/TELL"]="WHISPER", ["/SAY"]="SAY", ["/Y"]="YELL"
}
""")
    ns = lua.table_from([lua.globals().Core, lua.table(), lua.table()])
    for name in ("utils", "Whitelist", "Modules/UIManager", "Modules/Whispers",
                 "Modules/WhisperUnified", "Modules/WhisperReply", "Modules/ChatInputRouting"):
        lua.execute((src / (name + ".lua")).read_text(encoding="utf-8-sig"), "Sunder", ns)
    lua.execute("""
local function tick()
  local tasks=queue
  queue={}
  for _,run in ipairs(tasks) do run() end
end
local function drain()
  for i=1,5 do if #queue==0 then return end tick() end
  assert(#queue==0,"unbounded work")
end
local function frame(name,kind,target)
  local f={inUse=true,chatType=kind,chatTarget=target}
  local b={sunderChatFrame=f,text="",kind=kind,target=target,shown=true,cursor=0}
  f.editBox=b
  function f:GetName() return name end
  function b:IsVisible() return self.shown end
  function b:IsShown() return self.shown end
  function b:IsProtected() return false end
  function b:Hide() self.shown=false end
  function b:HasFocus() return focus==self end
  function b:GetText() return self.text end
  function b:SetText(v) self.text=v end
  function b:GetCursorPosition() return self.cursor end
  function b:SetCursorPosition(v) self.cursor=v end
  function b:GetChatType() return self.kind end
  function b:SetChatType(v) self.kind=v end
  function b:GetTellTarget() return self.target end
  function b:SetTellTarget(v) self.target=v end
  function b:GetStickyType() return self.sticky or "SAY" end
  function b:SetStickyType(v) self.sticky=v end
  function b:GetChannelTarget() return self.channel end
  function b:SetChannelTarget(v) self.channel=v end
  function b:UpdateHeader() end
  function b:RefreshInputPrompt() end
  UI.state.windows[name]={active=true,chatFrame=f,editBox=b}
  return f
end
function UI:RefreshChatFrameLayout() end
function WM:CancelRoomSelection() end
function WM:DeferNativeDraft(editor,run) self.deferred=run end
function WM:GetChatRoom(f) return f.room end
local function room(r,name,kind)
  r.frame=frame(name,kind)
  r.frame.room=r
  r.channel,r.groupInitialized,r.grouped=kind,true,true
  r.room={hub={IsShown=function() return true end}}
  function r:IsRoomConversationVisible() return true end
  function r:CanSend() return true end
  function r:ApplyInputChannel(box,activate)
    local policy=UI:InputChannelPolicy(box,self.channel,nil,activate)
    if policy~="default" then return policy end
    box:SetChatType(self.channel)
    box:SetStickyType(self.channel)
  end
end
-- The actual Whispers route, conversation guard and identity are loaded.
-- Simulate only placement and the presentation of the selected window.
function W:SelectConversation(f)
  contacts=contacts+1
  self.selected=f
end
function W:IsConversationDisplayed(f) return self.selected==f end
local peer="Mira Dawn"
local src,dst,person
local function setup()
  UI:OnInitialize()
  queue,opens,contacts={},0,0
  combat,restricted,override,joined=false,false,nil,true
  Core.db.profile={guildChat={enabled=true},partyChat={enabled=true},whispers={enabled=true}}
  ChatFrame1=frame("ChatFrame1","SAY")
  room(G,"ChatFrame4","GUILD")
  room(P,"ChatFrame5","RAID")
  person=frame("ChatFrame11","WHISPER",peer)
  W.ready,W.records,W.selected=true,{},nil
  local record=W:Record(person)
  record.placement,record.openScheduled='hub',true
  src,dst=ChatFrame1.editBox,G.frame.editBox
  active,focus,UI.inputFrame,channelID,channelName=src,src,ChatFrame1,2,"Trade"
end
local function command(kind,alias,body,target,send)
  src.kind,src.target,src.text=kind,target,body or ""
  UI:ObserveChatCommand(src,src.text,alias,send or 0)
end
local function quiet()
  drain()
  assert(opens==0 and contacts==0,"unexpected handoff")
end
local failures={}
local function test(name,fn)
  setup()
  local ok,err=pcall(fn)
  if not ok then failures[#failures+1]=name..": "..tostring(err) end
end
for name,change in pairs({
  combat=function() combat=true end, lockdown=function() restricted=true end,
  profile=function() Core.db.profile={guildChat={enabled=true}} end,
  field=function() focus={} end, override=function() override={} end,
  hidden=function() src.shown=false end, channel=function() src.kind="SAY" end,
  closed=function() UI:GetChatWindow(ChatFrame1).active=false end,
  recycled=function() frame("ChatFrame1","SAY") end,
  selection=function() UI.inputFrame=P.frame end,
  disabled=function() Core.db.profile.guildChat.enabled=false end,
  unguilded=function() joined=false end,
  unreadable=function() src.text=blocked end,
  secret=function() dst.text=secret end,
}) do
  test(name,function()
    command("GUILD","/G")
    change()
    quiet()
  end)
end
test("alias and cursor",function()
  command("GUILD","/G","draft")
  src.cursor=2
  drain()
  assert(focus==dst and dst.text=="draft" and dst.cursor==2 and src.text=="")
end)
test("occupied destination",function()
  dst.text="parked"
  command("GUILD","/GUILD","new")
  quiet()
  assert(src.text=="new" and dst.text=="parked" and focus==src)
end)
test("different audience",function()
  dst.text,dst.kind,dst.target="private","WHISPER",peer
  command("GUILD","/G")
  quiet()
  assert(dst.text=="private" and dst.kind=="WHISPER" and dst.target==peer)
end)
test("compatible draft",function()
  dst.text="resume"
  command("GUILD","/G")
  drain()
  assert(focus==dst and dst.text=="resume")
end)
test("submitted",function()
  command("GUILD","/G","already sent",nil,1)
  ChatFrameUtil.DeactivateChat(src)
  quiet()
end)
test("submitted bare",function()
  command("GUILD","/G","",nil,1)
  ChatFrameUtil.DeactivateChat(src)
  drain()
  assert(focus==dst and opens==1)
end)
test("different audience on same tick",function()
  command("GUILD","/G")
  command("RAID","/RAID","new")
  drain()
  assert(focus==P.frame.editBox and focus.text=="new" and opens==1)
end)
test("subgroup",function()
  command("PARTY","/P","subgroup")
  drain()
  assert(focus==P.frame.editBox and focus.kind=="PARTY" and focus.text=="subgroup")
end)
test("solo and unknown",function()
  P.grouped=false
  command("RAID","/RAID")
  quiet()
  command("GUILD","/RAID")
  quiet()
  command("GUILD","/OTHER")
  quiet()
end)
test("numbered channel",function()
  active,focus,src=dst,dst,dst
  src.channel=2
  command("CHANNEL","/2","offer")
  drain()
  local box=ChatFrame1.editBox
  assert(focus==box and box.text=="offer" and box.kind=="CHANNEL" and box.channel==2)
end)
test("renumbered",function()
  active,focus,src=dst,dst,dst
  src.channel=2
  command("CHANNEL","/2","offer")
  channelName="General"
  quiet()
  assert(src.text=="offer")
end)
test("unavailable channel",function()
  active,focus,src=dst,dst,dst
  src.channel=2
  command("CHANNEL","/2","draft")
  channelID=0
  quiet()
  assert(src.text=="draft")
end)
test("unreadable",function()
  for _,token in ipairs({secret,blocked}) do
    command("WHISPER","/W","",token)
    command("GUILD",token)
    command(token,"/G")
    command("GUILD","/G",token)
    quiet()
  end
end)
test("partial",function()
  command("WHISPER","/W","/w Mira ",peer)
  UI:ObserveTellTarget(src,peer)
  quiet()
end)
test("autocomplete",function()
  src.text="/w Mir"
  UI:ObserveTellTarget(src,peer)
  src.kind,src.target,src.text="WHISPER",peer,""
  drain()
  assert(focus==person.editBox and focus.target==peer and opens==1)
end)
test("fresh body",function()
  command("WHISPER","/TELL","unsent",peer)
  drain()
  assert(focus==person.editBox and focus.target==peer and focus.text=="unsent" and src.text=="")
end)
test("stale partial with previous target",function()
  src.text="/w Mir"
  UI:ObserveTellTarget(src,peer)
  src.kind,src.target,src.text="WHISPER","Mira Pine",""
  quiet()
end)
test("Battle.net display only",function()
  command("BN_WHISPER","/W","","Mira")
  quiet()
end)
test("matching parked draft",function()
  person.editBox.text="resume"
  command("WHISPER","/W","",peer.."-Forever")
  drain()
  assert(focus==person.editBox and focus.text=="resume")
end)
test("region alias",function()
  command("WHISPER","/W","unsent",peer.."-Forever")
  drain()
  assert(focus==person.editBox and focus.text=="unsent" and src.text=="")
end)
test("foreign realm",function()
  local other=frame("ChatFrame12","WHISPER",peer.."-Other")
  W:Record(other).placement="hub"
  command("WHISPER","/W","",other.chatTarget)
  drain()
  assert(focus==other.editBox)
end)
test("ambiguous",function()
  local other=frame("ChatFrame12","WHISPER",peer.."-Forever")
  W:Record(other).placement="hub"
  command("WHISPER","/W","",peer)
  quiet()
end)
test("reused recipient",function()
  command("WHISPER","/W","",peer)
  tick()
  person.chatTarget="Mira Pine"
  drain()
  assert(contacts==0 and opens==0 and focus==src)
end)
test("current recipient on recycled window",function()
  command("WHISPER","/W","",peer)
  tick()
  W.records[person]=nil
  W:Record(person).placement="hub"
  quiet()
end)
test("new focus during placement",function()
  command("WHISPER","/W","",peer)
  tick()
  focus={}
  drain()
  assert(contacts==0 and opens==0)
end)
test("alias appeared during contact placement",function()
  command("WHISPER","/W","new message",peer)
  tick()
  local other=frame("ChatFrame12","WHISPER",peer.."-Forever")
  W:Record(other).placement="hub"
  quiet()
  assert(focus==src and src.text=="new message")
end)
test("submitted command from a recycled whisper",function()
  src=person.editBox
  focus,active,UI.inputFrame=src,src,person
  command("GUILD","/G","",nil,1)
  active,focus=nil,nil
  W.records[person]=nil
  W:Record(person).placement="hub"
  quiet()
end)
test("public command in a native Reply",function()
  local to=UI:GetChatWindow(person)
  W.replyEditors={[src]={target=to,source=UI:GetChatWindow(ChatFrame1)}}
  to.replyEditBox=src
  command("SAY","/SAY","hello")
  drain()
  assert(not to.replyEditBox and not W.replyEditors[src] and focus==src)
  assert(src.text=="hello" and src.kind=="SAY")
end)
test("opening a new room clears the native source",function()
  G.frame=nil
  function G:Open()
    ChatFrameUtil.DeactivateChat(src)
    room(G,"ChatFrame4","GUILD")
    return true
  end
  command("GUILD","/G","hello")
  drain()
  assert(focus==G.frame.editBox and focus.text=="hello" and src.text=="")
end)
local function firstSlot()
  W.replyEditors={}
  ChatFrame2=frame("ChatFrame2","SAY")
  room(G,"ChatFrame3","GUILD")
  ChatFrame3=G.frame
  ChatFrame3.editBox.disableActivate=true
  return ChatFrame2.editBox,UI:GetChatWindow(ChatFrame3)
end
test("both native editors busy",function()
  local log=firstSlot()
  log.text="keep"
  command("GUILD","/G","new message")
  quiet()
  assert(focus==src and src.text=="new message" and log.text=="keep")
end)
test("no cross-room draft on close",function()
  local log,room=firstSlot()
  log.text="reserved"
  focus,active=nil,nil
  assert(not UI:OpenMessageInput(ChatFrame3))
  assert(not room.replyEditBox and UI:GetLayoutEditBox(UI:GetChatWindow(ChatFrame1))==src)
  assert(UI:OpenMessageInput(ChatFrame1,true) and focus==src and log.text=="reserved")
end)
test("parked room keeps its draft",function()
  local log,room=firstSlot()
  command("GUILD","/G","room text")
  drain()
  assert(focus==log and log.text=="room text" and src.text=="")
  UI:ParkWindowEditor(room)
  W:ReleaseReplyEditor(log,true)
  assert(UI:GetLayoutEditBox(room)==log and log.text=="room text")
  assert(UI:OpenMessageInput(ChatFrame1,true) and focus==src)
  assert(src.text=="/" and src.setText==1)
end)
test("empty lease restored after combat",function()
  local log,room=firstSlot()
  log.sticky="YELL"
  command("GUILD","/G")
  drain()
  assert(focus==log and log.kind=="GUILD")
  UI:ParkWindowEditor(room)
  combat=true
  W:ReleaseReplyEditor(log,true)
  assert(not UI:OpenMessageInput(ChatFrame2) and not focus)
  combat=false
  assert(UI:OpenMessageInput(ChatFrame2) and focus==log and not room.replyEditBox)
  assert(log.kind=="SAY" and log.sticky=="YELL")
  assert(WM.deferred)()
  assert(focus==log and log.kind=="SAY")
end)
test("a deleted native room cannot pass its draft to the next occupant",function()
  local log,room=firstSlot()
  command("GUILD","/G","guild text")
  drain()
  UI:ParkWindowEditor(room)
  W:OnWindowClosed(ChatFrame3)
  assert(not room.replyEditBox and not W.replyEditors[log])
  assert(log.text=="" and log.kind=="SAY")
end)
test("voice only is never an input",function()
  local log=firstSlot()
  ChatFrame3.room=nil
  focus,active=nil,nil
  assert(not UI:OpenMessageInput(ChatFrame3) and not focus and not W.replyEditors[log])
end)
assert(#failures==0,table.concat(failures,"\\n"))
""")
