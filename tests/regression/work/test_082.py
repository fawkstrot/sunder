exec(open('work/test_080.py',encoding='utf-8').read())
lua.execute('''
cfg.favoritesSeparate=false;W:MigrateFavoritesWorkspace();W:OpenMessages();W:SetMinimized(false,true)
local f=conversation("TabCountPerson","Count Person");W:OnWindowOpened(f);drain();W:MoveToWorkspace(f,"messages")
for _,r in pairs(W.records) do r.unread=0 end
W:SetPeopleFilter("all")
local bar=W.peopleFilters;local unreadTab=bar.buttons[2]
assert(bar:GetWidth()==W.hub:GetWidth(),"tabs did not fill window")
do
 local height=bar:GetHeight()
 local hub=W.hub
 for _,minimized in ipairs({true,false}) do
  W:SetMinimized(minimized)
  assert(bar:IsShown()==minimized,"first frame did not match the currently drawn body")
  local step=hub:GetScript("OnUpdate")
  local refresh,passes=W.RefreshPeopleFilterCounts,0
  function W:RefreshPeopleFilterCounts()passes=passes+1;return refresh(self)end
  step(hub,minimized and .12 or .025)
  W.RefreshPeopleFilterCounts=refresh
  local scroll=W.tabScroll
  local rail=assert(scroll.scrollRail)
  assert(rail:IsShown()==minimized and (not minimized or rail:GetHeight()==scroll:GetHeight()-8)
     and passes==0,("moving list rail=%s, viewport=%d, rail=%d, recounts=%d"):format(tostring(rail:IsShown()),scroll:GetHeight(),rail:GetHeight(),passes))
  assert(bar:IsVisible(),"filter row vanished ahead of the body")
  assert(bar:GetHeight()==math.min(height,hub:GetHeight()-W:HeaderHeight()),"filter row escaped the moving body")
  assert(bar.buttons[1]:GetHeight()==height and bar.clipsChildren and not hub.clipsChildren)
  assert(hub.windowSurface.frame.clipsChildren,"passive sidebar escaped the body")
  step(hub,.25)
  assert(bar:IsShown()==not minimized and not hub.windowSurface.frame.clipsChildren)
 end
 assert(bar:GetHeight()==height and not bar.clipsChildren)
end
for _,b in ipairs(bar.buttons) do
 assert(math.abs(b:GetWidth()-bar:GetWidth()/3)<1)
 assert(b:GetFontString():GetText()~=" " and b.icon:GetWidth()==12)
end
assert(not unreadTab.dot and unreadTab.unreadTotal==0 and unreadTab.counter:GetText()=="0")
W:RefreshConversationNavigation(false)
assert(W.conversationNavigation.total>0 and W.conversationNavigation.all:GetText()=="0","conversation count presented as unread")
local counter=W.conversationNavigation.all
local counterWidth=counter:GetWidth()
local function checkIdle()
 assert(W.hubMark.points.LEFT.x==12 and W.hubTitle.points.LEFT.x==30,"idle Whispers lead differs from General")
 assert(not counter.icon and counter:GetFontString().textColor[4]<1 and not counter:GetFontString():IsShown(),"visible zero")
 assert(counter:IsShown() and not counter.disabled and counter.points.LEFT.x==W.hubMark.points.LEFT.x
   and counter:GetWidth()==W.hubMark:GetWidth() and counter:GetHeight()==22,"icon lost its click action")
 assert(W.conversationNavigation.points.LEFT.x==counter.points.LEFT.x)
end
checkIdle()
local picker=W.ShowConversationPicker
local clicked
function W:ShowConversationPicker(preview,owner)assert(not preview);clicked=owner end
counter:GetScript("OnClick")(counter);assert(clicked==counter,"bubble did not open the picker")
local savedIcons=Core.db.profile.chatTitleIcons
Core.db.profile.chatTitleIcons=false;W:LayoutHeaderStrip()
assert(not counter:IsShown() and W.hubTitle.points.LEFT.x==12)
W.hubTitleButton:GetScript("OnClick")(W.hubTitleButton,"LeftButton")
assert(clicked==W.hubTitleButton,"picker unreachable with the title icon hidden")
Core.db.profile.chatTitleIcons=savedIcons;W:LayoutHeaderStrip();checkIdle()
W.ShowConversationPicker=picker
W.records[f].unread=2;W:UpdateBadges();drain()
assert(W.conversationNavigation.all:GetText()=="2" and W.hubTabs[f].unread:GetText()=="2")
local color=counter:GetFontString().textColor
assert(color[1]==1 and color[2]>.7 and color[3]==0 and counter:GetFontString():IsShown())
assert(counter:GetFontString().points.LEFT.x==counterWidth+3 and counter:GetWidth()>counterWidth)
assert(W.hubTitle.points.LEFT.x==counter.points.LEFT.x+counter:GetWidth()+3)
local singleWidth=counter:GetWidth()
assert(W.hubTitle:GetText()==W:WorkspaceName(),"title duplicates the unread count")
local tab=W.hubTabs[f]
local function checkRowFill(row)
  assert(#row.backgroundRegions==1 and row.backgroundRegions[1]==row.selection,"extra blanket over conversation list")
end
checkRowFill(tab)
local badge=tab.unread
assert(badge.unreadGlow and badge.unreadGlow:IsShown() and badge.unreadGlow.atlas and not badge.unreadPlate,"unread row missing soft gold badge")
assert(unreadTab.counter.unreadGlow and unreadTab.counter.unreadGlow:IsShown(),"unread filter missing glow")
local filterName,filterGlow=unreadTab:GetFontString(),unreadTab.counter.unreadTitleGlow
assert(filterGlow and filterGlow:IsShown(),"Unread tab is missing its gold title light")
for _,event in ipairs({"OnEnter","OnMouseDown","OnMouseUp","OnLeave"})do
 unreadTab:GetScript(event)(unreadTab,"LeftButton")
 assert(filterName.textColor[1]==1 and filterName.textColor[2]==.82 and filterName.textColor[3]==0,"Unread title lost gold")
end
W:MarkRead(f);W:UpdateBadges();drain()
assert(not filterGlow:IsShown() and filterName:GetAlpha()==1 and filterName.textColor[3]~=0,"Unread tab stayed lit after read")
assert(not badge.unreadIdentity, "read badge kept a stale person")
assert(W.conversationNavigation.all:GetText()=="0" and not badge.unreadGlow:IsShown() and not unreadTab.counter.unreadGlow:IsShown(),"read counter stayed stale")
checkIdle()
W.records[f].unread=4;W:UpdateBadges();drain()
assert(unreadTab.unreadTotal==4 and unreadTab.counter:GetText()=="4")
unreadTab:GetScript("OnClick")();assert(W.peopleFilter=="unread" and W.hubTabs[f]:IsShown())
W.records[f].unread=0;W:UpdateBadges();drain()
assert(unreadTab.counter:GetText()=="0" and not W.hubTabs[f]:IsShown())
-- The first unread is invisible until a deferred filter refresh. Count only
-- true arrivals, and only on the row that still owns the live conversation.
local other=conversation("TabGlowPerson","Glow Person");W:OnWindowOpened(other);drain();W:MoveToWorkspace(other,"messages");drain()
W:SetPeopleFilter("unread")
assert(not W.hubTabs[f]:IsShown() and not W.hubTabs[other]:IsShown(),"filter must start empty")
local wm=Core.Components.WindowManager
local original=wm.PulseUnreadText
local pulses={}
function wm:PulseUnreadText(label)
 if label and label:IsVisible() and label.headerUnreadCount and label.headerUnreadCount>0 then pulses[label]=(pulses[label] or 0)+1 end
end
local row1,row2=W.hubTabs[f].unread,W.hubTabs[other].unread
for _,frame in ipairs({f,other})do
 W.records[frame].unread=1;W:UpdateBadges();W:PulseHeaderUnread(W.records[frame])
end
drain()
assert(pulses[row1]==1 and pulses[row2]==1 and pulses[unreadTab.counter]==1,"deferred arrival missed the filter or person")
pulses={};W:UpdateBadges();W:LayoutPeopleRows(false);drain()
assert(not next(pulses),"refresh started a new pulse")
W.records[f].unread=2;W:UpdateBadges();W:PulseHeaderUnread(W.records[f])
W:MarkRead(f);W:MarkRead(other);W:UpdateBadges();drain()
assert(not pulses[row1] and not pulses[unreadTab.counter],"read before layout still pulsed")
-- Acknowledge a single message before its deferred refresh, then receive
-- the same total. The queued snapshot must reflect the final read state.
W.records[f].unread=1;W:UpdateBadges();W:PulseHeaderUnread(W.records[f])
W:MarkRead(f);W:UpdateBadges();drain()
assert(unreadTab.counter:GetText()=="0" and not W.hubTabs[f]:IsShown(),"quick read did not retire the row: "..unreadTab.counter:GetText()..","..tostring(W.hubTabs[f]:IsShown()))
pulses={};W.records[f].unread=1;W:UpdateBadges();W:PulseHeaderUnread(W.records[f]);drain()
assert(unreadTab.counter:GetText()=="1" and W.hubTabs[f]:IsShown(),"repeated total after a quick read was dropped")
assert(pulses[row1]==1 and pulses[unreadTab.counter]==1,"new unread lost its arrival cue")
W:MarkRead(f);W:UpdateBadges();drain()
W:SetPeopleFilter("favorites");pulses={}
W.records[f].unread=1;W:UpdateBadges();W:PulseHeaderUnread(W.records[f]);drain()
assert(not pulses[row1] and pulses[unreadTab.counter],"a filtered-out row pulsed or total was missed")
wm.PulseUnreadText=original
W:MarkRead(f);W:UpdateBadges();drain();W:SetPeopleFilter("unread")
W.records[f].unread=123;W:UpdateBadges();drain()
assert(unreadTab.unreadTotal==123 and unreadTab.counter:GetText()=="99+")
assert(counter:GetWidth()>singleWidth and counter:GetText()=="99+")
assert(W.hubTitle.points.LEFT.x==counter.points.LEFT.x+counter:GetWidth()+3)
local wm=Core.Components.WindowManager
local pulse=wm.PulseUnreadIndicator
local pulseCount=0
function wm:PulseUnreadIndicator(button) assert(button==counter);pulseCount=pulseCount+1 end
W:PulseHeaderUnread()
assert(pulseCount==1)
-- Switching to preview on a live arrival must not lend the sample a pulse.
local running=true
unreadTab.counter.unreadPulse={IsPlaying=function()return running end,Stop=function()running=false end}
W:StartPreview();for _,p in ipairs(W.previewConversations) do p.unread=0 end
assert(not running, "preview inherited a live arrival")
unreadTab.counter.unreadPulse=nil
checkRowFill(W.previewTabs[1])
W.previewConversations[1].unread=7;W:LayoutConversationStrip(true)
assert(unreadTab.unreadTotal==7,"sample count drifted from visible data")
W:RefreshConversationNavigation(true);W:PulseHeaderUnread()
assert(not W.conversationNavigation:IsShown() and W.previewNavigation:IsShown())
assert(W.previewNavigation.all:GetText()=="7" and counter:GetText()=="99+" and pulseCount==1)
wm.PulseUnreadIndicator=pulse
do
 local cfg=Core.db.profile
 local old={cfg.windowMinWidth,cfg.tabFontSize,cfg.memberListFontSize,cfg.bodyPadding}
 cfg.windowMinWidth,cfg.tabFontSize,cfg.memberListFontSize=280,18,18
 for _,pad in ipairs({8,32}) do
  cfg.bodyPadding=pad
  W.hub:SetWidth(280);W:LayoutConversationStrip(true)
  for _,count in ipairs({0,1,87,172,0}) do
   W.previewConversations[1].unread=count
   W:UpdatePreviewBadges();W:LayoutPeopleRows(true)
   local filter=unreadTab.counter
   local lead=unreadTab.icon:IsShown() and 17 or 0
   local group=lead+unreadTab:GetFontString():GetWidth()+5+filter:GetWidth()
   assert(group<=unreadTab:GetWidth()-4,"Unread label or digits crossed another filter")
   assert(filter:GetText()==(count>99 and "99+" or tostring(count)))
   if lead>0 then assert(math.abs(unreadTab.icon.points.LEFT.x+group/2)<1,"filter count drifted on refresh") end
   local row=W.previewTabs[1]
   local width=row:GetWidth()
   assert(width>=38 and row:GetFontString():GetWidth()>=width-12,"a narrow unread count hid its sender")
   assert(row.points.TOPLEFT.x+width<=W:ConversationListWidth()-11,"narrow sender overlaps the scrollbar")
   assert(row:GetHeight()==W:ConversationRowStep() and row.pinControl:GetHeight()>=16)
   if count>0 then
     assert(row.unread.points.TOPLEFT and row.unread:GetWidth()<=width-4,"narrow badge lost its own line")
     assert(not row.personDetails:IsShown(),"metadata crossed the count")
   end
  end
 end
 cfg.windowMinWidth,cfg.tabFontSize,cfg.memberListFontSize,cfg.bodyPadding=unpack(old,1,4)
end
for _,width in ipairs({480,680,1000}) do
 W.hub:SetWidth(width);W:ApplyWorkspaceMetrics();W:LayoutConversationStrip(true)
 for _,b in ipairs(bar.buttons) do assert(b.icon:GetWidth()==12 and b:GetText()~=" ") end
 for cycle=1,4 do
  W:SetMinimized(not W.minimized)
  for tick=1,16 do local fn=W.hub:GetScript("OnUpdate");if fn then fn(W.hub,.016) end;assert(W.previewTabScroll:GetHeight()>=1) end
 end
end
W:ClearPreviewData()
assert(W.conversationNavigation:IsShown() and not W.previewNavigation:IsShown())
''')
print('Full-width tab checks passed: equal widths at 480/680/1000, always-visible labels and 12px icons, no unread dot, live/zero/99+ and sample counters, click filtering and animated bounds.')

