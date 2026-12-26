from work.caret_cases import check_caret
from work.composer_cases import check_composer
from work.guild_firstnew_cases import guild_firstnew_cases
from work.whisper_fixture import create_whispers, root

check_caret()
check_composer()

lua = create_whispers()
lua.execute("""
local wm=Core.Components.WindowManager
local button=CreateFrame("Button",nil,UIParent)
button:SetSize(112,24);button:SetText("Action")
local label=button:GetFontString()
label:SetTextColor(.45,.52,.6)
local fontSize=select(2,label:GetFont())
local down,up,clicked=0,0,0
button:SetScript("OnMouseDown",function()down=down+1 end)
button:SetScript("OnMouseUp",function()up=up+1 end)
button:SetScript("OnClick",function()clicked=clicked+1 end)
wm:BindTextFeedback(button,label)
local function fire(event) button:GetScript(event)(button,"LeftButton") end
fire("OnEnter")
local hover=label.textColor[2]
assert(hover>.52)
fire("OnMouseDown")
assert(label.textColor[2]~=hover,"held action looks identical to hover")
assert(button:GetWidth()==112 and button:GetHeight()==24 and label:GetText()=="Action" and select(2,label:GetFont())==fontSize)
fire("OnMouseUp")
assert(label.textColor[2]==hover and down==1 and up==1 and clicked==0)
fire("OnClick");assert(clicked==1)
label:SetTextColor(.5,.58,.63)
wm:RefreshTextFeedback(button)
assert(label.textColor[2]==hover,"layout erased hover")
for _,event in ipairs({"OnLeave","OnDisable","OnHide"}) do
 fire("OnEnter");fire("OnMouseDown")
 if event=="OnDisable" then button:Disable() elseif event=="OnHide" then button:Show();button:Hide() else fire(event) end
 fire("OnMouseUp")
 assert(label.textColor[2]==.58,event.." left feedback behind")
 button:Enable()
end
-- Approximate linear-light blending over the dark card in both simulator hosts.
local action=wm:CreateTextAction(UIParent,"Whisper",function()end)
local fill
local function luminance(r,g,b)
 local function linear(c)return ((c+.055)/1.055)^2.4 end
 return .2126*linear(r)+.7152*linear(g)+.0722*linear(b)
end
function action.actionFill:SetColorTexture(r,g,b,a)
 fill=luminance(r,g,b)*a+.005*(1-a)
end
action:GetScript("OnEnter")(action)
local hoverFill=fill
action:GetScript("OnMouseDown")(action,"LeftButton")
local ink=luminance(action:GetFontString():GetTextColor())
assert((ink+.05)/(fill+.05)>=6,"held text loses contrast on the active backing")
assert(fill~=hoverFill)
action:GetScript("OnMouseUp")(action,"LeftButton")
assert(fill==hoverFill)
action:GetScript("OnLeave")(action)
local scope=wm:CreateTextAction(UIParent,"Scope",function()end,"filter")
function scope:Refresh()wm:StyleFilterButton(self,true,self.hovered,.4,.6,.5) end
scope:GetScript("OnMouseDown")(scope,"LeftButton")
assert(scope.pressed and scope:GetFontString():GetAlpha()<1,"text filter missed shared press feedback")
scope:GetScript("OnMouseUp")(scope,"LeftButton")
assert(not scope.pressed and scope:GetFontString():GetAlpha()==1)
local row=CreateFrame("Button");row:SetText("Person");row:SetWidth(160)
row.selection=row:CreateTexture()
function row.selection:SetColorTexture(_,_,_,alpha)self.opacity=alpha end
local options={person={},selected=true}
wm:LayoutPersonRow(W,row,options)
assert(row.underline:IsShown() and row.underline:GetWidth()==2,"selected person edge is too faint")
local selectedOpacity=row.selection.opacity
local width=row:GetFontString():GetWidth()
options.selected=false;options.unread=true
wm:LayoutPersonRow(W,row,options)
assert(not row.underline:IsShown() and row:GetFontString():GetWidth()==width)
assert(row.selection.opacity>0 and row.selection.opacity<selectedOpacity)
""")
lua.execute('secret={}')
lua.execute('''
GetServerTime=GetServerTime or function()return 1700000000 end
date=date or os.date
time=time or os.time
local m=getmetatable(UIParent).__index
function m:GetFrameStrata()return "MEDIUM" end
function m:EnableKeyboard(value)self.keyboardEnabled=value end
function m:SetPropagateKeyboardInput(value)self.propagates=value end
function m:SetGradient(direction,bottom,top)self.gradient={direction,bottom,top}end
function m:SetIndentedWordWrap()end
function m:GetStringWidth()return #(self:GetText()or "")*7 end
function m:GetLineHeight()return 12 end
function m:GetTextColor() end
function m:GetStringHeight()return 24 end
function m:ClearText()self.text=""end
function CreateColor(r,g,b,a)return {r=r,g=g,b=b,a=a}end
Core.Components.SlidingMessageFrameMixin={UpdatePinnedDate=function()end};Core.Components.SlidingMessageFrameHelpers={getMessageTopInset=function()return 20 end}
Core.db.profile.bodyPadding=12

''')
lua.execute(root.joinpath('Components/SlidingMessageFrameLayout.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
local mixin=Core.Components.SlidingMessageFrameMixin
local f=CreateFrame("Frame",nil,UIParent)
for k,v in pairs(mixin)do f[k]=v end
f.viewport=CreateFrame("Frame",nil,f);f.slider=CreateFrame("Frame",nil,f.viewport)
f.config={height=100,overflowHeight=20};f.state={scrollAtBottom=true,messages={CreateFrame("Frame")}}
f:UpdateViewportHeight();assert(f:GetHeight()==120 and f.slider:GetHeight()==76 and f.viewport.points.TOPLEFT.y==-12)
local extent=Core.Components.WindowManager.UpdateContentExtent;local reported
Core.Components.WindowManager.UpdateContentExtent=function(_,_,height)reported=height end
f.windowSurface=true;f.state.scrollIndex=1;f:UpdateViewportHeight()
assert(reported==100,"animation overflow buffer enlarged visible window bounds")
f.windowSurface=nil;Core.Components.WindowManager.UpdateContentExtent=extent
f.state.scrollAtBottom=false;f:UpdateViewportHeight(24);assert(f:GetHeight()==76 and f.slider:GetHeight()==52)
Core.db.profile.bodyPadding=8;f.state.scrollAtBottom=true;f:UpdateViewportHeight();assert(f.slider:GetHeight()==84 and f.viewport.points.TOPLEFT.y==-8)
Core.db.profile.bodyPadding=32;f.config.height=5;f:UpdateViewportHeight(24);assert(f.slider:GetHeight()==1)
-- Live geometry must not wait for history reflow or reset a scrolled-back reader.
Core.db.profile.bodyPadding=8
f.overlay=CreateFrame("Frame",nil,f)
function f.overlay:UpdateFrame()self.updated=true end
function f:CancelDynamicEditBoxLayout()end
local nextWidth,nextHeight=640,240
function f:GetLayoutWidth()return nextWidth end
function f:GetMessageFrameHeight()return nextHeight end
f.state.scrollAtBottom=false;f.state.scrollIndex=7
f.state.layoutRefreshPending=true
f.windowSurface=true
f:RefreshLayoutGeometry()
assert(f:GetWidth()==640 and f.config.height==240 and f.slider:GetWidth()==640)
assert(f.scrollRail:GetHeight()==208,"rail waited for deferred history layout")
assert(f.state.scrollIndex==7 and f.state.layoutRefreshPending,"geometry update disturbed readback or pending reflow")
nextWidth,nextHeight=720,310;f:RefreshLayoutGeometry()
assert(f:GetWidth()==720 and f.scrollRail:GetHeight()==278 and f.overlay.updated)
f.state.messageOffset=9;f.state.unreadMessages=true
function f:SetScrollPosition(index,offset)
 assert(index==7 and offset==9,"full reflow jumped to newest and acknowledged unread")
end
f.state.messages[1].UpdateFrame=function()end
f:RefreshLayout(false)
f.windowSurface=nil

''')
source=root.joinpath('Components/MessageLine.lua').read_text(encoding='utf-8')
lua.globals().messageMixin=lua.execute(source+'\nreturn MessageLineMixin','Sunder',lua.globals().vars)
lua.execute('''
Core.db.profile.bodyPadding=12;Core.db.profile.frameWidth=500;Core.db.profile.messageLinePadding=.25
Core.db.profile.chatBackgroundColor={r=0,g=0,b=0,a=.3}
local color=Core.db.profile.chatBackgroundColor
local row=CreateFrame("Frame",nil,UIParent);row.text=row:CreateFontString()
row.sunderRenderer={GetLayoutWidth=function()return 500 end}
for k,v in pairs(messageMixin)do row[k]=v end
row.WithTextDetached=function(_,fn)fn()end
row.UpdateFadeSettings=function()end
row.sunderBackgroundWidth=500
row.sunderBackgroundLeftFadeWidth=tonumber(Core.db.profile.backgroundFadeLeftPercent)or 0
row.sunderBackgroundRightFadeWidth=tonumber(Core.db.profile.backgroundFadeRightPercent)or 0
row.sunderBackgroundRed=color.r;row.sunderBackgroundGreen=color.g;row.sunderBackgroundBlue=color.b;row.sunderBackgroundAlpha=color.a
row:UpdateFrame();row:SetChainAnchor(nil,nil,"BOTTOMLEFT")
assert(row.text:GetWidth()==476 and row.text.points.TOPLEFT.x==12)
Core.db.profile.bodyPadding=8
row:UpdateFrame();assert(row.text:GetWidth()==484 and row.text.points.TOPLEFT.x==8)
Core.db.profile.bodyPadding=20
row:UpdateFrame();assert(row.text:GetWidth()==460 and row.text.points.TOPLEFT.x==20)
Core.db.profile.bodyPadding=32;row:UpdateFrame();assert(row.text:GetWidth()==436)
''')
lua.execute("""
local owner=CreateFrame("Frame");owner.widthNow=220;owner.whisperFullSurface=true
function owner:GetLayoutWidth()return self.widthNow end
local viewport=CreateFrame("Frame",nil,owner)
local slider=CreateFrame("Frame",nil,viewport)
local row=CreateFrame("Frame",nil,slider);row.text=row:CreateFontString();row.sunderRenderer=owner
for k,v in pairs(messageMixin)do row[k]=v end
row.WithTextDetached=function(_,fn)fn()end;row.UpdateFadeSettings=function()end;row.SetGradientBackground=function()end;row.SetBackgroundCoverage=function()end
Core.db.profile.bodyPadding=8
row:UpdateFrame();assert(row.sunderLayoutWidth==220 and row.text:GetWidth()==201)
owner.widthNow=140;row:UpdateFrame();assert(row.text:GetWidth()==121)
Core.db.profile.bodyPadding=0;row:UpdateFrame();assert(row.text:GetWidth()==129,"room scrollbar clearance lost at zero padding")
""")
# Exercise the actual native initializer and actual pool through viewport -> slider.
lua.execute("""
function CreateObjectPool(create,reset)
 return {Acquire=function(self)local row=self.saved or create();self.saved=nil;return row end,
 Release=function(self,row)reset(self,row);self.saved=row end}
end
function Mixin(target,...)for _,source in ipairs({...})do for key,value in pairs(source)do target[key]=value end end;return target end
Core.Components.FadingFrameMixin={Init=function(self)self.text=nil end,QuickHide=function(self)self:Hide()end}
Core.Components.GradientBackgroundMixin={Init=function()end,SetGradientBackground=function(self)
 self.centerBg=self:CreateTexture();self.leftBg=self:CreateTexture();self.rightBg=self:CreateTexture()
end}
GetServerTime=GetServerTime or function()return 1700000000 end
date=date or os.date
time=time or os.time
local m=getmetatable(UIParent).__index
function m:GetStringHeight()return math.max(1,math.ceil(#(self:GetText()or "")/math.max(1,self:GetWidth()/7)))*12 end
function m:SetWordWrap(value)self.wordWrap=value end
function m:SetNonSpaceWrap(value)self.nonSpaceWrap=value end
function m:SetMaxLines(value)self.maxLines=value end
function m:EnableDrawLayer()end
function m:DisableDrawLayer()end
function m:SetHyperlinksEnabled()end
""")
lua.globals().actualLine=lua.execute(source+'\nreturn MessageLineMixin','Sunder',lua.globals().vars)
lua.execute('actualLine.UpdateFadeSettings=function()end')
lua.execute(root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local renderer=CreateFrame("Frame",nil,UIParent)
for key,value in pairs(Core.Components.SlidingMessageFrameMixin)do renderer[key]=value end
renderer.config={width=220,height=180,overflowHeight=20};renderer.state={messages={},scrollAtBottom=true,scrollIndex=1}
renderer.widthNow=220;renderer.sharedFullSurface=true
function renderer:GetLayoutWidth()return self.widthNow end
function renderer:GetFrameLevel()return 3 end
function renderer:GetFrameStrata()return "MEDIUM"end
function renderer:SetHitRectInsets(_,_,_,bottom)self.hitBottom=bottom end
function renderer:SetSlideOffset()end
renderer.gapBackground=CreateFrame("Frame",nil,renderer)
renderer.overlay=CreateFrame("Frame",nil,renderer);renderer.overlay.UpdateFrame=function()end
renderer:InitializeScrollFrame()
assert(renderer.messageClip and renderer.messageClip:GetParent()==renderer.viewport
 and renderer.slider:GetParent()==renderer.messageClip and renderer.viewport:GetParent()==renderer,
 "readback content needs a separate clip under the input viewport")
-- Party directly above General: neither clicks on blank space nor wheel events
-- can extend below the visible transcript into the next window's title bar.
for _,latest in ipairs({true,false,true}) do
 renderer.state.scrollAtBottom=latest;renderer:UpdateViewportHeight(24)
 local visible=latest and 180 or 156
 assert(renderer:GetHeight()-renderer.viewport.points.BOTTOMRIGHT.y==visible,"viewport intercepts neighboring header")
 assert(renderer:GetHeight()-renderer.hitBottom==visible,"wheel target overlaps neighboring header")
end
local row=renderer.messageFramePool:Acquire()
assert(row.sunderRenderer==renderer,"native pool did not bind explicit owner")
row:SetDisplayText("[Party] Player: "..string.rep("A long linked quest message ",15))
Core.db.profile.bodyPadding=8;row:UpdateFrame()
assert(row:GetWidth()==220 and row.text:GetWidth()==201 and row.sunderHeight>12,"actual viewport hierarchy lost wrapping width/height")
assert(row.text.wordWrap and row.text.nonSpaceWrap and row.text.maxLines==0)
renderer.widthNow=140;row:UpdateFrame();assert(row.text:GetWidth()==121 and row.sunderHeight>24)
renderer.messageFramePool:Release(row)
local recycled=renderer.messageFramePool:Acquire();assert(recycled==row and recycled.sunderRenderer==renderer)
renderer.widthNow=126;Core.db.profile.bodyPadding=0
recycled:SetDisplayText(string.rep("X",180));recycled:UpdateFrame()
assert(recycled.text:GetWidth()==115 and recycled.sunderHeight>24)
assert(not pcall(Core.Components.CreateMessageLine,renderer.slider),"row accepted a missing owner")
assert(not pcall(Core.Components.CreateMessageLinePool,renderer.slider),"ownerless pool silently falls back to General")
""")
# Install the production height helper as well as the renderer for editor containment.
height_source=root.joinpath('Components/SlidingMessageFrame.lua').read_text(encoding='utf-8')
lua.execute('local Core,Constants=unpack(select(2,...))\n'
    +height_source[height_source.index('local function getMessageTopInset('):height_source.index('local function getScrollbackLimit(')]
    +height_source[height_source.index('local function getMessageFrameHeight('):height_source.index('Core.Components.SlidingMessageFrameHelpers =')]
    +'\nCore.Components.SlidingMessageFrameHelpers.getMessageFrameHeight=getMessageFrameHeight\nCore.Components.SlidingMessageFrameHelpers.getMessageTopInset=getMessageTopInset',
    'Sunder', lua.globals().vars)
lua.execute(root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute(root.joinpath('Components/SlidingMessageFrameLayout.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
# Use the installed detached-container resize callback with the actual renderer geometry.
lua.execute("""
Core.Components.CreateDetachedChatDock=function(parent)local dock=CreateFrame("Frame",nil,parent);dock:SetHeight(Constants.DOCK_HEIGHT);return dock end
function ui.container:AddHoverRegion()end
getmetatable(UIParent).__index.GetFrameStrata=function()return "MEDIUM"end
""")
lua.execute(root.joinpath('Modules/UIManager.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local native=CreateFrame("Frame",nil,UIParent)
local renderer=CreateFrame("Frame",nil,UIParent)
for k,v in pairs(Core.Components.SlidingMessageFrameMixin)do renderer[k]=v end
renderer.chatFrame=native;renderer.config={width=190,height=120,overflowHeight=0}
renderer.state={messages={},scrollAtBottom=false,scrollIndex=1,messageOffset=8}
renderer.windowSurface=true
local nativeHeaderTop=Core.Components.SlidingMessageFrameHelpers.getMessageTopInset()
function renderer:GetMessageFrameHeight()return self.layoutHeight-nativeHeaderTop end
function renderer:CancelDynamicEditBoxLayout()end
function renderer:ScheduleLayoutRefresh()self.widthChanges=(self.widthChanges or 0)+1 end
renderer.viewport=CreateFrame("Frame",nil,renderer);renderer.slider=CreateFrame("Frame",nil,renderer.viewport)
renderer.overlay=CreateFrame("Frame",nil,renderer);renderer.overlay.UpdateFrame=function()end
local layout=ui:CreateDetachedLayout({chatFrame=native,slidingMessageFrame=renderer})
local root=layout.container;renderer.detachedContainer=root;renderer:SetParent(root)
root:SetSize(190,170);root:SetSize(160,150)
assert(renderer.slider:GetWidth()==160 and renderer.scrollRail:GetHeight()==118-nativeHeaderTop,
 "detached viewport did not follow its owner: "..renderer.slider:GetWidth().." x "..renderer.scrollRail:GetHeight())
assert(root.windowSurface.bodyFrame:GetHeight()==root:GetHeight()-layout.dock:GetHeight())
assert(renderer.widthChanges==1 and renderer.state.messageOffset==8)
root:SetHeight(140);assert(renderer.widthChanges==1,"height-only drag queued a text pass")
-- Exercise real editor/renderer geometry rather than a scalar resize clamp.
renderer.GetMessageFrameHeight=Core.Components.SlidingMessageFrameMixin.GetMessageFrameHeight
local editor={height=32,shown=false}
function editor:GetHeight()return self.height end
function editor:GetReusableMessageHeight()return not self.shown and Core.db.profile.editBoxAnchor.position=="BELOW" and self.height-Core.db.profile.editBoxAnchor.yOfs or 0 end
renderer.layoutEditBox=editor
local oldAnchor=Core.db.profile.editBoxAnchor
Core.db.profile.editBoxAnchor={position="BELOW",yOfs=-2}
for _,padding in ipairs({0,8,19})do
 Core.db.profile.bodyPadding=padding
 for _,height in ipairs({220,240,300})do
  root:SetHeight(height);renderer:SetLayoutSize(root:GetWidth(),height)
  assert(renderer.config.height==height-Core.Components.SlidingMessageFrameHelpers.getMessageTopInset(),"closed editor grew the visible root")
  assert((root.windowContentExtent or 0)==0 and root.windowSurface.bottomExtent==0,"surface still extends beyond the shared minimum")
  editor.shown=true;renderer:RefreshLayoutGeometry()
  assert(renderer.config.height==height-Core.Components.SlidingMessageFrameHelpers.getMessageTopInset()-34,"open editor not reserved inside root")
  editor.height=64;renderer:RefreshLayoutGeometry()
  assert(renderer.config.height==height-Core.Components.SlidingMessageFrameHelpers.getMessageTopInset()-66,"growing editor escaped root")
  editor.shown=false;renderer:RefreshLayoutGeometry()
  assert(root.windowSurface.bottomExtent==0,"closing grown editor expanded surface")
  editor.height=32
 end
end
Core.db.profile.editBoxAnchor={position="ABOVE",yOfs=2};renderer:RefreshLayoutGeometry()
assert(root.windowSurface.bottomExtent==0,"above editor expanded visible bounds")
-- The clicked Trade offer lives above the actual message viewport. Neither
-- the editor nor a changing reference may move the saved reading position.
local strip={height=29}
function strip:Layout(width)
 assert(width==renderer:GetLayoutWidth(),"offer used another window's width")
 return self.height
end
for _,edge in ipairs({"ABOVE","BELOW"})do
 Core.db.profile.editBoxAnchor={position=edge,yOfs=edge=="ABOVE" and 2 or -2}
 editor.shown=true
 renderer:RefreshLayoutGeometry()
 local top,available,rail=renderer.points.TOPLEFT.y,renderer.config.height,renderer.scrollRail:GetHeight()
 renderer.transcriptHeader=strip
 renderer:RefreshLayoutGeometry()
 assert(renderer.config.height==available-29 and renderer.points.TOPLEFT.y==top-29,
   "pinned offer must reserve space above native text and the editor")
 assert(renderer.scrollRail:GetHeight()==rail-29 and root.windowSurface.bottomExtent==0,
   "pinned offer changed the exterior or covered the rail")
 renderer.transcriptHeader=nil
 renderer:RefreshLayoutGeometry()
 assert(renderer.config.height==available and renderer.points.TOPLEFT.y==top and renderer.state.messageOffset==8,
   "removing an offer disturbed readback")
end
editor.shown=false
Core.db.profile.editBoxAnchor=oldAnchor;Core.db.profile.bodyPadding=0
renderer:Show()
renderer:RefreshLayoutGeometry()
assert(renderer.points.TOPLEFT.y==-28 and root.windowSurface.bodyTop==28
 and renderer.state.messageOffset==8,"native viewport did not meet the shared header without changing readback")
renderer.detachedContainer=nil
root:SetWidth(340);assert(renderer.slider:GetWidth()==160,"parked detached shell reclaimed renderer")
""")
# Read-only archives use actual pooled MessageLine rows and preserve native link handlers.
lua.execute(root.joinpath('Components/ReadOnlyTranscript.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local old=Core.GetModule;local rows={}
function Core:GetModule(name,...)if name=="TextProcessing"then return {ProcessText=function(_,v)return v end,WhisperReplyStyle=function()end}end;return old(self,name,...)end
local create=Core.Components.CreateMessageLinePool
Core.Components.CreateMessageLinePool=function(parent,owner)
 local pool=create(parent,owner);local acquire=pool.Acquire
 function pool:Acquire()local row=acquire(self);rows[#rows+1]=row;return row end
 function pool:ReleaseAll()for _,row in ipairs(rows)do self:Release(row)end;rows={}end
 return pool
end
local panel=CreateFrame("Frame",nil,UIParent);panel:SetSize(260,140)
local view=Core.Components.CreateReadOnlyTranscript(panel,ChatFrame1);view:SetSize(220,100)
view:SetLines({{string.rep("Long linked message ",20),1,1,1,typeID=3}})
assert(#rows==1 and rows[1].text.wordWrap and rows[1].sunderHeight>24)
assert(view.datePin:IsShown() and rows[1]:GetParent()==view.messageClip and view.messageClip.clipsChildren)
assert(view.messageClip.points.TOPLEFT.y==-view.datePin:GetHeight(),"archive text paints through dimmed date")
assert(rows[1]:GetScript("OnHyperlinkClick") and not rows[1]:GetScript("OnMouseDown"),"archive stole live editor or lost links")
assert(rows[1].text:GetWidth()==209,"archive applied extra horizontal clearance at zero padding")
assert(rows[1].points.TOPLEFT.relative==view.child and rows[1].text.points.TOPLEFT.relative==rows[1],
 "archive row or its glyph was unplaced")
Core.db.profile.bodyPadding=20
view:SetLines({{string.rep("A",240)}, {string.rep("B",320)}})
assert(not view.datePin:IsShown(),"an inline date was duplicated above the archive")
local firstHeight=rows[1].sunderHeight
view:SetVerticalScroll(20+firstHeight+3)
view:SetSize(140,80);view:SetSize(130,75)
assert(view:GetScript("OnUpdate") and rows[1].text:GetWidth()==180,"archive rebuilt during every resize event")
view:GetScript("OnUpdate")(view)
assert(rows[1].text:GetWidth()==90 and rows[1].text.points.TOPLEFT.x==20)
assert(view:GetVerticalScroll()==20+rows[1].sunderHeight+3 and not view:GetScript("OnUpdate"))
assert(view.messageClip.points.TOPLEFT.y==-view:GetVerticalScroll()-view.datePin:GetHeight(),"archive clip did not move with scroll")
local page=Core.Components.WindowManager.keyboardViews[view]
local offset=view:GetVerticalScroll()
page(-1)
assert(offset-view:GetVerticalScroll()<=view:GetHeight()-view.datePin:GetHeight(),"archive page skipped text")
page(1);assert(view:GetVerticalScroll()==offset)
local first=rows[1];view:SetHeight(2000)
assert(rows[1]==first and not view:GetScript("OnUpdate") and view:GetVerticalScroll()==0)
assert(view.scrollRail:IsShown() and not view.scrollRail.thumb:IsShown())
assert(not view.datePin:IsShown() and not view.messageClip.clipsChildren,"archive clip outlived the pin")
view:SetHeight(75);assert(view.scrollRail.thumb:IsShown())
view:Hide();assert(not view.scrollRail:IsShown());view:Show();assert(view.scrollRail.thumb:IsShown())
local log={{string.rep("Wrapped practice line ",35)}}
view:ShowAppendedLines(log,ChatFrame1)
assert(view:GetVerticalScroll()>0,"initial practice log did not follow the latest line")
view:SetVerticalScroll(5);local retained=rows[1]
log[2]={"Arrives during readback"};view:ShowAppendedLines(log,ChatFrame1)
assert(rows[1]==retained and #rows==2 and view:GetVerticalScroll()==5,"arrival rebuilt or moved readback")
view:SetLines({{"Roster recorded",groupChange={kind="baseline",joined={{name="Sample",classFile="MAGE"}}}}})
assert(rows[1]:GetScript("OnEnter") and rows[1]:GetScript("OnLeave"),"roster event has no detail tooltip")
GameTooltip:SetOwner(view);GameTooltip:Show()
rows[1]:GetScript("OnLeave")(rows[1])
assert(GameTooltip:IsShown(),"late roster leave hid a foreign tooltip")
GameTooltip:SetOwner(rows[1])
rows[1]:GetScript("OnLeave")(rows[1])
assert(not GameTooltip:IsShown(),"roster leave retained its own tooltip")
GameTooltip:SetOwner(rows[1]);GameTooltip:Show()
view:SetLines({{"Ordinary message"}})
assert(not GameTooltip:IsShown(),"recycled roster retained its detail tooltip")
assert(not rows[1]:GetScript("OnEnter") and not rows[1]:GetScript("OnLeave"),"recycled message inherited roster tooltip")
view:SetLines({{"First",receivedAt=1700215200-86400},{string.rep("Next ",60),receivedAt=1700215200}})
view:SetVerticalScroll(Core.db.profile.bodyPadding+rows[1].sunderHeight-8)
view:GetScript("OnVerticalScroll")(view)
assert(rows[2].dateDivider:IsShown() and not view.datePin:IsShown(),"archive repeated its new-day divider")
local oldSecret=secret;secret="Restricted archive row"
view:SetLines({{"Normal archive row"},{secret}})
local protected=rows[2]
assert(not protected.sunderHeight and protected.points.TOPLEFT.relative==protected.text
 and protected.text.points.TOPLEFT.relative==view.child
 and protected.text.points.TOPLEFT.y < -rows[1].sunderHeight,
 "restricted archive glyph missed its native bounds or vertical placement")
secret=oldSecret
Core.Components.CreateMessageLinePool=create;Core.GetModule=old
""")
print('Shared native spacing passed: equal side insets, top/bottom viewport spacing, bounded tiny layouts, live wrapping updates and no top-shade renderer.')

# Real divider layout through the initialized viewport, slider and row pool.
source=root.joinpath('Components/SlidingMessageFrame.lua').read_text(encoding='utf-8')
pin=source[source.index('function SlidingMessageFrameMixin:UpdatePinnedDate()'):source.index('-- Distance from the pinned message')]
lua.execute('local SlidingMessageFrameMixin=Core.Components.SlidingMessageFrameMixin\n'+pin)
layout=source[source.index('function SlidingMessageFrameMixin:LayoutMessages()'):source.index('function SlidingMessageFrameMixin:UpdatePinnedDate()')]
lua.execute('local SlidingMessageFrameMixin=Core.Components.SlidingMessageFrameMixin\n'+layout)

lua.execute("""
local oldDate,oldClock=date,GetServerTime
date=function(format,value) return os.date("!"..format,value or 1700215200) end
GetServerTime=function()return 1700215200 end
local d=Core.Components.TranscriptDates
local today=1700215200
assert(d:Label(today):find("Today",1,true))
assert(d:Label(today-86400):find("Yesterday",1,true))
assert(d:Label(today-366*86400):find("2022",1,true))
assert(d:Label(nil)=="Date unknown")
assert(d:Boundary(today,today-3599,false)==nil)
assert(d:Boundary(today,today-3600,false)~=nil)
assert(d:Boundary(today,today-86400,false)==d:Label(today))
assert(d:Boundary(nil,nil,false)==nil)
local renderer=CreateFrame("Frame",nil,UIParent)
for key,value in pairs(Core.Components.SlidingMessageFrameMixin)do renderer[key]=value end
renderer.config={width=180,height=100,overflowHeight=0}
renderer.state={messages={},scrollAtBottom=true,scrollIndex=1}
renderer.widthNow=180;renderer.sharedFullSurface=true
function renderer:GetLayoutWidth()return self.widthNow end
renderer.gapBackground=CreateFrame("Frame",nil,renderer)
renderer.overlay=CreateFrame("Frame",nil,renderer);renderer.overlay.UpdateFrame=function()end
renderer:InitializeScrollFrame()
local row=renderer.messageFramePool:Acquire()
row:SetDisplayText(string.rep("wrapped text ",20));row.receivedAt=today
local oldSecret,oldMin=secret,math.min
secret=987654
math.min=function(first,second,...)
  assert(second~=secret,"date divider tried to use a restricted numeric width")
  return oldMin(first,second,...)
end
local fontMethods=getmetatable(UIParent).__index
local getStringWidth=fontMethods.GetStringWidth
local restrictedMeasurement=false
function fontMethods:GetStringWidth()
  if restrictedMeasurement and self:GetParent()==UIParent then return secret end
  return getStringWidth(self)
end
row:SetDateBoundary(today,today-86400,false)
local total=row.sunderHeight
assert(row.dateDivider:IsShown() and row.sunderDateHeight>0)
function row.dateDivider.label:GetStringWidth() return secret end
row:SetDateBoundary(today,today-1,false)
assert(not row.dateDivider:IsShown() and row.sunderHeight<total,"obsolete divider retained spacing")
restrictedMeasurement=true
row:SetDateBoundary(today,today-3600,false)
assert(row.dateDivider.label:GetWidth()==row.text:GetWidth()-32,"restricted width lost the bounded date label")
restrictedMeasurement=false
fontMethods.GetStringWidth=getStringWidth
row:SetChainAnchor(nil,nil,"TOPLEFT")
assert(row.text.points.TOPLEFT.y==-row.sunderTextPadding-row.sunderDateHeight)
local older=renderer.messageFramePool:Acquire()
older:SetDisplayText("previous day");older.receivedAt=today-86400;older:UpdateFrame()
renderer.state.messages={older,row};renderer.state.scrollAtBottom=false
renderer:LayoutMessages()
assert(older.sunderDateLabel==d:Label(today-86400) and row.sunderDateLabel==d:Label(today))

renderer:UpdatePinnedDate()
assert(renderer.datePin:IsShown() and renderer.datePin.label:GetText()==d:Label(today))
local clip=renderer.messageClip
local pad=Core.Components.WindowManager:BodyPadding()
assert(clip.clipsChildren and clip.points.TOPLEFT.y==-renderer.datePin:GetHeight(),"message ink crosses pinned date")
assert(clip.points.BOTTOMRIGHT.y==pad,"next message leaks into the jump row")
assert(renderer.datePin:GetParent()==renderer.viewport and renderer.slider:GetParent()==clip)
local height=renderer.slider:GetHeight()
local before=renderer.state.scrollIndex
renderer:SetAlpha(.35);renderer:UpdatePinnedDate()
assert(clip.clipsChildren and clip.points.TOPLEFT.y==-renderer.datePin:GetHeight())
assert(renderer.slider:GetHeight()==height and renderer.state.scrollIndex==before)
local oldHeight=row.sunderHeight;row.sunderHeight=nil;renderer:UpdatePinnedDate()
assert(not renderer.datePin:IsShown() and clip.points.TOPLEFT.y==0,"unknown row geometry carried a date")
-- Moving the bottom-anchored row down reveals an earlier day at the top.
row.sunderHeight=height+1
local pan=renderer.datePin:GetHeight()+6
renderer.state.messageOffset=pan;renderer:UpdatePinnedDate()
assert(renderer.datePin.label:GetText()==d:Label(today-86400),"partial scroll pinned the wrong day")
renderer:SetSlideOffset(pan)
assert(renderer.datePin.label:GetText()==d:Label(today),"slide offset moved the date the wrong way")
renderer.state.messageOffset=0;renderer:SetSlideOffset(0)
-- An exact notification target can leave enough room for its own inline
-- calendar rule. The pin must not repeat it.
row.sunderHeight=height-8
renderer:UpdatePinnedDate()
assert(not renderer.datePin:IsShown() and row.dateDivider:IsShown(),"pinned date duplicated a visible day")
row.sunderHeight=oldHeight
renderer.slider:SetHeight(10);renderer:UpdatePinnedDate()
assert(not renderer.datePin:IsShown(),"date covered a very short transcript")
renderer.slider:SetHeight(height);renderer:UpdatePinnedDate()
renderer.state.scrollAtBottom=true;renderer:UpdatePinnedDate()
assert(not renderer.datePin:IsShown(),"pinned date covered the newest conversation")
assert(not clip.clipsChildren,"latest message slide space was clipped")
renderer.messageFramePool:Release(row)
row=renderer.messageFramePool:Acquire()
assert(not row.sunderDateLabel and not row.dateDivider:IsShown(),"pooled row retained the previous date")
renderer.widthNow=100;row:SetDisplayText("narrow");row:SetDateBoundary(today,nil,true)
assert(row.dateDivider.label:GetWidth()<=row.text:GetWidth()-32)
secret,math.min=oldSecret,oldMin
date,GetServerTime=oldDate,oldClock
""")
print("Transcript dates passed calendar boundaries, one-hour gaps, unknown dates, real pooled row geometry, narrow widths and pinned history dates.")

create_row=source[source.index('function SlidingMessageFrameMixin:CreateMessageFrame('):source.index('function SlidingMessageFrameMixin:AddMessage(')]
lua.execute('local SlidingMessageFrameMixin=Core.Components.SlidingMessageFrameMixin;local TP={ProcessText=function(_,text)return text,text end,WhisperReplyStyle=function()end}\n'+create_row)
lua.execute('''
local renderer=CreateFrame("Frame",nil,UIParent)
for key,value in pairs(Core.Components.SlidingMessageFrameMixin)do renderer[key]=value end
renderer.config={width=180,height=100,overflowHeight=0};renderer.widthNow=180;renderer.sharedFullSurface=true
renderer.state={messages={},scrollAtBottom=true,scrollIndex=1}
function renderer:GetLayoutWidth()return self.widthNow end
renderer.gapBackground=CreateFrame("Frame",nil,renderer)
renderer.overlay=CreateFrame("Frame",nil,renderer);renderer.overlay.UpdateFrame=function()end
renderer:InitializeScrollFrame()
for iteration=1,180 do
 if #renderer.state.messages==24 then renderer.messageFramePool:Release(table.remove(renderer.state.messages,1))end
 renderer.widthNow=iteration%2==0 and 180 or 260
 local args={ChatFrame1,string.rep("wrapped row ",iteration%7+1),1,1,1};args.receivedAt=1700000000+iteration
 local row=renderer:CreateMessageFrame(args)
 assert(not row:IsShown(),"unpositioned incoming row painted at the bottom")
 table.insert(renderer.state.messages,row);renderer:LayoutMessages()
 local top=0
 for index=#renderer.state.messages,1,-1 do
  local line=renderer.state.messages[index]
  assert(line:GetHeight()==line.sunderHeight and line.sunderHeight>0)
  assert(line.text.points.TOPLEFT.relative==line,"readable text determines its own parent's height")
  assert(line.points.BOTTOMLEFT.relative==(renderer.state.messages[index+1]or renderer.slider),"pooled row retained a stale chain")
  local nextTop=top+line:GetHeight();assert(nextTop>top,"incoming rows overlap");top=nextTop
  line:Show()
 end
end
local row=renderer.state.messages[#renderer.state.messages]
local oldSecret=secret;secret="restricted message fixture"
local setWidth=row.text.SetWidth
function row.text:SetWidth(value)
 assert(self:GetText()~=secret,"restricted visible text resized without clearing")
 setWidth(self,value)
end
row:SetDisplayText(secret);row:UpdateFrame()
assert(not row.sunderHeight and row.points.TOPLEFT.relative==row.text)
-- Rebinding a font must not inspect a restricted channel, read the
-- restricted row bounds, or leave old text attached to a changing font.
function row.text:GetTextColor()return secret,secret,secret,secret end
local bound,returned=0,0
function row.text:SetFontObject(name)
 assert(self:GetText()~=secret,"restricted text remained during font change")
 bound=bound+1
end
function row.text:SetTextColor(...)
 assert(select("#",...)==4 and rawequal(select(1,...),secret))
 returned=returned+1
end
Core.messageFontRevision=(Core.messageFontRevision or 0)+1
row:UpdateFrame()
assert(bound>0 and returned==1 and not row.sunderHeight and row.text:GetText()==secret)
row:UpdateFrame()
assert(returned==1,"unchanged message style triggered another font switch")
row.text.GetTextColor,row.text.SetTextColor,row.text.SetFontObject=nil,nil,nil
row:SetDisplayText("Readable after reuse");row:UpdateFrame()
assert(row.sunderHeight and row.text.points.TOPLEFT.relative==row and not row.points.TOPLEFT)
secret=oldSecret
''')

# Exercise live General arrivals through the native message hook and real queued
# renderer and easing callbacks. The geometry-only fixture above skips this path.
lua.execute('''
LibStub={NewLibrary=function()
 local library={};Core.Libs.LibEasing=library;return library
end}
local methods=getmetatable(UIParent).__index
function methods:StopAnimating()end
function methods:SetTexCoord()end
function Core:GetThemeColor()return {r=1,g=1,b=1} end
function methods:SetVertexColor()end
function Core:Localize(text)return text end
function Core.Components.CreateSeparatorFrame(parent)
 local sep=CreateFrame("Frame",nil,parent)
 function sep:SetSeparatorColor()end
 return sep
end
local createFrame=CreateFrame
function CreateFrame(kind,...)
 local frame=createFrame(kind,...)
 if kind=="Frame" then frame.text=nil end
 return frame
end
function CreateObjectPool(create,reset)
 local available,active={},{}
 return {
  Acquire=function()
   local row=table.remove(available) or create()
   active[row]=true;return row
  end,
  Release=function(self,row)
   assert(active[row],"an unowned row was released")
   active[row]=nil;reset(self,row);available[#available+1]=row
  end,
  ReleaseAll=function(self)
   for row in pairs(active)do self:Release(row)end
  end,
 }
end
local oldGetModule=Core.GetModule
local processing={ProcessText=function(_,text)return text,text end,
 IsMessageBlacklisted=function()return false end,WhisperReplyStyle=function()end}
function Core:GetModule(name,...)
 if name=="TextProcessing" then return processing end
 return oldGetModule(self,name,...)
end
''')
lua.execute(root.parent.joinpath('libs/LibEasing/LibEasing.lua').read_text(encoding='utf-8'))
from work.motion_cases import bind_motion, exercise_motion
bind_motion(lua)
for name in ('FadingFrame', 'NewMessageAlertFrame', 'ScrollOverlayFrame', 'MessageLine', 'SlidingMessageFrame', 'SlidingMessageFrameLayout', 'SlidingMessageFrameNative'):
    lua.execute(root.joinpath(f'Components/{name}.lua').read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
lua.execute(root.joinpath('Modules/WhisperPeople.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
local profile=Core.db.profile
profile.bodyPadding=8;profile.frameWidth=210;profile.frameHeight=168
profile.scrollbackLines=200;profile.chatAlwaysVisible=true
profile.chatFadeInDuration=.4;profile.chatFadeOutDuration=.6
profile.chatSlideInDuration=.3;profile.chatSlideInEasing="OutCubic"
local native=CreateFrame("Frame","ChatFrame1",UIParent)
native.isDocked=true;native.count=0
function native:AddMessage()self.count=math.min(profile.scrollbackLines,self.count+1)end
function native:GetNumMessages()return self.count end
function native:Clear()self.count=0 end
local renderer=Mixin(CreateFrame("Frame",nil,UIParent),Core.Components.SlidingMessageFrameMixin)
function renderer:SecureHook(frame,event,callback)
 local original=frame[event]
 frame[event]=function(...)original(...);callback(...)end
end
renderer.Hook=renderer.SecureHook
function renderer:RawHook(frame,event,callback)
 self.hooks[frame]=self.hooks[frame] or {};self.hooks[frame][event]=frame[event]
 frame[event]=callback
end
function renderer:HookChatFrameVisibility()end
renderer.hooks={}
renderer:ResetForChatFrame(native)
renderer.sharedFullSurface=true
local hook=renderer.HookScript
function renderer:HookScript(owner,event,callback)
 if owner==self then return hook(self,event,callback) end
 return hook(self,owner,event)
end
profile.unreadMessageBackgroundColor={a=.5}
profile.textLeftPadding=8
renderer:InitializeScrollFrame()
function renderer.overlay:HideDelay()end
renderer:HookNativeMessages(native,true)
assert(renderer.viewport.clipsChildren,"live rows have no clipping viewport")

ui.pendingFrames={};ui.renderScheduled=false
ui.renderFrame=CreateFrame("Frame",nil,UIParent)
ui.renderOnUpdate=function()ui:ProcessPendingFrames()end
local function tick(elapsed)
 now=now+elapsed
 local render=ui.renderFrame:GetScript("OnUpdate")
 if render then render(ui.renderFrame,elapsed) end
 local easing=Core.Libs.LibEasing.frame
 local update=easing:GetScript("OnUpdate")
 if update then update(easing,elapsed) end
end
local create=renderer.CreateMessageFrame
function renderer:CreateMessageFrame(args)
 local row=create(self,args)
 assert(not row:IsShown(),"acquired row started a fade-out and painted before layout")
 assert(not next(row.points) and not next(row.text.points),"incoming row anchored at the bottom before batch layout")
 return row
end
local function add(text)
 native:AddMessage(text,1,.8,.1,17,0,native.count+1)
end
local state=renderer.state
for index=1,40 do add("Initial General line "..index)end
for _=1,3 do tick(.017)end
tick(1)
assert(#state.messages==40 and #state.incomingMessages==0 and not ui.renderScheduled)
local alert=renderer.overlay.newMessageAlertFrame
do
 local reveal,passes=renderer.RevealScrollHistory,0
 function renderer:RevealScrollHistory() passes=passes+1;reveal(self) end
 renderer:GetScript("OnMouseWheel")(renderer,1)
 assert(not state.scrollAtBottom and renderer.overlay.fadeHandle)
 local once=passes==1
 renderer.RevealScrollHistory=reveal
 renderer:SnapToBottom()
 assert(state.prevEasingHandle and state.slideOffset<0)
 renderer:Hide();renderer:Show()
 local settled=not state.prevEasingHandle and not state.jumpingToBottom and not state.slideEndsAt
     and state.slideOffset==0 and renderer.slider.points.TOPLEFT.y==0
 renderer:SetScrollPosition(5,2)
 renderer:Hide();renderer:Show()
 assert(state.scrollIndex==5 and state.messageOffset==2,"hide lost the history pin")
 tick(.05)
 local single=alert:IsVisible() and alert:GetAlpha()==1 and not alert.fadeHandle
 assert(once and settled and single,("wheel passes=%d, slide settled=%s, single fade=%s"):format(passes,tostring(settled),tostring(single)))
 assert(renderer.overlay:GetAlpha()>0 and renderer.overlay:GetAlpha()<1)
 tick(1)
 assert(renderer.overlay:GetAlpha()==1 and not Core.Libs.LibEasing.frame:GetScript("OnUpdate"))
end
renderer:SetScrollPosition(2,0)
local rail=renderer.scrollRail
local original=rail.offset
renderer:PageTranscript(-1)
local page=renderer.slider:GetHeight()-renderer.datePin:GetHeight()
assert(original-rail.offset>0 and original-rail.offset<=page,"paging skipped text behind the date")
renderer:PageTranscript(1)
assert(rail.offset==original,"page down did not return to the same message")
renderer:BackFillMessage(native,"Older");tick(.017)
assert(#state.messages==41 and not alert.badge:IsShown(),"reverse insertion counted as live")
renderer:SetScrollPosition(1,0)
add("Ordinary General arrival")
tick(.017)
assert(state.slideOffset<0,"ordinary arrival lost smooth scrolling")

local function verifyChain()
 local rows=state.messages
 local pin=#rows-state.scrollIndex+1
 local used={}
 for index,row in ipairs(rows)do
  assert(row:IsShown() and not used[row],"live row was hidden or used twice")
  used[row]=true
  local point=index>pin and "TOPLEFT" or "BOTTOMLEFT"
  local previous=index<pin and rows[index+1] or index>pin and rows[index-1] or renderer.slider
  local relative=index<pin and "TOPLEFT" or "BOTTOMLEFT"
  local anchor=(row.sunderHeight and row or row.text).points[point]
  assert(anchor and anchor.relative==previous and anchor.rpoint==relative,"live rows broke their anchor chain")
  if row.sunderHeight then assert(row:GetHeight()==row.sunderHeight and row.sunderHeight>0)end
 end
end
local advanced=0
for index=1,72 do
 add("Frequent General line "..index)
 tick(.017)
 if state.slideOffset==0 then advanced=advanced+1 end
end
assert(advanced>0,"ordinary arrivals indefinitely postponed the scroll animation deadline")
for burst=1,20 do
 for index=1,12 do add(("Dungeon reward %d: "):format(burst*12+index)..string.rep("wrapped text ",index%4+1))end
 tick(.017)
 assert(state.scrollAtBottom and state.scrollIndex==1 and state.messageOffset==0,"live burst stopped following newest")
 assert(state.slideOffset>=-renderer.config.overflowHeight,"live burst moved newest beyond the animation reserve")
 verifyChain()
end
assert(#state.messages==128 and state.messages[128].sourceText:find("252",1,true),"burst lost the newest row or escaped the render cap")
tick(1)
assert(state.slideOffset==0 and renderer.slider.points.TOPLEFT.y==0,"live animation did not settle without a wheel step")
assert(not Core.Libs.LibEasing.frame:GetScript("OnUpdate") and not ui.renderFrame:GetScript("OnUpdate"),"idle transcript kept a driver running")

local oldSecret=secret;secret="restricted dungeon receipt"
add("Before restricted receipt");add(secret);add("After restricted receipt");tick(.017)
assert(state.slideOffset==0 and not state.messages[#state.messages-1].sunderHeight,"mixed batch animated guessed restricted geometry")
verifyChain()
secret=oldSecret

renderer:SetScrollPosition(4,2)
assert(alert.badge and not alert.badge:IsShown(),"readback needs a hidden count before arrival")
local pinned=state.messages[#state.messages-3]
add("  ");tick(.017)
renderer:AddMessageAt(1,native,"History");tick(.017)
assert(not alert.badge:IsShown(),"history or a blank line counted as live")
add("Visible only after reading back");tick(.017)
assert(alert.badge:IsShown() and alert.badge:GetText()=="1" and alert.text:GetText()=="Jump to latest")
local arrow=renderer.overlay.icon
assert(arrow.points.BOTTOMRIGHT.x<=-20,"latest arrow overlaps the bottom-right resize grip")
assert(alert.text.points.RIGHT.x<=arrow.points.BOTTOMRIGHT.x-arrow:GetWidth()-4,"latest label covers the arrow")
assert(state.messages[#state.messages-state.scrollIndex+1]==pinned and state.messageOffset==2 and state.unreadMessages,
 "live arrival moved a readback anchor or acknowledged unread")
verifyChain()
renderer:SetScrollPosition(#state.messages,3)
local evicted=state.messages[1]
add("Arrival that recycles the pinned row");tick(.017)
assert(alert.badge:GetText()=="2")
assert(state.messages[#state.messages]==evicted,"fixture did not reuse the evicted row")
assert(state.scrollIndex==#state.messages and state.messageOffset==0,"readback retained an offset from the recycled row")
verifyChain()
renderer:GetScript("OnMouseWheel")(renderer,-#state.messages)
assert(state.scrollAtBottom and state.slideOffset==0 and not state.unreadMessages,"wheel-down could not reach the latest live row")
verifyChain()
tick(1)
assert(not alert.badge:IsShown())
renderer:SetScrollPosition(3,0)
for i=1,101 do add("Duplicate")end
local target=state.incomingMessages[1]
local first=assert(alert.firstNew,"missing First new action")
local function press() first:GetScript("OnMouseDown")(first,"LeftButton") end
local function release() first:GetScript("OnClick")(first,"LeftButton") end
assert(first:IsShown() and first.label:GetText()=="First new")

assert(alert.badge:GetText()=="99+")
local oldSize=profile.messageFontSize
profile.messageFontSize=32;alert:UpdateLayout()
assert(alert.badge:GetText()=="99+" and not alert.text.wordWrap)
assert(first:GetHeight()>=24 and first:GetWidth()>alert.badge:GetWidth() and not first.label.wordWrap)
assert(alert:GetHeight()==first:GetHeight()*2 and alert.text.points.RIGHT.relative==alert)
assert(alert.text.points.LEFT.y==first:GetHeight()/2,"compact latest action overlaps First new")
profile.messageFontSize=oldSize;alert:UpdateLayout()
for i=1,10 do tick(.1)end
local function verifyJump(token)
 local top=renderer.slider:GetHeight()+state.messageOffset
 for i=#state.messages-state.scrollIndex+1,1,-1 do
  local row=state.messages[i]
  top=top-row.sunderHeight
  if row.whisperSourceToken==token then
   assert(row.newDivider:IsShown() and row.newDivider.label:GetText()=="New messages" and row:IsShown())
   assert(top>=renderer.messageClip.clipTop and top+row.sunderHeight<=renderer.slider:GetHeight(),"target clipped")
   assert(not first:IsShown() and not alert.badge:IsShown() and not state.scrollAtBottom)
   verifyChain()
   return row
  end
 end
 error("jump missed first retained message")
end
press();release()
local marked=verifyJump(target)
renderer:RefreshLayout(true)
assert(verifyJump(target)==marked)
renderer.overlay.snapToBottomFrame:GetScript("OnMouseUp")(renderer.overlay.snapToBottomFrame,"LeftButton")
assert(state.scrollAtBottom and not marked.newDivider:IsShown())
renderer:SetScrollPosition(3,0)
add("Duplicate");tick(.1)
press()
for i=1,128 do add("Duplicate")end
local survivor=state.incomingMessages[1]
for i=1,10 do tick(.1)end
local previous=state.scrollIndex
release()
assert(state.scrollIndex==previous and first:IsShown(),"stale press followed recycled row")
press();release()
verifyJump(survivor)
assert(not marked.newDivider:IsShown(),"divider followed pooled row")
renderer:SnapToBottom()
renderer:SetScrollPosition(5,0)
add("Queued first")
local queued=state.incomingMessages[1]
for i=1,15 do add("Queued later") end
press();release()
renderer:RefreshLayout(true)
assert(state.scrollIndex==5,"click moved before the exact receipt rendered")
tick(.1)
verifyJump(queued)
renderer:SetScrollPosition(5,0)
add("Before hide");tick(.1)
press();first:Hide();first:Show();release()
assert(state.scrollIndex==6,"hidden action retained a press")
renderer:SnapToBottom()
for i=1,10 do tick(.1)end
assert(not alert.badge:IsShown() and state.scrollAtBottom)
add("Transition in progress");tick(.017)
assert(state.prevEasingHandle and state.slideOffset<0)
Core:SetChatMotion("off")
assert(not state.prevEasingHandle and state.slideOffset==0)
tick(.017)
renderer:SetScrollPosition(6,0);renderer:SnapToBottom()
add("Immediate arrival");tick(.017)
assert(not state.prevEasingHandle and state.slideOffset==0 and state.scrollAtBottom)
assert(not Core.Libs.LibEasing.frame:GetScript("OnUpdate"))
assert(state.messages[#state.messages]:GetAlpha()==1)
verifyChain()

-- Reuse the full renderer and saturated row pool in a Whispers room.
cfg.mode="hub";cfg.conversationLayout="list";cfg.enabled=true
local frame,window=conversation("ChatFrameDivider","Divider-Realm")
W:OnWindowOpened(frame);W:MoveToWorkspace(frame,"messages");W:OpenMessages()
W.hub:SetSize(440,300)
-- Simulate the native resolution of the two content anchors.
function W.hubContent:GetWidth()return W.hub:GetWidth()-self.points.TOPLEFT.x end
renderer.hooks[renderer.chatFrame].Hide=renderer.chatFrame.Hide
window.slidingMessageFrame=renderer
W:LayoutHub();tick(.017)
local recycled=state.messages[1]
add(string.rep("Wrapped message ",12));tick(.017)
add("Latest");tick(.017)
assert(state.messages[#state.messages-1]==recycled and recycled.sunderHeight>12)
renderer:SetScrollPosition(2,3)
add("Unread");tick(.017)
local height=recycled.sunderHeight
assert(W.hub:GetWidth()==440 and renderer.slider:GetWidth()>220)
local function verifyReadback()
 assert(alert.badge:GetText()=="1","divider reflow changed readback count")
 assert(state.messages[#state.messages-state.scrollIndex+1]==recycled and state.messageOffset==3 and state.unreadMessages,
  "divider reflow moved the readback anchor or cleared unread")
end
verifyReadback()
local divider=assert(W.peopleDivider,"Whispers divider missing")
cursorX,mouseDown=W.hub:GetLeft()+W:ConversationListWidth(),true
divider:GetScript("OnMouseDown")(divider,"LeftButton")
cursorX=cursorX+300
divider:GetScript("OnUpdate")(divider,.017)
assert(W.hub:GetWidth()==440 and renderer.slider:GetWidth()==220 and renderer.viewport:GetWidth()==220)
verifyReadback()
mouseDown=false
divider:GetScript("OnMouseUp")(divider,"LeftButton")
tick(.017)
assert(recycled.text:GetWidth()==201 and recycled.sunderHeight>height,"reused message failed to wrap")
verifyReadback()
verifyChain()
press()
native:Clear()
assert(not first:IsShown() and not renderer:FirstNewReceipt())
for i=1,12 do add("Restored") end
tick(.1)
renderer:SetScrollPosition(4,0)
add("Unread");tick(.1)
release()
assert(state.scrollIndex==5 and first:IsShown(),"rebuilt transcript kept a stale action")
for i=1,128 do renderer:AddMessageAt(1,native,"Unread") end
for i=1,10 do tick(.1) end
assert(not first:IsShown() and not renderer:FirstNewReceipt(),"no retained live receipt was available")
renderer:SnapToBottom()
native:Clear()
for i=1,64 do add("Initial") end
for i=1,4 do tick(.1) end
renderer:SetScrollPosition(3,0)
for i=1,15 do renderer:AddMessageAt(1,native,"Same text") end
for i=1,64 do add("Same text") end
local boundary=state.incomingMessages[16]
press();release()
tick(.1)
assert(not state.scrollAtBottom and first:IsShown(),"first batch acknowledged a jump before later arrivals rendered")
for i=1,4 do tick(.1) end
verifyJump(boundary)
renderer:SnapToBottom()
renderer:SetScrollPosition(3,0)
add("One new line");tick(.1)
press();release()
local single=state.messages[#state.messages]
assert(state.scrollAtBottom and single.newDivider:IsShown())
renderer:RefreshLayout(true)
assert(single.newDivider:IsShown(),"reflow discarded the single arrival marker")
renderer:SetScrollPosition(2,0);renderer:SetScrollPosition(1,0)
assert(not single.newDivider:IsShown(),"return to bottom kept the old marker")
profile.scrollbackLines=16
renderer:SetScrollPosition(3,0)
for i=1,15 do renderer:AddMessageAt(1,native,"Same text") end
for i=1,17 do add("Same text") end
local replacement=state.incomingMessages[17]
press();release()
tick(.1);tick(.1)
assert(not state.pendingFirst and not state.markedRow and not state.scrollAtBottom,"pending jump survived target eviction")
assert(first:IsShown() and renderer:FirstNewReceipt()==replacement)
renderer:SnapToBottom()
''' + guild_firstnew_cases + '''
state.isCombatLog=true
renderer:SetScrollPosition(4,0)
add("Combat log");tick(.1)
assert(not first:IsShown() and not renderer:FirstNewReceipt())
''')
print('Live General regression passed native arrival bursts, wrapping and reuse, bounded easing, protected rows, readback, wheel recovery and Whispers divider reflow.')

from work.room_fixture import lua, root
bind_motion(lua)
lua.execute('''
W:ClearPreviewData();cfg.enabled=true;cfg.mode="hub";cfg.conversationLayout="list"
W:OpenMessages();W:SetMinimized(false,true);W:SetPeopleFilter("all");W:StartPreview()
local header=W:HeaderHeight()
do
 local hub=W.hub
 local initial=hub:GetHeight()
 local previews=cfg.minimizedPreviews
 cfg.minimizedPreviews=false
 for _,mode in ipairs({"reduced","off"}) do
  Core:SetChatMotion("normal")
  W:SetMinimized(true)
  hub:GetScript("OnUpdate")(hub,.12)
  W:SetMinimized(false)
  Core:SetChatMotion(mode)
  assert(hub:GetHeight()==initial and not W.collapseAnimation and not Core.chatTransitions[hub])
  assert(W.previewBody:IsShown() and not W.previewBody.clipsChildren and W.peopleFilters:IsVisible())
  W:SetMinimized(true)
  assert(hub:GetHeight()==header and not hub:GetScript("OnUpdate") and not W.peopleFilters:IsShown())
  W:SetMinimized(false)
  assert(hub:GetHeight()==initial and not hub:GetScript("OnUpdate") and not W.previewBody.clipsChildren)
 end
 cfg.minimizedPreviews=previews
 Core:SetChatMotion("normal")
end
for _,padding in ipairs({0,8,12,24}) do
 Core.db.profile.bodyPadding=padding;W:RefreshHubStyle();W:LayoutPeopleRows(true)
 assert(W:BodyPadding()==padding and W:HeaderHeight()==header,"body setting changed headers")
 local top=W:HeaderHeight()+32
 assert(W.previewBody.points.TOPLEFT.x==W:ConversationBodyLeft()+padding)
 assert(W.previewBody.points.TOPRIGHT.x==-Core.Components.WindowManager:ScrollRightInset(padding))
 assert(W.previewBody.points.TOPLEFT.y==-top-padding)
 assert(W.previewBody:GetHeight()==math.max(1,W.hub:GetHeight()-top-padding*2))
 assert(W.previewTabs[1].points.TOPLEFT.x==padding)
 assert(W.previewTabs[1]:GetWidth()==W:ConversationListWidth()-padding-Core.Components.WindowManager:ScrollRightInset(padding))
 W.minimizedWhispers={};local person=W.previewConversations[2]
 -- Start one genuine entrance so the Off switch interrupts live motion.
 local previews=cfg.minimizedPreviews
 if padding==0 then cfg.minimizedPreviews=false end
 W:SetMinimized(true,true)
 cfg.minimizedPreviews=previews
 W:QueueMinimizedWhisper(person,true,"Spacing test")
 local tray=W.minimizedWhisperTray
 local toast=tray.rows[1]
 local entry=W.minimizedWhispers[1]
 if padding==0 then
   assert(tray:GetScript("OnUpdate"))
   W:FlashWhisperMessage(toast)
   Core:SetChatMotion("off")
   assert(not toast.whisperJumpFlash:IsShown() and not toast.whisperJumpFlash:GetScript("OnUpdate"))
 end
 assert(not tray:GetScript("OnUpdate") and toast:GetAlpha()==1 and toast.currentY==toast.targetY)
 W:UpdateMinimizedWhispers()
 assert(W.minimizedWhispers[1]==entry and not tray:GetScript("OnUpdate"))
 W:FlashWhisperMessage(toast)
 assert(not toast.whisperJumpFlash:IsShown())
 local inline=toast.snippet:GetText():gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
 assert(toast:IsVisible() and inline:gsub("|T.-|t *","")==person.name..": Spacing test","queued inline notification is missing")
 local firstPart=toast.star:IsShown() and toast.star or toast.snippet
 assert(not toast.name and firstPart.points.TOPLEFT.x==padding,"inline notification lost the shared body inset")
 W:SetMinimized(false)
 assert(not W.hub:GetScript("OnUpdate") and not W.collapseAnimation and W.previewBody:IsShown())
end
local prior=now;now=500
local sample={hub=W.hub,hubOpenedAt=GetTime()-11}
assert(W.SimulationWindowAlpha(sample)==1)
sample.hubOpenedAt=GetTime()-12.01
assert(W.SimulationWindowAlpha(sample)==0)
now=prior
Core:SetChatMotion("normal")
W:ClearPreviewData()
''')
print('Shared Whispers spacing passed at 0/8/12/24 px: sample body insets, people-list widths/alignment, resize-safe bounds and unchanged header metrics.')

# Exercise the production one-time profile migration without initializing the UI.
config=root.joinpath('Modules/Config.lua').read_text(encoding='utf-8')
migration=config[config.index('local function migrateSettings()'):config.index('local function normalizeFrameHeight()')]
lua.execute('local CURRENT_SETTINGS_VERSION=9\n'+migration+"\nspacingMigrate=migrateSettings")
lua.execute("""
local original=Core.db.profile
for _,value in ipairs({0,8,12,20,32}) do
 Core.db.profile={settingsVersion=8,bodyPadding=value}
 spacingMigrate()
 assert(Core.db.profile.bodyPadding==(value==12 and 8 or value))
 assert(Core.db.profile.settingsVersion==9)
 Core.db.profile.bodyPadding=12;spacingMigrate()
 assert(Core.db.profile.bodyPadding==12, "migration repeated after user chose 12")
end
Core.db.profile=original
""")
print('Padding migration passed: saved 12 becomes 8 once, other values and later explicit 12 are preserved.')

# Real notifications disappear on ordinary selection and visibility changes.
lua.execute("""
W:ClearPreviewData();cfg.enabled=true;cfg.mode="hub";cfg.minimizedPreviews=true
local first,firstWindow=conversation("ToastVisibilityFirst","First Last")
local second=conversation("ToastVisibilitySecond","Second Last")
W:OnWindowOpened(first);W:OnWindowOpened(second);drain()
W:MoveToWorkspace(first,"messages");W:MoveToWorkspace(second,"messages")
W:SetMinimized(true,true);W.minimizedWhispers={}
W:QueueMinimizedWhisper(first,false,"|cffff8800|Hplayer:First|h[First Last]|h|r whispers: hello: again")
W:QueueMinimizedWhisper(second,false,"Other person's message")
local entry=W.minimizedWhispers[2]
assert(entry.text=="hello: again", "native sender prefix duplicated the toaster heading")
W:SelectConversation(first,false)
assert(#W.minimizedWhispers==1 and W.minimizedWhispers[1].person==second, "queue="..#W.minimizedWhispers.." displayed="..tostring(W:IsConversationDisplayed(first)).." grouped="..tostring(W:IsGrouped(first)).." host="..W:HubFor(first).hostId.." minimized="..tostring(W:HubFor(first).minimized))
firstWindow.slidingMessageFrame.state.scrollAtBottom=false
W.minimizedWhispers[#W.minimizedWhispers+1]=entry;W:UpdateMinimizedWhispers()
assert(#W.minimizedWhispers==1, "visible scrolled-back conversation retained a stale toast")
local fmt=CHAT_WHISPER_GET;CHAT_WHISPER_GET="%s murmure : "
assert(W:WhisperToastText("[First Last] murmure : Bonjour")=="Bonjour")
CHAT_WHISPER_GET=fmt
assert(W:WhisperToastText("A plain message: with a colon")=="A plain message: with a colon")
-- Explicit selection updates native Enter ownership despite General chat focus.
local general,source=conversation("SelectionGeneralEditor","General","SAY")
local focus=source.editBox
GetCurrentKeyBoardFocus=function() return focus end
W:SelectConversation(first,false);assert(lastInput==firstWindow.editBox)
local unrelated={};focus=unrelated;lastInput=source.editBox
W:SelectConversation(first,false);assert(lastInput==source.editBox, "selection interrupted unrelated input")
focus=nil;W:SelectConversation(first,false);assert(lastInput==firstWindow.editBox)
firstWindow.replyEditBox=source.editBox
W:SelectConversation(first,false);assert(lastInput==source.editBox, "borrowed native reply editor was ignored")
firstWindow.replyEditBox=nil
GetCurrentKeyBoardFocus=nil
cfg.showOnIncoming=true;cfg.keepMessagesOpen=true;cfg.singleToasterStack=true;cfg.autoSelect=false
for _,collapsed in ipairs({false,true}) do
 W:OpenMessages();W:SelectConversation(first,false);W:SetMinimized(collapsed,true)
 W:BeginMessageWindowRestore();W.hub:Hide()
 lastInput=source.editBox;W.records[first].unread=3
 W:RestoreMessageWindows()
 assert(W.hub:IsShown() and W.minimized==collapsed and W.selected==first)
 assert(lastInput==source.editBox and W.records[first].unread==3,"startup invoked conversation selection")
 W.hub:Hide();W:SaveMessageWindowState()
 assert(Core.db.char.messageWindowStates.messages.open,"incidental hide erased the open checkpoint")
 W:QueueMinimizedWhisper(second,false,"Background conversation")
 assert(W.hub:IsShown() and W.minimized==collapsed and W.selected==first)
 assert(W.minimizedWhisperTray:IsShown() and W.minimizedWhispers[1].person==second)
end
W:CloseMessages();W:OnNativeMessage(second,ChatTypeInfo.WHISPER.id,{nil,"Closed window"})
assert(not W.hub:IsShown() and not Core.db.char.messageWindowStates.messages.open)
local sent,sentWindow=conversation("SentFromGeneral","New Recipient")
local oldInform=ChatTypeInfo.WHISPER_INFORM
ChatTypeInfo.WHISPER_INFORM={id=301}
W:OnNativeMessage(sent,301)
W:OnWindowOpened(sent)
local draft=source.editBox:GetText()
drain()
assert(W.hub:IsShown() and W.selected==sent and lastInput==sentWindow.editBox)
assert(source.editBox:GetText()==draft and not sentWindow.editBox:HasFocus())
ChatTypeInfo.WHISPER_INFORM=oldInform
""")
print('Live-conversation regressions passed: selected/visible toast cleanup, other-person retention, localized body-only previews, native chat selection and unrelated input preservation.')

lua.execute("""
W:OpenMessages()
local char=Core.db.char
local frame,window=conversation("DeleteGroupPeer","Moved Person")
local group=W:CreateWorkspace("To be deleted")
local id=group.hostId
W:MoveToWorkspace(frame,id)
window.editBox:SetText("Draft stays")
local oldArchive,oldTabs,oldLayouts=char.whisperArchive,char.whisperTabs,char.whisperLayouts
local archive={layout={workspace=id},lines={{"Retained message"}},favorite=true}
local tab={layout={workspace=id},lines={{"Checkpoint message"}}}
char.whisperArchive={peer=archive};char.whisperTabs={tab};char.whisperLayouts={peer={workspace=id}}
char.messageTabOrders=char.messageTabOrders or {};char.messageTabOrders[id]={"moved person"}
local previousDialogs,previousPopup=StaticPopupDialogs,StaticPopup_Show
local previousMenu=MenuUtil
local actions
MenuUtil={CreateContextMenu=function(owner,build)
 actions={}
 local menu={}
 function menu:CreateButton(label,action) actions[label]=action;return self end
 function menu:CreateDivider() end
 build(owner,menu)
end}
local dialog,data
StaticPopupDialogs={}
StaticPopup_Show=function(key,_,_,payload)dialog=StaticPopupDialogs[key];data=payload end
for _,key in ipairs({"messages","favorites","main","guild","party","missing-group"}) do
 assert(not W:RemoveWorkspace(key))
 W:PromptRemoveWorkspace(key);assert(not dialog,"built-in window offered deletion")
end
W:WorkspaceMenu(W.hub)
assert(not actions["Delete this group"],"Whispers menu offered deletion")
group:WorkspaceMenu(group.hub,frame)
assert(actions["Open Whispers"] and actions["Move to Whispers"] and not actions["Move to "..group:WorkspaceName()],
 "custom group needs separate open and move choices for Whispers, without a self move")
assert(actions["Delete this group"],"custom group window menu omitted deletion")
actions["Delete this group"]()
assert(dialog and char.messageWorkspaces[id],"opening confirmation removed the group")
combat=true;dialog.OnAccept(nil,data);combat=false
assert(char.messageWorkspaces[id],"group was removed in combat")
dialog.OnAccept(nil,data)
drain()
assert(not char.messageWorkspaces[id] and not W.workspaces[id] and not group.hub:IsShown())
assert(W.retiredWorkspaces[id]==group and not char.messageWindowStates[id] and not char.messageTabOrders[id])
assert(W.records[frame].workspace=="messages" and W.hubTabs[frame] and window.editBox:GetText()=="Draft stays")
assert(archive.layout.workspace=="messages" and archive.lines[1][1]=="Retained message" and archive.favorite)
assert(tab.layout.workspace=="messages" and tab.lines[1][1]=="Checkpoint message")
assert(char.whisperLayouts.peer.workspace=="messages")
local replacement=W:CreateWorkspace("New group")
assert(replacement==group and replacement:WorkspaceName()=="New group","deleted shell failed to reinitialize")
dialog.OnAccept(nil,data)
assert(char.messageWorkspaces[id],"stale confirmation removed a new group reusing the ID")
W:RemoveWorkspace(id);FCF_Close(frame);drain()
StaticPopupDialogs,StaticPopup_Show=previousDialogs,previousPopup
MenuUtil=previousMenu
char.whisperArchive,char.whisperTabs,char.whisperLayouts=oldArchive,oldTabs,oldLayouts
""")
print('Custom whisper group deletion passed: confirmation, protected built-ins, combat guard, active and saved relocation, retained drafts and transcripts, and safe reuse.')


lua.execute("""
W:ClearPreviewData();W:OpenMessages();W:SetMinimized(false,true)
local originalGet=Core.GetModule
local history={ImportArchive=function()return {
 ["WHISPER:archived-ordinary"]={target="Archived-Ordinary",lines={{"Saved ordinary message"}},closed=true},
 ["WHISPER:archived-favorite"]={target="Archived-Favorite",lines={{"Saved favorite message"}},closed=true,favorite=true}}
 end,ArchiveKey=function(_,frame)return type(frame.chatTarget)=="string" and "WHISPER:"..frame.chatTarget:lower() end,
 OpenArchive=function(_,key)openedArchive=key end}
function Core:GetModule(name,...)if name=="WhisperTabs" then return history end return originalGet(self,name,...) end
W:SetPeopleFilter("all")
assert(#W.savedFavoriteRows>0,"closed people are not discoverable in the flat list")
local ordinary,favorite
for _,row in ipairs(W.savedFavoriteRows) do
 if row:IsShown() and row.contact.archiveKey=="WHISPER:archived-ordinary" then ordinary=row end
 if row:IsShown() and row.contact.archiveKey=="WHISPER:archived-favorite" then favorite=row end
end
assert(ordinary and favorite,"archived favorite/ordinary rows missing")
ordinary:GetScript("OnClick")(ordinary,"LeftButton")
assert(openedArchive=="WHISPER:archived-ordinary")
W:SetPeopleFilter("favorites")
assert(not ordinary:IsShown() or ordinary.contact.archiveKey~="WHISPER:archived-ordinary")
local found=false;for _,row in ipairs(W.savedFavoriteRows) do if row:IsShown() and row.contact.archiveKey=="WHISPER:archived-favorite" then found=true end end
assert(found,"closed favorite vanished from Favorites filter")
Core.GetModule=originalGet
""")
print('Archive people UI passed: closed conversations discoverable under Archived, archived favorites stay in Favorites and clicks route by stable identity.')

lua.execute("""
W:SetPeopleFilter("all")
local first,second,firstIndex,secondIndex
for i,frame in ipairs(W.hubOrder) do
 if frame.chatTarget=="First Last" then first,firstIndex=frame,i end
 if frame.chatTarget=="Second Last" then second,secondIndex=frame,i end
end
assert(first and second)
local oldFriends,oldRealm,oldNormalizedRealm=C_FriendList,GetRealmName,GetNormalizedRealmName
local oldCount,oldBN=BNGetNumFriends,C_BattleNet
local firstOnline=false
GetRealmName=function()return "Test Realm"end
GetNormalizedRealmName=nil
C_FriendList={GetNumFriends=function()return 2 end,GetFriendInfoByIndex=function(i)
 if i==1 then return {name="First Last-TestRealm",connected=firstOnline} end
 return {name="Second Last",connected=true}
end}
BNGetNumFriends=function()return 1 end
C_BattleNet={GetFriendAccountInfo=function()
 return {bnetAccountID=19,battleTag="Contact#1234",gameAccountInfo={isOnline=false}}
end}
W:EnablePersonMetadata()
local events=W.personMetadataEvents
events:GetScript("OnEvent")(events,"FRIENDLIST_UPDATE");drain()
local initialFirst,initialSecond=W.peopleOffsets[firstIndex],W.peopleOffsets[secondIndex]
assert(initialFirst and initialSecond and W.hubTabs[first]:IsShown() and W.hubTabs[second]:IsShown())
assert(W.hubTabs[first]:GetFontString().textColor[4]==.45)
assert(W.hubTabs[second]:GetFontString().textColor[4]==1)
assert(W:PersonPresence({chatType="BN_WHISPER",chatTarget=19})==false)
assert(W:PersonPresence(nil,{battleTag="Contact#1234"})==false)
assert(W:PersonPresence({chatType="BN_WHISPER",chatTarget=20})==nil)
assert(W:PersonDetails("First Last-OtherRealm")==nil)
W:RefreshHubSelection()
assert(W.hubTabs[first]:GetFontString().textColor[4]==.45,"selection undimmed an offline name")
firstOnline=true
events:GetScript("OnEvent")(events,"FRIENDLIST_UPDATE");drain()
assert(W.peopleOffsets[firstIndex]==initialFirst and W.peopleOffsets[secondIndex]==initialSecond)
assert(W.hubTabs[first]:GetFontString().textColor[4]==1)
C_FriendList,GetRealmName,GetNormalizedRealmName=oldFriends,oldRealm,oldNormalizedRealm
BNGetNumFriends,C_BattleNet=oldCount,oldBN
W:RefreshPersonMetadata();drain()
assert(W.hubTabs[first]:IsShown() and W.hubTabs[first]:GetFontString().textColor[4]==.45)
""")
print('Whispers presence passed: realm aliases, known offline dimming, Battle.net ID and tag, collapsible sections, explicit reveal and event-driven status changes.')

# Exercise the actual native-history adapter, not a parallel metadata fixture.
native=root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8')
a=native.index('    hookMessage(self, self.historyBuffer, "PushBack"')
b=native.index('  self:HookChatFrameVisibility',a)
lua.execute('local Utils=vars[3];local captured;local self={historyBuffer={},chatFrame={GetMessageInfo=function()return "native",1,1,1,80,42,99 end}};local getReceivedAt=function()return 1234 end;local hookMessage=function(_,_,_,fn)captured=fn end;function self:BackFillMessageAt(...) nativeBackfill={...}end;'+native[a:b].rsplit('  end',1)[0]+' captured(nil,{message="native",r=1,g=1,b=1});assert(nativeBackfill[7]==80 and nativeBackfill[8]==42 and nativeBackfill[9]==99,"native backfill dropped direction/type metadata")')

# Live inserts without native time acquire one receipt. Reads later retain it.
start=native.index('  if self.historyBuffer and type(self.historyBuffer.PushFront)')
stop=native.index('  if self.historyBuffer and not self.state.isCombatLog',start)
lua.execute('''local captured
local self={historyBuffer={PushFront=function()end}}
local hookMessage=function(_,_,_,fn)captured=fn end
local getReceivedAt=vars[3].getMessageReceipt
local clock=1700000000
local GetServerTime=function()return clock end
'''+native[start:stop]+'''
local entry={}
captured(nil,entry)
clock=clock+14400
assert(getReceivedAt(entry)==1700000000)
local known={serverTime=1234}
captured(nil,known)
assert(getReceivedAt(known)==1234)
''')

lua.execute('''
local f=CreateFrame("Frame",nil,UIParent)
f.sharedFullSurface=true;f.config={height=100,overflowHeight=0}
f.state={scrollAtBottom=true,scrollIndex=1,messages={{sunderHeight=160},{sunderHeight=40},{sunderHeight=80}}}
f.UpdatePinnedDate=function()end
f.RevealScrollHistory=Core.Components.SlidingMessageFrameMixin.RevealScrollHistory
function f:CancelMessageHideTimer(clear)self.clearedFade=clear end
for _,row in ipairs(f.state.messages)do
 row.shown=false
 function row:Show()self.shown=true end
end
f.UpdateViewportHeight=Core.Components.SlidingMessageFrameMixin.UpdateViewportHeight
local wm=Core.Components.WindowManager;local extent=wm.UpdateContentExtent;wm.UpdateContentExtent=function()end
local pad=Core.db.profile.bodyPadding;Core.db.profile.bodyPadding=0
function f:SetScrollPosition(index,offset)
 self.state.scrollIndex=index;self.state.messageOffset=offset
 self.state.scrollAtBottom=index==1 and offset==0
 self:UpdateViewportHeight(20)
end
f.overlay={GetUnreadRowHeight=function()return 20 end}
f:UpdateViewportHeight()
local rail=f.scrollRail
local height,thumb=rail:GetHeight(),rail.thumb:GetHeight()
local function stable()assert(rail:GetHeight()==height and rail.thumb:GetHeight()==thumb and rail.maximum==200,"rail jumped at latest")end
stable();assert(rail.thumbOffset>0)
mouseDown=true;cursorY=rail:GetTop()
rail:GetScript("OnMouseDown")(rail,"LeftButton");rail:GetScript("OnUpdate")(rail)
assert(f.state.scrollIndex==3 and f.state.messageOffset==80,"drag to top missed start of wrapped row")
assert(f.clearedFade,"pointer scrolling did not cancel history fading")
for _,row in ipairs(f.state.messages)do assert(row.shown,"thumb moved but faded history remained invisible")end
cursorY=rail:GetTop()-rail:GetHeight();rail:GetScript("OnUpdate")(rail)
assert(f.state.scrollAtBottom and f.state.messageOffset==0)
stable()
local bottom=rail.thumbOffset
rail:GetScript("OnUpdate")(rail)
assert(rail.thumbOffset==bottom and f.state.scrollAtBottom,"held pointer bounced into readback")
mouseDown=false;rail:GetScript("OnUpdate")(rail);assert(not rail:GetScript("OnUpdate"))
local wheel=Core.Components.SlidingMessageFrameMixin.ScrollTranscriptWheel
wheel(f,1);assert(not f.state.scrollAtBottom)
stable();wheel(f,-1);assert(f.state.scrollAtBottom);stable()
f.state.messages={{sunderHeight=12,Show=function(row)row.shown=true end}};f:UpdateViewportHeight()
wheel(f,1);assert(not rail.thumb:IsShown() and f.state.scrollAtBottom and f.state.messages[1].shown)
wm.UpdateContentExtent=extent;Core.db.profile.bodyPadding=pad
''')

# Exercise a real registered grip and the common layout at unequal UI scales.
lua.execute('''
local wm=Core.Components.WindowManager
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(300,200)
local grip=wm:CreateWindowResizer(root,{})
assert(root.windowResizeGrip==grip)
function grip:GetRect()
 local _,_,_,dx,dy=self:GetPoint()
 return 300+dx-self:GetWidth(),dy,self:GetWidth(),self:GetHeight()
end
local pane=CreateFrame("Frame",nil,root)
local owner=CreateFrame("Frame",nil,pane)
function owner:GetEffectiveScale()return .8 end
local bottom,width=0,375
function owner:GetRect()return 0,bottom,width,200 end
local function refresh()
 return wm:UpdateScrollRail(owner,true,200,600,200,0,function()end)
end
local rail=refresh()
local function railBottom()return (bottom+200-4-rail:GetHeight())*.8 end
local _,gripBottom,_,gripHeight=grip:GetRect()
assert(railBottom()>gripBottom+gripHeight,"rail hit box crosses corner grip")
local available=rail:GetHeight()
refresh();assert(rail:GetHeight()==available)
width=140;refresh();assert(rail:GetHeight()==192,"left member rail lost height")
width=375;bottom=50;refresh();assert(rail:GetHeight()==192,"editor already clears the corner")
local oldAnchor=Core.db.profile.editBoxAnchor
Core.db.profile.editBoxAnchor={position="BELOW"}
local oldFocus=GetCurrentKeyBoardFocus
local editor=CreateFrame("EditBox",nil,pane)
editor.sunderMixinInitialized=true
function editor:GetRect()return 0,bottom,width,25 end
function editor:GetEffectiveScale()return .8 end
function editor:RefreshInputPrompt()self.inset=wm:EditorRightInset(self,8) end
GetCurrentKeyBoardFocus=function()return editor end
local function clearance(pad)return wm:EditorRightInset(editor,pad or 8) end
assert(clearance()==8,"raised editor lost typing space")
bottom=0;width=140
assert(clearance()==8,"inset column inherited unrelated grip")
width=375
local left=grip:GetRect()
local safe=width-left/.8+2
assert(clearance()==safe and clearance(0)==safe,"nested editor crossed scaled grip")
Core.db.profile.editBoxAnchor.position="ABOVE"
assert(clearance()==8,"upper editor lost space")
Core.db.profile.editBoxAnchor.position="BELOW"
grip:Hide()
assert(editor.inset==8,"locking General left an unused editor gap")
grip:Show()
assert(editor.inset==safe,"unlocking General covered a focused editor")
local foreign=CreateFrame("Frame",nil,UIParent)
local other=wm:CreateWindowResizer(foreign,{})
editor.inset=nil;other:Hide()
assert(editor.inset==nil,"an unrelated grip touched the focused editor")
local inside=wm:CreateWindowResizer(pane,{})
function inside:GetRect()return 280,2,24,24 end
assert(clearance()==width-280/.8+2)
inside:Hide()
assert(clearance()==safe,"a mounted room hid General's active grip")
function editor:IsForbidden()return true end
editor.inset=nil;grip:Hide();grip:Show()
assert(editor.inset==nil,"a forbidden focus received a prompt refresh")
editor.IsForbidden=nil
function grip:GetRect()return nil end
assert(clearance()==8,"missing bounds caused a speculative inset")
GetCurrentKeyBoardFocus=oldFocus
Core.db.profile.editBoxAnchor=oldAnchor
''')

lua.execute('''
local wm=Core.Components.WindowManager
local root=CreateFrame("Frame",nil,UIParent);root:SetSize(300,200)
local grip=wm:CreateWindowResizer(root,{})
local surface=wm:ApplySurface(root,{bottomExtent=70})
local _,relative=grip:GetPoint()
assert(relative==surface.frame,"early native grip remained anchored above the extended body")
wm:ApplySurface(root,{bottomExtent=120})
local _,anchor=grip:GetPoint()
assert(anchor==surface.frame and surface.bottomExtent==120,"grip failed to follow editor growth")
''')

lua.execute("""
local wm=Core.Components.WindowManager
local m=getmetatable(UIParent).__index
function m:EnableKeyboard(value)self.keyboardEnabled=value end
function m:SetPropagateKeyboardInput(value)self.propagates=value end
local view=CreateFrame("Frame",nil,UIParent);view:Show()
local pages=0;wm:RegisterTranscriptKeys(view,function(direction)pages=pages+direction end)
local driver=wm.keyboardDriver
local combat,blocked=false,0
function driver:SetPropagateKeyboardInput(value)
  if combat then blocked=blocked+1;return end
  self.propagates=value
end
local function transition(active)
  combat=active
  local event=active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
  if driver.events and driver.events[event] then driver:GetScript("OnEvent")(driver,event) end
end
local oldMouse,oldFocus,oldCombat=MouseIsOver,GetCurrentKeyBoardFocus,InCombatLockdown
MouseIsOver=nil -- Removed native global must not be required.
function view:IsMouseOver()return true end
InCombatLockdown=function()return combat end
GetCurrentKeyBoardFocus=function()return nil end
local key=driver:GetScript("OnKeyDown")
local oldRouter=wm.KeyboardTranscript
wm.KeyboardTranscript=function()error("ordinary key entered transcript routing")end
key(driver,"W");assert(driver.propagates,"movement key was swallowed")
wm.KeyboardTranscript=oldRouter
key(driver,"PAGEUP");assert(pages==-1 and not driver.propagates)
key(driver,"PAGEDOWN");assert(pages==0 and not driver.propagates)
GetCurrentKeyBoardFocus=function()return {}end
key(driver,"PAGEUP");assert(pages==0 and driver.propagates,"paging stole a text field key")
GetCurrentKeyBoardFocus=function()return nil end;view:Hide()
local oldGet=Core.GetModule;wm.keyboardTranscript=nil
local oldControl,searches=IsControlKeyDown,0
function Core:GetModule(name,...)
  if name=="UIManager" then return {GetSlidingMessageFrame=function()return view end} end
  if name=="ChatCopy" then return {ShowAllSearch=function()searches=searches+1 end} end
  return oldGet(self,name,...)
end
key(driver,"PAGEUP");assert(pages==0 and driver.propagates,"hidden transcript retained keys")
view.IsMouseOver=function()return false end;view:Show()
key(driver,"PAGEUP");assert(pages==-1 and not driver.propagates,"native selected chat was not used without hover")
local control=true
IsControlKeyDown=function()return control end
key(driver,"F");assert(searches==1 and not driver.propagates,"Ctrl+F did not consume and open search once")
-- Lockdown can start after a consumed shortcut, before any ordinary key resets propagation.
transition(true)
local released=driver.propagates or not driver.keyboardEnabled or not driver:IsVisible()
-- Exercise even a queued callback reaching the router after combat begins.
for _,button in ipairs({"W","PAGEUP","PAGEDOWN","F"}) do
  control=button=="F"
  key(driver,button)
  assert(blocked==0,"SetPropagateKeyboardInput attempted in combat on "..button)
  assert(pages==-1 and searches==1,"combat key reached transcript shortcuts")
end
assert(released,"consumed shortcut left gameplay input captured on entering combat")
transition(false)
control=false
assert(driver:IsVisible() and driver.keyboardEnabled,"keyboard driver did not resume after combat")
driver:GetScript("OnKeyDown")(driver,"PAGEUP");assert(pages==-2 and not driver.propagates)
driver:GetScript("OnKeyDown")(driver,"W");assert(driver.propagates,"movement stayed captured after paging")
driver.SetPropagateKeyboardInput=nil
IsControlKeyDown=oldControl
Core.GetModule=oldGet
MouseIsOver,GetCurrentKeyBoardFocus,InCombatLockdown=oldMouse,oldFocus,oldCombat
""")

# Execute the production native adapter against independently interactive children.
native_source=root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8')
lua.execute('local Core=unpack(select(2,...));local SlidingMessageFrameMixin=Core.Components.SlidingMessageFrameMixin\n'+native_source[native_source.index('function SlidingMessageFrameMixin:RetireReplacedNativeChatInput'):native_source.index('function SlidingMessageFrameMixin:ConfigureNativeLayout')], 'Sunder',lua.globals().vars)
lua.execute("""
local function control()
 return {click=true,motion=true,wheel=true,
 SetMouseClickEnabled=function(self,v)self.click=v end,
 SetMouseMotionEnabled=function(self,v)self.motion=v end,
 EnableMouse=function(self,v)self.mouse=v end,
 EnableMouseWheel=function(self,v)self.wheel=v end}
end
local native={ScrollBar=control(),ScrollToBottomButton=control(),clickAnywhereButton=control(),filters=control()}
native.ScrollBar.Track=control();native.ScrollBar.Track.Thumb=control()
native.ScrollBar.Back=control();native.ScrollBar.Forward=control()
local renderer=CreateFrame("Frame",nil,UIParent);renderer:Show();renderer.chatFrame=native
for k,v in pairs(Core.Components.SlidingMessageFrameMixin)do renderer[k]=v end
renderer:RetireReplacedNativeChatInput(native)
for _,part in ipairs({native.ScrollBar,native.ScrollBar.Track,native.ScrollBar.Track.Thumb,native.ScrollBar.Back,native.ScrollBar.Forward,native.ScrollToBottomButton,native.clickAnywhereButton})do
 assert(part.click==false and part.motion==false and part.mouse==false and part.wheel==false,"invisible native child still receives input")
end
assert(native.filters.click,"native filters were disabled")
native.clickAnywhereButton.shown=true -- Blizzard may show it again on editor changes.
assert(not native.clickAnywhereButton.click and not native.clickAnywhereButton.motion)
native.ScrollBar.Track.Thumb.click=true;renderer:RetireReplacedNativeChatInput(native)
assert(not native.ScrollBar.Track.Thumb.click,"native refresh restored competing input")
local hooks={};function renderer:SecureHook(_,method,callback)hooks[method]=callback end
function native:PageUp()end;function native:PageDown()end
renderer:BridgeNativePaging(native)
local wm=Core.Components.WindowManager;local oldViews,oldActive=wm.keyboardViews,wm.keyboardTranscript
local oldMouse,oldFocus=MouseIsOver,GetCurrentKeyBoardFocus
MouseIsOver=function()return false end;GetCurrentKeyBoardFocus=function()return nil end
local moved=0;wm.keyboardViews={[renderer]=function(direction)moved=moved+direction end};wm.keyboardTranscript=nil
hooks.PageUp();assert(moved==-1,"native page binding did not reach replacement content")
hooks.PageDown();assert(moved==0)
GetCurrentKeyBoardFocus=function()return {}end;hooks.PageUp();assert(moved==0,"native bridge stole editing input")
renderer.chatFrame={};GetCurrentKeyBoardFocus=function()return nil end;hooks.PageUp();assert(moved==0,"recycled renderer accepted old native input")
wm.keyboardViews,wm.keyboardTranscript=oldViews,oldActive;MouseIsOver,GetCurrentKeyBoardFocus=oldMouse,oldFocus
""")

# Combat Log uses native rows/history/offset, through the actual UI factory and
# detached refresh. Model native layout/refilter callbacks, not a second renderer.
lua.execute('''
function Mixin(target,...)for _,source in ipairs({...})do for key,value in pairs(source)do target[key]=value end end;return target end
Core.Libs.AceHook={Embed=function(_,target)
 target.hooks={}
 function target:SecureHook(owner,method,after)
  local original=owner[method]
  owner[method]=function(...)local result=original(...);after(...);return result end
 end
 function target:RawHook(owner,method,replacement)
  self.hooks[owner]=self.hooks[owner]or {};self.hooks[owner][method]=owner[method];owner[method]=replacement
 end
 function target:SecureHookScript(owner,script,after)owner:HookScript(script,after)end
 return target
end}
Core.Components.CreateChatTab=function(renderer,parent)local tab=CreateFrame("Button",nil,parent);tab.chatFrame=renderer.chatFrame;return tab end
Core.Components.CreateDetachedChatDock=function(parent,tab)
 local dock=CreateFrame("Frame",nil,parent);dock:SetHeight(20);dock.tab=tab
 function dock:SetTab(value)self.tab=value end;return dock
end
function ui.container:AddHoverRegion()end
local m=getmetatable(UIParent).__index
function m:SetFrameLevel(value)self.frameLevel=value end
function m:GetFrameStrata()return "MEDIUM" end
function m:GetFrameLevel()return self.frameLevel or 2 end
function m:SetFrameStrata(value)self.frameStrata=value end
function m:GetFrameStrata()return self.frameStrata or "MEDIUM" end
function m:SetMouseClickEnabled(value)self.click=value end
function m:SetMouseMotionEnabled(value)self.motion=value end
function m:SetHyperlinksEnabled(value)self.hyperlinks=value end
function m:EnableMouse(value)self.mouse=value end
function m:EnableMouseWheel(value)self.wheel=value end
function m:GetWidth()
 if self.width then return self.width end
 local p=self.parent and self.parent:GetWidth()or 500
 local t,b=self.points.TOPLEFT,self.points.BOTTOMRIGHT
 return p-(t and t.x or 0)+(b and b.x or 0)
end
nativeConfigListeners={}
function Core:Subscribe(event,callback)nativeConfigListeners[event]=nativeConfigListeners[event]or {};table.insert(nativeConfigListeners[event],callback);return {}end
function sendNativeConfig(event,value)for _,callback in ipairs(nativeConfigListeners[event]or {})do callback(value)end end
Constants.EVENTS.EDIT_BOX_LAYOUT_CHANGED="editor-layout"
Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED="editor-visibility"
function nativeCombatFixture()
 local frame=CreateFrame("Frame","ChatFrame2",UIParent);frame:SetSize(460,250)
 frame.FontStringContainer=CreateFrame("Frame",nil,frame)
 frame.ScrollBar=CreateFrame("Frame",nil,frame);frame.ScrollBar.Track=CreateFrame("Frame",nil,frame.ScrollBar)
 frame.ScrollBar.Track.Thumb=CreateFrame("Button",nil,frame.ScrollBar.Track)
 frame.ScrollToBottomButton=CreateFrame("Button",nil,frame)
 frame.count=100;frame.offset=0;frame.visibleLines={};frame.callbacks={};frame.nativeNotifications=0
 function frame:GetMaxScrollRange()return math.max(0,self.count-1)end
 function frame:GetScrollOffset()return self.offset end
 function frame:SetScrollOffset(value)self.offset=math.max(0,math.min(self:GetMaxScrollRange(),value));self.nativeNotifications=self.nativeNotifications+1 end
 function frame:GetPagingScrollAmount()return math.max(1,#self.visibleLines-1)end
 function frame:CalculateLineSpacing()return self.lineSpacing or 12 end
 function frame:CalculateNumVisibleLines()return math.ceil(self:GetHeight()/self:CalculateLineSpacing())+1 end
 function frame:RefreshLayout()
  self.visibleLines={}
  for index=1,self:CalculateNumVisibleLines()do
   local row=self.FontStringContainer:CreateFontString();row:SetWidth(self:GetWidth());row:SetPoint("BOTTOMLEFT",self,"BOTTOMLEFT")
   self.visibleLines[index]=row
  end
  self.layoutPasses=(self.layoutPasses or 0)+1
 end
 function frame:GetInsertMode()return 2 end
 function frame:MarkLayoutDirty()self.dirty=true end
 function frame:ResetAllFadeTimes()self.fadeResets=(self.fadeResets or 0)+1 end
 function frame:AddOnDisplayRefreshedCallback(callback)table.insert(self.callbacks,callback)end
 function frame:Display()if self.dirty then self.dirty=false;self:RefreshLayout()end;for _,callback in ipairs(self.callbacks)do callback()end end
 function frame:ScrollByAmount(delta)self:SetScrollOffset(self.offset+delta);self:ResetAllFadeTimes()end
 function frame:PageUp()self:ScrollByAmount(self:GetPagingScrollAmount())end
 function frame:PageDown()self:ScrollByAmount(-self:GetPagingScrollAmount())end
 function frame:SetFading(value)self.fading=value end
 function frame:SetScrollAllowed(value)self.allowScroll=value end
 function frame:SetClampRectInsets(...)self.clampInsets={...}end
 function frame:SetMaxLines(value)self.maximumLines=value end
 frame.nativeShows=0
 frame:SetScript("OnShow",function(self)self.nativeShows=self.nativeShows+1 end)
 return frame
end
''')
lua.execute(root.joinpath('Components/SlidingMessageFrame.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute(root.joinpath('Components/SlidingMessageFrameNative.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute(root.joinpath('Components/SlidingMessageFrameLayout.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
bind_motion(lua)
lua.execute(root.joinpath('Components/NativeCombatLog.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute(root.joinpath('Modules/UIManager.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
local native=nativeCombatFixture()
function native:SetTimeVisible(t) self.hold=t end
function native:SetFadeDuration(t) self.fade=t end
Core.db.profile.chatHoldTime=38
Core.db.profile.chatFadeOutDuration=1.3
ui.state.windows={};ui.slidingMessageFramePool={Acquire=function()error("Combat Log acquired a replacement row pool")end}
Core.db.profile.frameWidth=460;Core.db.profile.frameHeight=270;Core.db.profile.combatLogHidden=false
Core.db.profile.scrollbackLines=500
Core.db.profile.editBoxAnchor={position="BELOW",yOfs=-2}
local window=ui:CreateChatWindow(native,false)
local adapter=window.slidingMessageFrame
assert(adapter.nativeCombatLog and not adapter.messageFramePool and not adapter.slider)
assert(native.FontStringContainer:GetParent()==adapter.viewport and adapter.viewport.clipsChildren)
ui.GetLayoutEditBox=function()return false end
ui:RefreshChatFrameLayout(native)
function Core:Dispatch(event,value)sendNativeConfig(event,value)end
for _,pair in ipairs({{"off",0},{"reduced",.1},{"normal",1.3}})do
 Core:SetChatMotion(pair[1])
 assert(native.hold==38 and native.fade==pair[2])
end
local root=window.detachedLayout.container
root:SetSize(460,270);native:Display()
assert(native.visibleLines[1].points.BOTTOMLEFT.relative==adapter.viewport,"native glyphs anchored outside viewport")
assert(native.visibleLines[1]:GetWidth()==adapter.viewport:GetWidth())
local liveLine=native.visibleLines[1]
liveLine:SetText("restricted native glyphs")
local nativeSetWidth=liveLine.SetWidth
function liveLine:SetWidth(value)
 assert(self:GetText()~="restricted native glyphs","held resize mutated live restricted text geometry")
 nativeSetWidth(self,value)
end
root:SetWidth(440);native:Display();root:SetWidth(460);native:Display()
assert(adapter.scrollRail:GetFrameLevel()>native:GetFrameLevel(),"native input covers shared rail")
root.windowResizeGrip=CreateFrame("Button",nil,root)
root.windowResizeGrip:SetSize(24,24)
native:SetFrameStrata("DIALOG");native.FontStringContainer:SetFrameLevel(200)
adapter:RefreshLayoutGeometry()
assert(native:GetFrameStrata()==root:GetFrameStrata(),"native frame escaped shell input strata")
assert(root.windowResizeGrip:GetFrameStrata()==native:GetFrameStrata())
assert(root.windowResizeGrip:GetFrameLevel()>native.FontStringContainer:GetFrameLevel(),"native glyph container covers resize grip")
assert(not native.ScrollBar.Track.Thumb.click and native.ScrollBar:GetAlpha()==0)
native.ScrollBar:Show();native.ScrollBar:SetAlpha(1);native.ScrollToBottomButton:Show()
assert(not native.ScrollBar:IsVisible() and not native.ScrollToBottomButton:IsVisible(),"native refresh resurrected retired scrollbar chrome")
assert(native.allowScroll and native:GetAlpha()==1)
assert(not native.mouse and not native.wheel and not native.click and not native.motion,
 "native geometry frame still owns pointer input over the shared grip")
assert(adapter.viewport.mouse and adapter.viewport.wheel and adapter.viewport.hyperlinks,
 "native content lost its bounded input receiver")
for _,inset in ipairs(native.clampInsets)do assert(inset==0,"legacy native clamp inset retained")end
native:EnableMouse(true);native:EnableMouseWheel(true);native:SetMouseClickEnabled(true);native:SetMouseMotionEnabled(true)
adapter:RefreshLayoutGeometry()
assert(not native.mouse and not native.wheel and not native.click and not native.motion,
 "native refresh restored competing whole-frame pointer input")
assert(native.maximumLines==500,"native host ignored saved scrollback preference")
local linkReceiver,linkValue
native:SetScript("OnHyperlinkClick",function(frame,value)linkReceiver,linkValue=frame,value end)
adapter.viewport:GetScript("OnHyperlinkClick")(adapter.viewport,"spell:123","native text","LeftButton")
assert(linkReceiver==native and linkValue=="spell:123","hosted native links lost their receiver")
local thumb=adapter.scrollRail.thumb:GetHeight()
adapter.scrollRail.writeOffset(adapter,0)
assert(native:GetScrollOffset()==99 and native.nativeNotifications>0 and native.fadeResets>0)
native:PageDown();assert(adapter.scrollRail.offset==99-native:GetScrollOffset(),"native binding and rail diverged")
adapter:PageTranscript(-1);assert(native:GetScrollOffset()==99)
adapter:GetScript("OnMouseWheel")(adapter,-3);assert(native:GetScrollOffset()==96)
adapter.viewport:GetScript("OnMouseWheel")(adapter.viewport,-2)
assert(native:GetScrollOffset()==94,"bounded viewport wheel did not reach native scroll state exactly once")
adapter.scrollRail.writeOffset(adapter,99)
assert(native:GetScrollOffset()==0 and adapter.scrollRail.thumb:GetHeight()==thumb,"thumb changed size at newest")
-- Execute real rail press/held-drag/release, not only its write callback.
cursorY=adapter.scrollRail:GetTop()-adapter.scrollRail:GetHeight()/2;mouseDown=true
adapter.scrollRail:GetScript("OnMouseDown")(adapter.scrollRail,"LeftButton")
assert(native:GetScrollOffset()>0 and native:GetScrollOffset()<99)
cursorY=adapter.scrollRail:GetTop()-adapter.scrollRail:GetHeight()
adapter.scrollRail:GetScript("OnUpdate")(adapter.scrollRail)
assert(native:GetScrollOffset()==0)
adapter.scrollRail:GetScript("OnMouseUp")(adapter.scrollRail)
assert(not adapter.scrollRail:GetScript("OnUpdate"))
local editor={height=32,shown=false,GetHeight=function(self)return self.height end,
 SetSunderParent=function(self,parent)self.sunderParent=parent end,
 GetReusableMessageHeight=function(self)return self.shown and 0 or self.height+2 end}
ui.GetLayoutEditBox=function()return editor end
for _,padding in ipairs({0,8,19})do
 Core.db.profile.bodyPadding=padding
 ui:RefreshChatFrameLayout(native)
 root:SetSize(380,220);native:Display()
 assert(adapter.viewport:GetWidth()==380-padding-Core.Components.WindowManager:ScrollRightInset(padding))
 local top=Core.Components.SlidingMessageFrameHelpers.getMessageTopInset(true)
 assert(adapter:GetHeight()==220-top,"closed editor grew native content")
 editor.shown=true;editor.height=55
 sendNativeConfig("editor-layout");native:Display()
 assert(adapter:GetHeight()==220-top-57,"editor grew outside the root")
 native.lineSpacing=24;native:MarkLayoutDirty();native:Display()
 assert(#native.visibleLines==math.ceil(adapter.viewport:GetHeight()/24)+1)
 editor.shown=false
end
-- Refilter changes native history; display callback updates the same rail.
native.count=1;native:SetScrollOffset(0);native:Display()
assert(not adapter.scrollRail.thumb:IsShown() and not adapter.scrollRail.mouse)
native.count=80;native:Display();assert(adapter.scrollRail.thumb:IsShown())
native:Hide();assert(not adapter:IsShown() and not adapter.scrollRail:IsShown())
native:Show();assert(adapter:IsShown() and native.nativeShows==1,"native OnShow replaced or replayed")
-- Return to main, then detach again: no ancestor cycle or stale shell visibility.
-- FCF_DockFrame sets isDocked and points before UIManager moves the adapter.
native.isDocked=true
native:SetPoint("TOPLEFT",UIParent,"TOPLEFT",33,-44)
assert(native.points.TOPLEFT.relative==UIParent,"native dock hook anchored back to its own dependent shell")
ui:RefreshChatFrameLayout(native);native:Display()
assert(not root:IsShown() and adapter:GetParent()==ui.container)
assert(adapter.points.TOPLEFT.relative==ui.container and native.visibleLines[1].points.BOTTOMLEFT.relative==adapter.viewport)
local mark=native.MarkLayoutDirty
function native:MarkLayoutDirty()error("injected layout failure")end
local ok,err=pcall(adapter.RefreshLayoutGeometry,adapter)
assert(not ok and err:find("injected layout failure") and not adapter.applyingLayout,"layout error swallowed or guard stranded")
native.MarkLayoutDirty=mark
assert(native:GetParent()==UIParent)
native:SetPoint("TOPLEFT",UIParent,"TOPLEFT",999,-999)
assert(native.points.TOPLEFT.relative==ui.container,"native dock refresh displaced hosted content")
native.isDocked=false;ui:RefreshChatFrameLayout(native);native:Display()
assert(root:IsShown() and adapter:GetParent()==root)
Core.db.profile.combatLogHidden=true;adapter:ApplyCombatLogVisibility()
assert(native:IsShown() and not adapter:IsShown(),"visibility setting invoked native filter lifecycle")
Core.db.profile.combatLogHidden=false;adapter:ApplyCombatLogVisibility()
assert(adapter:IsShown() and native.nativeShows==1)
assert(not adapter:GetScript("OnUpdate") and not adapter.scrollRail:GetScript("OnUpdate"),"adapter retained idle frame work")
assert(not Core.Components.CanHostNativeCombatLog(CreateFrame("Frame")),"ordinary chat selected native Combat adapter")
nativeResizeFixture={native=native,root=root,adapter=adapter}
''')

lua.execute(root.joinpath('Components/ResizeHandle.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
detached_source=root.joinpath('Components/DetachedChatDock.lua').read_text(encoding='utf-8')
resize_callbacks=detached_source[detached_source.index('  local resizeOptions = {'):detached_source.index('  overlay:Hide()',detached_source.index('  local resizeOptions = {'))]
lua.execute('''
local Core,Constants=unpack(select(2,...))
local f=nativeResizeFixture
local parent=f.root;local overlay=CreateFrame("Frame",nil,parent)
overlay:SetFrameStrata("DIALOG")
local settings={}
local self={tab={chatFrame=f.native},StopWindowDrag=function()end,WindowSettings=function()return settings end}
function f.native:IsProtected()return false end
-- Resolve anchored geometry without synthesizing an OnSizeChanged on the shell.
-- This reproduces the missing notification that the old callback-only path relied on.
function parent:GetWidth()return f.native:GetWidth()end
function parent:GetHeight()return f.native:GetHeight()+Constants.DOCK_HEIGHT end
''' + resize_callbacks + '''
f.adapter:RefreshLayoutGeometry()
for _,handle in ipairs({self.roomResize,self.resizeHandle})do
 mouseDown=true;cursorX,cursorY=100,100
 local width,height=f.native:GetWidth(),f.native:GetHeight()
 handle:GetScript("OnMouseDown")(handle,"LeftButton")
 assert(handle.resizeState and handle:GetScript("OnUpdate"),"native host resize never starts")
 cursorX,cursorY=160,60;handle:GetScript("OnUpdate")(handle)
 assert(f.native:GetWidth()==width+60 and f.native:GetHeight()==height+40,"held native size did not change")
 assert(f.adapter:GetWidth()==parent:GetWidth(),"viewport lagged held resize without a shell notification")
 local pad=Core.Components.WindowManager:BodyPadding()
 assert(f.adapter.viewport:GetWidth()==parent:GetWidth()-pad-Core.Components.WindowManager:ScrollRightInset(pad),"clipped display width lagged resize")
 local railHeight=f.adapter.scrollRail:GetHeight();f.adapter:UpdateScrollRail()
 assert(f.adapter.scrollRail:GetHeight()==railHeight and railHeight>0 and railHeight<=f.adapter:GetHeight()-8,"rail needed a later refresh after held resize")
 assert(f.adapter.scrollRail.points.TOPRIGHT.relative==f.adapter,"rail lost its resized content anchor")
 local offset=f.native:GetScrollOffset();f.native:Display();assert(f.native:GetScrollOffset()==offset,"resize lost native readback")
 local layoutWidth=f.adapter.layoutWidth;f.native.isDocked=true
 Core:GetModule("UIManager"):RefreshDetachedLayoutSize(Core:GetModule("UIManager"):GetChatWindow(f.native),123,123)
 assert(f.adapter.layoutWidth==layoutWidth,"stale detached notification resized a docked renderer")
 f.native.isDocked=false
 assert(self.roomResize:GetFrameLevel()>f.native.FontStringContainer:GetFrameLevel())
 handle:GetScript("OnMouseUp")(handle,"LeftButton")
 assert(not handle.resizeState and not handle:GetScript("OnUpdate"))
 settings.movementLocked=true;handle:GetScript("OnMouseDown")(handle,"LeftButton")
 assert(not handle.resizeState,"native resize bypassed geometry lock")
 settings.movementLocked=false
end
''','Sunder',lua.globals().vars)
exercise_motion()

# Raid Chat uses the original native category on both initial display and reflow.
lua = create_whispers()
lua.execute("""
local manager=Core.Components.WindowManager
room={roomId="party",raid=true,channel="RAID",frame={}}
function manager:GetChatRoom(frame)if frame==room.frame then return room end end
TP={}
local get=Core.GetModule
function Core:GetModule(name,...)if name=="TextProcessing" then return TP end;return get(self,name,...)end
date=os.date;strfind=string.find
ChatTypeInfo={PARTY={id=41},PARTY_LEADER={id=42},RAID={id=43},INSTANCE_CHAT={id=44}}
CHAT_PARTY_GET="[Party] %s: ";CHAT_PARTY_LEADER_GET="[Party Leader] %s: "
local profile=Core.db.profile
profile.timestampAllWindows=true;profile.timestampsEnabled=true;profile.timestampFormat="%H:%M"
profile.timestampColorEnabled=false;profile.emojisEnabled=false
""")
lua.execute(root.joinpath('Modules/TextProcessing.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local stamp="|cff999999"..date("%H:%M",1006).."|r "
local body=": [Party] |Hchannel:PARTY|h[Party]|h |Hplayer:Other:7|h[Other]|h"
local function check(frame,id,raw,expected)
 local shown,source=TP:ProcessText(raw,frame,1006,id,17,nil,true)
 assert(shown==stamp..expected,"unexpected channel presentation: "..shown)
 assert(source==raw and TP:ProcessText(source,frame,1006,id,17,nil,true)==shown,"raw line changed on reflow")
end
for _,name in ipairs({"[Plain Player]","|cffabcdef|Hplayer:Some Player:123|h[Some Player]|h|r"})do
 local line=name..body
 check(room.frame,41,"[Party] "..line,"[Party] "..line)
 check(room.frame,42,"[Party Leader] "..line,"[Party] "..line)
 check(room.frame,41,line,"[Party] "..line)
 check(room.frame,42,"|cff40ff40|Hchannel:PARTY|h[Party Leader]|h|r "..line,"|cff40ff40|Hchannel:PARTY|h[Party]|h|r "..line)
 check({},42,"[Party Leader] "..line,"[Party Leader] "..line)
 room.raid=false
 check(room.frame,41,"[Party] "..line,line)
 check(room.frame,41,line,line)
 room.raid=true
end
local line="[Plain Player]: hello"
assert(TP:CompactMessageLabels("[12:34] [Party Leader] "..line,room.frame,42)=="[12:34] [Party] "..line)
assert(TP:CompactMessageLabels("[12:34:56] |Hchannel:PARTY|h[Party Leader]|h "..line,room.frame,42)=="[12:34:56] |Hchannel:PARTY|h[Party]|h "..line)
assert(TP:CompactMessageLabels("Unknown message",room.frame,nil)=="Unknown message")
ChatFrameUtil={GetTimestampFormat=function()return "[%H:%M] "end}
check(room.frame,42,date("[%H:%M] ",1006).."[Party Leader] "..line,"[Party] "..line)
CHAT_PARTY_LEADER_GET="[Chef de groupe] %s : "
check(room.frame,42,"[Chef de groupe] [Player] : hello","[Party] [Player] : hello")
check(room.frame,42,"|cff40ff40[Party Leader]|r "..line,"|cff40ff40[Party]|r "..line)
check(room.frame,43,"[Raid] "..line,line)
room.channel="INSTANCE_CHAT"
check(room.frame,41,"[Party] "..line,"[Party] "..line)
check(room.frame,44,"[Instance] "..line,line)
room.raid=false
check(room.frame,41,"[Party] "..line,line)
room.channel="PARTY"
check(room.frame,42,"[Party Leader] "..line,line)
""")

# Use a fresh room so divergent font choices cannot affect the spacing checks.
from runpy import run_path
type_room = run_path("work/room_fixture.py")["lua"]
type_room.execute("""
local m=getmetatable(UIParent).__index
function m:SetAutoFocus() end
function m:SetMaxLetters() end
function m:SetFocus() end
function m:ClearFocus() end
local profile=Core.db.profile
profile.windowTitleFontSize,profile.memberListFontSize,profile.tabFontSize=17,16,9
cfg.singleRowHeader=false
local title="SunderWindowTitleFont"
local function roleFont(role,size) return role..":"..size end
local member=roleFont("memberListFont",16)

local function check(button,role,size,font)
 local label=button:GetFontString()
 local name=button:GetText()
 assert(label.role==role and select(2,label:GetFont())==size,name.." has wrong label face or size")
 assert(button.normalFont==font and button.highlightFont==font and button.disabledFont==font,
  name.." has inconsistent state fonts")
end
local frame=conversation("TypeRoom","Fenn Last")
W:OnWindowOpened(frame);W:MoveToWorkspace(frame,"messages");W:OpenMessages()
W.hub:SetSize(300,320)
W.records[frame].unread=147
W:RefreshHubStyle();W:LayoutConversationStrip(false)
local bar=W.peopleFilters
local lines={}
function GameTooltip:AddLine(text) lines[#lines+1]=text end
local function checkAnchors(sample)
 local manager=Core.Components.WindowManager
 local owner,anchor=GameTooltip.SetOwner
 function GameTooltip:SetOwner(button,side,...)
  anchor=side
  return owner(self,button,side,...)
 end
 local top,scale,access=UIParent.GetTop,UIParent.GetEffectiveScale,canaccessvalue
 local y,es,rootY,rootScale=1810,.5,1000,1
 function UIParent:GetTop()return rootY end
 function UIParent:GetEffectiveScale()return rootScale end
 local function hover(button,expected)
  local t,s=button.GetTop,button.GetEffectiveScale
  function button:GetTop()return y end
  function button:GetEffectiveScale()return es end
  anchor=nil
  button:GetScript("OnEnter")(button)
  assert(anchor==expected and GameTooltip:IsOwned(button) and GameTooltip:IsShown(),
   (button.key or button.actionKey).." expected "..expected.." got "..tostring(anchor))
  button:GetScript("OnLeave")(button)
  assert(not GameTooltip:IsShown())
  button.GetTop,button.GetEffectiveScale=t,s
 end
 for _,button in ipairs(bar.buttons) do hover(button,"ANCHOR_BOTTOM") end
 if not sample then
  local action=manager:CreateAction(W.hub,"menu","Window menu",function()end)
  -- An ordinary one-line action can still sit clear above both rows.
  hover(action,"ANCHOR_TOP")
  y=1906
  hover(action,"ANCHOR_BOTTOM")
  y=1904
  hover(action,"ANCHOR_TOP")
  y=1808
  hover(action,"ANCHOR_TOP")
  local button=bar.buttons[2]
  hover(button,"ANCHOR_TOP")
  y,es,rootScale=452.5,1,.5
  hover(button,"ANCHOR_BOTTOM")
  for _,blocked in ipairs({y,es,rootY,rootScale}) do
   canaccessvalue=function(value)return value~=blocked end
   hover(button,"ANCHOR_TOP")
  end
  canaccessvalue=access
  rootScale=0
  hover(button,"ANCHOR_TOP")
  rootScale,es=.5,-1
  hover(button,"ANCHOR_TOP")
  es,rootY=1,nil
  hover(button,"ANCHOR_TOP")
 end
 UIParent.GetTop,UIParent.GetEffectiveScale,GameTooltip.SetOwner=top,scale,owner
end
checkAnchors(false)
for i,button in ipairs(bar.buttons) do
 check(button,"windowTitleFont",17,title)
 lines={}
 button:GetScript("OnEnter")(button)
 assert(lines[1]==({"All whispers","Unread whispers","Favorites"})[i])
 check(button,"windowTitleFont",17,title)
 button:GetScript("OnLeave")(button)
 check(button,"windowTitleFont",17,title)
end
local unread=bar.buttons[2]
assert(bar.unread:GetText()=="99+" and bar.unread.role=="windowTitleFont" and select(2,bar.unread:GetFont())==17,
 "narrow count lost title typography or compact total")
assert(bar.unread:GetWidth()>=Core.Components.WindowManager:TextWidth(bar.unread,"99+",17))
assert(unread:GetFontString():GetWidth()+5+bar.unread:GetWidth()<=unread:GetWidth())
do
 -- Both skins measured 61.74 for Unread and 35 for 99+ at title size 18.
 local minW,minH=profile.windowMinWidth,profile.windowMinHeight
 profile.windowMinWidth,profile.windowMinHeight=280,160
 local label=unread:GetFontString()
 function label:GetUnboundedStringWidth() return 61.74 end
 function bar.unread:GetUnboundedStringWidth() return self:GetText()=="99+" and 35 or 11 end
 profile.windowTitleFontSize=18
 W.hub:SetSize(315,201)
 W:LayoutConversationStrip(false)
 for _,button in ipairs(bar.buttons) do assert(button:GetWidth()==105 and button:GetHeight()==32) end
 local point,anchor,side,gap=bar.unread:GetPoint()
 local x=select(4,label:GetPoint())
 assert(label:GetWidth()>=62 and not unread.icon:IsShown(),"Unread clipped beside 99+ at 315")
 assert(point=="LEFT" and anchor==label and side=="RIGHT" and gap>=3 and bar.unread:GetWidth()>=35)
 assert(x>=-50.5 and x+label:GetWidth()+gap+bar.unread:GetWidth()<=50.5,"filter lost its outer inset")
 W.records[frame].unread=3
 W:RefreshPeopleFilterCounts()
 assert(unread.icon:IsShown() and select(4,bar.unread:GetPoint())==5,"roomy count kept compact spacing")
 W.records[frame].unread=147
 W:RefreshPeopleFilterCounts()
 assert(label:GetWidth()>=62 and not unread.icon:IsShown(),"count update clipped Unread")
 label.GetUnboundedStringWidth,bar.unread.GetUnboundedStringWidth=nil,nil
 profile.windowTitleFontSize=17
 profile.windowMinWidth,profile.windowMinHeight=minW,minH
 W.hub:SetSize(300,320)
 W:LayoutConversationStrip(false)
end
do
 local function change(n)
  lines={}
  W.records[frame].unread=n
  W:RefreshPeopleFilterCounts()
 end
 change(0)
 unread:GetScript("OnEnter")(unread)
 assert(lines[2]=="0 unread messages")
 change(3)
 assert(lines[2]=="3 unread messages" and bar.unread:GetText()=="3","hovered count lagged behind the filter")
 change(3);assert(#lines==0,"unchanged filter rebuilt tooltip")
 change(0);assert(lines[2]=="0 unread messages")
 GameTooltip:Hide()
 change(2);assert(#lines==0 and not GameTooltip:IsShown(),"filter reopened hidden tooltip")
 GameTooltip:SetOwner(bar.buttons[1],"ANCHOR_TOP");GameTooltip:Show()
 change(4);assert(#lines==0 and GameTooltip:IsOwned(bar.buttons[1]),"filter stole another tooltip")
 unread:GetScript("OnLeave")(unread)
 GameTooltip:Hide()
 change(147);assert(#lines==0)
end
do
 local manager=Core.Components.WindowManager
 local owner=CreateFrame("Frame",nil,W.hub)
 local renders=0
 local function render(b) assert(b==owner); renders=renders+1 end
 GameTooltip:SetOwner(owner,"ANCHOR_TOP"); GameTooltip:Show()
 manager:RefreshOwnedTooltip(owner,render)
 assert(renders==1 and GameTooltip:IsOwned(owner))
 manager:HideOwnedTooltip(unread)
 assert(GameTooltip:IsShown() and GameTooltip:IsOwned(owner),"unrelated control hid someone's hint")
 manager:RefreshOwnedTooltip(unread,render)
 assert(renders==1,"unrelated control stole the hint")
 owner:Hide()
 manager:RefreshOwnedTooltip(owner,render)
 assert(not GameTooltip:IsShown() and renders==1,"hidden control left a hint behind")
 owner:Show()
 manager:RefreshOwnedTooltip(owner,render)
 assert(renders==1,"resumed content reopened dismissed hint")
 GameTooltip:SetOwner(owner,"ANCHOR_TOP"); GameTooltip:Show()
 manager:HideOwnedTooltip(owner)
 assert(not GameTooltip:IsShown())
end
local row=W.hubTabs[frame]
check(row,"memberListFont",16,member)
Core.db.char.whisperFavorites={["saved last"]="Saved Last"}
W:SetPeopleFilter("favorites")
check(W.savedFavoriteRows[1],"memberListFont",16,member)
W:SetPeopleFilter("all")
cfg.conversationLayout="tabs";W:RefreshHubStyle()
assert(row==W.hubTabs[frame])
check(row,"windowTitleFont",17,title)
local label=row:GetFontString()
local three=label:GetWidth()
assert(row.unread:GetText()=="99+" and row.unread:IsShown())
do
 local reads=0
 function label:GetUnboundedStringWidth()
  reads=reads+1
  return #self:GetText()*(three+2)/#"Fenn Last"
 end
 local glow=row.unread.unreadTitleGlow
 W:UpdateBadges()
 assert(label:GetText():sub(-3)=="…" and label:GetUnboundedStringWidth()<=three,"strip name clipped before 99+")
 assert(row.lastLabel=="Fenn Last" and W.records[frame]==row.pinRecord)
 lines={};row:GetScript("OnEnter")(row);row:GetScript("OnLeave")(row)
 assert(lines[1]:find("Fenn Last",1,true),"missing full strip name on hover")
 reads=0;W:UpdateBadges()
 assert(reads==0 and row.unread.unreadTitleGlow==glow,"unchanged strip was remeasured or replaced its glow")
end
W.records[frame].unread=1;W:UpdateBadges()
local one=label:GetWidth()
assert(one>three,"single digit still reserved space for 99+")
W.records[frame].unread=0;W:UpdateBadges()
assert(not row.unread:IsShown() and label:GetWidth()>one,"read tab did not return badge space to the name")
assert(label:GetText()=="Fenn Last","read strip did not recover full name")
W.records[frame].unread=147;W:UpdateBadges()
assert(label:GetText():sub(-3)=="…" and row.unread:GetText()=="99+","badge return did not refit strip name")
W.records[frame].unread=0;W:UpdateBadges()
assert(label.points.LEFT.x+label:GetWidth()<=row:GetWidth()-4)
do
 local other=conversation("SecondRoom","Rin")
 W:OnWindowOpened(other);W:MoveToWorkspace(other,"messages");W:OpenMessages();W:UpdateBadges()
 local tab=W.hubTabs[other]
 lines={};tab:GetScript("OnEnter")(tab)
 assert(lines[1]:find("Rin",1,true) and GameTooltip:IsOwned(tab))
 lines={}
 W.whisperNames=W.whisperNames or {}
 W.whisperNames.rin="Rin Brightflower"
 W:UpdateBadges()
 assert(tab.lastLabel=="Rin Brightflower")
 assert(lines[1] and lines[1]:find(tab.lastLabel,1,true),"open tooltip lost a new surname")
 lines={};W:UpdateBadges();assert(#lines==0,"stable name rebuilt tooltip")
 tab:GetScript("OnLeave")(tab)
end
W:ShowConversationPicker(false,W.conversationNavigation.all)
check(W.conversationPicker.rows[1],"memberListFont",16,member)
profile.memberListFontSize=18;W:RefreshHubStyle()
check(W.conversationPicker.rows[1],"memberListFont",18,roleFont("memberListFont",18))
profile.memberListFontSize=16
W.conversationPicker:Hide()
cfg.hubMatchChat=false;cfg.tabFontSize=14;W:RefreshHubStyle()
check(row,"headerFont",14,roleFont("headerFont",14))
cfg.hubMatchChat=true;cfg.conversationLayout="list";W:RefreshHubStyle()
check(row,"memberListFont",16,member)
W:StartPreview()
check(W.previewTabs[1],"memberListFont",16,member)
check(W.peopleFilters.buttons[1],"windowTitleFont",17,title)
checkAnchors(true)
cfg.conversationLayout="tabs";W:RefreshHubStyle()
check(W.previewTabs[1],"windowTitleFont",17,title)
local sample=W.previewTabs[1]
local previewLabel=sample:GetFontString()
function previewLabel:GetUnboundedStringWidth()return #self:GetText()*15 end
local person=sample.previewBound
local original=person.name
for _,name in ipairs({"Elowen Summersong","Ren","Tala Whiteriver",original})do
 person.name=name;W:UpdatePreviewBadges()
 assert(sample.previewBound==person and sample.lastPreviewLabel==name)
 assert(previewLabel:GetUnboundedStringWidth()<=previewLabel:GetWidth() and
   (#name*15>previewLabel:GetWidth() and previewLabel:GetText():sub(-3)=="…" or previewLabel:GetText()==name),
   "reused preview strip lost its current name")
end
do
 local tab=W.previewTabs[2]
 lines={};tab:GetScript("OnEnter")(tab)
 local previous=tab.previewBound
 assert(lines[1]:find(previous.name,1,true))
 lines={}
 W:PreviewAction("Pin",previous)
 assert(tab.previewBound~=previous and tab:IsVisible() and GameTooltip:IsOwned(tab))
 assert(lines[1] and lines[1]:find(tab.previewBound.name,1,true),"held tooltip still names the old sample")
 lines={};W:UpdatePreviewBadges();assert(#lines==0,"unchanged sample repainted help")
 GameTooltip:Hide()
 W:PreviewAction("Pin",W.previewTabs[3].previewBound)
 assert(#lines==0 and not GameTooltip:IsShown(),"reopened a dismissed tip")
 GameTooltip:SetOwner(row,"ANCHOR_TOP");GameTooltip:Show()
 W:PreviewAction("Pin",W.previewTabs[4].previewBound)
 assert(#lines==0 and GameTooltip:IsOwned(row),"refresh took another owner's tooltip")
 GameTooltip:Hide()
end
""")

# Native title hints follow the owning window's position lock.
lua = create_whispers()
lua.globals().tabMixin = lua.execute(
    root.joinpath('Components/ChatTab.lua').read_text(encoding='utf-8') + '\nreturn ChatTabMixin',
    'Sunder', lua.globals().vars)
lua.execute("""
local wm=Core.Components.WindowManager
Core.db.profile.chatTabTooltips=true
local dock={windowControls={},UpdateTabOrder=function()end}
local lines,shows={},0
function GameTooltip:SetText(title)lines={title};shows=shows+1 end
function GameTooltip:AddLine(line)lines[#lines+1]=line end
ChatFrame1=CreateFrame("Frame","ChatFrame1",UIParent)
ChatFrame2=CreateFrame("Frame","ChatFrame2",UIParent)
local function check(frame,docked,title,drag)
 frame.isDocked=docked
 local tab=CreateFrame("Button",frame:GetName().."Tab",UIParent)
 for k,v in pairs(tabMixin)do tab[k]=v end
 tab.sunderHooks={hooks={},IsHooked=function()return true end}
 tab.Text=tab:CreateFontString();tab.Text:SetText(title)
 function tab:UpdateTitleDecoration()end
 function tab:StyleTabText()end
 function tab:GetLayoutWidth()return 100,80,100 end
 tab:Init({chatFrame=frame},dock)
 local cfg=wm:Settings(docked and "main" or frame:GetName())
 wm:Settings("main").movementLocked=not docked
 cfg.movementLocked=true
 tab:GetScript("OnEnter")(tab)
 assert(table.concat(lines,"|")==title.."|Click to select|Shift-click to copy|Right-click for chat options",
    title.." locked hint: "..table.concat(lines,"|"))
 if docked then
  cfg.movementLocked=false;tab:UpdateVisualState()
 else
  local header={tab=tab,StopWindowDrag=function()end}
  ui.state.windows[frame:GetName()]={chatFrame=frame,active=true,tab=tab,detachedLayout={dock=header,container=frame}}
  assert(wm:SetWindowLocked(frame:GetName(),false))
 end
 assert(lines[3]==drag,"missing available drag on "..title)
 local protected=true
 function frame:IsProtected()return protected end
 wm:RegisterChatOpacity(frame,frame:GetName())
 local events=wm.chatOpacityEvents
 local function fight(active)
  combat=active
  events:GetScript("OnEvent")(events,active and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
 end
 fight(true)
 assert(GameTooltip:IsOwned(tab) and GameTooltip:IsShown() and (lines[3]==drag)==docked,"protected detached drag hint stayed active")
 fight(false)
 assert(lines[3]==drag,"available native drag missing after combat")
 protected=false
 fight(true)
 assert(lines[3]==drag,"combat hid available drag")
 fight(false)
 tab.Text:SetText("Renamed");tab:UpdateTextLayout()
 assert(lines[1]=="Renamed","held hint kept previous title")
 local count=shows
 tab:UpdateVisualState();tab:UpdateTextLayout()
 assert(shows==count,"unchanged tab repainted tooltip")
 GameTooltip:Hide();cfg.movementLocked=true;tab:UpdateVisualState()
 assert(shows==count and not GameTooltip:IsShown())
 GameTooltip:SetOwner(UIParent);GameTooltip:Show()
 tab.Text:SetText("Other");tab:UpdateTextLayout()
 assert(shows==count and GameTooltip:IsOwned(UIParent))
 GameTooltip:Hide()
 Core.db.profile.chatTabTooltips=false
 tab:GetScript("OnEnter")(tab);tab:UpdateVisualState()
 assert(shows==count and not GameTooltip:IsShown(),"disabled hints reopened")
 Core.db.profile.chatTabTooltips=true
end
check(ChatFrame1,true,"General","Drag to move this window")
check(ChatFrame2,true,"Combat Log","Drag to reorder")
check(ChatFrame2,false,"Detached","Drag to move this window")
""")
