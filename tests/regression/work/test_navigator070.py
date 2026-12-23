exec(open('work/test_repair062.py',encoding='utf-8').read())
lua.execute('''
local m=getmetatable(UIParent).__index
function m:SetScrollOffset(n) self.scrollOffset=n end
cfg.minimizedPreviewUntilRead=true;cfg.minimizedPreviewRows=5;cfg.minimizedPreviews=true
W:ClearPreviewData();W:StartPreview();W:SetMinimized(false,true);W.minimizedWhispers={};W.whisperToastOffset=0
local c=W.previewConversations[2]
for i=1,60 do
 local line={text='Individual message '..i,outgoing=false,time=GetServerTime()};c.lines[#c.lines+1]=line
 W:QueueMinimizedWhisper(c,true,line.text)
end
assert(#W.minimizedWhispers==50 and W.minimizedWhispers[1].text=='Individual message 60')
local tray=W.minimizedWhisperTray;local anim=tray:GetScript('OnUpdate');if anim then anim(tray,.3) end
assert(tray:IsShown() and tray.rows[5]:IsShown() and (not tray.rows[6] or not tray.rows[6]:IsShown()) and tray.navigation:IsShown())
do
 local top,bottom=W.hub.GetTop,W.hub.GetBottom
 -- Use the actual top of the third row, including the pager and separators.
 local fit=tray.rows[3].currentY+tray.rows[3]:GetHeight()
 assert(tray.rows[1].currentY>=tray.navigation:GetHeight(),"first row covered the pager")
 for i=2,5 do
   local prior=tray.rows[i-1]
   assert(tray.rows[i].currentY>=prior.currentY+prior:GetHeight(),"paged notifications overlap")
 end
 function W.hub:GetTop() return UIParent:GetTop()-6-fit-1 end
 local function settle()
   W:UpdateMinimizedWhispers()
   local update=tray:GetScript("OnUpdate");if update then update(tray,.3) end
 end
 settle()
 assert(tray:GetHeight()<=fit+1 and tray.rows[3]:IsShown() and not tray.rows[4]:IsShown(),"toast stack covered the window header")
 assert(tray.points.BOTTOMLEFT and tray.navigation.label:GetText()=="1–3 / 50")
 tray.navigation.next:GetScript("OnClick")(tray.navigation.next,"LeftButton")
 assert(W.whisperToastOffset==3 and tray.rows[1].entry.text=="Individual message 57","a smaller page skipped entries")
 tray.navigation.previous:GetScript("OnClick")(tray.navigation.previous,"LeftButton")
 assert(W.whisperToastOffset==0 and cfg.minimizedPreviewRows==5)
 function W.hub:GetTop() return UIParent:GetTop()-2 end
 function W.hub:GetBottom() return UIParent:GetBottom()+6+fit+2 end
 settle()
 assert(tray.points.TOPLEFT and tray.points.TOPLEFT.relative==W.hub and tray:GetHeight()<=fit+1,"stack could not clear the top edge")
 -- A short first row and pager can fit above even when a wrapped row cannot.
 -- Keep placement stable across backfill, paging and the next refresh.
 local queue,width=W.minimizedWhispers,W.hub:GetWidth()
 local profile=Core.db.profile
 local size,pad,leading=profile.messageFontSize,profile.bodyPadding,profile.messageLeading
 profile.messageFontSize,profile.bodyPadding,profile.messageLeading=13,8,0
 W.hub:SetWidth(360)
 function W.hub:GetTop() return UIParent:GetTop()-66 end
 function W.hub:GetBottom() return UIParent:GetBottom()+300 end
 W.minimizedWhispers={}
 W:QueueMinimizedWhisper(c,true,("Words "):rep(40))
 W:QueueMinimizedWhisper(c,true,"Short.")
 settle()
 if tray.pageSize==1 then W:PageWhisperToasts(1) end
 settle();settle()
 assert(tray.pageSize==2 and tray.below==W.hub and not tray.navigation:IsShown(),
   "older wrapped whisper vanished on the next refresh")
 assert(tray.rows[2]:GetHeight()>tray.rows[1]:GetHeight())
 cfg.minimizedPreviewRows=1;settle()
 W:PageWhisperToasts(1);settle()
 assert(tray.below==W.hub and W.whisperToastOffset==1 and tray.rows[1].entry==W.minimizedWhispers[2])
 W:PageWhisperToasts(-1);settle()
 assert(tray.below==W.hub and W.whisperToastOffset==0 and tray.rows[1].entry==W.minimizedWhispers[1])
 -- A star can push a prior page over the wrapping threshold while it is
 -- offscreen. Newer must still land on the adjacent message in both cases.
 cfg.minimizedPreviewRows=5
 W.minimizedWhispers={}
 function W.hub:GetTop() return UIParent:GetTop()-100 end
 local measure=tray.measure.GetUnboundedStringWidth
 function tray.measure:GetUnboundedStringWidth()
   return self:GetText():find("borderline",1,true) and 307 or 40
 end
 for i=6,1,-1 do W:QueueMinimizedWhisper({name="Sera",host=W},true,i==2 and "borderline" or "Yo") end
 settle()
 local second=W.minimizedWhispers[2]
 assert(tray.pageSize==2 and tray.rows[2].entry==second)
 W:PageWhisperToasts(2);settle()
 assert(tray.newer==2)
 second.person.favorite=true;W:RefreshPersonFavorites();settle()
 tray.navigation.previous:GetScript("OnClick")(tray.navigation.previous,"LeftButton");settle()
 assert(tray.pageSize==1 and tray.rows[1].entry==second,"Newer skipped a newly starred whisper")
 W:PageWhisperToasts(1);settle()
 second.person.favorite=false;W:RefreshPersonFavorites();settle()
 assert(tray.newer==2,"Newer did not reclaim space after unstarring")
 W:PageWhisperToasts(-tray.newer);settle()
 assert(W.whisperToastOffset==0 and tray.pageSize==2 and tray.rows[2].entry==second)
 tray.measure.GetUnboundedStringWidth=measure
 W.minimizedWhispers=queue;cfg.minimizedPreviewRows=5
 profile.messageFontSize,profile.bodyPadding,profile.messageLeading=size,pad,leading
 W.hub:SetWidth(width)
 W.hub.GetTop,W.hub.GetBottom=top,bottom
 settle()
 assert(tray.rows[5]:IsShown() and tray.navigation.label:GetText()=="1–5 / 50" and #W.minimizedWhispers==50)
end
-- A new page (or an arrival) can rebind a visible row between press and release.
do
 local row=tray.rows[1]
 for _,button in ipairs({row,row.close}) do
   local down=button:GetScript("OnMouseDown")
   if down then down(button,"LeftButton") end
   W:PageWhisperToasts(1)
   button:GetScript("OnClick")(button,"LeftButton")
   assert(#W.minimizedWhispers==50 and not W.pendingWhisperToast,"stale press acted on a different notification")
   W:PageWhisperToasts(-1)
 end
end
W:PageWhisperToasts(5);assert(W.whisperToastOffset==5 and tray.rows[1].entry.text=='Individual message 55')
local target=tray.rows[3].entry;local retained=#W.minimizedWhispers
for i,person in ipairs(W.previewConversations) do if person==c then W:SelectPreviewConversation(i);break end end;W:JumpToWhisperToast(target)
assert(W.previewConversations[W.previewSelected]==c and W.previewJumpLine==target.line)
assert(W.previewBody.scrollOffset==W.previewRenderedRows-target.line.renderedRow and #W.minimizedWhispers==retained)
assert(not W.previewBody.whisperJumpFlash,'sample cue covered the whole transcript')
local body=W.previewBody
local clear,rail=body.Clear,body.RefreshScrollRail
function body:GetScrollOffset() return self.scrollOffset end
function body:RefreshScrollRail() self.offsetAtRefresh=self.scrollOffset end
function body:Clear() clear(self);self.scrollOffset=0 end
body:SetScrollOffset(7);now=now+1;W:Tick()
assert(not W.previewJumpLine and body.scrollOffset==7,'preview cue did not expire in place')
assert(not body.rows[target.line.renderedRow]:find('|cffffc738',1,true))
W:JumpToWhisperToast(target);body:Hide();body.GetScrollOffset=nil;body:Show();assert(not W.previewJumpLine)
W:JumpToWhisperToast(target);W:SelectPreviewConversation(1);assert(not W.previewJumpLine)
for i,person in ipairs(W.previewConversations) do if person==c then W:SelectPreviewConversation(i);break end end
local motion=Core.GetChatMotion
for _,mode in ipairs({'off','reduced'}) do
  Core.GetChatMotion=function() return mode end
  W:JumpToWhisperToast(target)
  assert(not W.previewJumpLine and body.scrollOffset==W.previewRenderedRows-target.line.renderedRow)
end
Core.GetChatMotion=motion
body.GetScrollOffset,body.RefreshScrollRail,body.Clear=nil,rail,nil
local old=tray.rows[1].entry
W.minimized=true;c.lines[#c.lines+1]={text='arriving while browsing',outgoing=false,time=GetServerTime()};W:QueueMinimizedWhisper(c,true,'arriving while browsing')
assert(tray.rows[1].entry==old and W.whisperToastOffset==6)
W:DismissMinimizedWhisper(c,target);assert(#W.minimizedWhispers==49)
for _,entry in ipairs(W.minimizedWhispers) do assert(entry~=target) end
cfg.minimizedPreviewRows=10;W:PageWhisperToasts(-100);assert(tray.rows[10].entry and W.whisperToastOffset==0)
c.unread=0;now=GetTime()+1000;W:UpdateMinimizedWhispers();assert(#W.minimizedWhispers==49)
cfg.minimizedPreviewUntilRead=false;W:UpdateMinimizedWhispers();assert(#W.minimizedWhispers==0)
-- Class colors use normal whisper metadata; unknown classes retain theme text.
RAID_CLASS_COLORS={MAGE={r=.25,g=.78,b=.92}}
function GetPlayerInfoByGUID(guid) return 'Mage','MAGE' end
W:RememberWhisperClass('Example-Realm','Player-1')
local real=conversation('ChatFrameNavigatorTest','Example-Realm');W:OnWindowOpened(real);drain()
W.records[real].key='example-realm'
local r,g,b=W:ConversationLabelColor(false,real);assert(r==.25 and g==.78 and b==.92)
W:ClearPreviewData();cfg.idleWhisperAction='minimize';cfg.visibility='timer';cfg.holdTime=5;cfg.fadeTime=1
W:OpenMessages();W:MoveToWorkspace(real,'messages');W:SetMinimized(false,true)
W:HubSettings().keepMessagesOpen=false;W.records[real].unread=0;W.records[real].lastActivity=GetTime()-50;W.hubOpenedAt=GetTime()-50
W.hub.IsMouseOver=function() return false end
Core.sunderMoverUnlocked=false;cfg.keepUnread=false;for _,record in pairs(W.records) do record.pinned=false;record.unread=0;record.lastActivity=GetTime()-50 end
now=GetTime()+2;W:Tick();assert(W.minimized and W.hub:IsShown() and W.hub:GetAlpha()==1)
''')
print('0.7 navigator checks passed: 50 individual entries, five expanded rows, 1–10 row limits, paging, exact sample target, retained read history, stable browsing on arrivals, individual dismissal, expiry, class metadata and idle collapse.')