lua.execute('''
W:SetMinimized(false,true)
for _,width in ipairs({481,680,1000})do
 W.hub:SetWidth(width);W:LayoutConversationStrip(false)
 local bar=W.peopleFilters;local endX=0
 for _,button in ipairs(bar.buttons)do
  assert(button:GetHeight()==bar:GetHeight(),"selection underline floats above filter baseline")
  assert(button.points.TOPLEFT.x==endX,"tab bounds overlap or leave a seam")
  endX=endX+button:GetWidth()
 end
 assert(endX==bar:GetWidth(),"tabs do not cover full row")
 for _,active in ipairs({"all","unread","favorites"})do
  W:SetPeopleFilter(active)
  for _,button in ipairs(bar.buttons)do
   assert((button.indicator.rgba[4]>0)==(button.key==active),"selection indicator disagrees with filter")
   button:GetScript("OnEnter")(button)
   button:GetScript("OnMouseDown")(button,"RightButton");assert(not button.pressed,"right-click depressed a filter")
   button:GetScript("OnMouseDown")(button,"LeftButton")
   assert(button.pressed and button.icon:GetAlpha()<1 and button:GetFontString():GetAlpha()==button.icon:GetAlpha())
   button:GetScript("OnHide")(button)
   assert(button:GetFontString():GetAlpha()==1)
   assert(not button.hovered and not button.pressed and button.icon:GetAlpha()==1,"hidden tab retained hover/press styling")
   assert(button.plate.rgba[4]==(button.key==active and .075 or 0),"inactive tab retained selected-looking fill")
  end
 end
end
''')
