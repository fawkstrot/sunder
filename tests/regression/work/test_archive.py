exec(open('work/test_whisper_history.py',encoding='utf-8').read())
lua.execute("""
Core.db.profile.keepWhisperTabs=true;cfg.enabled=true;cfg.mode="hub"
CHAT_FRAMES={};W.records={};Core.db.char.whisperArchive=nil
History.pendingHistory=nil;History.restoreArchive=nil;History.loggingOut=nil;History.liveSnapshot=nil
local frame=conversation("ArchiveRace","Archive-Realm")
frame.history={}
function frame:GetNumMessages() return #self.history end
function frame:GetMessageInfo(i) local e=self.history[i];return e.message,1,1,1,e.typeID end
frame.historyBuffer={GetEntryAtIndex=function(_,i)return frame.history[#frame.history-i+1] end}
function frame:BackFillMessage(text,r,g,b,typeID) table.insert(self.history,1,{message=text,typeID=typeID}) end
CHAT_FRAMES={frame:GetName()};W:Record(frame)
local checkpoint={{kind="WHISPER",target="Archive-Realm",lines={{"saved before reload",1,1,1,receivedAt=100}}}}
Core.db.char.whisperTabs=checkpoint
getmetatable(UIParent).__index.RegisterEvent=function(self,event) self.events=self.events or {};self.events[event]=true end
History:OnEnable();History:Save()
assert(Core.db.char.whisperTabs==checkpoint,"early save erased startup history")
drain()
assert(frame.history[1].message=="saved before reload" and frame.history[1].serverTime==100)
History:Save()
local key=History:ArchiveKey(frame)
assert(Core.db.char.whisperArchive[key].lines[1][1]=="saved before reload")
-- Capture before native close releases/clears the frame.
History:BeforeClose(frame);FCF_Close(frame);frame.history={};History:Save()
assert(Core.db.char.whisperArchive[key].closed and #Core.db.char.whisperArchive[key].lines==1)
frame.inUse=true;W:OnWindowOpened(frame);drain()
assert(frame.history[1].message=="saved before reload","archive did not restore on reopen")
History:OnConversationOpened(frame);drain();assert(#frame.history==1,"archive replay duplicated")
-- Preserve messages older than the small open-tab restore checkpoint.
frame.history={}
for i=1,80 do frame.history[i]={message="line "..i,serverTime=100+i} end
cfg.historyLines=20;cfg.archiveLines=100
History:ScheduleSave(frame);History:Save()
assert(#Core.db.char.whisperTabs[1].lines==20)
assert(#Core.db.char.whisperArchive[key].lines==81,"archive incorrectly used open-tab line cap")
History:Save();assert(#Core.db.char.whisperArchive[key].lines==81,"unchanged save duplicated lines")
frame.history[#frame.history+1]={message="line 80",serverTime=181}
History:ScheduleSave(frame);History:Save();assert(#Core.db.char.whisperArchive[key].lines==82,"repeated genuine message collapsed")
-- Separate confirmed deletion cannot be resurrected by a later checkpoint.
StaticPopupDialogs={};StaticPopup_Show=function(_,name,_,data) popupName,popupData=name,data end
History:RequestDelete(key);assert(Core.db.char.whisperArchive[key],"delete ran before confirmation")
assert(popupName=="Archive-Realm" and StaticPopupDialogs.SUNDER_DELETE_HISTORY.text:find("%%s"),"confirmation omitted the character and realm")
History:Save()
StaticPopupDialogs.SUNDER_DELETE_HISTORY.OnAccept(nil,popupData)
History:Save();assert(not Core.db.char.whisperArchive[key],"deleted archive resurrected")
Core.db.char.whisperArchive["BN_WHISPER:sample#1245"]={kind="BN_WHISPER",battleTag="Sample#1245",displayName="Ambiguous alt",lines={}}
History:RequestDelete("BN_WHISPER:sample#1245")
assert(popupName=="Sample#1245","confirmation used a transient Battle.net display name")
local replacement={kind="BN_WHISPER",battleTag="Sample#1245",lines={{"New transcript"}}}
Core.db.char.whisperArchive["BN_WHISPER:sample#1245"]=replacement
StaticPopupDialogs.SUNDER_DELETE_HISTORY.OnAccept(nil,popupData)
assert(Core.db.char.whisperArchive["BN_WHISPER:sample#1245"]==replacement,"old delete confirmation erased a replacement transcript for the same contact")
Core.db.char.whisperArchive["BN_WHISPER:sample#1245"]=nil
Core.db.char.whisperArchive["legacy"]={kind="BN_WHISPER",target="|Ktoken|k",displayName="|Tunsafe|t",lines={}}
History:RequestDelete("legacy")
assert(popupName and not popupName:find("|",1,true),"confirmation exposed a session token or markup")
Core.db.char.whisperArchive["legacy"]={kind="WHISPER",target="New-Realm",lines={{"Keep this line"}}}
StaticPopupDialogs.SUNDER_DELETE_HISTORY.OnAccept(nil,popupData)
assert(Core.db.char.whisperArchive["legacy"],"an old confirmation deleted replacement history")
-- Former count and byte limits must never evict saved people or messages.
Core.db.char.whisperArchive={};cfg.archiveConversations=5;cfg.archiveLines=20
local tabs={}
for n=1,6 do
 local lines={};for i=1,25 do lines[i]={"person "..n.." line "..i,1,1,1} end
 tabs[n]={kind="WHISPER",target="Budget"..n,lines=lines,favorite=n==1}
end
History:UpdateArchive(tabs)
local count=0;for _,entry in pairs(Core.db.char.whisperArchive) do count=count+1;assert(#entry.lines==25) end
assert(count==6 and Core.db.char.whisperArchive["WHISPER:budget1"] and not Core.db.char.whisperArchiveTrimmed)
History:UpdateArchive({{kind="WHISPER",target="Oversized",lines={{string.rep("x",8*1024*1024+1),1,1,1}}}})
assert(History.archiveBytes>8*1024*1024 and Core.db.char.whisperArchive["WHISPER:oversized"],"large archive was silently deleted")
""")
print('Durable archive passed: startup race, close/reopen, replay idempotence, separate checkpoint/archive limits, repeated messages, confirmed deletion and retention beyond former size limits.')