lua.execute("""
local frame=conversation('ChatFramePreciseToast','Precise-Realm');W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,'messages')
local window=Core:GetModule('UIManager'):GetChatWindow(frame);local smf=window.slidingMessageFrame
function frame:GetNumMessages() return self.nativeCount or 2 end
function frame:GetMessageInfo(i) return 'Repeated text' end
W.minimized=true;W:QueueMinimizedWhisper(frame,false)
local target=W.minimizedWhispers[1];assert(target.nativeIndex==2 and target.raw=='Repeated text')
frame.nativeCount=3;smf.state={messages={}}
for i=1,3 do local line=CreateFrame('Frame',nil,smf);line.sourceText='Repeated text';line.sourceFrame=frame;smf.state.messages[i]=line end
local methods=getmetatable(UIParent).__index
local mouse,gradient,color=methods.EnableMouse,methods.SetGradient,CreateColor
function methods:EnableMouse(enabled) self.mouseEnabled=enabled end
function methods:SetGradient(...) self.gradient={...} end
function CreateColor(...) return {...} end
savedTransitions=Core.chatTransitions;Core.chatTransitions={}
local a,b,c=unpack(smf.state.messages)
b:SetSize(96,64);b.sunderDateHeight=24
function smf:SetScrollPosition(index,offset) self.testScrollIndex=index end
W:JumpToWhisperToast(target)
assert(smf.testScrollIndex==2 and smf.state.messages[2].whisperJumpFlash,'matched the wrong repeated message')
local cue=b.whisperJumpFlash
assert(cue.edge and cue.wash and cue.mouseEnabled==false,'missing noninteractive golden cue')
assert(cue.points.TOPLEFT.y==-24 and cue.points.BOTTOMRIGHT.y==0 and b:GetHeight()==64 and b:GetWidth()==96)
assert(cue.edge:GetWidth()<=2 and cue.wash.gradient[1]=='HORIZONTAL' and cue.wash.gradient[3][4]==0)
cue:GetScript('OnUpdate')(cue,.4);assert(cue:GetAlpha()>0 and cue:GetAlpha()<1)
target.nativeIndex=3;W:JumpToWhisperToast(target)
assert(c.whisperJumpFlash==cue and not b.whisperJumpFlash and cue:GetParent()==c and cue:GetAlpha()==1)
assert(cue.points.TOPLEFT.y==0 and not a.whisperJumpFlash)
cue:GetScript('OnUpdate')(cue,1)
assert(not cue:IsShown() and not cue:GetScript('OnUpdate') and not Core.chatTransitions[cue])
W:JumpToWhisperToast(target);cue:Hide()
assert(not cue:GetScript('OnUpdate') and not Core.chatTransitions[cue])
W:JumpToWhisperToast(target);target.nativeIndex=4;W:JumpToWhisperToast(target)
assert(not cue:IsShown(),'absent target left a stale cue')
target.nativeIndex=2;smf.testScrollIndex=nil
local accessible=canaccessvalue
function canaccessvalue(v) return v~='Repeated text' end
W:JumpToWhisperToast(target);assert(not smf.testScrollIndex,'inaccessible history matched')
canaccessvalue=accessible
local count=frame.GetNumMessages
function frame:GetNumMessages() error('unavailable') end
W:JumpToWhisperToast(target);assert(not smf.testScrollIndex)
frame.GetNumMessages=count
methods.EnableMouse,methods.SetGradient,CreateColor=mouse,gradient,color
-- Pooled native frames must not expose the previous recipient's toast.
W.records[frame]={unread=0};W:UpdateMinimizedWhispers()
for _,entry in ipairs(W.minimizedWhispers) do assert(entry~=target) end
""")
print('Native target checks passed: repeated text resolves by exact position; recycled chat frames retire stale rows.')

