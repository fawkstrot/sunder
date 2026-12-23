exec(open('work/test_history075.py',encoding='utf-8').read())
source=root.joinpath('Modules/TextProcessing.lua').read_text(encoding='utf-8')
style=source[source.index('function TP:SenderDetails'):source.index('function TP:ProcessText(')]
lua.execute('TP={};canaccessvalue=_G.canaccessvalue;ChatTypeInfo.WHISPER_INFORM={id=80};ChatTypeInfo.BN_WHISPER_INFORM={id=81}')
lua.execute(style)
native=root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8')
lua.execute('''
local SlidingMessageFrameMixin={}
local getReceivedAt=function() return 100 end
local Utils={trackReceipt=function() end}
local Core={GetModule=function(_,name) return name=="TextProcessing" and TP or W end,
  Components={WindowManager={GetChatRoom=function()end,OnLiveChatMessage=function()end}}}
''' + native[native.index('function SlidingMessageFrameMixin:HookNativeMessages'):native.index('  hookMessage(self, chatFrame, "Clear"')] + '''
end
function notificationArgs(frame,text,id,payload,event)
  local renderer={state={incomingMessages={{}}},SecureHook=function(self,_,_,fn) self.deliver=fn end,
    AddLiveMessageAt=function()return true end}
  local original=W.OnNativeMessage
  local args
  W.OnNativeMessage=function(_,_,_,live) args=live end
  SlidingMessageFrameMixin.HookNativeMessages(renderer,frame)
  -- Forever repeats the history identifiers. Only the packed event and
  -- BNplayer link carry the per-message line ID.
  renderer.deliver(frame,text,1,1,1,ChatTypeInfo.BN_WHISPER.id,71,72,event or "CHAT_MSG_BN_WHISPER",payload or {[11]=id,[13]=42})
  W.OnNativeMessage=original
  return args
end
''')
lua.execute('''
cfg.enabled=true;cfg.distinguishReplies=true;cfg.replyColor={.70,.73,.78}
local f={chatType="WHISPER"}
local r,g,b=TP:WhisperReplyStyle(f,80)
assert(r==.70 and g==.73 and b==.78)
assert(TP:WhisperReplyStyle(f,ChatTypeInfo.WHISPER.id)==nil)
f.chatType="BN_WHISPER";assert(TP:WhisperReplyStyle(f,81)==.70)
assert(TP:WhisperReplyStyle(f,secret)==nil)
f.chatType="SAY";assert(TP:WhisperReplyStyle(f,80)==nil)
f.chatType="WHISPER";cfg.distinguishReplies=false;assert(TP:WhisperReplyStyle(f,80)==nil)
cfg.distinguishReplies=true;cfg.replyColor={.5,.6,.7};assert(TP:WhisperReplyStyle(f,80)==.5)
-- Native metadata must survive history save/restore, including Battle.net replies.
local f=BNHistory
function f:GetMessageInfo(i) return self.history[i].message,0,1,1,81 end
local restoredType
function f:BackFillMessage(text,r,g,b,typeID) restoredType=typeID;table.insert(self.history,{message=text}) end
History:Save();assert(Core.db.char.whisperTabs[1].lines[1].typeID==81)
f.history={};History:Restore();drain();assert(restoredType==81)
''')
print('Reply styling checks passed: character/Battle.net direction, incoming and ordinary chat unchanged, restricted IDs, custom color, opt-out, history metadata.')


lua.execute("""
ChatTypeInfo.GUILD={id=40};ChatTypeInfo.PARTY={id=41}
local unit=UnitGUID;local name=UnitName
UnitGUID=function()return "my-guid"end;UnitName=function()return "My Player","Forever"end
TP:RememberChatSender(101,"my-guid");TP:RememberChatSender(102,"other-guid")
local frame={chatType="GUILD"}
assert(TP:WhisperReplyStyle(frame,40,nil,"hello",101)==.5)
assert(not TP:WhisperReplyStyle(frame,40,nil,"hello",102))
assert(TP:IsOwnChatLine("|Hplayer:My Player:1|h[My Player]|h: hello",40))
assert(not TP:IsOwnChatLine("|Hplayer:Other Player:1|h[Other]|h: quoted |Hplayer:My Player:1|h[Me]|h",40))
for i=1,300 do TP:RememberChatSender(1000+i,"my-guid")end
assert(#TP.ownLineOrder==256 and TP.ownLineIDs[101]==nil)
UnitGUID=unit;UnitName=name
""")