lua.execute("ChatFrameEditBoxBaseMixin={};strfind=string.find")
lua.execute(open("work/Blizzard-WhisperSend.lua",encoding="utf-8").read())
lua.execute(root.joinpath("Modules/WhisperReply.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local token="|Kfixture-account|k"
local account={bnetAccountID=42,accountName=token,battleTag="Fixture#1234"}
BNGetNumFriends=function() return 1 end
C_BattleNet={
  GetFriendAccountInfo=function() return account end,
  GetAccountInfoByID=function(id) if id==42 then return account end end,
}
function BNet_GetBNetIDAccount(target)
  assert(type(target)=="string","native resolver requires an account name")
  if target==token then return 42 end
  if target=="Fixture" then return 99 end
end

CHAT_FRAMES={};W.records={};Core.db.char.whisperArchive={}
for _,host in pairs(W.workspaces) do host.hubOrder={};host.selected=nil end
History.pendingHistory=nil;History.liveSnapshot=nil
local openCount=0
function FCF_OpenTemporaryWindow(kind,target)
  assert(kind=="BN_WHISPER" and BNet_GetBNetIDAccount(target)==42)
  openCount=openCount+1
  local frame=conversation("NativeBattleNet"..openCount,target,kind)
  frame.history={}
  function frame:GetNumMessages() return #self.history end
  function frame:GetMessageInfo(i) return self.history[i],1,1,1 end
  function frame:BackFillMessage(message) table.insert(self.history,1,message) end
  CHAT_FRAMES[#CHAT_FRAMES+1]=frame:GetName()
  return frame
end
Core.db.char.whisperTabs={{kind="BN_WHISPER",battleTag=account.battleTag,lines={{"saved",1,1,1}}}}
History:Restore();drain()
local frame=assert(NativeBattleNet1,"checkpoint did not open with the native account token")
local key="BN_WHISPER:fixture#1234"
assert(History:ArchiveKey(frame)==key and frame.history[1]=="saved")
local input=frame.editBox
local sent={}
local oldChat=C_ChatInfo
C_ChatInfo={SendChatMessage=function(body,kind,_,target) sent[#sent+1]={kind,target,body} end}
C_BattleNet.SendWhisper=function(id,body) sent[#sent+1]={"BN_WHISPER",id,body} end
ChatFrameUtil.SubstituteChatMessageBeforeSend=function(body)return body end
ChatFrameUtil.SetLastToldTarget=function()end
function input:ParseText() end
function input:OnPreSendText() end
function input:GetChatType() return self.inputType end
function input:GetTellTarget() return self.inputTarget end
input:SetText("synthetic reply")
for _,target in ipairs({token,42}) do
  frame.chatTarget=target
  assert(ui:ApplyMessageInputDestination(frame,input))
  ChatFrameEditBoxBaseMixin.SendText(input)
  assert(sent[#sent][2]==42 and sent[#sent][3]=="synthetic reply")
  local _,reply=W:ReplyWindow(input)
  assert(reply==frame)
  assert(input.inputType=="BN_WHISPER" and BNet_GetBNetIDAccount(input.inputTarget)==42)
end
frame.chatTarget=token
local character=conversation("SameCharacter","First Last","WHISPER")
account.gameAccountInfo={isOnline=true,clientProgram="WoW",characterName="First Last"}
assert(W:ConversationName(frame)==W:ConversationName(character))
assert(W:ConversationLabel(frame)=="First Last" and W:ConversationLabel(frame)==W:ConversationLabel(character))
assert(History:ArchiveKey(frame)==key and History:ArchiveKey(character)~=key,"display identity changed the whisper transport")
assert(History:ArchiveKey(character)=="WHISPER:first last")
assert(ui:ApplyMessageInputDestination(character,input))
assert(input.inputType=="WHISPER" and input.inputTarget=="First Last")
ChatFrameEditBoxBaseMixin.SendText(input)
assert(#sent==3 and sent[3][1]=="WHISPER" and sent[3][2]=="First Last")
C_ChatInfo=oldChat
account.gameAccountInfo.characterName="Another Alt"
assert(W:ConversationName(frame)=="Another Alt" and History:ArchiveKey(frame)==key)
assert(ui:ApplyMessageInputDestination(frame,input) and input.inputTarget==token)
local oldMenu=MenuUtil
local buttons={}
MenuUtil={CreateContextMenu=function(owner,build)
 build(owner,{CreateButton=function(_,label,fn) buttons[label]=fn end,CreateDivider=function() end})
end}
W:ConversationMenu(frame,W.hub)
local close=assert(buttons["Close conversation"])
local favorite=assert(buttons["Add to Favorites"])
favorite();assert(W:IsFavorite(frame),"verified Battle.net menu refused a live account")
W:ToggleFavorite(frame)
MenuUtil=oldMenu
assert(vars[3].sameWhisperTarget("BN_WHISPER",42,token))
assert(not vars[3].sameWhisperTarget("BN_WHISPER",42,"Fixture"))
local other={bnetAccountID=99,accountName="Fixture",battleTag="Fixture#9999"}
C_BattleNet.GetAccountInfoByID=function(id) return ({[42]=account,[99]=other})[id] end
local twin=conversation("TwinTag","Fixture","BN_WHISPER")
assert(History:ArchiveKey(twin)=="BN_WHISPER:fixture#9999")
assert(ui:ApplyMessageInputDestination(twin,input))
ChatFrameEditBoxBaseMixin.SendText(input)
assert(sent[4][2]==99 and History:ArchiveKey(frame)==key)
W:Record(frame).favorite=true
assert(W:IsFavorite(frame) and not W:IsFavorite(character) and not W:IsFavorite(twin))
W:Record(frame).favorite=false
twin.inUse=false;character.inUse=false
local lookup=C_BattleNet.GetAccountInfoByID
C_BattleNet.GetAccountInfoByID=function()return nil end
assert(not History:ArchiveKey(frame),"missing BattleTag became a durable identity")
assert(ui:ApplyMessageInputDestination(frame,input),"missing profile blocked a verified live recipient")
ChatFrameEditBoxBaseMixin.SendText(input)
assert(sent[5][1]=="BN_WHISPER" and sent[5][2]==42)
W:TraceReplyInput(input)
assert(W.lastReplyInput:find("Battle.net",1,true))
W.messageFilter(frame,"CHAT_MSG_BN_WHISPER_INFORM","synthetic reply",token)
assert(W.lastReplyEvent=="CHAT_MSG_BN_WHISPER_INFORM")
-- The short alias changes owners while the editor is open. Assert the
-- account handed to native dispatch, independently of the displayed label.
local nativeResolver=BNet_GetBNetIDAccount
local aliasOwner,tokenAvailable=42,true
BNet_GetBNetIDAccount=function(name)
  if name=="ChangingAlias" then return aliasOwner end
  if name==token and not tokenAvailable then return nil end
  return nativeResolver(name)
end
C_BattleNet.GetAccountInfoByID=lookup
frame.chatTarget="ChangingAlias"
assert(ui:ApplyMessageInputDestination(frame,input))
aliasOwner=99
close();favorite()
assert(frame.inUse and not W:IsFavorite(frame),"a recycled Battle.net alias accepted a stale menu action")
ChatFrameEditBoxBaseMixin.SendText(input)
assert(#sent==6 and sent[6][1]=="BN_WHISPER" and sent[6][2]==42,"draft followed a reassigned short alias")
local resolveWarnings=0
format=string.format
BN_UNABLE_TO_RESOLVE_NAME="Unable to resolve %s"
ChatFrameUtil.DisplaySystemMessageInPrimary=function()resolveWarnings=resolveWarnings+1 end
tokenAvailable=false
ChatFrameEditBoxBaseMixin.SendText(input)
assert(#sent==6 and resolveWarnings==1,"unresolved recipient must produce a native error")
BNet_GetBNetIDAccount=nativeResolver
C_BattleNet.GetAccountInfoByID=function()return nil end
frame.chatTarget=token

local events=assert(W.deliveryEvents)
assert(events.events.BN_CHAT_WHISPER_UNDELIVERABLE)
local config=Core:GetModule("Config")
local previousPrint,previousErrors=config.Print,UIErrorsFrame
local printed,visible=0,0
config.Print=function(_,message) assert(message:find("undeliverable",1,true));printed=printed+1 end
UIErrorsFrame={AddMessage=function() visible=visible+1 end}
events:GetScript("OnEvent")(events,"BN_CHAT_WHISPER_UNDELIVERABLE",99)
assert(W.lastUndeliverableTime==GetTime() and printed==1 and visible==1 and #sent==6)
cfg.enabled=false
events:GetScript("OnEvent")(events,"BN_CHAT_WHISPER_UNDELIVERABLE",42)
assert(printed==1 and visible==1)
cfg.enabled=true
config.Print,UIErrorsFrame=previousPrint,previousErrors
local record=W:Record(frame)
local oldPlacement,oldDock=record.placement,frame.isDocked
record.placement="detached";frame.isDocked=false
local surface=ui:GetChatWindow(frame).slidingMessageFrame
local oldVisible,oldAlpha=surface.IsVisible,surface.GetAlpha
surface.IsVisible=function()return true end
surface.GetAlpha=function()return .05 end
assert(not W:IsConversationDisplayed(frame) and W:IsMessageInputAvailable(frame))
surface.IsVisible,surface.GetAlpha=oldVisible,oldAlpha
record.placement,frame.isDocked=oldPlacement,oldDock
record.verifiedAccountID=nil
assert(not W:GetInputDestination(frame))
W.messageFilter(frame,"CHAT_MSG_BN_WHISPER","sample",token,nil,nil,nil,nil,nil,nil,nil,nil,123,nil,42)
assert(not W:GetInputDestination(frame),"reconnect bypassed the saved account binding")
record.battleTag=nil
W.messageFilter(frame,"CHAT_MSG_BN_WHISPER","sample",token,nil,nil,nil,nil,nil,nil,nil,nil,123,nil,42)
assert(W:GetInputDestination(frame)=="BN_WHISPER")
C_BattleNet.GetAccountInfoByID=lookup
assert(History:ArchiveKey(frame)==key)
account.battleTag="Fixture#9999"
assert(not History:ArchiveKey(frame) and not W:GetInputDestination(frame),"reassigned account inherited a pane")
account.battleTag="Fixture#1234"
frame.chatTarget="|Kmissing|k"
assert(not W:GetInputDestination(frame))
local displayed,open,printMessage=W.IsConversationDisplayed,ui.OpenMessageInput,Core:GetModule("Config").Print
local warned,previousSelection=false,ui.inputFrame
W.IsConversationDisplayed=function()return true end
ui.OpenMessageInput=function()error("unresolved private reply opened another editor")end
Core:GetModule("Config").Print=function()warned=true end
ui.inputFrame=frame
ui:HandleChatInputBinding(false)
assert(warned)
W.IsConversationDisplayed,ui.OpenMessageInput,Core:GetModule("Config").Print=displayed,open,printMessage
ui.inputFrame=previousSelection
frame.chatTarget=secret
assert(not W:GetInputDestination(frame),"restricted target entered a Sunder editor")
frame.chatTarget=42
account.accountName=""
assert(not W:GetInputDestination(frame),"ambiguous short BattleTag targeted a different account")
account.accountName=token
frame.chatTarget=token
local scans=0
BNGetNumFriends=function() scans=scans+1; return 1 end
for i=1,30 do frame.history[#frame.history+1]=token.." sample "..i end
History:ScheduleSave(frame)
History:Save()
assert(scans==1,"history scanned the friend roster per message")
local checkpoint=Core.db.char.whisperTabs[1]
assert(checkpoint.battleTag==account.battleTag and checkpoint.target==nil)
History:OpenArchive(key);drain()
assert(openCount==1,"archive reopened a duplicate native conversation")
FCF_Close(frame)
History:OpenArchive(key);drain()
assert(openCount==2 and History:ArchiveKey(NativeBattleNet2)==key)

local previous=FCFManager_GetNumDedicatedFrames
FCFManager_GetNumDedicatedFrames=function(kind,name)
  return kind=="BN_WHISPER" and name==token and 1 or 0
end
assert(W.messageFilter({},"CHAT_MSG_BN_WHISPER","sample",token))
assert(not W.messageFilter({},"CHAT_MSG_WHISPER","sample","First Last"))
assert(not W.messageFilter({},"CHAT_MSG_BN_WHISPER","sample","missing"))
FCFManager_GetNumDedicatedFrames=previous
History.loadedArchiveFrames[NativeBattleNet2]=nil
NativeBattleNet2.history={}
History:OnConversationOpened(NativeBattleNet2)
assert(#NativeBattleNet2.history==12)
account.battleTag="Changed#2222"
drain()
assert(#NativeBattleNet2.history==12,"queued replay followed a reassigned token")
account.battleTag="Fixture#1234"
W.messageFilter(NativeBattleNet2,"CHAT_MSG_BN_WHISPER","sample",token,nil,nil,nil,nil,nil,nil,nil,nil,123,nil,99)
assert(not W:GetInputDestination(NativeBattleNet2) and not History:ArchiveKey(NativeBattleNet2))
BNet_GetBNetIDAccount=nil;BNGetNumFriends=nil;C_BattleNet=nil
""")
print("Battle.net routing passed: native editor token, numeric compatibility, restricted and ambiguous recipients, checkpoint restore and archive reopen.")

# Exercise the actual archive search/copy adapter without native chat windows.
lua.execute("""
local oldGet=Core.GetModule
copyModule={};copyProcessing={};widgets={}
local methods={}
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetText(text)self.text=text end
function methods:GetText()return self.text end
function methods:SetLabel(text)self.label=text end
function methods:SetTitle(text)self.title=text end
function methods:SetDisabled(value) self.disabled=value end
function methods:SetRelativeWidth(value) self.fraction=value end
function methods:SetCallback(event,callback)self[event]=callback end
local noop=function()end
Core.OptionMultiline="SunderMultiline"
Core.Libs.AceGUI={Create=function(_,kind)
 local widget=setmetatable({type=kind}, {__index=function(_,key)return methods[key] or noop end})
 widgets[#widgets+1]=widget;return widget end}
function Core:Localize(text)return text end
function Core:GetModule(name,...)
 if name=="ChatCopy" then return copyModule end
 if name=="TextProcessing" then return copyProcessing end
 return oldGet(self,name,...)
end
local frameMethods=getmetatable(UIParent).__index
-- Forever's font objects can reset alignment. A horizontally anchored
-- caption with no height can resolve to zero after the font is applied.
function frameMethods:SetFontObject() self.justifyH="CENTER" end
function frameMethods:SetJustifyH(value) self.justifyH=value end
function frameMethods:GetUnboundedStringWidth()
  local _,size=self:GetFont()
  return #self:GetText()*size*.55
end
function frameMethods:SetAutoFocus() end
function frameMethods:SetMaxLetters() end
function frameMethods:SetTextInsets() end
function frameMethods:SetNonSpaceWrap() end
function frameMethods:IsOwned() return false end
function frameMethods:SetFocus() self.focus=true end
function frameMethods:ClearFocus() self.focus=false end
function frameMethods:GetStringHeight()
  local _,size=self:GetFont()
  local lines=math.ceil(self:GetUnboundedStringWidth()/math.max(1,self:GetWidth()))
  return math.ceil(lines*size*1.3)
end
""")
lua.execute(root.joinpath('Components/ResizeHandle.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
for name in ('ChatCopy.lua', 'MessageSearch.lua', 'MessageSearchView.lua', 'TextProcessing.lua'):
    lua.execute(root.joinpath('Modules', name).read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local lines={};for i=1,500 do lines[i]={"history line "..i,1,1,1} end
lines[1]={"first archived fixture, escaped | pipe",1,1,1}
local entry={target="Read-only archive",lines=lines}
local manager=Core.Components.WindowManager
local originalSurface=manager.ApplySurface
local surface
function manager:ApplySurface(frame,options)
  if frame:GetName()=="SunderMessageSearch" then surface=options end
  return originalSurface(self,frame,options)
end
local subscribed,dispatch=Core.Subscribe,Core.Dispatch
local listeners,refreshListeners={},{}
Constants.EVENTS.REFRESH_CONFIG=Constants.EVENTS.REFRESH_CONFIG or "Sunder/REFRESH_CONFIG"
local function refreshProfile()
  for _,callback in ipairs(refreshListeners) do callback() end
end
function Core:Subscribe(event,callback)
  if event==Constants.EVENTS.REFRESH_CONFIG then refreshListeners[#refreshListeners+1]=callback end
  if event==Constants.EVENTS.UPDATE_CONFIG then listeners[#listeners+1]=callback end
end
local function searchUpdate(key)
  for _,callback in ipairs(listeners) do callback(key) end
end
copyModule:ShowArchive(entry)
local view=copyModule.searchView
assert(view.root.windowSurface and view.root.windowResizeGrip and view.input:HasFocus())
assert(view.scope=="archive" and #view.results==0)
drain()
assert(view.results[1].text=="history line 500" and #view.results==30 and not view.next.disabled)
local failures={}
local function check(value,description)
  if not value then failures[#failures+1]=description end
end
check(surface and surface.opacity==1 and surface.headerOpacity==1 and surface.fade==false,"live text behind search")
check(view.input.justifyH=="LEFT" and view.placeholder.justifyH=="LEFT","centered input")
check(view.placeholder.height==view.field:GetHeight(),"zero-height hint")
for index,button in ipairs(view.scopeButtons) do
  local label=button:GetFontString()
  check(label.height==button:GetHeight() and label.justifyH=="CENTER","missing scope "..index)
end
check(view.copy:GetFontString().height==view.copy:GetHeight(),"missing copy label")
local firstRow=view.rows[1]
check(firstRow.source.justifyH=="LEFT" and firstRow.stamp.justifyH=="RIGHT" and firstRow.body.justifyH=="LEFT",
  "result alignment")
local originalRequest=view.requestID
view.input:GetScript("OnTextChanged")(view.input,false)
check(view.requestID==originalRequest and #view.results==30,"duplicate text callback replaced a completed page")
drain()
assert(#failures==0,table.concat(failures,", "))
manager.ApplySurface=originalSurface
view.copy:GetScript("OnClick")()
assert(widgets[2].type==Core.OptionMultiline,"copied messages should use the top-left editor")
assert(widgets[2].text:find("history line 500",1,true) and widgets[2].text:find("history line 471",1,true)
  and not widgets[2].text:find("history line 470",1,true),"copy page included another page")
Core.Subscribe=subscribed
firstRow:GetScript("OnEnter")(firstRow)
assert(GameTooltip:IsOwned(firstRow) and GameTooltip:IsShown())
firstRow:GetScript("OnMouseDown")(firstRow)
local copiedPage=widgets[2].text
view.next:GetScript("OnClick")();drain()
assert(view.page==2 and view.results[1].text=="history line 470" and not view.previous.disabled)
firstRow:GetScript("OnClick")(firstRow)
assert(widgets[2].text==copiedPage,"recycled result copied a new message on release")
assert(not GameTooltip:IsOwned(firstRow) or not GameTooltip:IsShown(),"replaced result kept its hint")
GameTooltip:SetOwner(UIParent,"ANCHOR_CURSOR");GameTooltip:Show()
firstRow:GetScript("OnLeave")(firstRow)
assert(GameTooltip:IsOwned(UIParent) and GameTooltip:IsShown(),"result dismissed another tooltip")
GameTooltip:Hide()
local function typeQuery(query)
  view.input:SetText(query);view.input:GetScript("OnTextChanged")(view.input)
end
typeQuery("history");drain()
view.next:GetScript("OnClick")();drain()
view.scroll:SetVerticalScroll(81)
local pageResults=view.results
local action=view.rows[3].showContext
assert(action.points.BOTTOMRIGHT.y>=2 and action:GetHeight()>=24,"Show context spills across the next row")
assert(action.arrow and action.arrow.points.RIGHT and action:GetFontString().points.BOTTOMRIGHT.x<=-16)
firstRow:GetScript("OnEnter")(firstRow)
firstRow:GetScript("OnMouseDown")(firstRow)
local other=view.rows[2].showContext
other:GetScript("OnMouseDown")(other)
action:GetScript("OnMouseDown")(action);action:GetScript("OnClick")(action)
assert(not GameTooltip:IsOwned(firstRow) or not GameTooltip:IsShown(),"context retained old result hint")
assert(view.back:IsShown() and not view.field:IsShown() and not view.next:IsShown())
assert(view.back.arrow and view.back.arrow.points.LEFT and view.back:GetFontString().points.TOPLEFT.x>=16)
assert(#view.results==5 and view.results[3].selected and view.results[3].text=="history line 468")
assert(not action:IsShown() and view.rows[3].accent:IsShown() and not view.rows[2].accent:IsShown())
view.back:GetScript("OnClick")()
assert(view.input:GetText()=="history" and view.page==2 and view.results==pageResults
  and view.scroll:GetVerticalScroll()==81 and action:IsShown() and not view.rows[3].accent:IsShown())
firstRow:GetScript("OnClick")(firstRow)
other:GetScript("OnClick")(other)
assert(widgets[2].text==copiedPage and not view.returnPage,"return revived a stale copy or context press")
entry.lines={}
action:GetScript("OnMouseDown")(action);action:GetScript("OnClick")(action)
assert(view.back:IsShown() and view.empty:IsShown() and #view.results==0)
view.back:GetScript("OnClick")()
assert(not view.empty:IsShown() and view.results==pageResults)
entry.lines=lines
typeQuery("discard this search")
typeQuery('"first archived" pipe')
assert(not view.rows[1]:IsShown() and view.next.disabled,"stale results remained interactive")
drain()
assert(#view.results==1 and view.results[1].text==lines[1][1] and view.page==1)
assert(view.rows[1].body:GetText():find("|cff",1,true),"search terms were not highlighted")
local row=view.rows[1]
row:GetScript("OnMouseDown")(row);row:GetScript("OnClick")(row)
assert(widgets[2].text:find(lines[1][1],1,true),"copy changed the literal pipe or message text")
view:ShowContext(view.results[1])
local profile=Core.db.profile
local enabled,filter=profile.messageBlacklistEnabled,profile.messageBlacklist
local request=view.requestID
refreshProfile()
searchUpdate("messageBlacklist")
assert(view.returnPage and request==view.requestID and widgets[1].shown,"unchanged filter reset the context")
Core.db.profile=setmetatable({messageBlacklistEnabled=true,messageBlacklist="first archived"},{__index=profile})
refreshProfile()
assert(not widgets[1].shown and not view.returnPage and not view.rows[1]:IsShown(),"profile retained blocked copy or context")
drain()
assert(view.count==0,"profile retained blocked matches")
Core.db.profile=profile
refreshProfile()
drain()
assert(view.count==1,"profile restore lost matches")
row:GetScript("OnMouseDown")(row);row:GetScript("OnClick")(row)
view:ShowContext(view.results[1])
profile.messageBlacklistEnabled,profile.messageBlacklist=true,"first archived"
searchUpdate("messageBlacklist")
check(widgets[1].shown==false,"stale pristine copy remained visible")
assert(not view.returnPage and not view.rows[1]:IsShown(),"filtered context remained visible")
drain()
assert(view.count==0 and view.input:GetText()=='"first archived" pipe',"filter changed the search")
profile.messageBlacklistEnabled,profile.messageBlacklist=enabled,filter
searchUpdate("messageBlacklist");drain()
assert(#view.results==1 and view.results[1].text==lines[1][1],"restoring the filter lost the result")
view.copy:GetScript("OnClick")()
searchUpdate("messageBlacklist");drain()
check(widgets[1].shown,"unchanged filter retired a current copy")
widgets[2]:SetText("edited draft")
copyModule:ShowWebAddress("https://example.org")
profile.messageBlacklistEnabled,profile.messageBlacklist=true,"first archived"
searchUpdate("messageBlacklist");drain()
check(widgets[1].shown and widgets[2].text=="edited draft","filter discarded player edits")
check(copyModule.webFrame.shown and copyModule.webBox.text=="https://example.org","filter changed web address")
profile.messageBlacklistEnabled,profile.messageBlacklist=enabled,filter
searchUpdate("messageBlacklist");drain()
view.copy:GetScript("OnClick")()
widgets[2]:SetText("edited draft")
profile.messageBlacklistEnabled,profile.messageBlacklist=true,"first archived"
refreshProfile();drain()
check(widgets[1].shown and widgets[2].text=="edited draft","profile discarded player edits")
check(copyModule.webFrame.shown and copyModule.webBox.text=="https://example.org","profile changed web address")
copyModule:ShowText("Player name","Keva")
profile.messageBlacklistEnabled,profile.messageBlacklist=enabled,filter
refreshProfile();drain()
check(widgets[1].shown and widgets[2].text=="Keva","profile hid an unfiltered player name")
local oldLog,oldChar=SunderConversationLog,Core.db.char
SunderConversationLog={lines={{"first archived in General | pipe",receivedAt=123}}}
Core.db.char={}
view.scopeButtons[2]:GetScript("OnClick")();drain()
assert(view.scope=="all" and #view.results==1 and view.results[1].text:find("General",1,true))
view.scopeButtons[1]:GetScript("OnClick")();drain()
assert(view.scope=="archive" and #view.results==1)
SunderConversationLog,Core.db.char=oldLog,oldChar
typeQuery("history");view.root:Hide();drain()
assert(not copyModule.messageSearch and not view.rows[1]:IsShown() and not view.input:HasFocus())
-- Forever may deliver the edit box's text notification after the window
-- has closed and released its source. It must not start another search.
local closedRequest=view.requestID
view.input:GetScript("OnTextChanged")(view.input,false)
drain()
assert(view.requestID==closedRequest and not copyModule.messageSearch and not view.context)
copyModule:ShowArchive(entry)
typeQuery("history line 500");drain()
assert(view.root:IsShown() and view.input:HasFocus() and #view.results==1)
check(view.status:GetText()=="1 match","singular result count")
local profile=Core.db.profile
local pad,tab,message,match=profile.bodyPadding,profile.tabFontSize,profile.messageFontSize,cfg.hubMatchChat
local mw,mh=profile.windowMinWidth,profile.windowMinHeight
view.results[1].receivedAt=123
for _,scale in ipairs({13,18,24}) do
  profile.bodyPadding,profile.tabFontSize,profile.messageFontSize,cfg.hubMatchChat=8,13,scale,true
  view.root:SetSize(280,160)
  searchUpdate("messageFontSize")
  local _,sourceSize=row.source:GetFont()
  local _,actionSize=row.showContext:GetFontString():GetFont()
  local _,fieldSize=view.input:GetFont()
  check(sourceSize>=math.max(12,math.floor(scale*.78)) and actionSize>=sourceSize+1,"small metadata "..scale)
  check(fieldSize>=math.floor(scale*.9),"small controls "..scale)
  check(view.copy:GetFontString():GetUnboundedStringWidth()<=view.copy:GetWidth()-6,"copy clipped "..scale)
  check(row.stamp:GetUnboundedStringWidth()<=row.stamp:GetWidth(),"date clipped "..scale)
  check(view.status:GetUnboundedStringWidth()<=view.statusWidth,"count clipped "..scale)
  for _,scope in ipairs(view.scopeButtons) do
    check(scope:GetFontString():GetUnboundedStringWidth()<=scope:GetWidth()-6,"scope clipped "..scale)
  end
  check(row.showContext:GetFontString():GetUnboundedStringWidth()<=row.showContext:GetWidth()-24,
    "context action clipped "..scale)
end
profile.bodyPadding,profile.tabFontSize,profile.messageFontSize,cfg.hubMatchChat=32,32,32,true
profile.windowMinWidth,profile.windowMinHeight=280,160
view.root:SetSize(280,160)
typeQuery("");drain()
local button=view.scopeButtons[1]
check(button:GetFontString():GetUnboundedStringWidth() <= button:GetWidth()-6,"overlong contact label")
local statusWidth=view.root:GetWidth()-64-22-2*view.next:GetWidth()-12-view.copy:GetWidth()
check(view.status:GetUnboundedStringWidth()<=statusWidth,"clipped count")
local bodyHeight=view.root:GetHeight()-view.header:GetHeight()-64-3*view.field:GetHeight()-12
check(bodyHeight>=64+view.detailSize+5+view.bodySize,"search chrome leaves no legible results")
check(view.placeholder:GetUnboundedStringWidth() <= view.root:GetWidth()-64-27-view.clear:GetWidth()-6,"clipped prompt")
do
 local add,lines=GameTooltip.AddLine,{}
 function GameTooltip:AddLine(value)lines[#lines+1]=value end
 local original=view.context.label
 view.context.label="A long name that needs the full tooltip"
 searchUpdate("messageFontSize")
 button:GetScript("OnEnter")(button)
 assert(button.hovered and lines[2]==view.context.label)
 lines={}
 view.context.label="A different long name that also needs the full tooltip"
 searchUpdate("messageFontSize")
 assert(lines[1]=="This chat" and lines[2]==view.context.label,"same short label left wrong conversation on hover")
 lines={}
 searchUpdate("messageFontSize")
 assert(#lines==0,"unchanged context redrew the same tooltip")
 view.context.label=original
 searchUpdate("messageFontSize")
 GameTooltip.AddLine=add
end
button:GetScript("OnMouseDown")(button,"LeftButton")
assert(button.pressed and button.hovered,"scope missed the shared pressed state")
button:Hide()
assert(not button.pressed)
assert(not button.hovered)
-- A larger independent Whispers font can need more width than the native tabs.
local whisperTab=cfg.tabFontSize
profile.tabFontSize,profile.messageFontSize,cfg.hubMatchChat,cfg.tabFontSize=10,10,false,18
local activeRequest=view.requestID
function Core:Dispatch(event,key)
  if event==Constants.EVENTS.UPDATE_CONFIG then searchUpdate(key) end
end
W:ApplySettings(false,"tabFontSize")
Core.Dispatch=dispatch
local _,inputSize=view.input:GetFont()
check(inputSize==18 and view.field:GetHeight()==28 and view.requestID==activeRequest and #view.results==30,
  "open search missed the independent Whispers font update")
view.root:SetSize(280,160)
statusWidth=view.root:GetWidth()-64-22-2*view.next:GetWidth()-12-view.copy:GetWidth()
check(view.status:GetUnboundedStringWidth()<=statusWidth,"independent font clipped count")
cfg.tabFontSize=whisperTab
profile.tabFontSize,profile.messageFontSize,profile.bodyPadding,cfg.hubMatchChat=32,10,0,true
view.root:SetSize(280,160)
typeQuery("no results");drain()
bodyHeight=view.root:GetHeight()-view.header:GetHeight()-4-3*view.field:GetHeight()-12
check(view.empty:IsShown() and view.empty:GetStringHeight()<=bodyHeight,"wrapped empty hint clipped at minimum size")
typeQuery("");drain()
assert(#failures==0,table.concat(failures,", "))
profile.bodyPadding,profile.tabFontSize,profile.messageFontSize,cfg.hubMatchChat=pad,tab,message,match
profile.windowMinWidth,profile.windowMinHeight=mw,mh
view.root:SetSize(660,500)
assert(button:GetText()==entry.target and view.status:GetText():find("500 messages",1,true))
typeQuery("no results");drain()
assert(view.empty:IsShown() and view.empty:GetText():find("All history",1,true) and view.copy.disabled)
view.scopeButtons[2]:GetScript("OnClick")();drain()
assert(view.empty:IsShown() and not view.empty:GetText():find("All history",1,true) and view.copy.disabled)
view.root:Hide()
assert(#lines==500 and lines[1][1]=="first archived fixture, escaped | pipe")
""")
print('Archive search view passed: shared chrome, bounded rows, paging, scoped highlights, literal copy, scope changes and close cancellation.')

# Browse all chronological pages, including the short oldest page.
lua.execute("""
local db={lines={}}
for i=1,104 do db.lines[i]={"journal "..i,receivedAt=1000+i} end
local start=#widgets
copyModule:ShowLog(db,function() clearRequested=true end)
local older,newer,clear,view=widgets[start+2],widgets[start+3],widgets[start+4],widgets[start+5]
assert(view.type==Core.OptionMultiline,"history pages should use the top-left editor")
assert(view.text:find("journal 104",1,true))
assert(not older.disabled and newer.disabled and not clear.disabled)
assert(older.fraction+newer.fraction+clear.fraction<=1,"paging actions must fit one toolbar row")
older.OnClick();assert(view.text:find("journal 5",1,true))
older.OnClick();assert(view.text:find("journal 1",1,true) and not view.text:find("journal 5",1,true))
newer.OnClick();assert(view.text:find("journal 54",1,true))
clear.OnClick();assert(clearRequested and #db.lines==104)
local saved=db.lines
db.lines={}
copyModule:ShowLog(db,function()error("cannot clear an empty log")end)
assert(older.disabled==true and newer.disabled==true and clear.disabled==true)
assert(view.text=="" and view.label=="No saved messages.")
db.lines=saved
copyModule:ShowLog(db,function()end)
assert(not clear.disabled and not older.disabled and newer.disabled and #widgets==start+5)
""")

# Invoke the production close wrapper: capture must precede native data release.
ui_source=root.joinpath('Modules/UIManager.lua').read_text(encoding='utf-8')
close_hook=ui_source[ui_source.index('  -- Close window'):ui_source.index('\n  local function hookLayoutChange')]
lua.execute("""
closeManager={hooks={},ReleaseChatWindow=function()released=true end}
function closeManager:ReleaseMessageInput(frame) ui:ReleaseMessageInput(frame) end
function closeManager:RawHook(_,callback) closeCallback=callback end
local frame=conversation("CloseOrderFrame","CloseOrder-Realm")
frame.history={{message="kept before native release"}}
function frame:GetNumMessages()return #self.history end
function frame:GetMessageInfo(i)return self.history[i].message,1,1,1 end
W:Record(frame);closeOrderFrame=frame
closeManager.hooks.FCF_Close=function(f)
 local saved=Core.db.char.whisperArchive[History:ArchiveKey(f)]
 assert(saved and saved.closed and saved.lines[1][1]=="kept before native release")
 nativeClosed=true;f.inUse=false;f.history={}
end
""")
lua.execute('local self,L=closeManager,Core.Translate or string.format\n'+close_hook)
lua.execute("""
closeCallback(closeOrderFrame);assert(nativeClosed and released)
local original=History.BeforeClose;History.BeforeClose=function()error("synthetic capture failure")end
nativeClosed=false;released=false;closeOrderFrame.inUse=true
closeCallback(closeOrderFrame)
assert(not nativeClosed and not released and Core.db.char.whisperHistoryError)
History.BeforeClose=original
-- Cancel an old replay before reusing the same native frame for the same peer.
drain();Core.db.char.whisperArchive={};History.loadedArchiveFrames={};History.loadingArchive={}
local frame=closeOrderFrame;frame.chatTarget="ReplayReuse-Realm";frame.history={}
function frame:BackFillMessage(text,r,g,b,typeID)table.insert(self.history,1,{message=text}) end
local lines={};for i=1,40 do lines[i]={"replay "..i,1,1,1} end
local key=History:ArchiveKey(frame)
Core.db.char.whisperArchive[key]={kind="WHISPER",target=frame.chatTarget,lines=lines,closed=true}
History:OnConversationOpened(frame);assert(#frame.history==12)
History:BeforeClose(frame);frame.history={};frame.inUse=true
History:OnConversationOpened(frame);drain()
assert(#frame.history==20,"stale replay duplicated history after same-peer frame reuse")
""")
print('Native close/replay lifecycle passed: pre-release capture, failed capture keeps pane open, and same-peer frame reuse cancels stale replay.')

# Two isolated Lua sessions share only serialized SavedVariables from the first session.
from lupa.lua51 import LuaRuntime
def journal_session():
    vm=LuaRuntime(unpack_returned_tuples=True)
    vm.execute("""
        Copy={}; Core={Components={},db={char={},profile={keepWhisperTabs=true,guildChat={remember=true},partyChat={remember=true}}}}
        function Core:GetModule() return Copy end
        vars={Core,{},{}}
        function GetRealmName() return "Realm" end
        clock=1700000000
        function GetServerTime() return clock end
        function CreateFrame() return {registered={},RegisterEvent=function(s,e)s.registered[e]=true end,
          SetScript=function(s,k,v)s[k]=v end} end
        StaticPopupDialogs={};popups=0
        function StaticPopup_Show(key) popups=popups+1;lastPopup=key end
        notices={}
        DEFAULT_CHAT_FRAME={AddMessage=function(_,message) notices[#notices+1]=message end}
        function Copy:ShowLog(db,clear) rendered=db;requestClear=clear end
    """)
    for name in ('utils.lua','Modules/ConversationLog.lua'):
        vm.execute(root.joinpath(name).read_text(encoding='utf-8'),'Sunder',vm.globals().vars)
    return vm
vm=journal_session()
vm.execute("""
Core.db.char.guildRoomHistory={lines={{"legacy undated"}}}
Copy:OnEnable();log=Core.Components.ConversationLog;local f=log.events
assert(f.registered.CHAT_MSG_CHANNEL and not f.registered.COMBAT_LOG_EVENT_UNFILTERED)
local function emit(event,...) f:OnEvent(event,...) end
emit("CHAT_MSG_CHANNEL","repeat","Speaker",nil,"Trade")
clock=clock+86400
emit("CHAT_MSG_CHANNEL","repeat","Speaker",nil,"Trade")
emit("CHAT_MSG_WHISPER_INFORM","outgoing","Friend")
emit("CHAT_MSG_GUILD","guild","Speaker")
emit("CHAT_MSG_RAID_LEADER","raid","Speaker")
emit("COMBAT_LOG_EVENT_UNFILTERED","attack","Creature")
emit("CHAT_MSG_CHANNEL","|Ktoken|k","Speaker")
Core.db.profile.guildChat.remember=false
emit("CHAT_MSG_GUILD","private opt-out","Speaker")
local db=SunderConversationLog
assert(#db.lines==6 and db.lines[1].receivedAt==nil and db.lines[3].receivedAt-db.lines[2].receivedAt==86400)
log:ForgetPeer("WHISPER:friend-realm");assert(#db.lines==5)
db.bytes=4*1024*1024
emit("CHAT_MSG_SAY","still recording","Speaker");emit("CHAT_MSG_YELL","again","Speaker")
assert(#db.lines==7 and popups==0 and not StaticPopupDialogs.SUNDER_HISTORY_SIZE,
  "the automatic history warning entered Blizzard's shared popup list")
assert(#notices==1 and notices[1]:find("Review history",1,true) and notices[1]:find("4 MiB",1,true))
local review=assert(notices[1]:match("|H([^|]+)|h"))
assert(review:match(":Sunder:history:log$"))
-- Produce the plain table literal WoW can restore. No runtime globals survive.
function serialize(value)
 if type(value)=="string" then return string.format("%q",value) end
 if type(value)~="table" then return tostring(value) end
 local fields={}
 for k,v in pairs(value) do fields[#fields+1]="["..serialize(k).."]="..serialize(v) end
 return "{"..table.concat(fields,",").."}"
end
""")
saved=vm.eval('serialize(SunderConversationLog)')
vm=journal_session()
vm.execute('SunderConversationLog='+saved)
vm.execute("""
Copy:OnEnable();local log=Core.Components.ConversationLog
assert(#notices==1 and popups==0,"login showed an automatic Blizzard dialog")
log:Open();assert(#rendered.lines==7 and rendered.lines[2].receivedAt==1700000000 and rendered.lines[3].receivedAt==1700086400)
requestClear();assert(#rendered.lines==7)
StaticPopupDialogs.SUNDER_CLEAR_CONVERSATION_LOG.OnAccept();assert(#rendered.lines==0 and rendered.bytes==0)
log:Record("CHAT_MSG_SAY","after clearing","Speaker");assert(#rendered.lines==1)
-- Two identical native lines without any readable native history buffer.
local u=vars[3];local f={count=1,GetNumMessages=function(s)return s.count end}
u.trackReceipt(f,"repeat",100);f.count=2;u.trackReceipt(f,"repeat",200)
assert(u.frameReceipt(f,1,2,"repeat")==100 and u.frameReceipt(f,2,2,"repeat")==200)
f.count=3;u.trackReceipt(f,"undated",nil,true)
assert(not u.frameReceipt(f,1,3,"undated") and u.frameReceipt(f,2,3,"repeat")==100)
u.clearFrameReceipts(f);assert(not u.frameReceipt(f,2,3,"repeat"))
""")
print('Conversation log passed independent-session restore, date rollover, legacy unknown date, native receipt tracking, combat exclusion, recording preferences, soft warning, scoped deletion and confirmed clearing.')

# Global search yields between batches and cancels stale queries without altering saves.
lua.execute("""
local oldCombat=ChatFrame2;ChatFrame2=nil
local oldChar=Core.db.char;local oldLog=SunderConversationLog;local oldAfter=C_Timer.After
local queue={};C_Timer.After=function(_,fn)queue[#queue+1]=fn end
Core.db.char={whisperArchive={a={target="Fixture friend",lines={{"needle private",receivedAt=100}}}},partyRoomArchive={{lines={{"needle group",receivedAt=200}}}}}
SunderConversationLog={lines={}}
for i=1,450 do SunderConversationLog.lines[i]={"needle public "..i,receivedAt=300+i} end
local stale=false;local result,count
copyModule:SearchSaved("discarded",1,function()stale=true end)
copyModule:SearchSaved("needle",2,function(lines,n)result,count=lines,n end)
assert(result==nil,"global search blocked the input callback")
while #queue>0 do local fn=table.remove(queue,1);fn()end
assert(not stale and count==452 and #result==200,"global scope, pagination or cancellation failed")
copyModule:SearchSaved("private",1,function(lines,n)result,count=lines,n end)
while #queue>0 do local fn=table.remove(queue,1);fn()end
assert(count==1 and result[1]:find("Fixture friend",1,true) and result[1]:find(date("%Y-%m-%d %H:%M",100),1,true),"result lost conversation/date context")
assert(#SunderConversationLog.lines==450 and Core.db.char.whisperArchive.a.lines[1][1]=="needle private","search mutated saved history")
Core.db.char=oldChar;SunderConversationLog=oldLog;ChatFrame2=oldCombat;C_Timer.After=oldAfter
""")

# Main All owns closed transcripts, custom groups own only their live conversations.
for name in ("WhisperPeople","WhisperUnified"):
    lua.execute(root.joinpath("Modules",name+".lua").read_text(encoding="utf-8"),"Sunder",lua.globals().vars)
lua.execute("""
Core.db.profile.keepWhisperTabs=true
Core.db.char.whisperArchive=nil
Core.db.char.whisperTabs=nil
Core.db.char.whisperFavorites={contact="Contact"}
cfg.conversationLayout="list"
W.hubOrder={};W.records={}
local group={hostId="group1",hubOrder={}}
assert(not W:RoomTabState(W) and not Core.db.char.whisperArchive,"header imported history or counted a contact")
local frame=conversation("RoomDraft","Draft-Realm")
local record=W:Record(frame)
record.placement="hub";group.hubOrder={frame}
assert(W:RoomTabState(group),"live draft lost")
group.previewActive=true
assert(not W:RoomTabState(group),"preview counted")
group.previewActive=nil
local entry={kind="WHISPER",target="Draft-Realm",lines={{"retained"}}}
History:UpdateArchive({entry})
assert(not W:RoomTabState(W),"group history counted twice")
group.hubOrder={};record.placement="detached"
assert(not W:RoomTabState(group) and not W:RoomTabState(W),"detached history counted")
W.records[frame]=nil
assert(W:RoomTabState(W),"closed history missing")
cfg.conversationLayout="tabs"
assert(not W:RoomTabState(W),"saved row shown in tabs layout")
cfg.conversationLayout="list"
local original=pairs
pairs=function(t) assert(t~=Core.db.char.whisperArchive,"header rescanned history");return original(t) end
for i=1,100 do assert(W:RoomTabState(W)) end
pairs=original
local wm=Core.Components.WindowManager
local refresh=wm.RefreshMinimizedTabs
local visible=true
function wm:RefreshMinimizedTabs() visible=W:RoomTabState(W) end
History:RequestDelete("WHISPER:draft-realm")
StaticPopupDialogs.SUNDER_DELETE_HISTORY.OnAccept(nil,popupData)
assert(not visible and not W:RoomTabState(W),"last confirmed deletion left a shortcut")
Core.db.char.whisperArchive=nil
Core.db.char.whisperTabs={{kind="WHISPER",target="Recovered-Realm",lines={{"older"}}}}
assert(not W:RoomTabState(W) and not Core.db.char.whisperArchive,"reading the header consumed the checkpoint")
History:OnEnable()
assert(visible,"checkpoint import did not refresh the room shortcut")
wm.RefreshMinimizedTabs=refresh
Core.db.char.whisperArchive={empty={kind="WHISPER",target="Contact",lines={}}}
assert(not W:RoomTabState(W),"a different archive inherited the previous count")
local twin=conversation("RoomTwin","Draft-Realm")
W.records={[frame]={placement="main"},[twin]={placement="detached"}}
History:UpdateArchive({entry,{kind="WHISPER",target="Elsewhere-Realm",lines={{"saved"}}}})
assert(W:RoomTabState(W),"two receivers for one person hid someone else's saved messages")
local other=conversation("RoomOther","Elsewhere-Realm")
W.records[other]={placement="detached"}
assert(not W:RoomTabState(W),"archive contained only live identities and an empty contact")
other.inUse=false
assert(W:RoomTabState(W),"retired receiver masked a saved conversation")
""")