lua.execute("""
local frame=conversation('ChatFrameQueuedToast','Queued-Realm');W:OnWindowOpened(frame);drain();W:MoveToWorkspace(frame,'messages')
W.minimized=true
local args={frame,'This is the arriving message'}
W:QueueMinimizedWhisper(frame,false,args[2],nil,args)
local entry=W.minimizedWhispers[1];assert(entry.text==args[2])
local smf=Core:GetModule('UIManager'):GetChatWindow(frame).slidingMessageFrame
local line=CreateFrame('Frame',nil,smf);line.sourceFrame=frame;line.whisperSourceToken=args
smf.state={messages={line}};function smf:SetScrollPosition(i) self.queuedTarget=i end
W:JumpToWhisperToast(entry);assert(smf.queuedTarget==1 and line.whisperJumpFlash)
W:SetMinimized(false,true);W:SelectConversation(frame,false);W.hub:Show();smf:Show()
-- A native renderer embeds AceHook. Only its viewport accepts a normal
-- Frame:HookScript. A click can precede both the next tick and row rendering.
smf.viewport=CreateFrame('Frame',nil,smf)
local hook=smf.HookScript
smf.HookScript=function() error("attempt to hook AceHook as a Frame") end
local function click()
  smf.queuedTarget=nil
  entry={person=frame,record=W.records[frame],nativeToken=args}
  W:OpenMinimizedWhisper(entry)
  assert(W.pendingWhisperToast==entry)
end
click();local selected=W.selected;W.selected=nil;W:Tick()
assert(not smf.queuedTarget and not W.pendingWhisperToast,"jump changed a conversation left before the first tick")
W.selected=selected
click();local group=entry.record.workspace;entry.record.workspace="another";W:Tick()
assert(not smf.queuedTarget and not W.pendingWhisperToast,"jump crossed a workspace move")
entry.record.workspace=group
click();smf.viewport:Hide();smf.viewport:Show();W:Tick()
assert(not smf.queuedTarget and not W.pendingWhisperToast,"hide before the first tick kept the jump")
local function pending()
  smf.state={messages={},incomingMessages={args}}
  click();W:Tick()
  assert(W.pendingWhisperToast==entry and not smf.queuedTarget,'lost undrained token')
end
local function drainTarget(expected)
  smf.state={messages={line},incomingMessages={}};W:Tick()
  assert(not W.pendingWhisperToast and smf.queuedTarget==expected)
end
pending();drainTarget(1)
smf.queuedTarget=nil
smf.state={messages={},incomingMessages={args}}
W:JumpToWhisperToast({person=frame,record=W.records[frame],nativeToken=args})
drainTarget(1)
pending();now=now+2;drainTarget(nil)
pending();smf.viewport:Hide();smf.viewport:Show();drainTarget(nil)
pending();local selected=W.selected;W.selected=nil;drainTarget(nil);W.selected=selected
pending();local direct={person=frame,record=entry.record,nativeToken={frame,'other'}}
W:JumpToWhisperToast(direct);drainTarget(nil)
pending();local old=W.records[frame];W.records[frame]=setmetatable({},{__index=old});drainTarget(nil);W.records[frame]=old
smf.HookScript=hook
""")
lua.execute("""
savedPool=CreateObjectPool
function CreateObjectPool(create,release) return {Release=release} end
poolVars={{Components={}},Constants}
""")
lua.execute((root/"Components"/"MessageLine.lua").read_text(encoding="utf-8"),"Sunder",lua.globals().poolVars)
lua.execute("""
local renderer=CreateFrame('Frame',nil,UIParent)
function renderer:GetLayoutWidth() return 96 end
local pool=poolVars[1].Components.CreateMessageLinePool(renderer,renderer)
local row=CreateFrame('Frame',nil,renderer)
row.sunderRenderer=renderer;row.whisperSourceToken={}
function row:QuickHide() self:Hide() end
function row:ClearChainAnchor() end
row.text={ClearText=function() end}
W:FlashWhisperMessage(row)
local cue=row.whisperJumpFlash
-- A hidden ancestor can suppress delivery of another OnHide at release.
local hide=cue.Hide
function cue:Hide() self.shown=false end
pool:Release(row);row:Show()
cue.Hide=hide
assert(not row.whisperSourceToken and not row.whisperJumpFlash and not cue:IsShown() and not cue:GetScript("OnUpdate"))
W:FlashWhisperMessage(row);assert(row.whisperJumpFlash==cue)
Core.chatTransitions[cue](cue)
assert(not cue:IsShown() and not Core.chatTransitions[cue])
local previous=Core.GetChatMotion
for _,mode in ipairs({"off","reduced"}) do
  Core.GetChatMotion=function() return mode end
  W:FlashWhisperMessage(row);assert(not cue:IsShown() and not cue:GetScript("OnUpdate"))
end
Core.GetChatMotion=previous
Core.chatTransitions=savedTransitions
CreateObjectPool=savedPool
poolVars,savedPool,savedTransitions=nil,nil,nil
""")
print('Native pre-hook integration passed: toast uses the arriving message and follows its renderer token, independent of native-history timing.')

lua.execute("""
W:ClearPreviewData();W:StartPreview();W:SetMinimized(false,true)
W.previewSimulation={};W.SimulationWindowAlpha=function() return .1 end
local oldTick=W.TickMessageSimulation;W.TickMessageSimulation=function() end
W.simulationStatus:Show();W:Tick();assert(W.minimized and W.collapseAnimation)
assert(W.minimizedWhisperTray.anchorInset==W.simulationStatus:GetHeight()+12)
local animation=W.hub:GetScript('OnUpdate');animation(W.hub,.2)
now=GetTime()+1;W:Tick();assert(W.hub:GetScript('OnUpdate')==animation,'idle tick restarted collapse animation')
animation(W.hub,.1);assert(not W.collapseAnimation and W.hub:IsShown())
W.previewSimulation=nil;W.TickMessageSimulation=oldTick;W:ClearPreviewData()
""")
print('Idle animation check passed: repeated simulation fade ticks do not restart an active collapse.')