lua.execute("""
local previous=Core.Components.WindowManager
Core.Components.WindowManager={GetChatRoom=function(_,f)return f.roomId and f end}
CHAT_GUILD_GET="[Guild] %s: ";CHAT_PARTY_GET="[Party] %s: "
CHAT_WHISPER_GET="%s whispers: ";CHAT_WHISPER_INFORM_GET="To %s: "
local sender="|cffabcdef|Hplayer:Some Player:123|h[Some Player]|h|r"
local body="look |Hitem:123|h[Item]|h [Guild] whispers: unchanged"
local whisper={chatType="WHISPER"}
assert(TP:CompactMessageLabels(sender.." whispers: "..body,whisper,ChatTypeInfo.WHISPER.id)==sender:gsub("|h%[","|h"):gsub("%]|h","|h")..": "..body)
assert(TP:CompactMessageLabels("To "..sender..": "..body,whisper,80)==body)
local bn={chatType="BN_WHISPER"}
CHAT_BN_WHISPER_GET="%s whispers: "
local bnLink="|HBNplayer:BattleTag:42:101:WHISPER:0|h"
local native=bnLink.."[BattleTag]|h whispers: "..body
local whispers=Core:GetModule("Whispers")
local accountLookup=C_BattleNet
local current="First Last"
local oldChatUtil=ChatFrameUtil
local filters={}
ChatFrameUtil={AddMessageEventFilter=function(event,callback)filters[event]=callback end}
TP:OnEnable()
C_BattleNet={GetAccountInfoByID=function(id)
  assert(id==42)
  return {gameAccountInfo={isOnline=true,clientProgram="WoW",characterName=current}}
end}
assert(whispers:ConversationName({chatType="BN_WHISPER",chatTarget=42})=="First Last")
assert(filters.CHAT_MSG_BN_WHISPER(nil,"CHAT_MSG_BN_WHISPER",body,"BattleTag",nil,nil,nil,nil,nil,nil,nil,nil,101,nil,42)==nil)
current="Second Last"
TP:RememberBattleNetSender(101,42)
assert(TP:CompactMessageLabels(native,bn,ChatTypeInfo.BN_WHISPER.id,false,101)==bnLink.."First Last|h: "..body)
assert(TP:CompactMessageLabels(native,bn,ChatTypeInfo.BN_WHISPER.id,false,100)==bnLink.."BattleTag|h: "..body)
assert(TP:CompactMessageLabels(native:gsub(":42:",":43:"),bn,ChatTypeInfo.BN_WHISPER.id,false,101)==bnLink:gsub(":42:",":43:").."BattleTag|h: "..body)
-- The live client can show the desktop app as the primary game and use an
-- opaque account-name token in the native hyperlink.
local oldFriendIndex=BNGetFriendIndex
local oldPlayerInfo=GetPlayerInfoByGUID
local mage={isOnline=true,clientProgram="WoW",characterName="Mage",playerGuid="Player-1-123"}
GetPlayerInfoByGUID=function(guid)
  if guid==mage.playerGuid then return "Mage","MAGE","Human","Human",2,"Mage Player","Forever" end
end
local app={isOnline=true,clientProgram="App"}
local account={bnetAccountID=42,battleTag="BattleTag#1234",gameAccountInfo=app}
local sessions={app,mage}
C_BattleNet={GetAccountInfoByID=function(id,guid) assert(id==42 and guid==nil);return account end,
  GetFriendNumGameAccounts=function(index) assert(index==7);return #sessions end,
  GetFriendGameAccountInfo=function(index,i) assert(index==7);return sessions[i] end}
BNGetFriendIndex=function(id) assert(id==42);return 7 end
assert(whispers:ConversationName({chatType="BN_WHISPER",chatTarget=42})=="Mage Player")
assert(whispers:ConversationLabel({chatType="BN_WHISPER",chatTarget=42})=="Mage Player")
local tokenLink="|HBNplayer:|Kq9|k:42:103:WHISPER:0|h"
local tokenNative=tokenLink.."[|Kq9|k]|h whispers: "..body
filters.CHAT_MSG_BN_WHISPER(nil,"CHAT_MSG_BN_WHISPER",body,"|Kq9|k",nil,nil,nil,nil,nil,nil,nil,nil,103,mage.playerGuid,42)
assert(TP:CompactMessageLabels(tokenNative,bn,ChatTypeInfo.BN_WHISPER.id,false,103)==tokenLink.."Mage Player|h: "..body)
local receiptName=TP:BattleNetReceiptName(tokenNative,103)
assert(receiptName=="Mage Player")
local oldRealm,oldProject,oldFavorites=GetNormalizedRealmName,WOW_PROJECT_ID,Core.db.char.whisperFavorites
GetNormalizedRealmName=function()return "Forever"end
WOW_PROJECT_ID=1
bn.chatTarget=42;bn.GetName=function() return "SyntheticBN" end
local record={verifiedAccountID=42}
whispers.records[bn]=record
local favorites={["mage player"]=true}
Core.db.char.whisperFavorites=favorites
local args=notificationArgs(bn,tokenNative,103)
assert(args.battleNetCharacterKey=="mage player-forever","native receipt dropped verified character key")
assert(whispers:IsNotificationFavorite(bn,args) and not whispers:IsFavorite(bn))
assert(not whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative,103,{[11]=103,[13]=43})))
assert(not whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative,103,{[11]=secret,[13]=42})))
assert(not whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative,103,secret)))
assert(not whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative,103,nil,"CHAT_MSG_BN_WHISPER_INFORM")))
local wrongLine=notificationArgs(bn,tokenNative:gsub(":103:",":104:"),103)
assert(not wrongLine.battleNetCharacter and not whispers:IsNotificationFavorite(bn,wrongLine))
assert(not whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative:gsub(":42:",":43:"),103)))
favorites["mage player"]=nil;favorites.mage=true
assert(not whispers:IsNotificationFavorite(bn,args))
favorites["mage player-forever"]=true
assert(whispers:IsNotificationFavorite(bn,args))
assert(not whispers:IsNotificationFavorite(bn,{battleNetCharacter=receiptName}))
record.verifiedAccountID=99
assert(not whispers:IsNotificationFavorite(bn,args))
record.verifiedAccountID=42
record.favorite=true
assert(whispers:IsNotificationFavorite(bn,nil))
record.favorite=nil
local function checkReceipt(id,guid)
  TP:RememberBattleNetSender(id,42,guid)
  return whispers:IsNotificationFavorite(bn,notificationArgs(bn,tokenNative:gsub(":103:",":"..id..":"),id))
end
mage.realmName="Elsewhere";assert(not checkReceipt(106,mage.playerGuid))
mage.realmName="Forever";mage.wowProjectID=2;assert(not checkReceipt(107,mage.playerGuid))
mage.wowProjectID=1;assert(not checkReceipt(108,secret))
mage.realmName=secret;assert(not checkReceipt(109,mage.playerGuid));mage.realmName="Forever"
assert(checkReceipt(112,nil),"unique WoW session was ignored")
do
  local guid=mage.playerGuid
  mage.playerGuid=nil;mage.characterName="Mage Player";mage.wowProjectID=nil
  assert(not checkReceipt(121,nil),"name and realm alone borrowed a star from an unknown WoW project")
  mage.wowProjectID=1
  assert(checkReceipt(122,nil),"exact name and realm in the current WoW project lost the star")
  mage.playerGuid=guid;mage.characterName="Mage";mage.wowProjectID=nil
  assert(checkReceipt(123,nil),"verified local player lookup should work without a presence project")
  mage.wowProjectID=1
end
do
  local other={isOnline=true,clientProgram="WoW",characterName="Other Alt",playerGuid="Player-1-456",realmName="Forever",wowProjectID=1}
  account.gameAccountInfo=other
  assert(not checkReceipt(124,nil),"conflicting active WoW characters supplied a favorite")
  assert(checkReceipt(125,mage.playerGuid),"a verified receipt could not disambiguate active characters")
  other.characterName="Mage Player"
  assert(not checkReceipt(126,nil),"same label masked two different player GUIDs")
  other.characterName=secret
  assert(not checkReceipt(127,nil),"concealed primary character accepted the enumerated favorite")
  account.gameAccountInfo=mage
  assert(checkReceipt(128,nil),"agreeing primary and enumerated characters lost the favorite")
  account.gameAccountInfo=app
end
C_BattleNet.GetAccountInfoByGUID=function()return {bnetAccountID=99}end
C_BattleNet.GetGameAccountInfoByGUID=function()return mage end
assert(not checkReceipt(115,mage.playerGuid),"conflicting account accepted via friend index")
account.gameAccountInfo=mage
assert(not checkReceipt(120,mage.playerGuid),"conflicting account accepted via primary session")
account.gameAccountInfo=app
C_BattleNet.GetAccountInfoByGUID=nil;C_BattleNet.GetGameAccountInfoByGUID=nil
local lookup=GetPlayerInfoByGUID
-- Forever reports an empty normalized realm for a local player GUID.
GetPlayerInfoByGUID=function()return nil,nil,nil,nil,nil,"Mage Player",""end
mage.realmName=nil
assert(checkReceipt(116,mage.playerGuid),"same-realm GUID lost its local favorite")
assert(checkReceipt(117,""),"one verified session with no player GUID was ignored")
mage.realmName="Elsewhere"
assert(not checkReceipt(118,mage.playerGuid),"foreign realm overrode the local GUID")
mage.realmName="Forever"
assert(not checkReceipt(119,"not-a-guid"),"invalid GUID was treated as absent")
GetPlayerInfoByGUID=function()return nil,nil,nil,nil,nil,"Other Alt","Forever"end
mage.characterName="Mage Player"
assert(not checkReceipt(113,mage.playerGuid),"conflicting GUID lookup supplied a favorite")
mage.characterName="Mage";GetPlayerInfoByGUID=lookup
sessions[3]={isOnline=true,clientProgram="WoW",characterName=secret}
assert(not checkReceipt(114,nil),"private second WoW session was treated as absent")
assert(TP:BattleNetReceiptName(tokenNative,nil)==receiptName,"native link line ID did not recover the receipt observation")
assert(TP:CompactMessageLabels("BattleTag whispers: "..body,bn,ChatTypeInfo.BN_WHISPER.id,false,nil,{battleNetCharacter=receiptName})=="Mage Player: "..body)
sessions[3]={isOnline=true,clientProgram="WoW",characterName="Other Alt",playerGuid="Player-1-456"}
assert(not checkReceipt(110,nil) and not checkReceipt(111,"Player-1-999"))
assert(whispers:IsNotificationFavorite(bn,args),"later presence changed the receipt")
whispers.records[bn]=nil
GetNormalizedRealmName,WOW_PROJECT_ID,Core.db.char.whisperFavorites=oldRealm,oldProject,oldFavorites
assert(whispers:ConversationName({chatType="BN_WHISPER",chatTarget=42})=="BattleTag","ambiguous WoW sessions guessed a character")
TP:RememberBattleNetSender(104,42,mage.playerGuid)
TP:RememberBattleNetSender(105,42,"Player-1-999")
assert(TP.battleNetSenders[104].name=="Mage Player" and not TP.battleNetSenders[105].name)
-- A GUID lookup can identify a secondary game even without a friend index.
BNGetFriendIndex=nil
C_BattleNet.GetAccountInfoByGUID=function() return account end
C_BattleNet.GetGameAccountInfoByGUID=function(guid) if guid==mage.playerGuid then return mage end end
assert(whispers:BattleNetCharacterName(42,mage.playerGuid)=="Mage Player")
C_BattleNet.GetAccountInfoByGUID=function()return {bnetAccountID=99}end
assert(not whispers:BattleNetCharacterName(42,mage.playerGuid),"a different account supplied the character label")
assert(TP:CompactMessageLabels(tokenNative,bn,ChatTypeInfo.BN_WHISPER.id,false,103)==tokenLink.."Mage Player|h: "..body)
BNGetFriendIndex=oldFriendIndex
GetPlayerInfoByGUID=oldPlayerInfo
C_BattleNet={GetAccountInfoByID=function()
  return {battleTag="BattleTag#1234",gameAccountInfo={isOnline=true,clientProgram="App",characterName="Unknown"}}
end}
assert(whispers:ConversationName({chatType="BN_WHISPER",chatTarget=42})=="BattleTag")
TP:RememberBattleNetSender(102,42)
assert(TP:CompactMessageLabels(native,bn,ChatTypeInfo.BN_WHISPER.id,false,102)==bnLink.."BattleTag|h: "..body)
C_BattleNet=accountLookup
ChatFrameUtil=oldChatUtil
assert(TP:CompactMessageLabels("[Guild] "..sender..": "..body,{roomId="guild"},40)==sender..": "..body)
assert(TP:CompactMessageLabels("[Party] "..sender..": "..body,{roomId="party"},41)==sender..": "..body)
assert(TP:CompactMessageLabels("[Guild] "..sender..": "..body,{},40)=="[Guild] "..sender..": "..body,"General lost channel context")
assert(TP:CompactMessageLabels("system notice",whisper,ChatTypeInfo.WHISPER.id)=="system notice")
CHAT_WHISPER_GET="%s murmure : "
assert(TP:CompactMessageLabels("[Player] murmure : "..body,whisper,ChatTypeInfo.WHISPER.id)=="Player: "..body,"localized sender template failed")
assert(TP:CompactMessageLabels("[Party] [Plain Player]: "..body,{roomId="party"},41)=="[Plain Player]: "..body,"plain native Party header survived")
assert(TP:CompactMessageLabels("|cff40ff40[Guild]|r [Plain Player]: "..body,{roomId="guild"},40)=="|cff40ff40|r [Plain Player]: "..body,"plain colored Guild header survived")
local decorated="|cff40ff40|Hchannel:GUILD|h[Guild]|h|r "..sender..": "..body
local compact=TP:CompactMessageLabels(decorated,{roomId="guild"},40)
assert(not compact:find("|Hchannel:",1,true) and compact:find(sender,1,true) and compact:find(body,1,true),"decorated channel prefix survived")
local flat="|cff40ff40[Guild]|r "..sender..": "..body
compact=TP:CompactMessageLabels(flat,{roomId="guild"},40)
assert(compact=="|cff40ff40|r"..sender..": "..body,"flattened colored prefix survived")
Core.Components.WindowManager=previous
""")


