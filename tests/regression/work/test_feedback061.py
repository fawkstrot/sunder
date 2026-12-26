exec(open('work/test_interactions060.py',encoding='utf-8').read())
lua.execute('''
local m=getmetatable(UIParent).__index
function m:SetTexture(path) self.file=path end
function m:SetOrientation(v) self.orientation=v end
function m:SetValueStep(v) self.step=v end
function m:SetObeyStepOnDrag(v) end
function m:SetThumbTexture(v) self.thumb=self:CreateTexture() end
function m:GetThumbTexture() return self.thumb end
function m:SetMinMaxValues(a,b) self.minimum,self.maximum=a,b end
function m:SetValue(v) self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
''')
lua.execute(Path(os.environ['SUNDER_ADDON_ROOT']+'/Sunder/Modules/WhisperFeedback.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
cfg.minimizedPreviewUntilRead=false;cfg.conversationLayout='list';cfg.minimizedPreviews=true;cfg.minimizedPreviewRows=3;cfg.minimizedPreviewTime=20
cfg.previewConversations=30;W:StartPreview();W:RefreshHubStyle()
W.previewTabScroll:SetHeight(180);W:RefreshConversationNavigation(true)
local rail=W.previewTabScroll.scrollRail
assert(rail:IsShown() and rail.thumb:GetWidth()==3 and rail.thumb:GetHeight()>=18)
function rail:GetEffectiveScale()return .75 end
local function pointer(depth)cursorY=(rail:GetTop()-depth)*rail:GetEffectiveScale() end
mouseDown=true;pointer(rail.thumb:GetHeight()/2);rail:GetScript("OnMouseDown")(rail,"LeftButton")
pointer(rail:GetHeight());rail:GetScript("OnUpdate")(rail)
assert(W.previewTabScroll:GetVerticalScroll()==rail.maximum,"dragging down did not reach the last person")
pointer(0);rail:GetScript("OnUpdate")(rail);assert(W.previewTabScroll:GetVerticalScroll()==0)
mouseDown=false;rail:GetScript("OnUpdate")(rail);assert(not rail:GetScript("OnUpdate"))
mouseDown=true;pointer(rail:GetHeight()/2)
rail:GetScript("OnMouseDown")(rail,"LeftButton");assert(rail:GetScript("OnUpdate"))
rail:Hide();assert(not rail:GetScript("OnUpdate"),"hidden rail retained drag driver")
mouseDown=false
W.previewTabScroll:SetHeight(2000);W:RefreshConversationNavigation(true)
assert(rail:IsShown() and not rail.thumb:IsShown())
W.previewTabScroll:SetHeight(180);W:RefreshConversationNavigation(true);assert(rail.thumb:IsShown())
-- One full-width surface, with no restarted column gradients.
assert(W.whisperSurface and W.whisperSurface:IsShown())
assert(W.whisperSurface.points.TOPLEFT.x==0 and W.whisperSurface.points.TOPRIGHT.relative==W.hub and W.whisperSurface:GetHeight()>=1)
assert(W.whisperSurface.fill.paint.a==Core.db.profile.chatBackgroundColor.a)
assert(W.hubBackground.paint.a==0)
W:SetMinimized(true,true);assert(not W.whisperSurface:IsShown() and not rail:IsShown())
local first,second,third,fourth=unpack(W.previewConversations)
local m=getmetatable(UIParent).__index
local oldGroup,oldGradient,oldMode,oldTransitions=m.CreateAnimationGroup,m.SetGradient,Core.GetChatMotion,Core.chatTransitions
local oldColor=CreateColor
CreateColor=function(...)return {...}end
function m:SetGradient(axis,a,b)self.gradient={axis,a,b}end
function m:CreateAnimationGroup()
 local group={plays=0}
 function group:SetLooping(mode)self.loop=mode end
 function group:CreateAnimation(kind)
  assert(kind=="Alpha")
  local a={}
  for _,key in ipairs({"FromAlpha","ToAlpha","Duration","Order","Smoothing"}) do
   a["Set"..key]=function(self,v)self[key]=v end
  end
  self[#self+1]=a;return a
 end
 function group:Play()self.plays=self.plays+1;self.playing=true end
 function group:IsPlaying()return self.playing end
 function group:Stop()self.playing=false end
 return group
end
local motion="normal"
Core.GetChatMotion=function()return motion end
Core.chatTransitions={}
first.unread=1
for _,c in ipairs({first,second}) do W:QueueMinimizedWhisper(c,true,'A whisper from '..c.name) end
do
 local stack=W.minimizedWhisperTray
 assert(stack.navigation:IsShown() and not stack:GetScript("OnUpdate") and not Core.chatTransitions[stack],
  "full page still doing layout after a prepend")
 local latest=stack.rows[1]
 local retained=latest.entry
 assert(retained.person==second and latest:GetAlpha()==1)
 latest:GetScript("OnMouseDown")(latest,"LeftButton")
 local function aligned()
  local y=stack.navigation:IsShown() and stack.navigation:GetHeight() or 0
  for i=1,stack.pageSize do
   local current=stack.rows[i]
   assert(current.currentY==y and current.points.BOTTOMLEFT.y==y,"notification overlaps another row or pager")
   y=y+current:GetHeight()
  end
 end
 local close=latest.close
 local previous=#W.minimizedWhispers
 assert(stack.pageSize==3 and stack.rows[3]:IsShown())
 cfg.minimizedPreviewRows=2
 close:GetScript("OnMouseDown")(close,"LeftButton")
 W:QueueMinimizedWhisper(third,true,("A long whisper from "..third.name.." "):rep(10))
 assert(stack.pageSize==2 and not stack.rows[3]:IsShown(),"old preview crosses a taller arrival")
 cfg.minimizedPreviewRows=3
 assert(latest:GetHeight()>stack.rows[2]:GetHeight(),"expected a two-line notification")
 aligned()
 close:GetScript("OnClick")(close,"LeftButton")
 assert(#W.minimizedWhispers==previous+1 and latest.entry.person==third,"held dismissal removed the new message")
 assert(stack.rows[2].entry==retained and stack.rows[2]:GetAlpha()==1,"arrival blanked a settled whisper")
 assert(stack.rows[1]==latest and latest:GetAlpha()>0,"arrival left an invisible click target")
 assert(not stack:GetScript("OnUpdate") and not Core.chatTransitions[stack],"settled two-row page retained a layout driver")
 aligned()
 local alpha=latest:GetAlpha()
 W:QueueMinimizedWhisper(fourth,true,'A whisper from '..fourth.name)
 aligned()
 assert(stack.rows[3].entry==retained and stack.rows[3]:GetAlpha()==1,"burst dimmed a settled whisper")
 assert(stack.rows[2].entry.person==third and stack.rows[2]:GetAlpha()>=alpha,"burst restarted the previous fade")
 latest:GetScript("OnClick")(latest)
 assert(W.minimized and latest.entry.person==fourth,"a held press opened a replacement whisper")
end
local tray=W.minimizedWhisperTray
assert(tray.navigation:IsShown() and not tray:GetScript("OnUpdate") and not Core.chatTransitions[tray],
 "paged prepend reanimated a settled stack")
assert(tray.rows[1].entry.person==fourth and tray.rows[3].entry.person==second)
assert(not tray.rows[4] or not tray.rows[4]:IsShown())
assert(tray:GetHeight()>100 and not tray:GetScript('OnUpdate'))
local function inline(row)
 local text=row.snippet:GetText()
 assert(text:find("|c%x%x%x%x%x%x%x%x") and text:find("|r",1,true),"sender lost its color")
 return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t *",""))
end
local row=tray.rows[1]
do
 local glow=assert(tray.unreadFrame,"missing whisper notification glow")
 local pulse=assert(glow.pulse)
 local cap=tray.unreadCount
 local total=first.unread+second.unread+third.unread+fourth.unread
 assert(cap:IsShown() and cap.label:GetText()==total.." unread","unread total omitted an off-page person")
 assert(pulse:IsPlaying() and pulse.loop=="REPEAT" and #pulse==2 and pulse[1].FromAlpha==1 and pulse[1].ToAlpha>0
   and pulse[1].ToAlpha<1 and pulse[2].ToAlpha==1 and pulse[2].Smoothing=="IN_OUT" and pulse[1].Duration>=1.5)
 local plays=pulse.plays
 first.unread=first.unread+7;W:UpdateMinimizedWhispers()
 assert(cap.label:GetText():find(tostring(total+7),1,true) and pulse.plays==plays,"count refresh restarted pulse or used cached queue length")
 first.unread=first.unread-7
 motion="reduced";assert(Core.chatTransitions[pulse])(pulse);W:UpdateMinimizedWhispers()
 assert(not pulse:IsPlaying() and glow:IsShown() and not Core.chatTransitions[pulse])
 motion="off";W:UpdateMinimizedWhispers();assert(not pulse:IsPlaying())
 motion="normal";W:UpdateMinimizedWhispers();assert(pulse:IsPlaying())
 tray:Hide();assert(not pulse:IsPlaying() and not cap:IsShown() and not Core.chatTransitions[pulse])
 tray:Show();assert(pulse:IsPlaying() and cap:IsShown())
 local oldSpace=W.ToastStackSpace
 local space=tray.rows[1]:GetHeight()+tray.navigation:GetHeight()+1
 function W:ToastStackSpace()return 0,space end
 W:UpdateMinimizedWhispers()
 assert(tray.below and tray.pageSize==1 and tray.navigation:IsShown() and not cap:IsShown(),
   "a count in a cramped gap would cover the room")
 space=space+24;W:UpdateMinimizedWhispers()
 assert(cap:IsShown() and tray.anchorGap==tray.anchorInset+24 and cap.points.BOTTOMLEFT.relative==tray,
   "below-room stack did not reserve a separate count above the rows")
 W.ToastStackSpace=oldSpace;W:UpdateMinimizedWhispers()
end
assert(not row.name and inline(row)==fourth.name..": A whisper from "..fourth.name,"notification must show sender and message inline")
assert(tray.windowSurface and tray.windowSurface.bodyTop==0 and not row.fill and not tray.rows[2].fill,
 "notifications need a single shared surface without a title band")
assert(row.close:GetWidth()==24 and row.close:GetHeight()==24 and row.close.icon:GetWidth()==12 and row.close.icon:GetHeight()==12)
fourth.favorite=true;W:UpdateMinimizedWhispers()
assert(row.star and row.star:IsShown() and row.star.file:find('favorite-filled.tga',1,true),'favorite notification lost its filled star')
assert(row.star:GetWidth()==12 and row.snippet.points.TOPLEFT.x>=row.star.points.TOPLEFT.x+12)
fourth.favorite=false
W:UpdateMinimizedWhispers()
assert(not row.star:IsShown(),"unstar left a stale notification badge")
local oldPadding=Core.db.profile.bodyPadding
Core.db.profile.bodyPadding=0;W:UpdateMinimizedWhispers();assert(row.snippet.points.TOPLEFT.x==0)
Core.db.profile.bodyPadding=19;W:UpdateMinimizedWhispers();assert(tray.rows[1].snippet.points.TOPLEFT.x==19)
Core.db.profile.bodyPadding=oldPadding
local original=#W.minimizedWhispers
W:QueueMinimizedWhisper(fourth,true,'Updated whisper');assert(#W.minimizedWhispers==original+1)
assert(tray.unreadCount.total==first.unread+second.unread+third.unread+fourth.unread,"duplicate stacked sender counted twice")
assert(tray.rows[1]==row and inline(row)==fourth.name..': Updated whisper' and row.entry.text=='Updated whisper')
do
 -- Model native unwrapped width and a same-size font swap on a recycled row.
 local methods=getmetatable(UIParent).__index
 local measure,apply,resolve=methods.GetUnboundedStringWidth,fontAdapter.ApplyLabel,fontAdapter.ResolvePath
 local p=Core.db.profile
 local oldSize,oldTab,oldFace,oldWidth=p.messageFontSize,p.tabFontSize,p.messageFont,W.hub:GetWidth()
 function methods:GetUnboundedStringWidth()
   local text=(self:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t","*")
   return #text*select(2,self:GetFont())*.5
 end
 function fontAdapter:ResolvePath(role,...)
   if role=="messageFont" then return p.messageFont end
   return resolve(self,role,...)
 end
 function fontAdapter:ApplyLabel(label,size,role)
   if role=="messageFont" then label:SetFont(self:ResolvePath(role),size,"")
   else apply(self,label,size,role) end
 end
 local entry=row.entry
 local function check()
   W:RefreshHubStyle()
   local face,size=row.snippet:GetFont()
   assert(row.entry==entry and tray.rows[1]==row and inline(row)==fourth.name..": Updated whisper")
   assert(face==p.messageFont and size==p.messageFontSize,"queued notification retained a stale font")
   assert(tray.navigation:IsShown() and tray.navigation.label:GetText()=="1–3 / "..(original+1),"font change lost the current page")
 end
 W.hub:SetWidth(760)
 p.tabFontSize,p.messageFontSize,p.messageFont=8,13,"First.ttf"
 check()
 local small=row:GetHeight()
 p.messageFontSize=24
 check()
 local cap=tray.unreadCount
 assert(select(2,cap.label:GetFont())==14 and cap:GetWidth()>=cap.label:GetUnboundedStringWidth()+20,
   "large message type clipped the unread capsule")
 local single=row:GetHeight()
 assert(single>small,"font growth did not resize the notification")
 p.messageFont="Second.ttf"
 check()
 W.hub:SetWidth(200);W:UpdateMinimizedWhispers()
 local oldUnread=fourth.unread
 fourth.unread=100000;W:UpdateMinimizedWhispers()
 assert(cap:GetWidth()<=200 and cap:GetWidth()>=cap.label:GetUnboundedStringWidth()+20,
   "wide unread count overflowed the narrow stack")
 fourth.unread=oldUnread;W:UpdateMinimizedWhispers()
 assert(tray.navigation:IsShown() and tray.scrollRail:IsShown(),"narrow notifications lost their pager or rail")
 assert(row.snippet.maxLines==2 and row:GetHeight()>single and row:GetHeight()<=single*2,
   "narrow notification should wrap once")
 assert(row.snippet.points.TOPLEFT.x==W:BodyPadding() and inline(row)==fourth.name..": Updated whisper")
 assert(tray.rows[2].targetY>=row.targetY+row:GetHeight(),"wrapped notification covered its neighbor")
 W.hub:SetWidth(760);W:UpdateMinimizedWhispers()
 assert(row:GetHeight()==single and row.entry==entry,"widened notification retained a second line")
 methods.GetUnboundedStringWidth,fontAdapter.ApplyLabel,fontAdapter.ResolvePath=measure,apply,resolve
 p.messageFontSize,p.tabFontSize,p.messageFont=oldSize,oldTab,oldFace
 W.hub:SetWidth(oldWidth);W:RefreshHubStyle();W:UpdateMinimizedWhispers()
end
local remaining=0;for _,entry in ipairs(W.minimizedWhispers) do if entry.person~=fourth then remaining=remaining+1 end end
tray.rows[2]:GetScript('OnClick')()
assert(not W.minimized and W.previewConversations[W.previewSelected]==fourth)
local finish=W.hub:GetScript('OnUpdate');if finish then finish(W.hub,.3) end
assert(#W.minimizedWhispers==remaining and W.previewTabs[W.previewSelected].pinRecord==fourth)
-- Toggle off means no tray; expiry does not clear unread counts.
W.minimizedWhispers={};cfg.minimizedPreviews=false;W:SetMinimized(true,true);W:QueueMinimizedWhisper(first,true,'hidden');assert(#W.minimizedWhispers==0)
cfg.minimizedPreviews=true;first.unread=7;W:QueueMinimizedWhisper(first,true,'expires')
do
 local animate=assert(tray:GetScript("OnUpdate"),"new unpaged stack lost its entrance")
 animate(tray,.045)
 assert(tray.rows[1]:GetAlpha()>0 and tray.rows[1]:GetAlpha()<1 and Core.chatTransitions[tray])
 animate(tray,.2)
 assert(tray.rows[1]:GetAlpha()==1 and not tray:GetScript("OnUpdate") and not Core.chatTransitions[tray])
end
now=GetTime()+21;W:UpdateMinimizedWhispers()
assert(#W.minimizedWhispers==0 and first.unread==7)
assert(not tray.unreadFrame.pulse:IsPlaying() and not tray.unreadCount:IsShown(),"expired tray kept pulsing")
W:QueueMinimizedWhisper(first,true,'seed',true)
W:QueueMinimizedWhisper(first,true,'seed',true)
assert(#W.minimizedWhispers==1 and tray.unreadCount.total==7,"one seed must represent the full unread conversation")
W:DismissMinimizedWhisper(first)
assert(not tray.unreadCount:IsShown() and not tray.unreadFrame.pulse:IsPlaying() and first.unread==7)
m.CreateAnimationGroup,m.SetGradient,Core.GetChatMotion,Core.chatTransitions=oldGroup,oldGradient,oldMode,oldTransitions
CreateColor=oldColor
-- The detached sample queues clear alongside all test content.
W:PreviewAction('Detach',second);local detached=second.host;detached:SetMinimized(true,true)
detached:QueueMinimizedWhisper(second,true,'detached test');assert(#detached.minimizedWhispers>=1)
W:ClearPreviewData();assert(#detached.minimizedWhispers==0)
-- Native previews restore the selected real conversation, with the native renderer/editor.
W:OpenMessages();local real=conversation('ChatFramePreviewReal','PreviewReal-Realm')
W:OnWindowOpened(real);drain();W:MoveToWorkspace(real,'messages');W:SetMinimized(true,true)
W.records[real].unread=1;W:QueueMinimizedWhisper(real,false,'A real incoming whisper')
local priorTotal=tray.unreadCount.total
W.records[real].unread=4;W:UpdateMinimizedWhispers()
assert(tray.unreadCount.total==priorTotal+3,"a native whisper must use the live record")
local realRow=W.minimizedWhisperTray.rows[1]
assert(inline(realRow)==realRow.entry.name..": A real incoming whisper")
do
 local bn=CreateFrame("Frame","ChatFrameNotificationAccount")
 bn.chatType,bn.chatTarget="BN_WHISPER",42
 local record={verifiedAccountID=42,frame=bn}
 W.records[bn]=record
 local evidence={battleNetCharacter="Tala River",battleNetCharacterKey="tala river-realm",battleNetAccountID=42}
 W:QueueMinimizedWhisper(bn,false,"[Tala] whispers: At the bridge.",false,evidence)
 assert(inline(realRow)=="Tala River: At the bridge." and not realRow.star:IsShown())
 W:SetPersonFavorite("tala river-realm","Tala River-Realm",true)
 assert(realRow.star:IsShown() and not W:IsFavorite(bn),"queued account label did not follow a character favorite")
 W:SetPersonFavorite("tala river-realm","Tala River-Realm",false)
 assert(not realRow.star:IsShown(),"queued account retained a removed character favorite")
 W:DismissMinimizedWhisper(bn)
 W.records[bn]=nil
 assert(realRow.entry.person==real and not realRow.star:IsShown())
end
realRow:GetScript('OnClick')()
assert(not W.minimized and W.selected==real)
assert(tray.unreadCount.total==priorTotal-1,"opening a conversation left its unread messages in the count")
for _,entry in ipairs(W.minimizedWhispers) do assert(entry.person~=real) end
local f=W.hub:GetScript('OnUpdate');if f then f(W.hub,.3) end
local window=Core:GetModule('UIManager'):GetChatWindow(real)
assert(window.slidingMessageFrame.whisperFullSurface and window.slidingMessageFrame:GetParent()==W.hubContent)
W:Place(real,'main',false);assert(not window.slidingMessageFrame.whisperFullSurface)
''')
print('Whisper feedback checks passed: proportional draggable overflow scrollbar, end cues, full-width gradient, bounded upward previews, deduplication, click-to-restore/select, option off, expiry/unread preservation, detached test cleanup and native renderer reset on redock.')


lua.execute("Core.Components.SlidingMessageFrameMixin={};Core.Components.SlidingMessageFrameHelpers={}")
lua.execute(Path(os.environ['SUNDER_ADDON_ROOT']+'/Sunder/Components/SlidingMessageFrameLayout.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
local line={SetBackgroundCoverage=function(self,n) self.coverage=n end}
local frame={whisperFullSurface=true,state={messages={line}},gapBackground=CreateFrame('Frame')}
Core.Components.SlidingMessageFrameMixin.UpdateGapBackground(frame)
assert(line.coverage==1 and frame.gapBackground:GetAlpha()==0)
''')
print('Native background integration passed: grouped rows and gap filler defer to the shared full-width surface.')


lua.execute('''
local wm=Core.Components.WindowManager
local owner=CreateFrame("ScrollFrame",nil,UIParent)
local native=CreateFrame("Slider",nil,owner)
local child=CreateFrame("Frame",nil,owner)
owner:SetHeight(100);child:SetHeight(400)
native:SetMinMaxValues(0,1000)
function native:GetMinMaxValues()return self.minimum,self.maximum end
function native:GetValue()return self.value end
native:SetValue(500)
wm:BindWidgetScrollRail(owner,native,child)
local rail=owner.scrollRail
assert(rail and rail.maximum==300 and not native:IsShown())
rail.writeOffset(owner,75);assert(native:GetValue()==250)
native:SetValue(1000);assert(rail.thumbOffset==rail:GetHeight()-rail.thumb:GetHeight())
child:SetHeight(50);assert(not rail.thumb:IsShown())
native:Show();assert(not native:IsShown())
owner:Hide();assert(not rail:IsShown())
owner:Show();assert(rail:IsShown())
''')
