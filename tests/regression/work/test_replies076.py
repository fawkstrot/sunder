exec(open('work/test_history075.py',encoding='utf-8').read())
source=root.joinpath('Modules/TextProcessing.lua').read_text(encoding='utf-8')
style=source[source.index('function TP:SenderDetails'):source.index('function TP:ProcessText(')]
lua.execute('TP={};canaccessvalue=_G.canaccessvalue;ChatTypeInfo.WHISPER_INFORM={id=80};ChatTypeInfo.BN_WHISPER_INFORM={id=81}')
lua.execute(style)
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
assert(TP:BattleNetReceiptName(tokenNative,nil)==receiptName,"native link line ID did not recover the receipt observation")
assert(TP:CompactMessageLabels("BattleTag whispers: "..body,bn,ChatTypeInfo.BN_WHISPER.id,false,nil,{battleNetCharacter=receiptName})=="Mage Player: "..body)
sessions[3]={isOnline=true,clientProgram="WoW",characterName="Other Alt",playerGuid="Player-1-456"}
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
