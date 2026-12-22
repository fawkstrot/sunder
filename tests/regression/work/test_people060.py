exec(open('work/test_scenario051.py',encoding='utf-8').read())
lua.execute('local m=getmetatable(UIParent).__index; function m:SetRotation(value) self.rotation=value end')
lua.execute(Path(os.environ['SUNDER_ADDON_ROOT']+'/Sunder/Modules/WhisperPeople.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
cfg.name=nil;cfg.conversationLayout=nil;cfg.conversationListRatio=30;cfg.hubMatchChat=true
W:ClearPreviewData();W:OpenMessages();W.hub:SetWidth(600);W:RefreshHubStyle()
assert(W:IsConversationList() and not W:SingleRowHeader())
assert(W.minimumWorkspaceWidth<=W.headerActionWidth+Core.Components.WindowManager:RoomHeaderMinimumWidth(W,W.hubTitle.points.LEFT.x),"people list reserved hidden inline tabs")
assert(W:WorkspaceName()=='Whispers')
assert(W:ConversationListWidth()==130 and W:ConversationBodyLeft()==130,"vertical header gap changed the sidebar seam")
cfg.previewConversations=30;W:StartPreview();W:RefreshHubStyle()
assert(W.previewTabScroll.points.TOPLEFT.y==-W:HeaderHeight())
assert(W.previewBody.points.TOPLEFT.x==W:ConversationBodyLeft()+W:BodyPadding())
assert(W.previewBody.points.TOPLEFT.y==-W:HeaderHeight()-W:BodyPadding())
assert(W.previewTabs[2].points.TOPLEFT.y==-W:ConversationRowStep()-W:BodyPadding())
assert(W.previewTabs[2]:GetWidth()==W:TabWidth())
assert(W.previewTabChild:GetHeight()==30*W:ConversationRowStep()+W:BodyPadding())
assert(W.previewTabScroll:GetHeight()==W.hub:GetHeight()-W:HeaderHeight()-math.max(5,W:BodyPadding()))
assert(W.previewTabChild:GetHeight()-W.previewTabScroll:GetHeight()==
  30*W:ConversationRowStep()+W:BodyPadding()+math.max(5,W:BodyPadding())-W.hub:GetHeight()+W:HeaderHeight(),
  "preview added a second bottom gap")
do
 local profile=Core.db.profile
 local apply=fontAdapter.ApplyLabel
 function fontAdapter:ApplyLabel(label,size,role)
  label.testRole=role
  apply(self,label,size,role)
 end
 local saved=profile.messageFontSize
 profile.messageFontSize=16;W:RefreshHubStyle()
 local function expect(label,size,role)
  assert(select(2,label:GetFont())==size and label.testRole==role,role.." followed a hidden or stale font")
 end
 local function expectPreview(title,names)
  expect(W.hubTitle,title,"windowTitleFont")
  expect(W.previewNavigation.all:GetFontString(),title,"windowTitleFont")
  local row=W.previewTabs[1]
  expect(row:GetFontString(),names,"memberListFont")
  expect(row.unread,names,"memberListFont")
  local detail=select(2,row.personDetails:GetFont())
  assert(detail<names and row.personDetails.testRole=="memberListFont")
  assert(row:GetHeight()==names+detail+9 and row:GetWidth()==W:TabWidth())
 end
 expectPreview(16,16)
 profile.windowTitleFontSize=11;profile.memberListFontSize=23
 W:RefreshHubStyle();expectPreview(11,23)
 profile.windowTitleFontSize=100;profile.memberListFontSize=100
 W:RefreshHubStyle();expectPreview(18,32)
 profile.windowTitleFontSize=0;profile.memberListFontSize=0;profile.messageFontSize=6
 W:RefreshHubStyle();expectPreview(8,8)
 profile.messageFontSize=13
 W:RefreshHubStyle();expectPreview(13,13)
 fontAdapter.ApplyLabel=apply
 profile.messageFontSize=saved;W:RefreshHubStyle()
end
do
 local d=assert(W.peopleDivider)
 local x,y,held=cursorX,cursorY,mouseDown
 local scale=d.hint.GetEffectiveScale
 d.hint.GetEffectiveScale=function()return .75 end
 local function atCursor()
  local p=d.hint.points.CENTER
  assert(p.relative==UIParent and p.rpoint=="BOTTOMLEFT" and p.x==cursorX/.75 and p.y==cursorY/.75,
    "divider cue missed the pointer at fractional scale")
 end
 cursorX,cursorY,mouseDown=200,599,true
 d:GetScript("OnEnter")(d)
 assert(d.mark:IsShown() and not d:GetScript("OnUpdate"))
 atCursor()
 assert(d.left:GetWidth()==14 and d.right:GetWidth()==14 and d.line:GetWidth()==1)
 local follow=assert(d.hint:GetScript("OnUpdate"))
 local anchor=d.hint.points.CENTER
 follow(d.hint,.016)
 assert(d.hint.points.CENTER==anchor,"stationary cue rewrote its anchors")
 cursorX,cursorY=202,480
 follow(d.hint,.016);atCursor()
 d:GetScript("OnLeave")(d)
 GameTooltip:Hide();drain()
 assert(not d.mark:IsShown() and not GameTooltip:IsShown(),"tooltip appeared after leaving")
 assert(not d.hint:GetScript("OnUpdate"))
 cursorX=200
 d:GetScript("OnEnter")(d);drain()
 assert(GameTooltip:IsOwned(d) and GameTooltip:IsShown())
 d:GetScript("OnMouseDown")(d,"LeftButton")
 assert(not GameTooltip:IsShown() and d.mark:IsShown())
 assert(not d.hint:GetScript("OnUpdate"),"a drag had two frame handlers")
 cursorX,cursorY=245,450
 d:GetScript("OnUpdate")(d,.016)
 atCursor()
 assert(W.previewTabScroll:GetWidth()==175 and W.previewBody.points.TOPLEFT.x==175+W:BodyPadding())
 mouseDown=false
 d:GetScript("OnUpdate")(d,.016)
 assert(not d:GetScript("OnUpdate") and not d.mark:IsShown())
 assert(W:HubSettings().peoplePaneWidth==175 and cfg.peoplePaneWidth==nil,"preview changed the real window")
 -- A second press on the same seam can arrive without a new OnEnter.
 mouseDown=true
 cursorY=436
 d:GetScript("OnMouseDown")(d,"LeftButton")
 assert(d.mark:IsShown(),"a repeated drag lost the visible cue")
 atCursor()
 cursorX,cursorY=252,424
 d:GetScript("OnUpdate")(d,.016);atCursor()
 assert(d.mark:IsShown() and W.previewTabScroll:GetWidth()==182)
 mouseDown=false
 d:GetScript("OnMouseUp")(d,"LeftButton")
 assert(not d:GetScript("OnUpdate") and not d.mark:IsShown() and not d.hint:GetScript("OnUpdate"))
 d:GetScript("OnDoubleClick")(d,"LeftButton")
 assert(W.previewTabScroll:GetWidth()==130)
 d:GetScript("OnEnter")(d)
 d:Hide();drain()
 assert(not d.hint:GetScript("OnUpdate") and not d.mark:IsShown() and not GameTooltip:IsShown())
 d:Show()
 d.hint.GetEffectiveScale=scale
 cursorX,cursorY,mouseDown=x,y,held
end
W.previewTabScroll:SetHeight(180);W.previewTabScroll:SetVerticalScroll(0)
W.previewTabScroll:GetScript("OnMouseWheel")(W.previewTabScroll,-1);assert(W.previewTabScroll:GetVerticalScroll()>0)
W:SelectPreviewConversation(30)
assert(W.previewTabScroll:GetVerticalScroll()>=29*W:ConversationRowStep()+W:ConversationRowHeight()-W.previewTabScroll:GetHeight())
local selected=W.previewConversations[W.previewSelected]
W:SortConversationTabs('name');assert(W.previewConversations[W.previewSelected]==selected)
W:PreviewAction('Pin',selected);assert(W.previewConversations[1]==selected)
W.previewTabScroll:SetVerticalScroll(0)
local index=W:TabInsertionIndex(true,100,W.previewTabScroll:GetTop()-W:ConversationRowStep()*3)
assert(index==4)
W:ShowTabInsertion(true,4);assert(W.tabInsertion:GetHeight()==1 and W.tabInsertion:GetWidth()==W:TabWidth())
local scroll=W.previewTabScroll
W:ScrollListEdge(true,100,scroll:GetTop()-scroll:GetHeight()+1,.05)
assert(scroll:GetVerticalScroll()>0)
W:SetMinimized(true,true);assert(not scroll:IsShown() and W.previewNavigation:IsShown())
W:SetMinimized(false,true);assert(scroll:IsShown())
-- Round trip the old layout without losing people, selected identity or order.
cfg.conversationLayout='tabs';W:RefreshHubStyle();assert(not W:IsConversationList())
cfg.conversationLayout='list';W:RefreshHubStyle();assert(W.previewConversations[W.previewSelected]==selected)
-- Real conversation uses only the right pane, with native editors and a header-sized dock inset.
W:ClearPreviewData()
local f=conversation('ChatFrameListTest','ListTest-Realm');W:OnWindowOpened(f);W:MoveToWorkspace(f,'messages');W:LayoutHub()
local window=Core:GetModule('UIManager'):GetChatWindow(f)
assert(W.hubContent.points.TOPLEFT.x==W:ConversationBodyLeft())
assert(window.slidingMessageFrame.whisperDock==W.hubChrome)
assert(window.slidingMessageFrame:GetParent()==W.hubContent)
local favorites=W:GetWorkspace('group2');favorites:OpenMessages();favorites:RefreshHubStyle()
assert(not favorites.contactPane and not favorites.contactScroll)
assert(favorites:ConversationListWidth()==Core.Components.WindowManager.PEOPLE_SIDEBAR_WIDTH)
-- A drag changes both pane bounds immediately, but saves only on release.
local cursor,mouseDown=GetCursorPosition,IsMouseButtonDown
local function drag(host,delta)
  local handle=assert(host.peopleDivider,"missing Whispers people divider")
  assert(handle:IsShown() and not handle:GetScript("OnUpdate"))
  local hub,settings=host.hub,host:HubSettings()
  local width,height,left,top=hub:GetWidth(),hub:GetHeight(),hub:GetLeft(),hub:GetTop()
  local x,held=(left+130)*.75,true
  local scale,handleScale=hub.GetEffectiveScale,handle.GetEffectiveScale
  hub.GetEffectiveScale=function()return .75 end
  handle.GetEffectiveScale=hub.GetEffectiveScale
  GetCursorPosition=function()return x,(top-100)*.75 end
  IsMouseButtonDown=function(button)return held and button=="LeftButton" end
  handle:GetScript("OnMouseDown")(handle,"LeftButton")
  x=x+delta*.75
  handle:GetScript("OnUpdate")(handle,.016)
  assert(host.tabScroll:GetWidth()==130+delta and host.hubContent.points.TOPLEFT.x==130+delta,"live split lost cursor scale")
  assert(settings.peoplePaneWidth==nil,"drag persisted before release")
  held=false
  handle:GetScript("OnMouseUp")(handle,"LeftButton")
  assert(not handle:GetScript("OnUpdate") and settings.peoplePaneWidth==130+delta)
  assert(hub:GetWidth()==width and hub:GetHeight()==height and hub:GetLeft()==left and hub:GetTop()==top)
  hub.GetEffectiveScale,handle.GetEffectiveScale=scale,handleScale
  GetCursorPosition,IsMouseButtonDown=cursor,mouseDown
end
local function reset(host)
  local handle=host.peopleDivider
  handle:GetScript("OnDoubleClick")(handle,"LeftButton")
  assert(host:HubSettings().peoplePaneWidth==nil and host.tabScroll:GetWidth()==130)
end
assert(favorites~=W,"expected a distinct custom group")
drag(W,60)
assert(favorites:ConversationListWidth()==130)
drag(favorites,32)
assert(W:ConversationListWidth()==190 and cfg.peoplePaneWidth==190)
reset(favorites)

do
 local wm=Core.Components.WindowManager
 local pane={hub=CreateFrame("Frame",nil,UIParent),roomController={},inMain=true,tabMinimized=true}
 local saved={peoplePaneWidth=190,hubWidth=640,hubHeight=410}
 function pane:HubSettings()return saved end
 function pane:InterfaceAccent()return 1,.8,0 end
 function pane:LayoutHub()self.width=wm:PeopleSidebarWidth(self.hub:GetWidth(),self)end
 pane.hub:SetSize(540,320)
 pane:LayoutHub()
 wm:LayoutPeopleDivider(pane,pane.width,28)
 local d=pane.peopleDivider
 local x,held=cursorX,mouseDown
 cursorX,mouseDown=100,true
 assert(pane.width==190,"first dock should inherit the floating width")
 d:GetScript("OnMouseDown")(d,"LeftButton")
 cursorX=80
 d:GetScript("OnUpdate")(d,.016)
 assert(pane.width==170 and saved.dockedPeoplePaneWidth==nil and saved.peoplePaneWidth==190)
 d:GetScript("OnMouseUp")(d,"LeftButton")
 assert(saved.dockedPeoplePaneWidth==170 and saved.peoplePaneWidth==190,"docked drag changed the floating width")
 assert(wm:PeopleSidebarWidth(355,pane)==135 and wm:PeopleSidebarWidth(540,pane)==170,"clamp lost the chosen width")
 d:GetScript("OnMouseDown")(d,"LeftButton")
 cursorX=70
 d:GetScript("OnUpdate")(d,.016)
 pane.inMain,pane.tabMinimized=nil,nil
 assert(wm:PeopleSidebarWidth(540,pane)==190,"docked drag leaked into the floating layout")
 d:GetScript("OnMouseUp")(d,"LeftButton")
 assert(not d.drag and saved.dockedPeoplePaneWidth==170 and saved.peoplePaneWidth==190)
 pane.inMain,pane.tabMinimized=true,true
 d:GetScript("OnDoubleClick")(d,"LeftButton")
 assert(not saved.dockedPeoplePaneWidth and saved.peoplePaneWidth==190 and pane.width==190)
 cursorX,mouseDown=x,held
 local descriptor={kind="room",host=pane,frame=pane.hub,settings=saved,state=saved}
 function pane:StopHubMove()error("docked match touched the visible frame")end
 wm:WriteWindowSize(descriptor,670,440,true)
 assert(pane.hub:GetWidth()==540 and pane.hub:GetHeight()==320,"room size match resized General")
 pane.inMain,pane.tabMinimized,pane.dockTransition=nil,nil,true
 local w,h=wm:ReadWindowSize(descriptor)
 assert(w==670 and h==440,"transition sampled General instead of floating size")
 pane.dockTransition,pane.inMain,pane.maximized=nil,true,true
 saved.maximized=true
 saved.roomRestore={hubWidth=670,hubHeight=440}
 wm:WriteWindowSize(descriptor,700,460,true)
 assert(pane.maximized and saved.roomRestore.hubWidth==700 and saved.hubWidth==670)
 wm:WriteWindowSize(descriptor,680,430)
 assert(not pane.maximized and not saved.maximized and not saved.roomRestore,"explicit size left stale maximize state")
 assert(saved.hubWidth==680 and pane.hub:GetWidth()==540)
end

local wide=W.hub:GetWidth()
W.hub:SetWidth(380);W:LayoutHub()
assert(W:ConversationListWidth()==160 and W.hubContent.points.TOPLEFT.x==160 and cfg.peoplePaneWidth==190)
W.hub:SetWidth(380.25);W:LayoutHub()
do
 local d=W.peopleDivider
 local x,held=cursorX,mouseDown
 cursorX,mouseDown=110,true
 assert(W:ConversationListWidth()==160.25)
 for _,delta in ipairs({0,1,-1}) do
  d:GetScript("OnMouseDown")(d,"LeftButton")
  cursorX=cursorX+delta
  d:GetScript("OnUpdate")(d,.016)
  d:GetScript("OnMouseUp")(d,"LeftButton")
  assert(cfg.peoplePaneWidth==190,"click at fractional width overwrote the saved name width")
  assert(W:ConversationListWidth()==160.25 and not d:GetScript("OnUpdate"))
 end
 d:GetScript("OnMouseDown")(d,"LeftButton")
 cursorX=80
 d:GetScript("OnUpdate")(d,.016)
 assert(W:ConversationListWidth()==130)
 cursorX=110
 d:GetScript("OnMouseUp")(d,"LeftButton")
 assert(cfg.peoplePaneWidth==190 and W:ConversationListWidth()==160.25)
 cursorX,mouseDown=x,held
end
W.hub:SetWidth(wide);W:LayoutHub()
assert(W.hubContent.points.TOPLEFT.x==190)
cfg.conversationLayout="tabs";W:RefreshHubStyle()
assert(not W.peopleDivider:IsShown() and not W.peopleDivider:GetScript("OnUpdate"))
cfg.conversationLayout="list";W:RefreshHubStyle()
assert(W.peopleDivider:IsShown() and W.tabScroll:GetWidth()==190)
do
 local d=W.peopleDivider
 local x,held=cursorX,mouseDown
 cursorX,mouseDown=100,true
 d:GetScript("OnMouseDown")(d,"LeftButton")
 cursorX=101
 d:GetScript("OnMouseUp")(d,"LeftButton")
 assert(cfg.peoplePaneWidth==190,"a click with one unit of jitter saved a new width")
 d:GetScript("OnMouseDown")(d,"LeftButton")
 cursorX=130
 d:GetScript("OnUpdate")(d,.016)
 assert(W.tabScroll:GetWidth()>190)
 W:SetMinimized(true,true)
 assert(not d:IsShown() and not d:GetScript("OnUpdate") and cfg.peoplePaneWidth==190)
 W:SetMinimized(false,true)
 assert(d:IsShown() and W.tabScroll:GetWidth()==190 and d.points.TOPLEFT.x==190)
 cursorX,mouseDown=x,held
end
reset(W)
''')
print('People layout passed: independent resizable name panes, preview isolation, reset and narrow bounds, native/sample right-pane bounds, 30 vertical rows, wheel scrolling and selection reveal, sorting/pinning, horizontal insertion marker, edge scrolling, minimized navigation and reversible tab layout.')

# Exercise the complete timed scenario with the new layout loaded.
run_timed_scenario()
