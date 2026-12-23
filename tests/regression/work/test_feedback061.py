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
first.unread=1
for _,c in ipairs({first,second,third,fourth}) do W:QueueMinimizedWhisper(c,true,'A whisper from '..c.name) end
local tray=W.minimizedWhisperTray
local animate=tray:GetScript('OnUpdate');assert(animate);animate(tray,.2)
assert(tray.rows[1].entry.person==fourth and tray.rows[3].entry.person==second)
assert(not tray.rows[4] or not tray.rows[4]:IsShown())
assert(tray:GetHeight()>100 and not tray:GetScript('OnUpdate'))
local function inline(row)
 local text=row.snippet:GetText()
 assert(text:find("|c%x%x%x%x%x%x%x%x") and text:find("|r",1,true),"sender lost its color")
 return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t *",""))
end
local row=tray.rows[1]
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
 local single=row:GetHeight()
 assert(single>small,"font growth did not resize the notification")
 p.messageFont="Second.ttf"
 check()
 W.hub:SetWidth(200);W:UpdateMinimizedWhispers()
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
cfg.minimizedPreviews=true;first.unread=7;W:QueueMinimizedWhisper(first,true,'expires');now=GetTime()+21;W:UpdateMinimizedWhispers()
assert(#W.minimizedWhispers==0 and first.unread==7)
-- The detached sample queues clear alongside all test content.
W:PreviewAction('Detach',second);local detached=second.host;detached:SetMinimized(true,true)
detached:QueueMinimizedWhisper(second,true,'detached test');assert(#detached.minimizedWhispers>=1)
W:ClearPreviewData();assert(#detached.minimizedWhispers==0)
-- Native previews restore the selected real conversation, with the native renderer/editor.
W:OpenMessages();local real=conversation('ChatFramePreviewReal','PreviewReal-Realm')
W:OnWindowOpened(real);drain();W:MoveToWorkspace(real,'messages');W:SetMinimized(true,true)
W.records[real].unread=1;W:QueueMinimizedWhisper(real,false,'A real incoming whisper')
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