lua.execute("""
local wm=Core.Components.WindowManager
local custom=CUSTOM_CLASS_COLORS
CUSTOM_CLASS_COLORS={MAGE={r=.2,g=.4,b=.6}}
local text="|Hplayer:Class Person:123|h[Class Person]|h: Class Person said |Hitem:1|h[Item]|h"
local colored=TP:ColorPersonNames(text,{sender="Class Person",classFile="MAGE"})
assert(colored=="|Hplayer:Class Person:123|h|cff336699[Class Person]|r|h: Class Person said |Hitem:1|h[Item]|h","class coloring altered payload/body")
assert(TP:ColorPersonNames("Unknown: Class Person") == "Unknown: Class Person")
assert(TP:ColorPersonNames("[2026-11-17 12:30] [Guild] Class Person: body",{sender="Class Person",classFile="MAGE"}):find("|cff336699Class Person|r",1,true))
assert(TP:ColorPersonNames("[Whisper to Class Person] hi",{sender="Class Person",classFile="MAGE"}):find("|cff336699Class Person|r",1,true))
assert(wm:FormatPersonName("Unknown",{classFile="NOT_A_CLASS"})=="Unknown")
CUSTOM_CLASS_COLORS=custom
""")
print("Shared name colors passed: saved class tokens, custom palette, native link payloads, plain/datestamped headers, unknown fallback and unchanged message bodies.")
