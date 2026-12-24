"""Trade's clipped, pooled board on the shared chat UI fixture."""
from work.guild_fixture import lua, root

lua.execute("""
T={room=G.room}
local modules={TradeChat=T,TextProcessing={},ChatCopy={}}
local previous=Core.GetModule
function Core:GetModule(name,...) return modules[name] or previous(self,name,...) end
function T:GetBoard() return self.board end
function T:TradeChannelStatus() return self.status or "joined" end
function RegionalUniqueNamesEnabled()return true end
local m=getmetatable(UIParent).__index
function m:SetFocus() self.focus=true end
function resize(w,h)
 T.room.hubContent:SetSize(w,h)
 T:LayoutTradeBoard()
end
function click(b) b:GetScript("OnClick")(b,"LeftButton") end
function press(b) b:GetScript("OnMouseDown")(b,"LeftButton") end
""")
for path in ("Whitelist", "Modules/TextProcessing", "Modules/TradeView"):
    lua.execute((root / (path + ".lua")).read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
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
press(row)
b[row.seller.key]=nil;table.remove(b.list,1)
T:TradeBoardChanged(b:add("Another Seller"))
drain();click(row)
assert(not v.detail,"recycled press opened a different seller")
resize(680,430)
assert(v.scroll:GetHeight()>=8*row:GetHeight())
assert(v.scroll:GetHeight()%row:GetHeight()<1,"normal window shows a cut-off offer")
""")
lua.execute((root / "Modules/TradeBoard.lua").read_text(encoding="utf-8"), "Sunder", lua.globals().vars)
lua.execute("""
local clock=100
function GetTime()return clock end
local b=Core.Components.NewTradeBoard()
T.board=b
v.list={}
function send(name,text)
 local s,p,k=b:Observe(name,nil,text,clock)
 assert(s)
 T:TradeBoardChanged(s,p,k)
 return s,p
end
function query(text)
 v.search:SetText(text);v.search:GetScript("OnTextChanged")(v.search,true)
end
T.status="away"
resize(560,245)
assert(v.empty:IsVisible() and v.empty:GetText():find("Trade"))
T.status="joined"
local link="|Hitem:19|h[Amber]|h"
for i=1,22 do send("Seller "..string.char(64+i),"WTS ore "..i.."g") end
send("Anne Vale","WTB "..link.." 8g")
local name="Elle Vale-Dawn"
local s,p=send(name,"WTS "..link.." 3g each discord.gg/Example")
send(name,"WTS ore 9g")
assert(not b:Observe(name,nil,"|Hitem:9|hBroken",clock))
drain()
assert(#v.list==24 and not v.search:HasFocus())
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
assert(v.rows[1].post==anchor and v.new:IsVisible() and v.new:GetText():find("1"))
v.new:GetScript("OnEnter")(v.new)
assert(tips[1]=="1 new")
send("Another Seller","WTS ore 3g");drain()
assert(v.new:GetText()=="2 new" and shown and owner==v.new and tips[1]=="2 new","stale pending offer tooltip")
click(row)
assert(not shown,"pending offer tooltip survived entering a seller")
assert(v.detail and v.back:IsVisible())
send("Next Seller","WTS ore 7g")
drain();click(v.back)
assert(v.scroll:GetVerticalScroll()==y and v.rows[1].post==anchor)
click(v.new)
assert(v.scroll:GetVerticalScroll()==0 and v.rows[1].seller.name=="Next Seller")
v.scroll.hovered=true
send("A Buyer","WTB ore")
drain()
assert(v.rows[1].seller.name=="Next Seller" and v.new:IsVisible())
v.scroll.hovered=false
query("amber 3g")
assert(#v.list==1 and row.post==p)
-- Room geometry may be the user's minimum in General or floating. The
-- widest content inset and independent member role must still be usable.
do
 local profile=Core.db.profile
 local oldPad,oldTitle,oldMember=profile.bodyPadding,profile.windowTitleFontSize,profile.memberListFontSize
 profile.bodyPadding,profile.windowTitleFontSize=32,18
 for _,member in ipairs({13,24,32}) do
  profile.memberListFontSize=member
  resize(280,160)
  assert(v.scroll:GetHeight()>=v.rowHeight,"large padding obscures even the first offer")
  assert(row.meta:GetStringWidth()<=row.meta:GetWidth() and row.name:GetStringWidth()<=row.name:GetWidth())
  assert(v.search:GetWidth()>=70)
  click(row)
  assert(v.scroll:GetHeight()>=v.metaSize+11+v.size+4,"detail must show first message line")
  assert(v.who:GetWidth()>=v.who:GetStringWidth() and v.hide:IsVisible() and v.whisper:IsVisible())
  assert(v.whisper:IsEventRegistered("PLAYER_REGEN_DISABLED") and v.whisper:IsEventRegistered("PLAYER_REGEN_ENABLED"))
  combat=true
  v.whisper:GetScript("OnEvent")(v.whisper,"PLAYER_REGEN_DISABLED")
  assert(v.whisper.disabled)
  combat=false
  v.whisper:GetScript("OnEvent")(v.whisper,"PLAYER_REGEN_ENABLED")
  assert(not v.whisper.disabled,"Whisper did not recover after combat")
  click(v.posts[1].items[1])
  assert(v.back:IsVisible() and v.search:GetWidth()>=70)
  v.scroll.hovered=true
  send("Market "..string.char(65+member%26),"WTS "..link.." iron")
  drain()
  assert(v.new:IsVisible() and v.search:GetWidth()>=70 and v.more:IsVisible())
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
  click(row)
  assert(v.scroll:GetHeight()>=v.metaSize+11+v.size+4,"long name squeezed the pitch")
  assert(v.who:GetStringWidth()<=v.who:GetWidth())
  v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
  assert(v.scroll:GetVerticalScroll()<=v.scroll:GetHeight()-v.size-4,"scroll skipped text")
  click(v.back)
 end
 s.name=original;profile.messageFontSize=13
 profile.bodyPadding,profile.windowTitleFontSize,profile.memberListFontSize=oldPad,oldTitle,oldMember
 resize(560,245)
end
click(v.filters.sell);assert(row.compare:IsShown())
assert(row.pitch:GetText():find("|cff",1,true),"linked item lacks contrast")
-- The same item in a different scope is a distinct comparison, too.
query(link)
assert(v.itemID==19 and #v.list==1 and v.scope=="sell")
click(row);click(v.posts[1].items[1])
assert(#v.list==2 and v.scope=="all" and v.back:IsVisible(),"Compare lost exact-search origin")
click(v.back)
assert(v.itemID==19 and #v.list==1 and v.scope=="sell" and v.search:GetText()=="[Amber]")
query("amber 3g")
row:GetScript("OnEnter")(row)
assert(tips[1]==s.name and tips[2]:find("discord.gg/Example",1,true))
row:GetScript("OnLeave")(row)
click(row)
assert(v.detail==s and v.posts[1].pitch:GetText():find("3g each") and v.posts[2]:IsShown())
assert(not v.posts[1].meta:GetText():find("posts"))
v.hide:GetScript("OnEnter")(v.hide)
assert(tips[1]=="Hide · "..name)
b:SetHidden(s.key,true);T:LayoutTradeBoard()
assert(owner==v.hide and shown and tips[1]=="Restore · "..name,"restore tooltip lost its action or seller")
b:SetHidden(s.key,false);T:LayoutTradeBoard()
assert(tips[1]=="Hide · "..name)
v.hide:GetScript("OnLeave")(v.hide)
local oldSecond=v.posts[2].post
send(name,"WTS ore 10g")
drain()
assert(v.posts[2].post==oldSecond and v.posts[3].post==s.posts[1],"reading order changed")
local opened,copied,contact
function SetItemRef(link)opened=link end

Core:GetModule("ChatCopy").ShowWebAddress=function(_,url)copied=url end
W.OpenSavedFavorite=function(_,c)contact=c.target end
local r=v.posts[1]
local activate=r:GetScript("OnHyperlinkClick")
activate(r,"item:21","[Amber]","LeftButton")
activate(r,"sunderweb:discord.gg/Other","discord.gg/Other","LeftButton")
assert(not opened and not copied)
activate(r,"item:19","[Amber]","LeftButton")
activate(r,"sunderweb:discord.gg/Example","discord.gg/Example","LeftButton")
assert(opened=="item:19" and copied=="discord.gg/Example" and not contact)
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
combat=true;click(v.whisper);assert(not contact)
combat=false;click(v.whisper);assert(contact==name)
click(v.back)
assert(v.query=="amber 3g" and v.scope=="sell" and #v.list==1)
click(row);click(r.items[1])
assert(v.itemID==19 and #v.list==2)
-- A programmatic SetText callback can arrive after the click has returned.
v.search:GetScript("OnTextChanged")(v.search,false)
assert(v.itemID==19 and v.back:IsVisible() and not row.compare:IsShown(),"deferred edit lost exact item and Back")
click(row);click(v.back);click(v.back)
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
assert(row.pitch:GetText():find("discord.gg/Example",1,true) and row.pitch:GetText():find("|cff",1,true),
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
for i=1,6 do send("Amber "..string.char(64+i),"WTS amber ore 1g") end
drain();query("amber");click(v.filters.sell)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-3)
local readAt=v.scroll:GetVerticalScroll()
assert(readAt>0)
local selected
for _,r in ipairs(v.rows) do if r:IsShown() and r.seller==s then selected=r end end
assert(selected); click(selected);click(v.posts[1].items[1])
assert(v.itemID==19 and v.back:IsVisible())
click(v.back)
assert(v.scope=="sell" and v.query=="amber" and v.scroll:GetVerticalScroll()==readAt)
click(v.clear);query("|cff11aa11"..link.."|r")
assert(v.itemID==19 and #v.list==2)
send("Amber Forge","WTS "..link.." or |Hitem:31|h[Rock]|h")
drain()
click(v.rows[1]);click(v.posts[1].items[2])
assert(v.itemID==31 and v.back:IsVisible())
click(v.back)
assert(v.itemID==19 and v.search:GetText()=="[Amber]")
b:Remove("amber forge")
T:LayoutTradeBoard()
local changes=0
function G:MemberActivityChanged()changes=changes+1 end
click(row);click(v.hide)
assert(changes==1)
assert(s.hidden and #v.list==1)
click(v.filters.hidden)
assert(#v.list==1 and row.seller==s)
click(row);click(v.hide)
assert(changes==2 and not s.hidden)
click(v.clear);query("Elle")
send(name,string.rep("long ad ",120))
drain();click(row)
assert(v.posts[1].pitch:GetHeight()>v.scroll:GetHeight())
-- A blacklist edit can remove just the selected post from a live seller.
local selectedPost=table.remove(s.posts,1)
assert(selectedPost==v.match)
contact=nil
click(v.whisper)
assert(not contact)
T:TradeBoardChanged();drain()
assert(v.empty:IsVisible() and not v.posts[1]:IsVisible() and v.whisper.disabled)
v.whisper:GetScript("OnEvent")(v.whisper,"PLAYER_REGEN_ENABLED")
assert(v.whisper.disabled and not v.whisper:IsVisible(),"withdrawn ad regained a Whisper action")
assert(not v.match and not v.order and not v.posts[1].post and v.posts[1].pitch:GetText()=="",
 "withdrawn terms survived in detail controls")
click(v.back);click(row)
resize(280,160)
assert(v.whisper:GetWidth()>46 and v.back:GetWidth()>32 and v.scroll:GetHeight()>50)
contact=nil
clock=1001;click(v.whisper);assert(not contact)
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
assert(first.meta:GetText():find("101",1,true) and layouts==before,"identical offers rebuilt the entire board")
click(first)
before=layouts
send(advertiser.name,offer.raw);drain()
assert(layouts==before and v.posts[1].meta:GetText():find("102",1,true),"detail repeat was stale")
click(v.back)
before=layouts
send(advertiser.name,offer.raw)
send(advertiser.name,"WTS "..link.." 9g")
send(advertiser.name,"WTS "..link.." 9g")
drain()
assert(layouts==before+1 and first.post.raw:find("9g",1,true) and first.post.count==2,"new terms were mistaken for a repeat")
assert(v.rows[1].compare:IsVisible())
v.scroll:GetScript("OnMouseWheel")(v.scroll,-18)
local older=v.rows[1].seller
press(v.rows[1].compare)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-1)
click(v.rows[1].compare)
assert(v.rows[1].seller~=older and not v.itemID,"recycled Compare press redirected")
-- Compare can wrap its toolbar. A raw offset uses a different unit on the way back.
resize(430,430)
v.scroll:GetScript("OnMouseWheel")(v.scroll,100)
v.scroll:GetScript("OnMouseWheel")(v.scroll,-10)
local initial,place,step=first.post,v.scroll:GetVerticalScroll(),v.rowHeight
click(first);click(v.posts[1].items[1])
assert(step~=v.rowHeight and v.back:IsVisible(),"fixture should cross a toolbar wrap")
click(v.back)
assert(first.post==initial and v.scroll:GetVerticalScroll()==place,"Compare returned to another seller")
-- UIParent visibility can change without a close or a room layout.
function T:IsTradeOpen()return true end
click(first);click(v.posts[1].items[1]);click(first)
local reading=v.match
local function sleep()
 T.room.hubContent:Hide()
 v:GetScript("OnHide")(v)
end
local function wake()
 T.room.hubContent:Show()
 v:GetScript("OnShow")(v)
end
sleep()
assert(not v.ticker and #v.list==0 and not v.detail and not v.match and not v.order,
 "hidden board retained seller records")
assert(not v.origin.list and not v.posts[1].post and not v.posts[1].items[1].item and
 v.posts[1].pitch:GetText()=="" and first.pitch:GetText()=="" and v.who:GetText()=="",
 "hidden comparison retained offers in widgets or origin")
-- A hidden layout from a config change must leave the view suspended.
T:LayoutTradeBoard()
assert(#v.list==0 and not v.ticker and not v.posts[1].post)
wake()
assert(v.match==reading and v.posts[1].post==reading and v.back:IsVisible())
click(v.back);click(v.back)
assert(first.post==initial and v.scroll:GetVerticalScroll()==place,"hidden Compare lost its reading position")
click(first);click(v.posts[1].items[1]);click(first)
press(v.whisper)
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
contact=nil;click(v.whisper);assert(not contact,"stale whisper press targeted another seller")
click(v.back);click(v.back)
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
-- Crossing an expiry must force a fresh layout even if the only event is a repeat.
clock=1101;send("Second Smith","WTS gear");drain()
clock=1901;send("Second Smith","WTS gear");drain()
assert(#v.list==1 and v.list[1].seller.name=="Second Smith" and v.list[1].post.count==2)
-- Keep the pointer over gear while the board buffers a different offer.
v.scroll.hovered=true
first:GetScript("OnEnter")(first)
press(first)
before=layouts
send("Second Smith","WTS gear");drain()
assert(layouts==before and tips[3]:find("×3",1,true),"stationary tip missed repeat")
clock=1962;send("Second Smith","WTS ore");drain()
assert(first.held==first.post.id and tips[2]=="WTS gear" and tips[3]:find("1m ago") and tips[3]:find("2 posts"),
 "buffered offer left stale age or post count")
clock=2000;send("Second Smith","WTS gear");drain()
clock=2863;T:LayoutTradeBoard()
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
clock=3764;send("Third Smith","WTS cloth");drain()
assert(not shown and first.seller.name=="Third Smith","recycled row kept a stale tooltip")
click(first)
assert(not v.detail,"held press transferred to another seller")
v:Hide()
assert(not v.ticker and not v:GetScript("OnUpdate"))
""")
