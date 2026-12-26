"""Trade's clipped, pooled board on the shared chat UI fixture."""
from work.guild_fixture import lua, root

lua.execute("""
T={room=G.room}
local modules={TradeChat=T,TextProcessing={},ChatCopy={},Hyperlinks={}}
vars[2].ACTIONS=vars[2].ACTIONS or {}
vars[2].EVENTS=vars[2].EVENTS or {}
local previous=Core.GetModule
function Core:GetModule(name,...) return modules[name] or previous(self,name,...) end
function T:GetBoard() return self.board end
function T:IsTradeOpen()return true end
function T:TradeChannelStatus() return self.status or "joined" end
function UnitGUID(unit) if unit=="player" then return "Player-1-99" end end
function GetUnitName(unit) if unit=="player" then return "Other Hero" end end
function RegionalUniqueNamesEnabled()return true end
local m=getmetatable(UIParent).__index
function m:SetFocus() self.focus=true end
function m:SetTexture(path) self.texturePath=path end
function resize(w,h)
 T.room.hubContent:SetSize(w,h)
 T:LayoutTradeBoard()
end
function click(b) b:GetScript("OnClick")(b,"LeftButton") end
function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
""")
for path in ("Whitelist", "Modules/TextProcessing", "Modules/Hyperlinks", "Modules/TradeTools", "Modules/TradeArrival", "Modules/TradeActions", "Modules/TradeInput", "Modules/TradeView"):
    lua.execute((root / (path + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
Core:GetModule("Hyperlinks"):OnInitialize()
assert(T.LayoutTradeBoard,"Missing Trade board surface")
local b={list={}}
T.board=b
function b:Rows()return self.list end
function b:Seller(k) return self[k] end
function b:HiddenCount()return 0 end
function b:add(name)
 local p={display="WTS ore 8g",tags={sell=true},items={},count=1,last=GetTime()}
 local s={name=name,key=name,posts={p}}
 self[name]=s
 table.insert(self.list,1,{seller=s,post=p})
 return s,p,"new"
end
for n=1,20 do b:add("Seller "..string.char(64+n)) end
resize(560,245)
v=T.tradeView
local row=v.rows[1]
assert(v.scroll:GetHeight()>=4*row:GetHeight() and #v.rows<12 and v.scroll.clipsChildren)
assert(v.scroll:GetHeight()%row:GetHeight()<1,"short window shows a cut-off offer")
assert(row.seller.name=="Seller T" and row.pitch:GetText()=="WTS ore 8g")
local wm=Core.Components.WindowManager
assert(wm.FitPlainLabel,"missing measured preview")
local sample=row:CreateFontString()
local run="é星é星é星é星é星é星"
for width=1,225 do
 wm:FitPlainLabel(sample,run,width)
 assert(sample:GetStringWidth()<=width)
 local shown=sample:GetText()
 if shown~="" and shown~=run then
  assert(shown:sub(-3)=="…" and run:sub(1,#shown-3)==shown:sub(1,-4))
  assert((#shown-3)%5==0 or (#shown-3)%5==2,"truncated UTF-8")
 end
end
wm:FitPlainLabel(sample,"WTS |Hfake",400)
assert(sample:GetText()=="WTS ||Hfake","literal pipe became markup")
wm:FitPlainLabel(sample,"WTS ore 123456g",98)
assert(sample:GetText()=="WTS ore…","truncated price looks like a different price")
local original=T.WhisperTradeSeller
function T:WhisperTradeSeller() error("redirected a held press") end
press(row)
b[row.seller.key]=nil;table.remove(b.list,1)
T:TradeBoardChanged(b:add("Another Seller"))
drain();click(row)
T.WhisperTradeSeller=original
assert(not v.detail,"recycled press opened a different seller")
resize(680,430)
assert(v.scroll:GetHeight()>=8*row:GetHeight())
assert(v.scroll:GetHeight()%row:GetHeight()<1,"normal window shows a cut-off offer")
""")
lua.execute((root / "Modules/TradeBoard.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local clock=70 -- the arrival checks advance to 100 before the expiry cases
function GetTime()return clock end
-- Separate the controlled receipt clock from drain()'s short batching queue.
local deadlines={}
function C_Timer.NewTimer(delay,run)
 local timer={due=clock+delay,run=run}
 deadlines[timer]=true
 function timer:Cancel() deadlines[self]=nil end
 return timer
end
local function advanceTradeClock(seconds)
 clock=clock+seconds
 local due={}
 for timer in pairs(deadlines) do if timer.due<=clock then due[#due+1]=timer end end
 for _,timer in ipairs(due) do
  if deadlines[timer] then deadlines[timer]=nil; timer.run() end
 end
 for _,r in ipairs(v.rows) do
  local run=r:GetScript("OnUpdate")
  if run then run(r,seconds) end
 end
end
local b=Core.Components.NewTradeBoard()
T.board=b
v.list={}
function send(name,text)
 local s,p,k,previous=b:Observe(name,nil,text,clock)
 assert(s)
 T:TradeBoardChanged(s,p,k,previous)
 return s,p
end
function query(text)
 v.search:SetText(text);v.search:GetScript("OnTextChanged")(v.search,true)
end
-- A board with no readable channel status explains General when space
-- permits. At minimum size the explanation must fit above the bottom rim.
do
 local profile=Core.db.profile
 local oldPad,oldTitle=profile.bodyPadding,profile.windowTitleFontSize
 local oldMember,oldMessage=profile.memberListFontSize,profile.messageFontSize
 T.status="unknown"
 profile.bodyPadding=32
 local function fits(expected)
  assert(v.empty:IsVisible() and v.empty:GetText():find(expected or "Trade"),v.empty:GetText())
  assert(v.empty:GetStringHeight()+4<=v.empty:GetHeight(),"Trade guidance clipped by compact filters")
 end
 resize(280,160)
 fits()
 profile.windowTitleFontSize,profile.messageFontSize,profile.memberListFontSize=18,20,32
 resize(344,172)
 fits()
 profile.memberListFontSize,profile.messageFontSize=10,16
 T.status="away"
 resize(288,160)
 fits()
 T.status="joined"
 resize(288,160)
 fits("Waiting")
 click(v.filters.sell)
 T:ToggleTradeAge()
 fits("sellers")
 assert(v.empty:GetText():find("5"))
 query("silk")
 fits("match")
 assert(v.query=="silk" and v.scope=="sell" and v.clear:IsVisible())
 T:ToggleTradeAge()
 click(v.clear)
 T.status="unknown"
 profile.memberListFontSize,profile.messageFontSize=32,20
 resize(680,430)
 fits()
 assert(v.empty:GetText():find("General"),"growing Trade lost its channel guidance")
 query("silk")
 assert(v.query=="silk" and v.clear:IsVisible() and v.empty:GetText():find("filters"))
 click(v.clear)
 profile.bodyPadding,profile.windowTitleFontSize=oldPad,oldTitle
 profile.memberListFontSize,profile.messageFontSize=oldMember,oldMessage
end
T.status="away"
resize(560,245)
assert(v.empty:IsVisible() and v.empty:GetText():find("Trade"))
T.status="joined"
click(v.filters.buy)
assert(v.empty:GetText():find("buyers") and v.empty:GetText():find("All"))
T:ToggleTradeAge()
assert(v.empty:GetText():find("5 minutes"))
T:ToggleTradeAge()
click(v.clear)
local link="|Hitem:19|h[Amber]|h"
for i=1,22 do send("Seller "..string.char(64+i),"WTS ore "..i.."g") end
send("Anne Vale","WTB "..link.." 8g")
local name="Elle Vale-Dawn"
local s,p=send(name,"WTS "..link.." 3g each discord.gg/Example")
send(name,"WTS ore 9g")
assert(not b:Observe(name,nil,"|Hitem:9|hBroken",clock))
drain()
assert(#v.list==24 and not v.search:HasFocus())
do
 local field=v.search
 assert(field.icon and field.icon.texturePath:find([[Sunder\\Media\\Icons\\search.tga]],1,true),
   "Trade search needs the Sunder magnifier")
 local left,right=unpack(field.textInsets)
 assert(select(4,field.icon:GetPoint())+field.icon:GetWidth()<left and field.icon:IsVisible())
 local start=select(4,field.hint:GetPoint())
 assert(start==left+4 and field.hint:GetWidth()==field:GetWidth()-start-right,
   "Trade hint needs space after the caret")
 local width=field:GetWidth()
 local function event(name)field:GetScript(name)(field)end
 local idle,fill,icon=field.underline.rgba[4],field.fill.rgba[4],field.icon.tint[1]
 assert(field.fill.rgba[1]==1 and field.fill.rgba[2]==1 and field.fill.rgba[3]==1
   and fill>=.04 and fill<.15,"Trade must use the shared light input background")
 event("OnEnter")
 local hover=field.underline.rgba[4]
 assert(idle>0 and hover>idle and field.icon.tint[1]>icon and field.fill.rgba[4]>fill and not field:HasFocus())
 field:SetFocus();event("OnEditFocusGained")
 event("OnLeave")
 local r,g,b=Core:GetModule("Whispers"):InterfaceAccent()
 assert(field.icon.tint[1]==r and field.icon.tint[2]==g and field.icon.tint[3]==b)
 assert(field.underline.rgba[4]>hover and field:GetWidth()==width and field.textInsets[1]==left)
 query("ore")
 assert(field.icon:IsVisible() and not field.hint:IsShown() and v.clear:IsVisible())
 assert(select(4,field:GetPoint())+field:GetWidth()<select(4,v.clear:GetPoint()))
 event("OnEscapePressed");event("OnEditFocusLost")
 assert(field.underline.rgba[4]==idle and not field:HasFocus() and v.query=="ore")
 click(v.clear)
 assert(field.hint:IsVisible() and field:GetWidth()==width)
 event("OnEnter");field:Hide();field:Show()
 assert(field.underline.rgba[4]==idle,"hidden search retained hover")
 field:SetFocus();event("OnEditFocusGained");event("OnEnter")
 v:Hide();v:Show()
 assert(not field:HasFocus() and field.underline.rgba[4]==idle and field.fill.rgba[4]==fill,
   "closing Trade retained search focus or hover")
 local measure=field.hint.GetUnboundedStringWidth
 function field.hint:GetUnboundedStringWidth()return self:GetText()=="Search" and 40 or 9999 end
 T:LayoutTradeBoard()
 assert(field.hint:IsVisible() and field.hint:GetText()=="Search")
 function field.hint:GetUnboundedStringWidth()return 9999 end
 T:LayoutTradeBoard()
 assert(field.icon:IsVisible() and not field.hint:IsShown(),"unfittable hint clips into other controls")
 field.hint.GetUnboundedStringWidth=measure
 T:LayoutTradeBoard()
 assert(field.hint:IsVisible() and field.hint:GetText()=="Search offers or paste an item")
end
do
 local profile=Core.db.profile
 local member,size=profile.memberListFontSize,profile.messageFontSize
 profile.memberListFontSize,profile.messageFontSize=17,17
 click(v.filters.sell)
 for height=176,252 do
   resize(336,height)
   assert(v.scroll:GetHeight()>=v.rowHeight and v.scroll:GetHeight()%v.rowHeight<1,
     "partial result on compact Selling at height "..height)
 end
 profile.memberListFontSize,profile.messageFontSize=member,size
 click(v.clear)
 resize(560,245)
end
do
 local _,wanted=send(name,"[WTB:] "..link.." 2g each")
 drain()
 click(v.filters.buy)
 assert(#v.list==2 and v.rows[1].post==wanted)
 query("amber 3g")
 assert(#v.list==0 and v.empty:IsVisible() and v.empty:GetText():find("search"))
 click(v.filters.sell)
 assert(#v.list==1 and v.rows[1].post==p and v.rows[1].meta:GetText()=="New")
 assert(not v.rows[1]:GetScript("OnUpdate"))
 b:RemovePost(s,1)
 click(v.clear)
 assert(#v.list==24 and v.rows[1].post==s.posts[1])
end
v.scroll:GetScript("OnMouseWheel")(v.scroll,-3)
local row=v.rows[1]
local anchor=row.post
b:Remove(v.list[3].seller.key)
T:LayoutTradeBoard()
assert(v.rows[1].post==anchor,"removal above viewport skipped a readable offer")
Core.db.profile.messageFontSize=18
T:LayoutTradeBoard()
assert(v.rows[1].post==anchor,"font change moved the reading anchor")
Core.db.profile.messageFontSize=13
T:LayoutTradeBoard()
local y=v.scroll:GetVerticalScroll()
local owner,shown,tips
function GameTooltip:SetOwner(button) owner=button;tips={} end
function GameTooltip:IsOwned(button) return owner==button end
function GameTooltip:Show() shown=true end
function GameTooltip:IsShown() return shown end
function GameTooltip:Hide() owner=nil;shown=false end
function GameTooltip:AddLine(text) tips[#tips+1]=text end
for i=1,100 do send("New Seller","WTS ore 99g") end
drain()
assert(v.rows[1].post==anchor and v.list[1].seller.name=="New Seller" and #v.list==24,
 "new arrivals must insert above a preserved reading anchor")
assert(not v.new and not v.buffered,"manual refresh button still owns the board")
assert(row.arrivalTimer and not row:GetScript("OnUpdate") and row.meta:GetText()=="New",
 "scrolling to a recent row should restore just its steady cue")
row:GetScript("OnEnter")(row)
assert(tips[1]==row.seller.name)
send("Another Seller","WTS ore 3g");drain()
assert(v.list[1].seller.name=="Another Seller" and shown and owner==row and tips[1]==row.seller.name,
 "inserting above a hovered row changed the tooltip")
local whisper=T.WhisperTradeSeller
local replies={}
function T:WhisperTradeSeller(seller,post) replies[#replies+1]={seller,post} end
press(row);click(row)
assert(#replies==1 and replies[1][1]==row.seller and replies[1][2]==anchor and not v.detail,
 "a primary click must whisper exactly the displayed offer once")
assert(not shown and row.count:IsVisible() and row.count:GetText()=="1 post")
assert(row.count.chevron:IsShown() and not row.count:GetFontString():IsShown(),"single post should be a quiet disclosure")
press(row.count);click(row.count)
assert(v.detail==row.seller and v.posts[1].post==anchor and #replies==1 and not v.back:IsVisible())
assert(not row.pitch:IsShown() and not row.meta:IsShown() and row.name:IsShown(),"expanded listing duplicated the selected offer")
assert(row.count.expanded and row.count.chevron:IsShown() and row.count:GetFontString():IsShown())
row.count:GetScript("OnEnter")(row.count)
assert(shown and tips[1]:find("Hide recent posts",1,true))
row.count:GetScript("OnLeave")(row.count)
assert(v.search:IsVisible() and row:IsVisible() and v.rows[2]:IsVisible() and v.scroll:GetVerticalScroll()==y+2*v.rowHeight)
assert(select(5,v.rows[2]:GetPoint())<select(5,v.posts[1]:GetPoint()),"seller history overlapped the next result")
assert(select(4,v.posts[1]:GetPoint())==20 and select(4,v.rows[2]:GetPoint())==0,
 "the next seller must return to the list edge")
press(row)
local priorProfile=Core.db.profile
Core.db.profile={}
click(row)
Core.db.profile=priorProfile
assert(#replies==1,"profile change redirected a held offer")
press(row)
press(row.count)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
click(row.count)
assert(v.match==anchor and #replies==1,"held post count opened another seller")
v.scroll:GetScript("OnMouseWheel")(v.scroll,1)
click(row)
assert(#replies==1,"recycled and rebound result accepted a stale press")
T.WhisperTradeSeller=whisper
send("Next Seller","WTS ore 7g")
drain();click(row.count)
assert(v.scroll:GetVerticalScroll()==y+3*v.rowHeight and v.rows[1].post==anchor)
do
 local place=v.scroll:GetVerticalScroll()
 local last=v.rows[math.floor(v.scroll:GetHeight()/v.rowHeight)]
 local target=last.post
 click(last.count)
 assert(v.match==target and -select(5,v.posts[1]:GetPoint())+v.control+v.size+4<=v.scroll:GetVerticalScroll()+v.scroll:GetHeight(),
   "expansion at the bottom did not reveal any text")
 T:LayoutTradeBoard()
 for _,r in ipairs(v.rows) do if r.post==target then click(r.count);break end end
 assert(not v.detail and v.scroll:GetVerticalScroll()==place and row.post==anchor,"collapsing a bottom result lost the original position")
end
v.scroll:GetScript("OnMouseWheel")(v.scroll,100)
assert(v.scroll:GetVerticalScroll()==0 and v.rows[1].seller.name=="Next Seller")
v.scroll.hovered=true
send("A Buyer","WTB ore")
drain()
assert(v.rows[1].seller.name=="A Buyer" and v.scroll:GetVerticalScroll()==0,"hover froze live results")
-- At 29 seconds both a user filter and a repeated offer must leave just one second.
assert(select(5,row.pitch:GetPoint())>select(5,row.name:GetPoint()),"original offer must lead each row")
assert(row.arrivalID==row.post.id and row.meta:GetText()=="New","live arrival not identified")
advanceTradeClock(.2)
assert(row.arrivalEdge:IsShown() and not row.slideDuration)
advanceTradeClock(3)
assert(row.arrivalID and row.arrivalEdge:IsShown() and row.meta:GetText()=="New" and not row:GetScript("OnUpdate"))
advanceTradeClock(25.8)
click(v.filters.buy)
assert(row.post.raw=="WTB ore" and row.arrivalEdge:IsShown() and row.meta:GetText()=="New")
assert(not row:GetScript("OnUpdate"),"filter replayed the entry")
local original=row.arrivalTimer
send("A Buyer","WTB ore");drain()
assert(row.arrivalTimer==original and row.meta:GetText()=="New","repeat changed the cue")
advanceTradeClock(1)
assert(not row.arrivalID and not row.arrivalEdge:IsShown() and row.meta:GetText()=="Now")
send("A Buyer","WTB ore");drain()
assert(not row.arrivalID,"repeat restarted the arrival cue")
click(v.filters.all)
v.scroll.hovered=false
query("amber 3g")
assert(#v.list==1 and row.post==p)
-- Room geometry may be the user's minimum in General or floating. The
-- widest content inset and independent member role must still be usable.
do
 local profile=Core.db.profile
 local oldPad,oldTitle,oldMember=profile.bodyPadding,profile.windowTitleFontSize,profile.memberListFontSize
 profile.bodyPadding,profile.windowTitleFontSize=32,18
 -- A tall heading and generous insets used to expose just the timestamp.
 local oldMessage=profile.messageFontSize
 profile.messageFontSize,profile.memberListFontSize=20,32
 resize(346,206)
 click(row.count)
 local first=v.posts[1]
 local bottom=v.scroll:GetVerticalScroll()+v.scroll:GetHeight()
 assert(v.gap.top+first.pitchTop+v.size+4<=bottom,
   "expanding Trade cut off the first line of the post")
 assert(v.gap.top-v.scroll:GetVerticalScroll()>=18 and row.count:IsVisible())
 click(row.count)
 profile.messageFontSize=oldMessage
 for _,member in ipairs({13,24,32}) do
  profile.memberListFontSize=member
  resize(280,160)
  assert(v.scroll:GetHeight()>=v.rowHeight,"large padding obscures even the first offer")
  assert(row.meta:GetStringWidth()<=row.meta:GetWidth() and row.name:GetStringWidth()<=row.name:GetWidth())
  assert(v.search:GetWidth()>=70)
  local prev=p.count
  p.count=123456789
  assert(row.count:IsVisible() and row.count:GetText()=="2 posts" and row.count:GetFontString():GetStringWidth()<=row.count:GetWidth())
  click(row.count)
  local meta=v.posts[1].meta
  assert(meta:GetStringWidth()<=meta:GetWidth() and meta:GetText():find("Now",1,true),
    "the repeat count clipped the detail timestamp")
  p.count=prev
  assert(v.scroll:GetHeight()>=v.metaSize+11+v.size+4,"detail must show first message line")
  assert(v.scroll:GetVerticalScroll()>0 and row.count:IsVisible(),"minimum-height disclosure did not reveal any controls")
  v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
  assert(v.scroll:GetVerticalScroll()>=v.rowHeight and v.posts[1].whisper:IsVisible(),"full offer unreachable")
  local whisper=v.posts[1].whisper
  local text=whisper:GetText()
  whisper:SetText("Open a conversation now")
  T:LayoutTradeBoard()
  assert(select(5,whisper:GetPoint())~=select(5,v.hide:GetPoint()) or
    select(4,whisper:GetPoint())+whisper:GetWidth()<=select(4,v.hide:GetPoint()),"long actions overlapped")
  whisper:SetText(text)
  T:LayoutTradeBoard()
  v.scroll:GetScript("OnMouseWheel")(v.scroll,100)
  if member==24 then
   local item=p.items[1]
   local label=item.label
   item.label="[Extraordinary Flask of Supreme Power]"
   T:LayoutTradeBoard()
   local compare=v.posts[1].items[1]
   local text=compare:GetFontString()
   assert(text:GetStringWidth()<=compare:GetWidth()-6 and text:GetText():find("^Compare ") and text:GetText():sub(-3)=="…",
     "a long item clipped the Compare action")
   compare:GetScript("OnEnter")(compare)
   assert(owner==compare and tips[1]=="Compare "..item.label,"missing full item on hover")
   item.label=label
   T:LayoutTradeBoard()
   assert(not shown and text:GetText()=="Compare [Amber]","stale truncated label after rebind")
   compare:GetScript("OnLeave")(compare)
  end
  assert(row.name:GetWidth()>=row.name:GetStringWidth() and v.hide:IsVisible() and v.posts[1].whisper:IsVisible())
  assert(v:IsEventRegistered("PLAYER_REGEN_DISABLED") and v:IsEventRegistered("PLAYER_REGEN_ENABLED"))
  combat=true
  v:GetScript("OnEvent")(v,"PLAYER_REGEN_DISABLED")
  assert(v.posts[1].whisper.disabled)
  combat=false
  v:GetScript("OnEvent")(v,"PLAYER_REGEN_ENABLED")
  assert(not v.posts[1].whisper.disabled,"Whisper did not recover after combat")
  click(v.posts[1].items[1])
  assert(v.back:IsVisible() and v.search:GetWidth()>=70)
  v.scroll.hovered=true
  send("Market "..string.char(65+member%26),"WTS "..link.." iron")
  drain()
  assert(v.rows[1].seller.name:find("Market") and v.search:GetWidth()>=70 and v.more:IsVisible())
  assert(v.scroll:GetHeight()>=v.rowHeight,"new offers cue crowded out the first result")
  v.scroll.hovered=false
  click(v.back)
  b:Remove(("Market "..string.char(65+member%26)):lower())
  assert(T.room.hubContent:GetWidth()==280 and T.room.hubContent:GetHeight()==160)
 end
 -- A large message role and a long name can compete for a second fixed
 -- toolbar line. The age and first pitch must stay accessible together.
 local original=s.name
 s.name="Extraordinarily Long Lastname-Foreignrealm"
 profile.memberListFontSize,profile.bodyPadding=32,8
 for _,size in ipairs({24,28,32}) do
  profile.messageFontSize=size
  resize(size*14+16,math.max(160,size*4+44))
  assert(v.scroll:GetHeight()>=v.rowHeight)
  click(row.count)
  assert(v.scroll:GetHeight()>=v.metaSize+11+v.size+4,"long name squeezed the pitch")
  assert(row.name:GetStringWidth()<=row.name:GetWidth())
  local start=v.scroll:GetVerticalScroll()
  v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
  assert(v.scroll:GetVerticalScroll()-start<=v.scroll:GetHeight()-v.size-4,"scroll skipped text")
  v.scroll:GetScript("OnMouseWheel")(v.scroll,100)
  click(row.count)
 end
 s.name=original;profile.messageFontSize=13
 profile.bodyPadding,profile.windowTitleFontSize,profile.memberListFontSize=oldPad,oldTitle,oldMember
 resize(560,245)
end
click(v.filters.sell);assert(row.compare:IsShown())
do
 local b=row.compare
 local function color() return table.concat({b:GetFontString():GetTextColor()},",") end
 local idle=color()
 b:GetScript("OnEnter")(b)
 local hot=color()
 T:LayoutTradeBoard()
 assert(hot~=idle and color()==hot,"Compare lost hover during reflow")
 b:GetScript("OnLeave")(b)
 assert(color()==idle and not row:GetScript("OnHyperlinkEnter"))
end
assert(row.pitch:GetText():find("|cff",1,true),"linked item lacks contrast")
assert(row.watch:IsVisible() and row.watch.itemID==19 and not row.watch.actionSelected)
click(row.watch)
assert(T:IsWatchedItem(19) and row.watch.actionSelected and v.filters.watched:IsShown())
click(v.filters.watched)
assert(v.scope=="watched" and #v.list==1 and row.post==p,"exact watched filter failed")
click(v.filters.sell)
local priorMenu=T.TradePlayerMenu
local rightClick
function T:TradePlayerMenu(owner,seller,post)rightClick=post end
press(row);row:GetScript("OnClick")(row,"RightButton")
assert(rightClick==p and not v.detail,"right-click opened details")
rightClick=nil
row.compare:GetScript("OnClick")(row.compare,"RightButton")
assert(rightClick==p and not v.itemID,"right-click followed Compare")
T.TradePlayerMenu=priorMenu
click(row.watch)
assert(not T:IsWatchedItem(19) and not row.watch.actionSelected and not v.filters.watched:IsShown())
-- The same item in a different scope is a distinct comparison, too.
query(link)
assert(v.itemID==19 and #v.list==1 and v.scope=="sell")
click(row.count);click(v.posts[1].items[1])
assert(#v.list==2 and v.scope=="all" and v.back:IsVisible(),"Compare lost exact-search origin")
click(v.back)
assert(v.itemID==19 and #v.list==1 and v.scope=="sell" and v.search:GetText()=="[Amber]")
query("amber 3g")
row:GetScript("OnEnter")(row)
assert(tips[1]==s.name and tips[2]:find("discord.gg/Example",1,true))
assert(tips[2]=="WTS [Amber] 3g each discord.gg/Example",
  "the noninteractive tooltip should not measure the hidden link payload")
row:GetScript("OnLeave")(row)
click(row.count)
assert(v.detail==s and v.posts[1].pitch:GetText():find("3g each") and v.posts[2]:IsShown())
do
 local function checkPosts(inset)
  local bottom=v.gap.top
  for i,post in ipairs(v.order) do
   local child=v.posts[i]
   local _,parent,_,x,y=child:GetPoint()
   assert(child.post==post and child:IsVisible() and parent==v.child)
   assert(x==inset and x+child:GetWidth()==v.child:GetWidth(),"post must indent without shifting its right edge")
   assert(-y==bottom and child.pitch:GetWidth()==child:GetWidth()-10,"posts must reflow in sequence")
   assert(select(4,child.whisper:GetPoint())+child.whisper:GetWidth()<=child:GetWidth())
   for _,item in ipairs(child.items) do
    if item:IsVisible() then
     assert(select(4,item.watch:GetPoint())+item.watch:GetWidth()<=child:GetWidth())
    end
   end
   bottom=bottom+child:GetHeight()
  end
  assert(bottom==v.gap.top+v.gap.height)
 end
 checkPosts(20)
 local first=v.posts[1]
 resize(352,396)
 checkPosts(12)
 resize(560,245)
 checkPosts(20)
 assert(first==v.posts[1] and first.post==p and v.match==p)
end
assert(v.posts[1].items[1].watch:IsVisible(),"missing individual watch action")
assert(not v.posts[1].meta:GetText():find("posts"))
assert(not v.posts[1].meta:GetText():find("WTS"),"the ad already says WTS")
v.hide:GetScript("OnEnter")(v.hide)
assert(tips[1]=="Hide · "..name)
click(v.hide)
assert(not v.detail and not v.posts[1].post and not shown)
click(v.filters.hidden);click(row.count)
v.hide:GetScript("OnEnter")(v.hide)
assert(owner==v.hide and shown and tips[1]=="Restore · "..name,"restore tooltip lost its action or seller")
click(v.hide)
click(v.filters.sell);query("amber 3g");click(row.count)
v.hide:GetScript("OnEnter")(v.hide)
assert(tips[1]=="Hide · "..name)
v.hide:GetScript("OnLeave")(v.hide)
local oldSecond=v.posts[2].post
send(name,"WTS ore 10g")
drain()
assert(v.posts[2].post==oldSecond and v.posts[3].post==s.posts[1],"reading order changed")
local opened,copied,contact
function SetItemRef(link)opened=link end

Core:GetModule("ChatCopy").ShowWebAddress=function(_,url)copied=url end
function T:WhisperTradeSeller(seller,post)
 assert(seller==s)
 contact=post
end
local r=v.posts[1]
local function metaColor() return table.concat({r.meta:GetTextColor()},",",1,3) end
local idleColor,face=metaColor(),table.concat({r.meta:GetFont()},",")
local function hoverPost()
 local enter=r:GetScript("OnEnter")
 if enter then enter(r) end
end
hoverPost()
assert(metaColor()~=idleColor,"right-clickable Trade post did not highlight its timestamp on hover")
assert(table.concat({r.meta:GetFont()},",")==face,"hover changed the timestamp font")
rightClick=nil
function T:TradePlayerMenu(owner,seller,post)
 assert(owner==r and seller==s)
 rightClick=post
end
r:GetScript("OnMouseDown")(r,"RightButton")
r:GetScript("OnClick")(r,"RightButton")
assert(rightClick==r.post and not opened and not copied and not contact,"post hover changed the menu target")
T.TradePlayerMenu=priorMenu
do
 local enter,leave=r:GetScript("OnHyperlinkEnter"),r:GetScript("OnHyperlinkLeave")
 assert(enter and leave,"detail links have no hover feedback")
 local preference=Core.db.profile.mouseOverTooltips
 Core.db.profile.mouseOverTooltips=false
 enter(r,"item:19","[Amber]")
 press(r);click(r)
 assert(not contact,"a hyperlink without hover geometry also opened Whispers")
 r:GetScript("OnHyperlinkClick")(r,"item:19","[Amber]","LeftButton")
 assert(opened=="item:19" and not contact)
 opened=nil
 leave(r,"item:19")
 enter(r,"item:21","[Amber]",r.pitch,15,3,42,14)
 assert(not r.hotLink)
 enter(r,"item:19","[Amber]",r.pitch,15,3,42,14)
 assert(r.linkHighlight:IsShown() and r.linkHighlight:GetWidth()==42 and r.linkHighlight:GetHeight()>1)
 local width,size=r.pitch:GetWidth(),Core.db.profile.messageFontSize
 T:LayoutTradeBoard()
 assert(r.linkHighlight:IsShown(),"regular refresh lost link feedback")
 Core.db.profile.messageFontSize=size+2
 T:LayoutTradeBoard()
 assert(r.pitch:GetWidth()==width and not r.linkHighlight:IsShown(),"fixed-width font resize kept stale link bounds")
 Core.db.profile.messageFontSize=size
 T:LayoutTradeBoard()
 local fonts=Core:GetModule("Fonts")
 local apply=fonts.ApplyLabel
 function fonts:ApplyLabel(label,...)
   apply(self,label,...)
   if label==r.pitch then label:SetFont("Alternate.ttf",size,"") end
 end
 enter(r,"item:19","[Amber]",r.pitch,15,3,42,14)
 T:LayoutTradeBoard()
 assert(r.pitch:GetWidth()==width and not r.linkHighlight:IsShown(),"typeface change kept stale link bounds")
 fonts.ApplyLabel=apply
 T:LayoutTradeBoard()
 enter(r,"sunderweb:discord.gg/Example","discord.gg/Example",r.pitch,67,3,75,14)
 leave(r,"item:19")
 assert(r.linkHighlight:IsShown() and r.linkHighlight:GetWidth()==75)
 leave(r,"sunderweb:discord.gg/Example")
 assert(not r.linkHighlight:IsShown() and not opened and not copied)
 Core.db.profile.mouseOverTooltips=preference
end
local activate=r:GetScript("OnHyperlinkClick")
activate(r,"item:21","[Amber]","LeftButton")
activate(r,"sunderweb:discord.gg/Other","discord.gg/Other","LeftButton")
assert(not opened and not copied)
activate(r,"item:19","[Amber]","LeftButton")
activate(r,"sunderweb:discord.gg/Example","discord.gg/Example","LeftButton")
assert(opened=="item:19" and copied=="discord.gg/Example" and not contact)
r:GetScript("OnLeave")(r)
assert(metaColor()==idleColor,"Trade post kept its hover color after leaving")
r:Disable()
local disabledColor=metaColor()
hoverPost()
assert(metaColor()==disabledColor,"disabled Trade post brightened on hover")
r:GetScript("OnLeave")(r)
r:Enable()
send(name,"WTS "..link.." 3g each discord.gg/ExAmple")
drain()
local corrected=v.posts[4]
assert(corrected and corrected:IsShown() and corrected.pitch:GetText():find("discord.gg/ExAmple",1,true),
 "missing the corrected invite while reading earlier posts")
copied=nil
activate(corrected,"sunderweb:discord.gg/Example","discord.gg/Example","LeftButton")
assert(not copied,"previous destination remained active on the corrected post")
activate(corrected,"sunderweb:discord.gg/ExAmple","discord.gg/ExAmple","LeftButton")
assert(copied=="discord.gg/ExAmple")
do
 local skill="trade:Player-3-00000104:7411:333"
 send(name,"LFW |cffffd000|H"..skill.."|h[Enchanting]|h|r")
 drain()
 local skillRow=assert(v.posts[5])
 opened=nil
 activate(skillRow,skill,"[Another trade]","LeftButton")
 activate(skillRow,"trade:Player-3-00000105:7411:333","[Enchanting]","LeftButton")
 assert(not opened,"unrelated profession link dispatched")
 activate(skillRow,skill,"[Enchanting]","LeftButton")
 assert(opened==skill,"the profession link should reach the native handler")
end
combat=true;click(v.posts[1].whisper);assert(not contact)
combat=false;click(v.posts[1].whisper);assert(contact==p)
press(v.posts[2]);click(v.posts[2]);assert(contact==oldSecond)
contact=nil
press(v.posts[2].whisper);click(v.posts[2].whisper);assert(contact==oldSecond)
function T:WhisperTradeSeller(seller,post) contact=post end
click(row.count)
assert(v.query=="amber 3g" and v.scope=="sell" and #v.list==1)
click(row.count);click(r.items[1])
assert(v.itemID==19 and #v.list==2)
-- A programmatic SetText callback can arrive after the click has returned.
v.search:GetScript("OnTextChanged")(v.search,false)
assert(v.itemID==19 and v.back:IsVisible() and not row.compare:IsShown(),"deferred edit lost exact item and Back")
click(row.count);click(v.back)
assert(not v.itemID and v.scope=="sell" and v.query=="amber 3g" and v.search:GetText()==v.query)
local profile=Core.db.profile
profile.memberListFontSize,profile.windowTitleFontSize,profile.messageFontSize=24,18,20
resize(360,240)
assert(select(2,row.meta:GetFont())==Core.Components.WindowManager:MemberDetailSize())
assert(select(2,v.search:GetFont())==20 and select(2,v.search.hint:GetFont())==20)
assert(select(2,v.filters.sell:GetFontString():GetFont())==18)
assert(v.search:GetWidth()>=70 and v.scroll:GetHeight()>100)
resize(280,220)
assert(v.more:IsVisible() and not v.filters.sell:IsVisible(),"large type needs reachable compact filter")
assert(row.pitch:GetText():sub(-3)=="…" and row.pitch:GetStringWidth()<=row.pitch:GetWidth(),
 "a cut-off ad should clearly indicate more text")
assert(p.display:find("discord.gg/Example",1,true),"preview lost full text")
resize(680,430)
assert(row.pitch:GetText():find("discord.gg/ExAmple",1,true) and row.pitch:GetText():find("|cff",1,true),
 "wider row did not restore item color and text")
resize(280,220)
local fonts=Core:GetModule("Fonts")
local choices={}
function fonts:CreateContextMenu(owner,show)
 show(owner,{CreateButton=function(_,title,fn)choices[title]=fn end})
end
click(v.more)
assert(choices.Selling and choices.Buying and choices.Services)
v.more:GetScript("OnEnter")(v.more)
assert(tips[1]=="Selling…")
choices.Buying()
assert(v.scope=="buy")
assert(shown and owner==v.more and tips[1]=="Buying…","compact tooltip missed filter change")
GameTooltip:SetOwner(v.search)
choices.Selling()
v.more:GetScript("OnLeave")(v.more)
assert(shown and owner==v.search and #tips==0,"filter stole another tooltip")
GameTooltip:SetOwner(v.more);shown=false
choices.Buying()
assert(not shown and #tips==0,"filter reopened dismissed tooltip")
profile.memberListFontSize,profile.windowTitleFontSize,profile.messageFontSize=0,0,13
resize(560,245)
click(v.clear)
send("Fresh Smith","WTS |Hitem:29|h[Only]|h")
drain();assert(not row.compare:IsShown())
send("Fresh Smith","WTS |Hitem:29|h[Only]|h 4g")
drain();assert(not row.compare:IsShown(),"two prices from one person advertised a competing player")
for i=1,6 do send("Amber "..string.char(64+i),"WTS amber ore 1g") end
drain();query("amber");click(v.filters.sell)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-3)
local readAt=v.scroll:GetVerticalScroll()
assert(readAt>0)
local selected
for _,r in ipairs(v.rows) do if r:IsShown() and r.seller==s then selected=r end end
assert(selected); click(selected.count);click(v.posts[1].items[1])
assert(v.itemID==19 and v.back:IsVisible())
click(v.back)
assert(v.scope=="sell" and v.query=="amber" and v.scroll:GetVerticalScroll()==readAt)
click(v.clear);query("|cff11aa11"..link.."|r")
assert(v.itemID==19 and #v.list==2)
send("Amber Forge","WTS "..link.." or |Hitem:31|h[Rock]|h")
drain()
click(v.rows[1].count);click(v.posts[1].items[2])
assert(v.itemID==31 and v.back:IsVisible())
click(v.back)
assert(v.itemID==19 and v.search:GetText()=="[Amber]")
b:Remove("amber forge")
T:LayoutTradeBoard()
local changes=0
function G:MemberActivityChanged()changes=changes+1 end
click(row.count);click(v.hide)
assert(changes==1)
assert(s.hidden and #v.list==1)
click(v.filters.hidden)
assert(#v.list==1 and row.seller==s)
click(row.count);click(v.hide)
assert(changes==2 and not s.hidden)
click(v.clear);query("Elle")
send(name,"WTS "..string.rep("long ad ",120))
drain();click(row.count)
assert(v.posts[1].pitch:GetHeight()>v.scroll:GetHeight())
-- A blacklist edit can remove just the selected post from a live seller.
local selectedPost=table.remove(s.posts,1)
assert(selectedPost==v.match)
contact=nil
click(v.posts[1].whisper)
assert(not contact)
T:TradeBoardChanged();drain()
assert(row:IsVisible() and not v.posts[1]:IsVisible() and v.posts[1].whisper.disabled)
v:GetScript("OnEvent")(v,"PLAYER_REGEN_ENABLED")
assert(v.posts[1].whisper.disabled and not v.posts[1].whisper:IsVisible(),"withdrawn ad regained a Whisper action")
assert(not v.match and not v.order and not v.posts[1].post and v.posts[1].pitch:GetText()=="",
 "withdrawn terms survived in detail controls")
click(row.count)
resize(280,160)
assert(v.posts[1].whisper:GetWidth()>46 and row.count:GetWidth()>32 and v.scroll:GetHeight()>50)
contact=nil
clock=1001;click(v.posts[1].whisper);assert(not contact)
T:LayoutTradeBoard()
assert(v.empty:IsVisible())
T:FocusTradeSearch()
assert(v.search:HasFocus())
T:ResetTradeView()
assert(not v.search:HasFocus() and #v.list==0 and not v.detail and not v.posts[1].post)
assert(v.query=="" and not v.rows[1].seller and not v.posts[1].items[1].item)
local layouts=0
local layout=T.LayoutTradeBoard
function T:LayoutTradeBoard()layouts=layouts+1;layout(self)end
for i=1,250 do
 local target="Smith "..string.char(65+math.floor(i/26),65+i%26)
 for price=1,8 do send(target,"WTS "..link.." "..price.."g") end
end
drain()
assert(layouts==1 and #v.list==250 and #v.rows<13,"unbounded redraw or row pool")
resize(680,430)
-- Steady repeats occur on separate frames. Updating their counters should
-- never search, sort or lay out the 2,000 retained posts again.
local before=layouts
local first=v.rows[1]
local advertiser,offer=first.seller,first.post
for i=1,100 do
 send(advertiser.name,offer.raw);drain()
end
assert(first.seller==advertiser and first.post==offer and offer.count==101)
first:GetScript("OnEnter")(first)
assert(tips[3]:find("101",1,true) and not first.meta:GetText():find("101",1,true) and layouts==before,
 "repeats belong in the tooltip, without rebuilding")
first:GetScript("OnLeave")(first)
click(first.count)
before=layouts
send(advertiser.name,offer.raw);drain()
assert(layouts==before and v.posts[1].meta:GetText():find("102",1,true),"detail repeat was stale")
click(first.count)
before=layouts
send(advertiser.name,offer.raw)
send(advertiser.name,"WTS "..link.." 9g")
send(advertiser.name,"WTS "..link.." 9g")
drain()
assert(layouts==before+1 and first.post.raw:find("9g",1,true) and first.post.count==2,"new terms were mistaken for a repeat")
assert(v.rows[1].compare:IsVisible())
v.scroll:GetScript("OnMouseWheel")(v.scroll,-18)
local older=v.rows[1].seller
v.rows[1].compare:GetScript("OnEnter")(v.rows[1].compare)
press(v.rows[1].compare)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
assert(not v.rows[1].compare.actionHoverLabel,"hover followed the recycled seller")
click(v.rows[1].compare)
assert(v.rows[1].seller~=older and not v.itemID,"recycled Compare press redirected")
-- Compare can wrap its toolbar. A raw offset uses a different unit on the way back.
resize(430,430)
v.scroll:GetScript("OnMouseWheel")(v.scroll,100)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-10)
local initial,place,step=first.post,v.scroll:GetVerticalScroll(),v.rowHeight
click(first.count)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-3)
assert(v.scroll:GetVerticalScroll()>place+v.rowHeight and v.posts[2].items[1]:IsVisible())
click(v.posts[2].items[1])
assert(step~=v.rowHeight and v.back:IsVisible(),"fixture should cross a toolbar wrap")
click(v.back)
assert(first.post==initial and v.scroll:GetVerticalScroll()==place,"Compare returned to another seller")
-- UIParent visibility can change without a close or a room layout.
function T:IsTradeOpen()return true end
click(first.count);click(v.posts[1].items[1]);click(first.count)
local reading=v.match
local function sleep()
 local generation=v.suspendGeneration or 0
 T.room.hubContent:Hide()
 v:GetScript("OnHide")(v)
 assert(v.suspendGeneration==generation+1,"suspended board retained pending recipient")
end
local function wake()
 T.room.hubContent:Show()
 v:GetScript("OnShow")(v)
end
sleep()
assert(not v.ticker and #v.list==0 and not v.detail and not v.match and not v.order,
 "hidden board retained seller records")
assert(not v.origin.list and not v.posts[1].post and not v.posts[1].items[1].item and
 v.posts[1].pitch:GetText()=="" and first.pitch:GetText()=="" and first.name:GetText()=="",
 "hidden comparison retained offers in widgets or origin")
-- A hidden layout from a config change must leave the view suspended.
T:LayoutTradeBoard()
assert(#v.list==0 and not v.ticker and not v.posts[1].post)
wake()
assert(v.match==reading and v.posts[1].post==reading and v.back:IsVisible())
click(v.back)
assert(first.post==initial and v.scroll:GetVerticalScroll()==place,"hidden Compare lost its reading position")
click(first.count);click(v.posts[1].items[1]);click(first.count)
press(v.posts[1].whisper)
local probes=setmetatable({},{__mode="v"})
for _,entry in ipairs(v.list)do
 for _,offer in ipairs(entry.seller.posts)do probes[offer.id]=offer end
end
advertiser,offer,older,initial,reading=nil,nil,nil,nil,nil
sleep()
local calls=layouts
-- Use the actual capacity turnover path, not just wiping the table.
for i=1,250 do
 local target="Smith-Realm"..i
 for n=1,8 do send(target,"WTS replacement "..n.."g")end
end
drain();collectgarbage("collect")
assert(not next(probes),"hidden board retained evicted offers")
assert(layouts==calls and not v.ticker)
wake()
assert(v.empty:IsVisible() and not v.match and not v.posts[1].post)
contact=nil;click(v.posts[1].whisper);assert(not contact,"stale whisper press targeted another seller")
click(v.back)
assert(#v.list==250 and not v.origin)
T.room.hubContent:Hide()
v:GetScript("OnHide")(v)
calls=layouts
for key in pairs(b.sellers) do b:Remove(key) end
T:TradeBoardChanged();drain()
assert(calls==layouts and not v.ticker)
T.room.hubContent:Show()
assert(v:GetScript("OnShow"),"hidden board has no wakeup")
v:GetScript("OnShow")(v)
assert(#v.list==0 and not v.rows[1]:IsVisible() and v.empty:IsVisible())
send("Another Smith","WTS ingots")
drain()
assert(v.ticker)
T.room.hubContent:Hide()
v:GetScript("OnHide")(v)
assert(not v.ticker)
T.room.hubContent:Show()
v:GetScript("OnShow")(v)
assert(v.ticker and #v.list==1)
assert(first.meta:GetText()=="New" and first.arrivalEdge:IsVisible() and not first:GetScript("OnUpdate"))
advanceTradeClock(25)
sleep()
assert(not next(deadlines),"hidden results retained a fresh timer")
wake()
assert(first.meta:GetText()=="New" and first.arrivalTimer.due==first.post.first+30)
advanceTradeClock(5)
assert(not first.arrivalID and first.meta:GetText()=="Now","return renewed a listing's deadline")
-- Crossing an expiry must force a fresh layout even if the only event is a repeat.
clock=1101;send("Second Smith","WTS gear");drain()
clock=1901;send("Second Smith","WTS gear");drain()
assert(#v.list==1 and v.list[1].seller.name=="Second Smith" and v.list[1].post.count==2)
-- Keep the pointer over gear while a new offer replaces it.
v.scroll.hovered=true
first:GetScript("OnEnter")(first)
press(first)
before=layouts
send("Second Smith","WTS gear");drain()
assert(layouts==before and tips[3]:find("Posted 3 times",1,true),"stationary tip missed repeat")
clock=1962;send("Second Smith","WTS ore");drain()
assert(first.held~=first.post.id and first.post.raw=="WTS ore" and not shown,
 "a held offer froze the board or kept a stale tooltip")
click(first);assert(not v.detail,"the later post captured a pending click")
first:GetScript("OnEnter")(first)
assert(tips[2]=="WTS ore" and tips[3]:find("2 posts"))
clock=2000;send("Second Smith","WTS gear");drain()
clock=2863;T:LayoutTradeBoard()
assert(first.post.raw=="WTS gear" and not shown,"expired row kept a stale tooltip")
first:GetScript("OnEnter")(first)
assert(shown and owner==first and tips[3]:find("14m ago") and not tips[3]:find("posts"),"expired sibling still counted")
GameTooltip:SetOwner(v.search)
send("Second Smith","WTS gear");drain()
T:LayoutTradeBoard()
assert(shown and owner==v.search and #tips==0,"board stole another tooltip")
GameTooltip:SetOwner(first);shown=false
send("Second Smith","WTS gear");drain()
T:LayoutTradeBoard()
assert(not shown and #tips==0,"board reopened a dismissed tooltip")
first:GetScript("OnEnter")(first)
press(first)
clock=3764;send("Third Smith","WTS cloth");drain()
assert(not shown and first.seller.name=="Third Smith","recycled row kept a stale tooltip")
click(first)
assert(not v.detail,"held press transferred to another seller")
-- A short view is a reversible filter. Keep older detail and use an older
-- matching post when the latest post by the same person is unrelated.
query("")
clock=4066
T:ToggleTradeAge()
assert(#v.list==0 and b:HasOffers(clock),"age filter destroyed retained ads")
local newest=send("Third Smith","WTS "..link.." 9g")
drain()
assert(#v.list==1 and row.seller==newest)
assert(v.short:IsVisible())
v.short:GetScript("OnEnter")(v.short)
assert(tips[1]:find("5 minutes",1,true) and tips[1]:find("15 minutes",1,true),"time control needs the action on hover")
v.short:GetScript("OnLeave")(v.short)
local busy=layouts
for i=1,100 do send("Third Smith",newest.posts[1].raw);drain() end
assert(layouts==busy and newest.posts[1].count==101,"busy view re-sorted every identical post")
click(row.count)
assert(#v.order==2 and v.posts[2].pitch:GetText()=="WTS cloth","short view lost seller history")
click(row.count)
query("cloth")
assert(#v.list==0)
send("Third Smith","WTS cloth");drain()
assert(#v.list==1 and row.post.count==2 and not row.arrivalID,"a repeated older offer didn't reenter the five-minute filter quietly")
query("")
click(v.short)
assert(not v.short:IsVisible() and T:TradeAgeLimit()==900)
function T:IsGuildSeller(seller)return seller.name=="Third Smith" end
send("Other Seller","WTS ore 11g");drain()
local activeOffer=row.post
advanceTradeClock(1.4)
send("Third Smith","WTS "..link.." 8g");drain()
assert(v.rows[2].post==activeOffer and v.rows[2].arrivalMotion and not v.rows[2].slideDuration and v.rows[2].meta:GetText()=="New","a second batch canceled or replayed a live cue")
advanceTradeClock(1.7)
assert(not v.rows[2].arrivalMotion and row.arrivalMotion,"consecutive animations must finish independently")
advanceTradeClock(27)
assert(not v.rows[2].arrivalID and row.arrivalID and row.meta:GetText()=="New","consecutive markers must finish independently")
T:ShowGuildTradeFilter()
assert(#v.list==1 and row.crest:IsShown() and row.seller.name=="Third Smith")
click(v.filters.all)
assert(#v.list==2 and row.crest:IsShown() and not v.rows[2].crest:IsShown(),"recycled the wrong guild crest")
function GetPlayerInfoByGUID(guid)if guid=="Player-1-42" then return "Mage","MAGE" end end
-- Stale presses stay tied to each mouse button even when a second
-- button is pressed after the live board replaced the row.
T.tradeBoard=b
local function receive(who,text)
  local s,p,kind=b:Observe(who,nil,text,clock)
  T:ObserveTradeWatch(s,p,kind)
  T:TradeBoardChanged(s,p,kind)
  drain()
  return s,p
end
receive("One Merchant","WTS "..link.." 6g")
press(row.watch)
local rock="|Hitem:21|h[Rock]|h"
receive("Two Merchant","WTS "..rock.." 3g")
row.watch:GetScript("OnMouseDown")(row.watch,"RightButton")
click(row.watch)
assert(not T:IsWatchedItem(21),"right press redirected a held left press")
click(row.watch)
assert(T:IsWatchedItem(21))
local _,unseen=receive("Two Merchant","WTS "..rock.." 4g")
receive("Two Merchant","WTS "..rock.." 5g newest")
assert(T:HasTradeMatches())
query("newest");click(v.filters.watched)
assert(#v.list==1 and unseen.pendingWatches and T.watchSignal,"query hid one match but canceled its alert")
query("")
assert(not T:HasTradeMatches() and not T.watchSignal)
click(v.clear)
T:ToggleWatchedItem(21)
local ss=receive("Three Merchant","WTS "..rock)
receive("Three Merchant","WTS "..link)
receive("Three Merchant","Looking for work")
click(row.count)
local second=v.posts[2]
assert(second.post.items[1].id==19)
press(second)
second:GetScript("OnMouseDown")(second,"RightButton")
second:GetScript("OnEnter")(second)
second:GetScript("OnHyperlinkEnter")(second,"item:19","[Amber]",second.pitch,15,3,42,14)
assert(second.linkHighlight:IsShown())
table.remove(ss.posts,2)
T:LayoutTradeBoard()
assert(second.post.items[1].id==21)
assert(not second.linkHighlight:IsShown() and not second.hotLink,"link feedback followed the recycled offer")
function T:TradePlayerMenu() error("held right click opened a recycled post") end
second:GetScript("OnClick")(second,"RightButton")
T.TradePlayerMenu=priorMenu
second:GetScript("OnLeave")(second)
opened=nil
activate(second,"item:21","[Rock]","LeftButton")
assert(not opened,"held hyperlink activated terms the user did not press")
press(second)
activate(second,"item:21","[Rock]","LeftButton")
assert(opened=="item:21")
click(row.count)
local seller=b:Observe("Color Test","Player-1-42","WTB gear",clock)
T:LayoutTradeBoard()
assert(row.seller==seller and row.name.textColor[1]==RAID_CLASS_COLORS.MAGE.r)
click(row.count)
assert(row.name.textColor[1]==RAID_CLASS_COLORS.MAGE.r and v.posts[1].seller==seller)
click(row.count)
send("Blank Color","WTB gear");drain()
assert(row.name.textColor[1]~=RAID_CLASS_COLORS.MAGE.r,"unknown player borrowed the last class")
-- Trade keeps chatter accessible after all eligible offers. An unrelated
-- response cannot bump the earlier offer or inflate watched / guild counts.
do
  clock=5100
  click(v.clear)
  resize(680,430)
  T:ToggleWatchedItem(21)
  local third,ad=receive("Third Smith","WTS "..rock.." 5g")
  local fourth,wtb=receive("Fourth Smith","WTB "..rock.." 2g")
  click(v.filters.watched)
  assert(not T.watchSignal)
  click(v.filters.all)
  local _,thanks=receive("Third Smith","thanks!")
  local fifth,question=receive("Fifth Smith","Where can I find "..rock.."?")
  assert(not T.watchSignal,"chatter lit a watch")
  assert(#v.list==3 and row.post==wtb and v.rows[2].post==ad and v.rows[3].post==question)
  assert(not v.rows[3].arrivalID and v.rows[3].meta:GetText():find("Other",1,true))
  assert(v.counts[21]==2 and row.compare:IsShown(),"chatter counted as a competing seller")
  click(row.compare)
  assert(#v.list==2 and v.itemID==21 and v.origin)
  click(v.back)
  click(v.rows[2].count)
  assert(v.posts[1].post==ad and v.posts[2].post==thanks,"seller lost their other messages")
  click(v.rows[2].count)
  click(v.filters.other)
  assert(#v.list==2 and row.post==question and v.rows[2].post==thanks)
  click(v.filters.all)
  local _,valuation=receive("Fifth Smith","Price check: is "..rock.." worth 15g?")
  assert(not T.watchSignal and v.counts[21]==2 and #v.list==3)
  assert(v.rows[3].post==valuation and not v.rows[3].arrivalID,"price question rose as a new offer")
  click(v.filters.watched)
  assert(#v.list==2 and row.post==wtb and v.rows[2].post==ad)
  T:ShowGuildTradeFilter()
  assert(#v.list==1 and row.post==ad)
  clock=5350
  receive("Third Smith","still here?")
  clock=5400
  T:ToggleTradeAge()
  assert(#v.list==0,"a reply kept a guild sale in the short view")
  click(v.filters.all)
  assert(#v.list==1 and row.post.raw=="still here?")
  T:ToggleTradeAge()
  assert(#v.list==3 and row.post==wtb and v.rows[2].post==ad)
  receive("Third Smith","WTS "..rock.." type ||Texample||t")
  row:GetScript("OnEnter")(row)
  assert(tips[2]=="WTS [Rock] type ||Texample||t","typed pipes became game markup on hover")
  row:GetScript("OnLeave")(row)
  click(row.count)
  assert(v.posts[1].pitch:GetText():find(rock,1,true),"clickable item link lost its payload in detail")
end
-- A wheel event can rebind old rows before a new price reaches the list.
do
  click(row.count)
  clock=6500
  resize(560,245)
  for i=1,12 do send("Trader "..string.char(64+i),"WTS "..rock.." 1g") end
  drain()
  click(v.filters.watched)
  local old=v.rows[2].post
  local seller,price,kind=b:Observe("Trader K",nil,"WTS "..rock.." 2g",clock)
  T:ObserveTradeWatch(seller,price,kind)
  T:TradeBoardChanged(seller,price,kind)
  local wheel=v.scroll:GetScript("OnMouseWheel")
  wheel(v.scroll,-1)
  assert(row.post==old and old==seller.posts[2])
  drain()
  assert(v.list[1].post==price and v.scroll:GetVerticalScroll()>=v.rowHeight)
  assert(price.pendingWatches and T.watchSignal,"scrolling the old price acknowledged an unseen replacement")
  wheel(v.scroll,100)
  assert(row.post==price and not T.watchSignal,"viewing the replacement did not clear its signal")
end
do
  click(v.clear)
  local own,post=send("Other Hero","WTS "..rock.." 2g")
  drain()
  function T:WhisperTradeSeller() error("opened a whisper to self") end
  assert(row.post==post)
  press(row);click(row)
  click(row.count)
  assert(v.detail==own and v.posts[1].post==post and v.posts[1].whisper.disabled)
  click(v.posts[1])
  click(row.count)
end
v:Hide()
assert(not v.ticker and not v:GetScript("OnUpdate"))
""")
