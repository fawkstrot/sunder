"""Member activity uses only local, attributed records."""
from work.guild_fixture import lua, root

lua.execute("""
-- A scan can fill the same visible row with a new member who took the old
-- character name. Never send a held action to the replacement.
local get=GetGuildRosterInfo
local function refresh(guid)
  function GetGuildRosterInfo(i)
    if i~=1 then return get(i) end
    local member={get(i)}
    member[17]=guid
    return unpack(member,1,17)
  end
  G:RefreshRoster();drain()
  local row=assert(G.rows[1])
  assert(row:IsVisible() and row.member.guid==guid and G:IsCurrentMember(row.member))
  return row
end
local row=refresh("Player-Test-A")
local pin,star=row.pinControl,row.favoriteButton
local function down(c)c:GetScript("OnMouseDown")(c,"LeftButton")end
local function click(c)c:GetScript("OnClick")(c,"LeftButton")end
down(pin);assert(refresh("Player-Test-B")==row);click(pin)
assert(not G:IsMemberPinned(row.member),"held pin landed on replacement member")
down(star);assert(refresh("Player-Test-C")==row);click(star)
assert(not G:IsMemberFavorite(row.member),"held favorite landed on replacement member")
local selected=G.selectedMember
down(row);assert(refresh("Player-Test-D")==row);click(row)
assert(G.selectedMember==selected and not G.infoMode,"held card opened for replacement member")
down(row);row:Hide();row:Show();click(row)
assert(G.selectedMember==selected and not G.infoMode,"retired row accepted a held click")
down(pin);assert(refresh("Player-Test-D")==row);click(pin)
assert(G:IsMemberPinned(row.member),"unchanged roster cancelled a deliberate click")
down(pin);click(pin)
GetGuildRosterInfo=get
G:RefreshRoster();drain()
""")

