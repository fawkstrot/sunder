exec(open('work/test_080.py',encoding='utf-8').read())
lua.execute('''
cfg.favoritesSeparate=false;W:MigrateFavoritesWorkspace();W:OpenMessages();W:SetMinimized(false,true)
local f=conversation("TabCountPerson","Count Person");W:OnWindowOpened(f);drain();W:MoveToWorkspace(f,"messages")
for _,r in pairs(W.records) do r.unread=0 end
W:SetPeopleFilter("all")
local bar=W.peopleFilters;local unreadTab=bar.buttons[2]
assert(bar:GetWidth()==W.hub:GetWidth(),"tabs did not fill window")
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
assert(W.hubTabs[f].unread.unreadPlate:IsShown(),"unread row missing visible badge")
W:MarkRead(f);W:UpdateBadges();drain()
assert(W.conversationNavigation.all:GetText()=="0" and not W.hubTabs[f].unread.unreadPlate:IsShown(),"read counter stayed stale")
checkIdle()
W.records[f].unread=4;W:UpdateBadges();drain()
assert(unreadTab.unreadTotal==4 and unreadTab.counter:GetText()=="4")
unreadTab:GetScript("OnClick")();assert(W.peopleFilter=="unread" and W.hubTabs[f]:IsShown())
W.records[f].unread=0;W:UpdateBadges();drain()
assert(unreadTab.counter:GetText()=="0" and not W.hubTabs[f]:IsShown())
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
W:StartPreview();for _,p in ipairs(W.previewConversations) do p.unread=0 end
W.previewConversations[1].unread=7;W:LayoutConversationStrip(true)
assert(unreadTab.unreadTotal==7,"sample count drifted from visible data")
W:RefreshConversationNavigation(true);W:PulseHeaderUnread()
assert(not W.conversationNavigation:IsShown() and W.previewNavigation:IsShown())
assert(W.previewNavigation.all:GetText()=="7" and counter:GetText()=="99+" and pulseCount==1)
wm.PulseUnreadIndicator=pulse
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
   button:GetScript("OnEnter")();button:GetScript("OnMouseDown")()
   button:GetScript("OnHide")()
   assert(not button.hovered and not button.pressed and button.icon:GetAlpha()==1,"hidden tab retained hover/press styling")
   assert(button.plate.rgba[4]==(button.key==active and .075 or 0),"inactive tab retained selected-looking fill")
  end
 end
end
''')