lua.execute("""
T={};Copy={};TP={};Core.Libs=Core.Libs or {}
local get=Core.GetModule
function Core:GetModule(name,...)
 if name=="TextProcessing" then return TP end
 if name=="TradeChat" then return T elseif name=="ChatCopy" then return Copy end
 return get(self,name,...)
end
function RegionalUniqueNamesEnabled() return true end
function GetTime() return 1000 end
function GetServerTime() return 5000 end
""")
for module in ("Whitelist", "Modules/TradeBoard", "Modules/ChatCopy", "Modules/TextProcessing", "Modules/GuildActivity"):
    lua.execute((root / (module + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)

lua.execute(r"""
local member=assert(G.memberByName["zara ember"])
local function card()
 local out={}
 if G.AddMemberActivity then
   G:AddMemberActivity(member,function(_,value) out[#out+1]=value end)
 end
 return table.concat(out,"\n")
end
local lines={}
Core.db.char.guildRoomHistory={key=G.currentGuild,lines=lines}
local function add(body,sender)
 local line={body,1,1,1,sender=sender,typeID=40,receivedAt=4880,own=false}
 lines[#lines+1]=line
 return line
end
add("[Zara Ember]: first","Zara Ember")
add("[Guild] |Hplayer:Zara Ember-Forever:33|h[Zara Ember]|h: |Hitem:7|h[Ore]|h","Zara Ember-Forever")
add("secret","Zara Ember-Other")
add("secret","Zara Stone")
add("Zara Ember said secret")
add("[Bob Stone]: |Hplayer:Zara Ember:42|h[Zara Ember]|h secret","Zara Ember")
add("Bob Stone: secret","Zara Ember")
add("secret","Zara Ember").typeID=41
add("secret","Zara Ember").own=true
add("|Kprivate|k secret","Zara Ember")
add("restricted","Zara Ember")
function canaccessvalue(v) return v~="restricted" end
local board=Core.Components.NewTradeBoard()
T.tradeBoard=board
Core.db.profile.tradeChat={enabled=true}
board:Observe("Zara Ember-Other","b","WTS secret",960)
board:Observe("Zara Ember","a","WTS expired",0)
local seller=assert(board:Observe("Zara Ember-Forever","a","WTS cloth",940))
local output=card()
assert(output:find("%[Ore%].*first") and output:find("2m"),"missing attributed recent Guild excerpts")
assert(output:find("WTS cloth") and not output:find("expired"),"missing active Trade or retained expired offer")
assert(not output:find("secret") and not output:find("restricted") and not output:find("|"),output)
gp.remember=false
assert(not card():find("first"))
board:SetHidden(seller.key,true)
assert(card()=="")
board:SetHidden(seller.key,false)
Core.db.profile.tradeChat.enabled=false
assert(card()=="")
gp.remember=true
Core.db.char.guildRoomHistory.key="Other@Forever"
assert(card()=="")
Core.db.char.guildRoomHistory.key=G.currentGuild
add("[Zara Ember]: latest","Zara Ember")
assert(card():find("latest"))
roster[1][1]="Zara Ember-Other"
assert(card()=="")
roster[1][1]="Zara Ember"
Core.db.char.guildRoomHistory=nil
assert(card()=="")
Core.db.profile.tradeChat.enabled=true
function GetTime() return 2000 end
assert(card()=="")
""")

lua.execute(r"""
local person=G.memberByName["zara ember"]
local saved={key=G.currentGuild,lines={}}
Core.db.char.guildRoomHistory=saved
local line={"[Zara Ember]: original",sender=person.name,typeID=40,own=false}
saved.lines[1]=line
T.tradeBoard:Observe(person.name,"a","WTS fresh",1910)
assert(T.tradeBoard:Observe(person.name,"a","Thanks for the reply",1990))
local expiry
function C_Timer.NewTimer(delay,callback)
 expiry={delay=delay,callback=callback,Cancel=function(self)self.cancelled=true end}
 return expiry
end
G:ShowMemberCard(person)
function visibleGuildCardText()
 local p=G.infoDrawer
 local entries={p.body:GetText()}
 for _,label in ipairs(p.activityLabels or {}) do
   if label:IsVisible() then entries[#entries+1]=label:GetText() end
 end
 return table.concat(entries," ")
end
local text=visibleGuildCardText
local p=G.infoDrawer
assert(p.activityLabels and #p.activityLabels==5,"activity headings, timestamps and posts need separate typography")
local guild,_,trade,age,post=unpack(p.activityLabels)
assert(guild:GetText()=="Recent guild messages" and trade:GetText()=="Recent Trade offers")
assert(guild.points.TOPLEFT.y<=-p.body:GetHeight()-10 and trade.points.TOPLEFT.y<guild.points.TOPLEFT.y)
assert(select(2,age:GetFont())<select(2,post:GetFont()) and post.points.TOPLEFT.x>=age:GetWidth()+4)
assert(p.child:GetHeight()>=post:GetHeight()-post.points.TOPLEFT.y)
assert(text():find("original") and text():find("WTS fresh"),text())
assert(expiry and expiry.delay==810)
line[1]="[Zara Ember]: next arrival"
G:MemberActivityChanged("Zara Ember-Other");drain()
assert(not text():find("next arrival"))
G:MemberActivityChanged("Zara Ember-Forever");drain()
assert(text():find("next arrival"))
function GetTime() return 2810 end
expiry.callback()
assert(not text():find("WTS fresh") and not text():find("Thanks for the reply"))
assert(T.tradeBoard:Seller(person.key,GetTime()),"reply expired with the offer")
assert(not trade:IsShown() and not age:IsShown() and not post:IsShown(),"stale activity labels")
line[1]="[Zara Ember]: no longer allowed"
C_FriendList={IsIgnored=function() return true end}
G:MemberActivityChanged();drain()
assert(not text():find("no longer allowed"))
C_FriendList.IsIgnored=function() return nil end
G:MemberActivityChanged();drain()
assert(not text():find("no longer allowed"),"uncertain ignore state leaked messages")
C_FriendList.IsIgnored=function() return false end
T.tradeBoard:Observe(person.name,"a","WTS again",2800)
G:MemberActivityChanged(person.key);drain()
assert(text():find("WTS again"))
G:CloseGuildInfo()
assert(expiry.cancelled)
""")

lua.execute(r"""
local person=G.memberByName["zara ember"]
G:ShowMemberCard(person)
local text=visibleGuildCardText
assert(text():find("WTS again"))
T.tradeBoard:Remove(person.key)
G:MemberActivityChanged("new advertiser");drain()
assert(not text():find("WTS again"),"eviction left stale card")
T.tradeBoard:Observe(person.name,"a","WTS recent",2801)
T.disabled=true
G:MemberActivityChanged();drain()
assert(not text():find("WTS recent"))
T.disabled=nil
local line=Core.db.char.guildRoomHistory.lines[1]
line[1]="unrelated |Hplayer:Zara Ember:13|h[Zara Ember]|h secret"
G:MemberActivityChanged();drain()
assert(not text():find("secret"))
local original=GetGuildRosterInfo
function GetGuildRosterInfo(i)
 if i==1 then return person.name,nil,nil,nil,nil,nil,nil,nil,true,nil,nil,nil,nil,nil,nil,nil,"b" end
 return original(i)
end
person.guid="b"
G:ShowMemberCard(person)
assert(G:IsCurrentMember(person) and not text():find("WTS recent"))
C_FriendList.IsIgnoredByGuid=function() return true end
line[1]="[Zara Ember]: blocked"
G:MemberActivityChanged();drain()
assert(not text():find("blocked"))
""")

lua.execute(r"""
C_FriendList.IsIgnoredByGuid=function() return false end
local line=Core.db.char.guildRoomHistory.lines[1]
line[1]="[12:34] [Guild] [Zara Ember]: timestamped"
G:MemberActivityChanged();drain()
assert(visibleGuildCardText():find("timestamped"),"lost timestamped sender")
G.historyScheduled=true
G:MemberActivityChanged()
C_Timer.After(.2,function()
  line[1]="[Zara Ember]: second arrival"
  G.historyScheduled=nil
end)
drain()
assert(visibleGuildCardText():find("second arrival"),"missed pending recall write")
""")

lua.execute(r"""
local frame=G.frame
G.frame=nil
CHAT_GUILD_GET="[Guild] %s: "
for i=1,4 do
 assert(G:RecordClosedMessage("retained "..i,"Zara Ember-Forever",i,"b"))
end
G.frame=frame
G:RefreshGuildInfo()
local text=visibleGuildCardText()
assert(text:find("retained 4.*retained 3.*retained 2") and not text:find("retained 1"))
local p=G.infoDrawer
local board=T.tradeBoard
board:Remove("zara ember")
for i=0,3 do
 assert(board:Observe("Zara Ember","b","WTS offer "..i.." "..string.rep("silver ",12),2802+i))
end
assert(board:Observe("Zara Ember","b","Thanks for the reply",2806))
G.room.hub:SetSize(348,245)
Core.db.profile.messageFontSize=18
G.room:LayoutHub()
assert(#p.activityLabels==14 and p.activityLabels[8]:GetText()=="Recent Trade offers")
local last=p.activityLabels[14]
assert(last:IsVisible() and last:GetText():find("offer 1"))
assert(last:GetHeight()-last.points.TOPLEFT.y<=p.child:GetHeight())
assert(p.child:GetHeight()>p.scroll:GetHeight(),"short member card should scroll")
p.scroll:GetScript("OnMouseWheel")(p.scroll,-100)
assert(last:GetHeight()-last.points.TOPLEFT.y-p.scroll:GetVerticalScroll()<=p.scroll:GetHeight(),"last offer clipped at bottom")
assert(p.viewport.points.BOTTOMRIGHT.y>=p.whisper:GetHeight()+p.whisper.points.BOTTOMLEFT.y+4,"footer overlaps viewport")
assert(p.scroll:GetVerticalScroll()>0 and p.whisper:IsVisible() and p.favorite:IsVisible())
G:RefreshGuildInfo()
assert(p.activityLabels[14]==last and p.scroll:GetVerticalScroll()>0,"refresh lost activity or scroll")
G:ShowGuildInfo()
for _,label in ipairs(p.activityLabels)do assert(not label:IsShown(),"activity escaped into Overview") end
""")

lua.execute(r"""
local frame=G.frame
G.frame=nil
local old=assert(G:RecordClosedMessage("OLD-IDENTITY","Zara Ember",1,"Player-1-CAFE"))
local new=assert(G:RecordClosedMessage("CURRENT-IDENTITY","Zara Ember",2,"b"))
local blocked=assert(G:RecordClosedMessage("PRIVATE","Zara Ember",3,"restricted"))
local missing=assert(G:RecordClosedMessage("NO-GUID","Zara Ember",4,nil))
assert(blocked[1]:find("PRIVATE") and not blocked.guid and not old.guid and not new.guid)
G.frame=frame
local person=G.memberByName["zara ember"]
assert(person.guid=="b" and G:IsCurrentMember(person))
local failures={}
local function check(label)
 G:ShowMemberCard(person)
 local text=visibleGuildCardText()
 if not text:find("CURRENT%-IDENTITY") or text:find("OLD%-IDENTITY") then failures[#failures+1]=label end
end
check("closed Guild message crossed character identities")
assert(not visibleGuildCardText():find("PRIVATE"),"restricted closed GUID allowed attribution")
assert(visibleGuildCardText():find("NO%-GUID"),"absent GUID blocked full name fallback")
frame.history={};G.restoredFrame=nil
G:RestoreHistory();drain();G:SaveHistory()
check("backfill lost sender evidence")
assert(not visibleGuildCardText():find("PRIVATE"),"restricted GUID lost on replay")
local read=frame.GetMessageInfo
frame.history={{text="OLD-IDENTITY"},{text="CURRENT-IDENTITY"},{text="https://example.test:8080/raid"}}
function frame:GetMessageInfo(i)
 local value=self.history[i].text
 return value,1,1,1,40,0,99,"CHAT_MSG_GUILD",{value,"Zara Ember-Forever",[11]=100+i,[12]=i==1 and "Player-1-CAFE" or "b"}
end
G:SaveHistory()
check("open Guild message crossed character identities")
assert(#failures==0,table.concat(failures,", "))
assert(visibleGuildCardText():find("https://example.test:8080/raid",1,true),"colon stripped from attributed body")
for _,line in ipairs(Core.db.char.guildRoomHistory.lines) do
 assert(not line.guid and not line.senderGuid)
end
frame.GetMessageInfo=read
""")

lua.execute("""
-- The drawer reuses its controls. A delayed release must not select a
-- different recipient, even when the new card also has a valid member.
local a,b=assert(G.memberByName["zara ember"]),assert(G.memberByName["bob stone"])
local p=G.infoDrawer
local whisper,invite,group=W.OpenSavedFavorite,InviteUnit,IsInGroup
local recipient
function W:OpenSavedFavorite(who) recipient=who.target end
function InviteUnit(name) recipient=name end
function IsInGroup()return false end
local function press(button)
  local down=button:GetScript("OnMouseDown")
  if down then down(button,"LeftButton") end
end
local function release(button)button:GetScript("OnClick")(button,"LeftButton")end
for _,button in ipairs({p.whisper,p.invite}) do
  recipient=nil
  G:ShowMemberCard(a);press(button)
  G:ShowMemberCard(b);release(button)
  assert(not recipient,"held card click transferred to another guildmate")
  press(button);p:Hide();release(button)
  assert(not recipient,"hidden card allowed a contact")
  p:Show();press(button);p:Hide();p:Show();release(button)
  assert(not recipient,"reopening restored an old card click")
  press(button);G:RefreshGuildInfo();release(button)
  assert(recipient==b.name,"ordinary same-card refresh blocked a deliberate contact")
end
G:ShowMemberCard(a);press(p.favorite)
G:ShowMemberCard(b)
local before=G:IsMemberFavorite(b)
release(p.favorite)
assert(before==G:IsMemberFavorite(b),"held card click changed another favorite")
W.OpenSavedFavorite,InviteUnit,IsInGroup=whisper,invite,group
G:ShowMemberCard(a)
""")

lua.execute(r"""
local saved=Core.db.char.guildRoomHistory
local line={"[Zara Ember]: hidden claim",typeID=40,sender="Zara Ember"}
local receipt={sender="Zara Ember"}
G:TrackActivitySender(line,nil,"CHAT_MSG_GUILD",{[2]="Zara Ember",[12]="restricted"})
G:BindRestoredActivity(line,receipt)
local copy=clone(line)
G:TrackActivitySender(copy,receipt,nil,nil)
saved.lines={copy,{"https://example.test:8080",typeID=40,sender="Zara Ember"}}
G:RefreshGuildInfo()
local text=visibleGuildCardText()
assert(not text:find("hidden claim"),"replay discarded restricted sender evidence")
assert(text:find("https://example.test:8080",1,true),"URL treated as sender header")
""")

lua.execute(r"""
local person=G.memberByName["zara ember"]
local frame=G.frame
G.frame=nil
Core.db.profile.messageBlacklistEnabled=true
Core.db.profile.messageBlacklist="blocked"
local hidden=assert(G:RecordClosedMessage("WTS ||cnblocked: item",person.name,20,person.guid))
assert(TP:IsMessageBlacklisted(hidden[1]))
assert(G:RecordClosedMessage("WTS |cnIQ2:|Hitem:7|h[Ore]|h|r",person.name,21,person.guid))
assert(G:RecordClosedMessage("Keep ||Tliteral||t in text",person.name,22,person.guid))
G.frame=frame
G:ShowMemberCard(person)
local text=visibleGuildCardText()
assert(not text:find("blocked"),"escaped phrase returned on the member card")
assert(text:find("WTS [Ore]",1,true) and not text:find("cnIQ2"),"named color leaked on the card")
assert(text:find("Keep ||Tliteral||t in text",1,true),"typed pipes turned into active markup")
assert(hidden[1]:find("||cnblocked",1,true),"card filtering rewrote the saved message")
frame.history={{text="Keep ||Tliteral||t in text",typeID=40}}
local read=frame.GetMessageInfo
function frame:GetMessageInfo(i)
 local value=self.history[i].text
 return value,1,1,1,40,0,99,"CHAT_MSG_GUILD",{value,"Zara Ember-Forever",[11]=100+i,[12]=person.guid}
end
G:SaveHistory();drain()
assert(visibleGuildCardText():find("Keep ||Tliteral||t in text",1,true))
frame.history[1].text="someone else"
function frame:GetMessageInfo(i)
 local value=self.history[i].text
 return value,1,1,1,40,0,99,"CHAT_MSG_GUILD",{value,"Ada Stone",[11]=100+i,[12]="c"}
end
G:MemberActivityChanged("Ada Stone")
G:SaveHistory();drain()
assert(not visibleGuildCardText():find("literal"),"native recall evicted the line but the card retained it")
frame.GetMessageInfo=read
-- Only the currently visible Activity pane needs the updated link.
local runs=0
G.infoMode,G.infoTab="guild","activity"
function G:RefreshGuildDashboard()runs=runs+1 end
for i=1,100 do G:MemberActivityChanged("Zara Ember") end
drain()
assert(runs==1,"trade offers did not coalesce into a visible Activity update")
G:GuildOffersChanged();drain()
assert(runs==2,"expiry missed Activity")
G:GuildOffersChanged()
G.infoTab="overview";drain()
assert(runs==2,"deferred update leaked into Overview")
""")
