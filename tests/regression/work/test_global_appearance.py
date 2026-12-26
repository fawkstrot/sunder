from work.settings_fixture import settings_runtime
from work.main_tab_order_cases import MAIN_TAB_ORDER

lua = settings_runtime()
lua.execute('''
local chatCategory=options.args.chat
local appearance=chatCategory.args.appearance
assert(appearance.name=="Appearance" and not appearance.childGroups and appearance.args.preview.arg=="chatPreview")
assert(appearance.args.typography.args.messageFontSize)
assert(not chatCategory.args.messages.args.section1.args.messageFontSize)
assert(not chatCategory.args.whispers.args.appearance)
assert(appearance.args.windows.args.surfaces.args.opacity and appearance.args.windows.args.surfaces.args.blend)
assert(not chatCategory.args.whispers.args.visibility.args.appearance)
assert(not appearance.args.headers and not appearance.args.typography.args.labels and not appearance.args.typography.args.inset)
assert(not appearance.args.surfaces.args.header and not appearance.args.windows.args.surfaces.args.headerOpacity)
assert(not appearance.args.design and not appearance.args.surfaces.args.windows)
assert(chatCategory.args.whispers.args.routing.args.layout and appearance.args.surfaces.args.bodyPadding)
local tabBehavior=chatCategory.args.windows.args.tabs.args
assert(tabBehavior.chatTabTooltips and tabBehavior.tabUnreadCount and not tabBehavior.keepWhisperTabs and not tabBehavior.tabFontSize)
assert(chatCategory.args.whispers.args.display.args.keepHistory.type=="toggle")
assert(core.db.profile.messageFontSize==before.messageFontSize and core.db.profile.whispers.headerFont==before.whispers.headerFont)
local counts={}
local function walk(t)
 for k,v in pairs(t.args or {}) do counts[k]=(counts[k] or 0)+1;if v.type=="group" then walk(v) end end
end
walk(options)
do
 local t=appearance.args.typography.args
 local dispatch,path=core.Dispatch,modules.Ellesmere.GetFontPath
 local changes=0
 function core:Dispatch(_,key) assert(key=="font");changes=changes+1 end
 function modules.Ellesmere:GetFontPath() return "Global.ttf" end
 local last=t.source.order
 for _,role in ipairs({{"windowTitleFont",18},{"memberListFont",32}}) do
  local key,max=unpack(role)
  local face,size=t[key],t[key.."Size"]
  assert(face and size and counts[key]==1 and counts[key.."Size"]==1,"missing or duplicate typography pair: "..key)
  assert(face.type=="select" and size.type=="select" and not face.hidden and not size.hidden)
  assert(last<face.order and face.order<size.order and size.order<t.details.order)
  last=size.order
  assert(face.get()=="" and size.get()==0 and face.values()[""]=="Match chat" and size.values[0]=="Match chat")
  assert(face.sorting()[1]=="" and face.values()["Game default"]=="Game default")
  core.db.profile[key]="Missing font"
  assert(face.values()[face.get()] and face.values()[face.get()]:find("Missing font",1,true),"missing saved face left the picker blank")
  assert(core.db.profile[key]=="Missing font")
  core.db.profile[key]=""
  assert(size.sorting[1]==0 and #size.sorting==max-6)
  for n=8,max do assert(size.sorting[n-6]==n and size.values[n]==tostring(n)) end
  face.set(nil,"Game default");size.set(nil,max)
  assert(core.db.profile[key]=="Game default" and core.db.profile[key.."Size"]==max)
  assert(not t.source.name():find("all chat text"))
  face.set(nil,"");assert(face.get()=="" and size.get()==max);size.set(nil,0)
 end
 assert(changes==8)
 core.Dispatch,modules.Ellesmere.GetFontPath=dispatch,path
end
assert(counts.messageFontSize==1 and counts.editBoxFontSize==1 and counts.hubBackgroundColor==nil)
for _, key in ipairs({"tabMessageSpacing", "tabFont", "tabFontFlags", "tabTextColor", "tabHighlightTextColor", "textLeftPadding",
 "headerBackgroundColor", "tabMessageSeparatorColor", "compact", "headerFont", "headerFontFlags", "headerFontSize", "toolbarIconSize",
 "headerPadding", "toolbarSpacing", "minimal", "refined"}) do assert(not counts[key], "Retired header option: "..key) end
local pages={}
for key,page in pairs(chatCategory.args) do
 local path=core:GetSettingsPath("chat",key)
 assert(path[1]=="chat" and path[2]==key and not pages[page.order])
 pages[page.order]=page.name
end
assert(table.concat(pages,",")=="Windows,Appearance,Messages,Visibility,Whispers,Guild,Party & Raid,Trade")
assert(not options.args.chat_windows and not options.args.chat_whispers and not options.args.chat_appearance)
assert(not chatCategory.args.resetFeature and not appearance.args.resetFeature)
core.db.profile.whispers.headerFontSize=19;core.db.profile.whispers.mode="hub"
function modules.Whispers:ApplySettings() end
core.features.whispers.resetOptions()
assert(core.db.profile.whispers.headerFontSize==19 and core.db.profile.whispers.mode==core.defaults.profile.whispers.mode)

core.db.profile.frameWidth=677;core.db.profile.messageFontSize=17;core.db.profile.chatFadeOutDuration=123
function modules.Whispers:RefreshHubStyle() end
function core:Dispatch() end
local wm=core.Components.WindowManager
local frameStyle=appearance.args.surfaces.args.windowFrameStyle
assert(frameStyle.get()=="inherit" and wm:FrameStyle()=="current")
assert(frameStyle.values.inherit=="Automatic" and frameStyle.desc:find("Ellesmere",1,true))
local active=appearance.args.surfaces.args.active
assert(active.name()=="Active frame: Sunder neutral")
modules.Ellesmere.renderedWindowLook="forever"
assert(active.name()=="Active frame: Aged bronze, following Ellesmere Forever")
assert(wm:FrameStyle()=="bronze")
frameStyle.set(nil,"current")
assert(wm:FrameStyle()=="current")
modules.Ellesmere.renderedWindowLook=nil
frameStyle.set(nil,"bronze")
assert(wm:FrameStyle()=="bronze")
frameStyle.set(nil,"inherit")
assert(wm:FrameStyle()=="current")
assert(core.db.profile.messageFontSize==17 and core.db.profile.frameWidth==677 and core.db.profile.chatFadeOutDuration==123)
''')

lua.execute("""
local config=modules.Config;config.options=options
local oldWidth,oldHeight=core.db.profile.windowMinWidth,core.db.profile.windowMinHeight
core.db.profile.windowMinWidth,core.db.profile.windowMinHeight=520,300
config:RefreshWindowSizeOptions()
local found={}
local function inspect(group)
 for key,option in pairs(group.args or {})do
  if option.type=="range"then
   for _,bound in ipairs({"min","max","softMin","softMax","step"})do assert(option[bound]==nil or type(option[bound])=="number","AceConfig requires numeric range bounds: "..key.."."..bound)end
   if key=="frameWidth" or key=="frameHeight"then found[key]=option end
  elseif option.type=="group"then inspect(option)end
 end
end
inspect(options)
assert(not found.frameWidth and not found.frameHeight,"old ranges duplicated the live fields")
local inspector=options.args.chat.args.windows.args.inspector.args
assert(inspector.width.type=="input" and inspector.height.type=="input")
assert(inspector.summary.name():find("520 × 300",1,true),"live minimum is missing")
local pw,ph=core.db.profile.frameWidth,core.db.profile.frameHeight
inspector.width.set(nil,"110"); inspector.height.set(nil,"150")
assert(inspector.width.get()=="520" and inspector.height.get()=="300","typed values escaped the window minimum")
inspector.lock.set(nil,true)
assert(inspector.width.disabled() and inspector.height.disabled())
inspector.width.set(nil,"820"); inspector.height.set(nil,"900")
assert(inspector.width.get()=="520" and inspector.height.get()=="300","typed values bypassed the lock")
inspector.lock.set(nil,false)
local manager=core.Components.WindowManager
local db=core.db
local key=db:GetCurrentProfile()
db.char.windowSizeLinks={[key]={messages={width="main"}},Retired={main={height="messages"}}}
manager.sessionSizeLinks={ChatFrame8={}}
manager:ChangeSizeProfile("OnProfileDeleted","Retired")
assert(not db.char.windowSizeLinks.Retired and db.char.windowSizeLinks[key].messages)
manager:ChangeSizeProfile("OnProfileChanged",key)
assert(db.char.windowSizeLinks[key].messages and not manager.sessionSizeLinks)
manager:ChangeSizeProfile("OnProfileReset")
assert(not db.char.windowSizeLinks[key],"a profile reset retained matching rules")
core.db.profile.frameWidth,core.db.profile.frameHeight=pw,ph
local frame=options.args.chat.args.windows.args.section3.args
assert(frame.minimumWidth and frame.minimumHeight)
core.db.profile.windowMinWidth,core.db.profile.windowMinHeight=oldWidth,oldHeight
config:RefreshWindowSizeOptions()
""")
print("Shared dimension settings passed: one exposed width/height pair and live numeric AceConfig bounds.")

print('Global appearance schema passed: retired title controls, shared Chat/Whispers appearance, preserved profile values and scope-safe resets.')
# Exercise ChatTab layout and native click hooks on the existing frame mock.
exec(open('work/test_whispers.py',encoding='utf-8').read())
lua.execute('''
Core.Libs.AceHook={}
function FCFDock_GetSelectedWindow(dock)return dock.selected end
function FCFDock_HideInsertHighlight(dock)dock.insertHighlight:Hide() end
function FCF_StopAlertFlash()end
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return alt end
function IsControlKeyDown()return control end
local accent={r=.2,g=.5,b=.8,a=1}
function Core:GetThemeColor() return accent end
Constants.COLORS={apache={r=.8,g=.6,b=.3}}
''')
components=Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder/Components'
lua.execute((components.parent/'constants.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
for component in ('ChatDock.lua','MainTabOrder.lua','ChatDockTabs.lua'):
    lua.execute((components/component).read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
source=(components/'ChatTab.lua').read_text(encoding='utf-8')
mixin=lua.execute(source+'\nreturn ChatTabMixin','Sunder',lua.globals().vars)
lua.globals().tabMixin=mixin
lua.execute('''
local methods=getmetatable(UIParent).__index
function methods:SetAlpha(v) assert(type(v)=="number");self.alpha=v end
function methods:SetVertexColor(r,g,b,a) self.vertex={r,g,b,a} end
function methods:SetTexture(v) self.texture=v end
function methods:SetColorTexture(r,g,b,a) self.color={r,g,b,a} end
function methods:SetGradient(direction,left,right) self.gradient={direction,left,right} end
function CreateColor(r,g,b,a) return {r=r,g=g,b=b,a=a} end
function methods:GetTextWidth() return 50 end
function methods:GetStringWidth() return #(self:GetText() or "")*7 end
local function makeTab(frame)
 local tab=CreateFrame("Button",nil,UIParent)
 for k,v in pairs(tabMixin) do tab[k]=v end
 tab.chatFrame=frame;tab.Text=tab:CreateFontString();tab.sunderHooks={hooks={}}
 return tab
end
Core.db.profile.textLeftPadding=4;Core.db.profile.chatTitleIconGap=6
Core.db.profile.chatTitleIconSize=nil;Core.db.profile.chatTitleIconOpacity=.5
Core.db.profile.chatTitleIcons=true;Core.db.profile.chatSelectionIndicator=true
ChatFrame1=CreateFrame("Frame","ChatFrame1",UIParent);ChatFrame1.isDocked=true
GENERAL_CHAT_DOCK.selected=ChatFrame1
local tab=makeTab(ChatFrame1);tab:UpdateTextLayout()
assert(tab.Text:GetWidth()==50,"native title kept its original text box")
function tab.Text:GetUnboundedStringWidth()return 68.2 end
tab:UpdateTextLayout()
assert(tab.Text:GetWidth()==69,"native title did not remeasure the actual font")
local header=tab:GetParent()
header.windowActionWidth,header.windowTitleInset=header:GetWidth()-110,8
ChatFrame1.isDocked=false;tab:UpdateTextLayout()
assert(tab:GetWidth()<=102 and tab.Text:GetWidth()+tab.Text.points.LEFT.x+4<=102,
 "detached title crossed the header actions")
do
 local measure=tab.Text.GetUnboundedStringWidth
 local title="Silverwing Battleground Dispatches"
 tab.Text:SetText(title)
 function tab.Text:GetUnboundedStringWidth()return 235 end
 tab:UpdateTextLayout()
 local fitted=assert(tab.sunderShortTitle,"detached native title still draws across controls")
 assert(fitted:IsShown() and not tab.Text:IsShown() and tab.Text:GetText()==title)
 assert(fitted:GetText():find("…",1,true) and fitted:GetStringWidth()<=fitted:GetWidth())
 assert(tab:GetWidth()<=102 and not tab.sunderFullDockWidth)
 -- A detached Whisper can accrue unread messages while scrolled back.
 local oldCreate,oldMotion=methods.CreateAnimationGroup,Core.GetChatMotion
 local groups,mode={},"normal"
 function Core:GetChatMotion()return mode end
 function methods:CreateAnimationGroup()
  local group={owner=self}
  groups[#groups+1]=group
  function group:SetLooping(value)self.loop=value end
  function group:IsPlaying()return self.playing end
  function group:Play()self.playing=true end
  function group:Stop()self.playing=false end
  function group:CreateAnimation()
   local function ignore()end
   return {SetFromAlpha=ignore,SetToAlpha=ignore,SetDuration=ignore,SetOrder=ignore,SetSmoothing=ignore}
  end
  return group
 end
 local whisper=makeTab(ChatFrame1)
 ChatFrame1.isTemporary=true
 whisper.sunderWhisperManaged,whisper.sunderWhisperBadge=true,true
 whisper.Text:SetText("Tala Whiteriver-Forever")
 function whisper.Text:GetUnboundedStringWidth()return 170 end
 whisper:UpdateTextLayout()
 whisper:SetUnreadCount(3)
 local short,badge=whisper.sunderShortTitle,whisper.unreadText
 local function cue(visible)
  local active={}
  if visible then
   assert(visible:IsVisible() and badge:IsVisible() and badge.unreadTitle==visible,
    "detached Whisper unread cue targets a hidden title")
   assert(badge.unreadTitleGlow.points.LEFT.relative==visible and badge.unreadTitleGlow:IsVisible())
   for _,label in ipairs({visible,badge})do
    local r,g,b=label:GetTextColor()
    assert(r==1 and g==.82 and b==0,"visible unread label lost its gold color")
   end
   if mode=="normal" then active={[visible]=true,[badge.unreadGlow]=true,[badge.unreadTitleGlow]=true} end
  end
  for _,group in ipairs(groups)do
   if group:IsPlaying()then
    assert(active[group.owner] and group.loop=="REPEAT","stale or duplicate unread track")
    active[group.owner]=nil
   end
  end
  assert(not next(active),"missing visible unread track")
 end
 cue(short)
 header.windowActionWidth=header:GetWidth()-450
 whisper:UpdateTextLayout();cue(whisper.Text)
 local allocated=#groups
 header.windowActionWidth=header:GetWidth()-110
 whisper:UpdateTextLayout();cue(short)
 whisper:Hide();cue(nil)
 whisper:Show();cue(short)
 for _,value in ipairs({"reduced","off","normal"})do
  mode=value;whisper:StyleTabText();cue(short)
 end
 assert(#groups==allocated,"refitting a detached title leaked animation groups")
 whisper:SetUnreadCount(0);cue(nil)
 assert(not badge:IsShown() and not badge.unreadTitleGlow:IsShown() and select(2,short:GetTextColor())~=.82)
 ChatFrame1.isTemporary=nil
 methods.CreateAnimationGroup,Core.GetChatMotion=oldCreate,oldMotion
 header.windowActionWidth=header:GetWidth()-450
 tab:UpdateTextLayout()
 assert(not fitted:IsShown() and tab.Text:IsShown() and tab.Text:GetWidth()==235 and tab.Text:GetText()==title)
 tab.Text.GetUnboundedStringWidth=measure
 tab.Text:SetText("General")
end
header.windowActionWidth,header.windowTitleInset=nil,nil
ChatFrame1.isDocked=true;tab:UpdateTextLayout()
assert(tab.Text:GetWidth()==69)
assert(tab.titleIcon:IsShown() and tab.titleIcon:GetWidth()==12 and tab.titleIcon:GetHeight()==12 and tab:GetIconWidth()==18)
assert(tab.titleIcon.texture:find("chat-title.tga",1,true),"plain tab uses the old inbox action")
Core.db.profile.chatTitleIconSize=14;tab:UpdateTextLayout()
assert(tab.titleIcon:GetWidth()==14 and tab:GetIconWidth()==20,"saved title size was lost")
Core.db.profile.chatTitleIconSize=nil;tab:UpdateTextLayout()
assert(tab.selectionLine:IsShown() and tab.titleIcon.alpha==.5 and tab.titleIcon.vertex[1]==.74)
local line,light=tab.selectionLine,tab.selectionLight
local start,finish=line.points.BOTTOMLEFT,line.points.BOTTOMRIGHT
assert(start.relative==tab and start.rpoint=="LEFT" and start.x==4 and start.y==-14,
 "native selection missed the header divider")
assert(finish.relative==tab and finish.rpoint=="RIGHT" and finish.x==-4 and finish.y==start.y)
assert(line:GetHeight()==1 and line.color[1]==.2 and line.color[4]==.87)
assert(light:IsShown() and light:GetHeight()==6 and light.points.BOTTOMLEFT.relative==line
 and light.points.BOTTOMLEFT.rpoint=="TOPLEFT" and light.points.BOTTOMRIGHT.rpoint=="TOPRIGHT")
local gradient=light.gradient
assert(gradient[1]=="VERTICAL" and gradient[2].b==.8 and gradient[2].a==.135 and gradient[3].a==0)
Core.db.profile.chatSelectionIndicator=false;tab:UpdateVisualState()
assert(not line:IsShown() and not light:IsShown(),"hidden line kept its highlight")
Core.db.profile.chatSelectionIndicator=true;tab:UpdateVisualState()
assert(line:IsShown() and light:IsShown() and light==tab.selectionLight and gradient==light.gradient)
local oldHeight,oldScreen=GetScreenHeight,GetPhysicalScreenSize
local create,listener=CreateFrame
function CreateFrame(...) listener=create(...);return listener end
GetScreenHeight=function() return 1250 end
GetPhysicalScreenSize=function() return 1600,1000 end
tab:UpdateVisualState()
CreateFrame=create
assert(line:GetHeight()==1.25,"80% UI scale dropped the selection between pixels")
assert(listener.events.UI_SCALE_CHANGED and listener.events.DISPLAY_SIZE_CHANGED)
GetScreenHeight=function() return 800 end
listener:GetScript("OnEvent")(listener,"UI_SCALE_CHANGED")
assert(line:GetHeight()==1 and line.points.BOTTOMLEFT.y==-14,"scale moved the baseline")
GetScreenHeight,GetPhysicalScreenSize=oldHeight,oldScreen
Core:GetThemeColor().r=.6;tab:UpdateVisualState()
assert(light==tab.selectionLight and line.color[1]==.6 and light.gradient[2].r==.6,
 "accent changed without updating the highlight")
GENERAL_CHAT_DOCK.selected=nil;tab:UpdateVisualState()
assert(not tab.selectionLine:IsShown() and tab.titleIcon.alpha==.5)
Core.db.profile.chatHoverWash=true;tab.sunderHovered=true;tab:UpdateVisualState()
assert(tab.hoverWash:IsShown() and tab.titleIcon.alpha==.9)
assert(not light:IsShown() and not line:IsShown(),"hover selected an inactive tab")
Core.db.profile.chatTabIconOverrides={ChatFrame1="favorite"};tab:UpdateTextLayout()
assert(tab.titleIcon.texture:find("favorite.tga",1,true))
Core.db.profile.chatTabIconOverrides.ChatFrame1="none";tab:UpdateTextLayout();assert(tab:GetIconWidth()==0)
-- Native conversation identity wins, including with custom icons disabled.
Core.db.profile.chatTitleIcons=false;tab.conversationIcon=tab:CreateTexture();tab.conversationIcon:SetSize(16,16)
tab:UpdateTextLayout();assert(not tab.titleIcon:IsShown() and tab:GetIconWidth()==22)
tab.conversationIcon:Hide();tab:UpdateTextLayout();assert(tab:GetIconWidth()==0)
do
 local measure=tab.Text.GetUnboundedStringWidth
 function tab.Text:GetUnboundedStringWidth()return 6.8 end
 tab:UpdateTextLayout()
 assert(tab:GetWidth()>=24,"single-letter tab too narrow to click")
 tab.Text.GetUnboundedStringWidth=measure
end
Core.db.profile.chatTitleIcons=true;Core.db.profile.chatTabIconOverrides.ChatFrame1=nil
ChatFrame1.messageTypeList={"SAY","GUILD"};tab:UpdateTextLayout()
assert(tab.titleIcon.texture:find("chat-title.tga",1,true))
Core.db.profile.tabUnreadCount=true
tab:SetUnreadCount(12)
assert(tab.unreadText:IsShown() and tab.unreadText:GetText()=="12" and tab.unreadText.points.LEFT.x==19)
assert(tab.titleIcon.points.LEFT.x==4 and tab.Text.points.LEFT.x==19+tab:GetUnreadWidth())
tab.conversationIcon:Show();tab:UpdateTextLayout()
assert(not tab.titleIcon:IsShown() and tab.conversationIcon.points.LEFT.x==4 and tab.unreadText.points.LEFT.x==23)
tab.conversationIcon:Hide()
tab:SetUnreadCount(0);assert(not tab.unreadText:IsShown() and tab.Text.points.LEFT.x==22)
ChatFrame2=CreateFrame("Frame","ChatFrame2",UIParent)
local combat=makeTab(ChatFrame2);combat:UpdateTextLayout()
assert(combat.titleIcon.texture:find("combat-log.tga",1,true),"automatic Combat Log should use the page")
Core.db.profile.chatTabIconOverrides.ChatFrame2="read"
combat:UpdateTextLayout();assert(combat.titleIcon.texture:find("read.tga",1,true),"explicit native override lost")
Core.db.profile.chatTabIconOverrides.ChatFrame2=nil
combat:UpdateTextLayout()
local wm=Core.Components.WindowManager
local oldCycle,oldMenu,oldModule=wm.CycleUnreadRooms,wm.ShowRoomMenu,Core.GetModule
local cycles,selections,copies,drags,menus,maximized,nativeMenus=0,0,0,0,0,0,0
local available=true
function wm:CycleUnreadRooms()cycles=cycles+1;return available end
function wm:ShowRoomMenu(owner)assert(owner==self.roomShortcut);menus=menus+1 end
local manager={container=CreateFrame("Frame",nil,UIParent),mainControls={}}
function manager:SelectMessageInput()selections=selections+1 end
function manager:GetChatWindow()return {tab=tab} end
function manager:ToggleMainMaximized()maximized=maximized+1 end
local dock=CreateFrame("Frame",nil,manager.container)
manager.dock=dock
for k,v in pairs(Core.Components.ChatDockMixin)do dock[k]=v end
dock.windowControls=CreateFrame("Frame",nil,dock);dock.windowActionWidth=82;dock.windowTitleInset=8
dock.scrollFrame=CreateFrame("ScrollFrame",nil,dock)
dock.scrollFrame.child=CreateFrame("Frame",nil,dock.scrollFrame)
dock.overflowButton=CreateFrame("Button",nil,dock);dock.overflowButton:SetWidth(20)
dock.overflowButton.list=CreateFrame("Frame",nil,dock);dock.overflowButton.list:Hide()
dock:SetSize(580,22);manager.container:SetWidth(580)
for _,key in ipairs({"OnDragStart","OnDragStop"})do dock:SetScript(key,function()drags=drags+1 end)end
function Core:GetModule(name)
 if name=="UIManager" then return manager end
 if name=="ChatCopy" then return {Show=function()copies=copies+1 end} end
 return oldModule(self,name)
end
local function initTab(t)
 t.name=t.chatFrame:GetName().."Tab"
 _G[t.name]=t
 t.subscriptions={}
 t:SetScript("OnClick",function(_,button)if button=="RightButton" then nativeMenus=nativeMenus+1 end end)
 t.sunderHooks.hooks[t.Text]={SetTextColor=t.Text.SetTextColor}
 function t.sunderHooks:IsHooked(_,key)return key~="OnClick" and key~="OnLeave" end
 function t.sunderHooks:SecureHookScript(owner,key,fn)owner:HookScript(key,fn)end
 t:Init({chatFrame=t.chatFrame},dock)
 assert(t.normalFont=="SunderWindowTitleFont" and t.highlightFont==t.normalFont and t.disabledFont==t.normalFont,
   "native button state can replace the window title font")
end
ChatFrame2.isDocked=true
GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES={ChatFrame1,ChatFrame2}
initTab(tab);initTab(combat)
local function click(t,button)t:GetScript("OnClick")(t,button or "LeftButton")end
wm:EnableRoomTabs();dock:UpdateTabOrder()
local shortcut=assert(wm.roomShortcut,"missing dedicated bubbles")
function shortcut:SetFrameLevel(level) self.level=level end
wm:RaiseNativeActions(dock)
assert(shortcut.level>dock.scrollFrame.child:GetFrameLevel()+1,"scrolled tabs cover the edge of the shortcut")
assert(wm:HasRoomShortcut(tab) and not tab.titleIcon:IsShown(),"duplicate General bubbles")
local function generalIcon()
 assert(shortcut:IsVisible() and shortcut.points.LEFT.relative==tab, "General lost its own bubble action")
 assert(shortcut.points.LEFT.x>=(tab.points.LEFT.x==0 and -dock.windowTitleInset or 0) and shortcut.points.LEFT.x+shortcut:GetWidth()<=tab.Text.points.LEFT.x,
   "bubble hit target overlaps General text or neighbor")
end
generalIcon()
do
 local edge=tab:GetWidth()-tab.Text.points.LEFT.x-tab.Text:GetWidth()
 assert(edge==8,"General right inset")
 assert(combat.titleIcon.points.LEFT.x==8 and combat:GetWidth()-combat.Text.points.LEFT.x-combat.Text:GetWidth()==edge,
   "native tabs should use the same two margins as room tabs")
 assert(shortcut.points.LEFT.x+shortcut.icon.points.LEFT.x==4,"first tab lost its title inset")
 assert(combat.points.LEFT.x+combat.titleIcon.points.LEFT.x-tab.Text.points.LEFT.x-tab.Text:GetWidth()==17,
   "mismatched General to Combat Log seam")
 tab.glow=tab:CreateTexture();tab:UpdateTextLayout()
 assert(tab.glow.points.BOTTOMRIGHT.x==-edge,"glow extends past native text")
 -- The bubbles have their own count. General's count always follows its fitted title.
 local start,width=tab.Text.points.LEFT.x,tab:GetWidth()
 for _,n in ipairs({7,42,105}) do
  tab:SetUnreadCount(n)
  local count=tab.unreadText
  local right=count.points.RIGHT
  assert(right and not count.points.LEFT and right.relative==tab and right.rpoint=="RIGHT"
   and right.x==-edge,"General unread must follow the title within its own tab")
  assert(tab.Text.points.LEFT.x==start and tab:GetWidth()==width+tab:GetUnreadWidth())
  local gap=tab:GetWidth()+right.x-count:GetStringWidth()-start-tab.Text:GetWidth()
  assert(gap==wm.HEADER_TITLE_GAP and count:GetText()==(n>99 and "99+" or tostring(n)))
  generalIcon()
 end
 tab:SetUnreadCount(0)
 assert(tab:GetWidth()==width and tab.Text.points.LEFT.x==start and not tab.unreadText:IsShown())
end
do
 local order,selected=Core.db.profile.tabOrder,GENERAL_CHAT_DOCK.selected
 Core.db.profile.tabOrder={"ChatFrame2","ChatFrame1"}
 GENERAL_CHAT_DOCK.selected=ChatFrame1
 dock:UpdateTabOrder()
 assert(combat.points.LEFT.x==0 and tab.points.LEFT.x==combat:GetWidth()+1,"wrong saved order")
 assert(combat.titleIcon.points.LEFT.x==4 and shortcut.points.LEFT.x+shortcut.icon.points.LEFT.x==8,
   "saved order left native spacing on the wrong tab")
 generalIcon()
 assert(tab.selectionLine:IsShown() and tab.selectionLine.points.BOTTOMRIGHT.x==-8 and not combat.selectionLine:IsShown())
 Core.db.profile.tabOrder=order; GENERAL_CHAT_DOCK.selected=selected
 dock:UpdateTabOrder()
end
assert(combat.titleIcon:IsShown(),"Combat Log icon lost")
local unreadHint,menuHint
function GameTooltip:AddLine(line)
 if line:find("unread",1,true) then unreadHint=true end
 if line:find("Right-click",1,true) then menuHint=true end
end
Core.db.profile.chatTabTooltips=false
shortcut:GetScript("OnEnter")(shortcut);assert(unreadHint and menuHint,"room shortcuts are undiscoverable")
shortcut:GetScript("OnLeave")(shortcut)
do
 local owner,access,anchor=GameTooltip.SetOwner,canaccessvalue
 function GameTooltip:SetOwner(button,side,...)anchor=side;return owner(self,button,side,...) end
 local top=shortcut.GetTop
 function shortcut:GetTop()return 901 end
 canaccessvalue=function(v)return v~=901 end
 shortcut:GetScript("OnEnter")(shortcut)
 assert(anchor=="ANCHOR_TOP","room tooltip used a restricted top")
 shortcut:GetScript("OnLeave")(shortcut)
 shortcut.GetTop,GameTooltip.SetOwner,canaccessvalue=top,owner,access
end
Core.db.profile.chatTabTooltips=true
click(shortcut);click(shortcut)
assert(cycles==2 and selections==0 and menus==0 and not shortcut:GetScript("OnDoubleClick"),"bubble click stole native input")
click(shortcut,"RightButton")
assert(menus==1 and cycles==2,"right-click must open menu without cycling")
available=false;click(shortcut);available=true
assert(menus==2 and cycles==3 and maximized==0,"empty cycle must open the room menu")
click(tab)
shift=true;click(tab);shift=false
alt=true;click(tab);alt=false
control=true;click(tab);control=false
click(tab,"RightButton");click(combat)
Core.db.profile.chatTitleIcons=false;tab:UpdateTextLayout();click(tab)
assert(shortcut:IsVisible() and shortcut.icon:IsVisible(),"decorative icon preference hid the room control")
assert(cycles==3 and selections==6 and copies==1 and menus==2 and nativeMenus==1,"ordinary tab actions changed")
Core.db.profile.chatTitleIcons=true;tab:UpdateTextLayout()
tab:GetScript("OnDragStart")(tab,"LeftButton");tab:GetScript("OnDragStop")(tab,"LeftButton")
assert(drags==2 and cycles==3)
GENERAL_CHAT_DOCK.selected=ChatFrame1
local previousLeave=wm.LeaveRoomTab
local leaves=0
function wm:LeaveRoomTab()self.activeRoomTab=nil;leaves=leaves+1 end
wm.activeRoomTab={inMain=true}
dock:UpdateTabVisualStates()
assert(not tab:IsSelected() and not tab.selectionLine:IsShown(),"native tab retained a second selection")
shift=true;click(tab);shift=false;click(tab,"RightButton")
assert(leaves==0 and wm.activeRoomTab,"modified or context clicks left the room")
click(tab)
assert(leaves==1 and tab:IsSelected(),"clicking the underlying native tab failed to return to it")
local item=CreateFrame("Button",nil,dock.overflowButton.list)
local overflowList=dock.overflowButton.list
do
 local unused=CreateFrame("Button",nil,overflowList);unused:Hide()
 overflowList.buttons={item,unused}
 overflowList.numTabs=overflowList:CreateFontString()
 function overflowList.numTabs:SetFontObject(font) self.font=font end
 function overflowList.numTabs:GetStringHeight() return 18 end
 function overflowList.numTabs:GetUnboundedStringWidth() return self.font=="SunderWindowTitleFont" and 146.2 or 90 end
 local width,measures=186.1,0
 local label=item:GetFontString()
 function label:GetUnboundedStringWidth()
   measures=measures+1
   return item.normalFont=="SunderWindowTitleFont" and width or 70
 end
 unused:GetFontString().GetUnboundedStringWidth=function() return 900 end
 overflowList:SetWidth(147)
 local center=overflowList:CreateTexture(nil,"BACKGROUND")
 overflowList.NineSlice={Center=center}
 function overflowList:SetBackdropColor(...) self.NineSlice.Center:SetVertexColor(...) end
 function overflowList:SetIgnoreParentAlpha(value) self.independent=value end
 overflowList:SetPoint("LEFT",dock.overflowButton,"RIGHT")
 local bottom=dock.GetBottom
 function dock:GetBottom() return 400 end
 item:SetText("Combat Log");item:SetHeight(8)
 function item:GetTextHeight() return self.normalFont=="SunderWindowTitleFont" and 36 or 8 end
 dock:StyleOverflowList()
 assert(overflowList.numTabs.font=="SunderWindowTitleFont" and item.normalFont==overflowList.numTabs.font
   and item.highlightFont==item.normalFont and item.disabledFont==item.normalFont,"overflow kept the legacy dock size")
 assert(overflowList:GetWidth()>=187+50 and overflowList:GetWidth()<300 and item:GetWidth()==overflowList:GetWidth()-10,
   "native overflow did not fit the visible title and its conversation icon margins")
 assert(overflowList.points.TOPRIGHT and overflowList.points.TOPRIGHT.rpoint=="BOTTOMRIGHT" and not overflowList.points.LEFT,
   "native overflow still covers the header")
 assert(center.color and center.color[4]==1 and center.vertex[4]==1 and overflowList.independent,
   "translucent native tooltip center or faded dock lets chat text bleed through")
 assert(overflowList.points.TOPRIGHT.y==-math.max(0,(dock:GetHeight()-dock.overflowButton:GetHeight())/2),
   "overflow gap extends beyond the dock edge")
 local previousMeasures=measures
 item:GetScript("OnEnter")(item);item:GetScript("OnLeave")(item)
 assert(previousMeasures==measures,"hover should only update the current row color")
 item:GetScript("OnEnter")(item)
 item:Hide();item:Show()
 assert(not item.sunderHovered,"recycled native row retained hover after dismissal")
 function dock:GetBottom() return 10 end
 width=60
 dock:StyleOverflowList()
 assert(overflowList:GetWidth()>=147+48 and overflowList:GetWidth()<237 and item:GetWidth()==overflowList:GetWidth()-10,
   "reused button kept stale width or clipped the heading")
 assert(overflowList.points.BOTTOMRIGHT and overflowList.points.BOTTOMRIGHT.rpoint=="TOPRIGHT" and not overflowList.points.TOPRIGHT,
   "overflow near the bottom must open above its owner")
 assert(#overflowList.backgroundRegions==1 and not item.independent,"popup backing leaked into pooled buttons")
 local accessible,restricted=canaccessvalue,{}
 canaccessvalue=function(value) return value~=restricted end
 function dock:GetBottom() return restricted end
 width=3000
 function overflowList:GetEffectiveScale() return 2 end
 dock:StyleOverflowList()
 assert(overflowList:GetWidth()==UIParent:GetWidth()/2 and overflowList.points.TOPRIGHT,
   "overflow exceeded the scaled screen or used restricted geometry")
 overflowList.GetEffectiveScale=nil
 canaccessvalue=accessible
 dock.GetBottom=bottom
 local top=-item.points.TOPLEFT.y
 assert(top>=5+18 and item:GetHeight()==36 and overflowList:GetHeight()==top+36+3+6,
   "overflow must refit the heading and wrapped row once, excluding hidden buttons")
 -- Stress a tall list without needing forty real chat slots. Blizzard
 -- resolves a native choice through its parents, so scrolling must not
 -- reparent the buttons or make the last one unreachable.
 local rows={}
 for i=1,40 do
   local row=CreateFrame("Button",nil,overflowList)
   row:SetText("Window "..i)
   function row:GetTextHeight() return 36 end
   rows[i]=row
 end
 overflowList.sunderRows=rows
 dock:StyleOverflowList()
 assert(overflowList:GetHeight()<=UIParent:GetHeight() and not rows[40]:IsShown()
   and rows[1]:IsShown(),"oversized picker left choices offscreen")
 local wheel=assert(overflowList:GetScript("OnMouseWheel"))
 wheel(overflowList,-40)
 assert(not rows[1]:IsShown() and rows[40]:IsShown() and rows[40]:GetParent()==overflowList)
 wheel(overflowList,40)
 assert(rows[1]:IsShown() and not rows[40]:IsShown())
 for _,row in ipairs(rows) do row:Hide() end
 overflowList.sunderRows=nil
 dock:StyleOverflowList()
end
dock:BindOverflowSelection(overflowList);dock:BindOverflowSelection(overflowList)
item.chatFrame=ChatFrame2
wm.activeRoomTab={inMain=true}
local beforeOverflow=selections
click(item)
assert(leaves==2 and selections==beforeOverflow+1,"overflow click must return to the current native tab once")
wm.LeaveRoomTab=previousLeave
tab:GetScript("OnDoubleClick")(tab,"LeftButton")
assert(maximized==1 and cycles==3 and menus==2,"native double-click did not maximize")
local priorTheme=Core.GetThemeColor
function Core:GetThemeColor(key)
 if key=="tabTextColor" then return {r=.31,g=.4,b=.5,a=1} end
 return priorTheme(self,key)
end
Core.db.profile.chatHoverWash=true
combat:GetScript("OnEnter")(combat);assert(combat.Text.textColor[1]==.6,"hover lost the title accent")
do
 local down,up=combat:GetScript("OnMouseDown"),combat:GetScript("OnMouseUp")
 assert(down and up,"native tab has no press feedback")
 local hover,alpha,width=combat.hoverWash.color[4],combat.Text.alpha,combat:GetWidth()
 down(combat,"RightButton")
 assert(combat.Text.alpha==alpha and combat.hoverWash.color[4]==hover)
 down(combat,"LeftButton")
 assert(combat.Text.alpha<alpha and combat.Text.alpha>=alpha*.8 and combat.hoverWash.color[4]>hover
   and combat:GetWidth()==width and not combat.selectionLine:IsShown(),"held tab looked hovered or shifted")
 up(combat,"RightButton");assert(combat.Text.alpha<alpha)
 up(combat,"LeftButton")
 assert(combat.Text.alpha==alpha and combat.hoverWash.color[4]==hover)
 down(combat,"LeftButton");combat:Hide();combat:Show()
 assert(not combat.sunderHovered and not combat.hoverWash:IsShown() and combat.Text.textColor[1]==.31,
   "hiding a held tab left the highlight behind")
 local enabled=combat.IsEnabled
 combat.IsEnabled=function()return false end
 combat:GetScript("OnEnter")(combat);down(combat,"LeftButton")
 assert(not combat.hoverWash:IsShown() and combat.Text.textColor[1]==.31)
 combat.IsEnabled=enabled
 Core.db.profile.chatHoverWash=false
 tab:UpdateVisualState()
 local normal=tab.Text.alpha
 tab:GetScript("OnEnter")(tab)
 assert(not tab.hoverWash:IsShown())
 tab:GetScript("OnMouseDown")(tab,"LeftButton")
 assert(tab.hoverWash:IsShown() and tab.selectionLine:IsShown() and tab.Text.alpha<normal,
   "press lost selection or depended on hover preference")
 tab:GetScript("OnLeave")(tab)
 assert(not tab.hoverWash:IsShown() and tab.selectionLine:IsShown() and tab.Text.alpha==normal)
 combat:SetUnreadCount(42)
 combat:GetScript("OnEnter")(combat);down(combat,"LeftButton")
 assert(combat.hoverWash:IsShown() and combat.unreadText.alpha==1 and combat.unreadText:GetText()=="42")
 combat:GetScript("OnDisable")(combat)
 assert(not combat.hoverWash:IsShown() and not combat.sunderHovered)
 combat:SetUnreadCount(0)
 Core.db.profile.chatHoverWash=true
 combat:GetScript("OnEnter")(combat)
end
combat:GetScript("OnLeave")(combat);assert(combat.Text.textColor[1]==.31,"hover retained the title accent")
Core.GetThemeColor=priorTheme
Core.db.profile.chatTabIconOverrides.ChatFrame1="favorite";tab:UpdateTextLayout()
assert(tab.titleIcon:IsShown() and tab.titleIcon.sunderTitleKey=="favorite","custom General icon lost")
Core.db.profile.chatTabIconOverrides.ChatFrame1=nil;tab:UpdateTextLayout()
-- Use the real native dock ordering, selected-tab reveal and drag placeholder.
local trailingFrame=CreateFrame("Frame","ChatFrame3",UIParent);trailingFrame.isDocked=true
local trailing=makeTab(trailingFrame)
GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES={ChatFrame1,ChatFrame2,trailingFrame}
GENERAL_CHAT_DOCK.selected=trailingFrame
Core.db.profile.combatLogHidden=false
Core.db.profile.tabOrder={"ChatFrame1","ChatFrame2","ChatFrame3"}
initTab(trailing)
local viewport,overflow=dock.scrollFrame,dock.overflowButton
local function resize(width)
 manager.container:SetWidth(width);dock:SetWidth(width);dock:UpdateTabOrder()
end
do
 -- Two four-unit margins disappear on resize, exactly the size of one more digit.
 local measure=combat.unreadText.GetStringWidth
 function combat.unreadText:GetStringWidth()return #self:GetText()*8 end
 resize(780)
 combat:SetUnreadCount(9);drain()
 local wide=combat:GetWidth()
 resize(355)
 assert(combat:GetWidth()==wide-8 and not dock.tabOrderPending,"expected a settled compact row")
 combat:AddUnreadMessage();drain()
 assert(combat:GetWidth()==wide and trailing.points.LEFT.x==combat.points.LEFT.x+wide+1,
   "second unread digit overlapped the next native tab after resize")
 resize(780)
 combat:AddUnreadMessage()
 assert(not dock.tabOrderPending and combat.unreadText:GetText()=="11","equal-width count refit the dock")
 combat.unreadText.GetStringWidth=measure
 combat:SetUnreadCount(0);drain()
end
resize(275)
assert(overflow:IsShown() and viewport:GetHorizontalScroll()>0,"trailing native tab never scrolled")
assert(overflow.points.RIGHT.x==-dock.windowActionWidth and viewport.points.RIGHT.relative==overflow,
 "overflow collided with header actions")
local left=viewport.points.LEFT.x
local capacity=dock:GetWidth()-dock.windowActionWidth-overflow:GetWidth()+viewport.points.RIGHT.x-left
local visibleStart=trailing.points.LEFT.x-viewport:GetHorizontalScroll()
assert(not shortcut:IsShown(),"bubbles stayed on another native label after General overflowed")
assert(left==dock.windowTitleInset and visibleStart>=0
 and visibleStart+trailing:GetWidth()==capacity,
 "selected tab clipped under the bubbles or overflow")
local function wholeNativeTabs()
 local start=viewport:GetHorizontalScroll()
 local width=dock:GetWidth()-dock.windowActionWidth-overflow:GetWidth()+viewport.points.RIGHT.x-viewport.points.LEFT.x
 for _,native in ipairs({tab,combat,trailing})do
  local x=native.points.LEFT.x-start
  local right=x+native:GetWidth()
  if x<width and right>0 then
   assert(x>=0 and right<=width,"native overflow exposed a clipped label")
  else
   assert(native.chatFrame~=GENERAL_CHAT_DOCK.selected,"selected native title scrolled away")
  end
 end
end
wholeNativeTabs()
for _,active in ipairs({ChatFrame1,ChatFrame2,trailingFrame}) do
 GENERAL_CHAT_DOCK.selected=active
 dock:UpdateTabOrder()
 wholeNativeTabs()
end
local before=trailing.points.LEFT.x
local previousRooms,previousHosts=wm.chatRooms,wm.minimizedHosts
local guild={room={tabMinimized=true},unread=98,CanOpenRoom=function()return true end}
wm.chatRooms,wm.minimizedHosts={guild=guild},{[guild.room]=true}
local scroll=viewport:GetHorizontalScroll()
local reparents=0
function trailing:SetParent(p)reparents=reparents+1;methods.SetParent(self,p)end
wm:RefreshMinimizedTabs()
local delta=trailing.points.LEFT.x-before
assert(delta>0 and viewport.points.LEFT.x==left and not shortcut:IsShown() and shortcut.badge:GetText()=="98" and viewport:GetHorizontalScroll()==scroll+delta,
 "overflow unread count clipped the selected native tab")
wholeNativeTabs()
guild.unread=0;wm:RefreshMinimizedTabs()
assert(reparents==0 and viewport:GetHorizontalScroll()==scroll and not shortcut.badge:IsShown(),
 "clearing overflow unread moved native tabs or retained badge space")
'''+MAIN_TAB_ORDER+'''
do
 local savedOrder=Core.db.profile.tabOrder
 Core.db.profile.tabOrder={"ChatFrame3","ChatFrame1","ChatFrame2"}
 local oldOverflowWidth=overflow:GetWidth()
 function overflow:GetNormalTexture() end
 function overflow:GetHighlightTexture() end
 dock.sunderHooks={HookScript=function(_,owner,key,fn) owner:HookScript(key,fn) end}
 dock:StyleOverflowButton()
 assert(overflow.sunderDots and #overflow.sunderDots==3,"missing vertical dots")
 overflow:GetScript("OnEnter")(overflow)
 assert(overflow.sunderDots[2].vertex[1]==Constants.COLORS.apache.r and overflow.sunderText.textColor[1]==Constants.COLORS.apache.r)
 overflow:GetScript("OnLeave")(overflow)
 assert(not overflow.sunderHovered)
 local single=false
 -- Leave a measurable range where More fits but the localized room title does not.
 local room=guild.room.minimizedTab
 local font=room:GetFontString()
 function font:GetUnboundedStringWidth()return 120 end
 wm.roomTabFontRevision=(wm.roomTabFontRevision or 0)+1
 GENERAL_CHAT_DOCK.selected=ChatFrame1
 local combined,roomOnly=false,false
 for _,hideCombat in ipairs({false,true}) do
  Core.db.profile.combatLogHidden=hideCombat
  local ordered=hideCombat and {trailing,tab} or {trailing,tab,combat}
  for width=280,780,5 do
   resize(width)
   local start=viewport:GetHorizontalScroll()
   generalIcon()
   local span=width-viewport.points.LEFT.x+viewport.points.RIGHT.x
   if overflow:IsShown() then span=span-dock.windowActionWidth-overflow:GetWidth() end
   local hidden=0
   for _,native in ipairs(ordered) do
    local x=native.points.LEFT.x-start
    if x>=span or x+native:GetWidth()<=0 then
     hidden=hidden+1
     assert(native~=tab and dock.hiddenNativeTabs and dock.hiddenNativeTabs[hidden]==native.chatFrame,
       "More lost stored native order or hid the selection")
    else
     assert(x>=0 and x+native:GetWidth()<=span,"More left a native title fragment")
    end
   end
   local whispers=assert(wm.roomLaunchers.whispers or Core:GetModule("Whispers").minimizedTab)
   local omitted=0
   for _,candidate in ipairs({room,whispers}) do
     if not candidate:IsShown() then
       omitted=omitted+1
       assert(dock.hiddenRoomTabs[omitted]==candidate,"More lost omitted room order at "..width)
     end
   end
   assert(#dock.hiddenNativeTabs==hidden and #dock.hiddenRoomTabs==omitted,
     "More included a stale or ineligible tab at "..width)
   local count=hidden+omitted
   assert(overflow:IsShown()==(count>0) and (count==0 or overflow.sunderText:GetText()==tostring(count)),
     "More must count all omitted native and room tabs")
   if count==1 then
     single=true
     assert(overflow:GetWidth()<=28,"single hidden tab consumed too much header space")
   end
   if omitted==2 and hidden==2 then combined=true end
   if omitted>0 and hidden==0 then roomOnly=true end
  end
  assert(not overflow:IsShown() and viewport:GetHorizontalScroll()==0,"More persisted after widening")
 end
 assert(single and combined and roomOnly,"width sweep missed combined or room-only overflow "..tostring(combined).."/"..tostring(roomOnly))
 local whispers=assert(wm.roomLaunchers.whispers or Core:GetModule("Whispers").minimizedTab)
 local exact=viewport.points.LEFT.x+dock.windowActionWidth+whispers.tabX+whispers.tabWidth
 local wideRoom,wideWhispers=room.tabWidth,whispers.tabWidth
 local function shave(width) return math.min(4,math.floor((width-44)/2))*2 end
 -- First tab can give up four units at its right edge. General gives up
 -- four per side, but needs two back to keep the bubbles clickable.
 local compact=exact-shave(wideRoom)-shave(wideWhispers)-4-8+2
 resize(exact)
 assert(not overflow:IsShown(),"exact fit hid a tab")
 resize(exact-1)
 assert(room:IsShown() and whispers:IsShown() and not overflow:IsShown(),"did not tighten room padding first")
 resize(compact)
 assert(trailing:GetWidth()-trailing.Text.points.LEFT.x-trailing.Text:GetWidth()==4
    and tab:GetWidth()-tab.Text.points.LEFT.x-tab.Text:GetWidth()==4,
   "native labels kept spare space at the admission boundary")
 generalIcon()
 for _,btn in ipairs({room,whispers}) do
   assert(btn:IsVisible() and btn:GetWidth()>=44 and btn:GetFontString():GetWidth()>=btn.textWidth)
   assert(btn.layoutPad>=4 and btn.layoutPad<=8 and btn:GetFontString().points.LEFT.x==btn.layoutPad+btn.markWidth)
   if btn.markWidth>0 then assert(btn.roomMark.points.LEFT.x==btn.layoutPad,"icon did not follow room inset") end
 end
 assert(not overflow:IsShown(),"exact compact fit hid a tab")
 resize(compact-1)
 assert(room:IsShown() and not whispers:IsShown() and overflow.sunderText:GetText()=="1","lost two tabs on first overflow")
 resize(exact)
 assert(not overflow:IsShown() and room.tabWidth==wideRoom and whispers.tabWidth==wideWhispers and room.layoutPad==8)
 resize(compact-1)
 do
   -- A long custom group list needs an extra digit only once ten
   -- actual omissions remain. Leave exactly one digit beside Guild.
   local prepared=dock.preparedRoomTabs
   local initial=#prepared
   for i=1,9 do prepared[#prepared+1]={launcher=true,naturalWidth=600,unreadCount=0} end
   local space=compact-viewport.points.LEFT.x-dock.windowActionWidth-whispers.tabWidth-1+dock:OverflowSpace(1)
   -- The digit changes on the count of actual omissions.
   wm:LayoutRoomTabs(dock,dock.nativeTabWidth,space,"frameWidth")
   assert(not room:IsShown() and #dock.hiddenRoomTabs==11,"two-digit overflow covered the preceding room")
   prepared[#prepared]=nil
   wm:LayoutRoomTabs(dock,dock.nativeTabWidth,space,"frameWidth")
   assert(room:IsShown() and #dock.hiddenRoomTabs==9,"eligible count displaced an exactly fitting tab")
   for i=#prepared,initial+1,-1 do prepared[i]=nil end
   resize(compact-1)
   function methods:GetTexture() return self.texture end
   function methods:GetTextHeight() return 16 end
   combat:SetUnreadCount(3)
   dock.hiddenNativeTabs={ChatFrame2}
   dock.hiddenRoomTabs={room,whispers}
   room.unreadCount,whispers.unreadCount=7,12
   overflowList:Show()
   local rows=overflowList.sunderRows
   assert(#rows==3 and rows[1].sunderBadge:GetText()=="3" and rows[2].sunderBadge:GetText()=="7"
     and rows[3].sunderBadge:GetText()=="12","missing per-choice unread totals")
   combat:SetUnreadCount(4)
   assert(rows[1].sunderBadge:GetText()=="4","same-width native count went stale")
   Core.db.profile.tabUnreadCount=false
   combat:SetUnreadCount(4)
   assert(not rows[1].sunderBadge:IsShown(),"native preference ignored")
   Core.db.profile.tabUnreadCount=true
   combat:SetUnreadCount(0)
   assert(not rows[1].sunderBadge:IsShown(),"stale native badge")
   room.unreadCount,whispers.unreadCount=0,0
   overflowList:Hide()
 end
 -- A docked frame can have no active tab button. The saved position
 -- remains in the profile and must return on the next visible layout.
 trailing:Hide()
 resize(280)
 assert(not dock.nativeTabOffsets[trailingFrame] and #dock.hiddenNativeTabs==0,
   "a hidden native button still consumed space or entered More")
 assert(Core.db.profile.tabOrder[1]=="ChatFrame3")
 trailing:Show()
 resize(780)
 assert(trailing.points.LEFT.x==0 and not overflow:IsShown())
 overflow.sunderMeasure,overflow.width=nil,nil
 overflow:SetWidth(oldOverflowWidth)
 Core.db.profile.tabOrder,Core.db.profile.combatLogHidden=savedOrder,false
 GENERAL_CHAT_DOCK.selected=trailingFrame
 resize(275)
end
wm.chatRooms,wm.minimizedHosts=previousRooms,previousHosts
dock:LayoutDockedTabs(dock:GetOrderedDockFrames(),false,{index=2,width=41})
assert(trailing.points.LEFT.x==before+42,"drag placeholder displaced native tabs incorrectly")
assert(viewport.points.RIGHT.x==-5,"drag needs full viewport for edge scrolling")
-- An oversized selected native tab used to alternate between its left and
-- right edges on successive refreshes. Keep the beginning readable.
trailing.Text:SetText("Expedition logistics")
local natural=trailing.Text:GetWidth()
resize(180)
local selectedLeft=trailing.points.LEFT.x
for i=1,4 do
 dock:UpdateTabOrder()
 assert(viewport:GetHorizontalScroll()==selectedLeft,"oversized selected title jumped between edges")
 local span=dock:GetWidth()-dock.windowActionWidth-overflow:GetWidth()+viewport.points.RIGHT.x-viewport.points.LEFT.x
 assert(trailing:GetWidth()<=span and trailing.Text:GetText()=="Expedition logistics",
   "Oversized active tab crosses the available viewport or lost its native title")
end
do
 local press=trailing:GetScript("OnMouseDown")
 trailing:GetScript("OnEnter")(trailing);press(trailing,"LeftButton")
 local compact=assert(trailing.sunderShortTitle)
 assert(compact:IsShown() and compact.alpha<1 and trailing.hoverWash:IsShown())
 trailing:Init({chatFrame=trailingFrame},dock)
 assert(trailing:GetScript("OnMouseDown")==press and compact.alpha==1 and not trailing.hoverWash:IsShown(),
   "native slot reuse accumulated press hooks or retained a held title")
end
Core.db.profile.combatLogHidden=true;dock:UpdateTabOrder()
assert(not combat:IsShown() and trailing.points.LEFT.x==tab:GetWidth()+1,"hidden Combat Log reserved a slot")
resize(680)
assert(trailing:GetWidth()==natural+trailing:GetIconWidth()+16 and trailing.Text:GetWidth()==natural
 and trailing.Text:IsShown(),"wide tab kept its compact label or lost its insets")
assert(not overflow:IsShown() and viewport:GetHorizontalScroll()==0,"stale scroll offset after widening")
assert(viewport.points.RIGHT.x==-dock.windowActionWidth,"wide native tabs overlap header actions")
function tab.Text:GetUnboundedStringWidth()return 102 end
tab:UpdateTextLayout();dock:UpdateTabOrder()
assert(tab.Text:GetWidth()==102 and trailing.points.LEFT.x==tab:GetWidth()+1,"font remeasure lost native tab alignment")
wm.CycleUnreadRooms,wm.ShowRoomMenu,Core.GetModule=oldCycle,oldMenu,oldModule
''')
print('Chat decorations passed: measured icon spacing, accent/idle/hover states, native conversation identity, per-tab overrides, Guild/combat roles and text-only mode.')
# Verify shared edge-fade rendering without touching text or window alpha.
lua.execute('''
local methods=getmetatable(UIParent).__index
function Mixin(target,source) for k,v in pairs(source) do target[k]=v end;return target end
''')
lua.execute(Path(os.environ['SUNDER_ADDON_ROOT']+'/Sunder/Components/GradientBackground.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute('''
local texture=UIParent:CreateTexture();texture:SetWidth(500)
local color={r=.1,g=.2,b=.3}
Core.db.profile.backgroundFadeLeftPercent=10;Core.db.profile.backgroundFadeRightPercent=60
Core.Components.PaintGradientTexture(texture,color,.6,true)
local p=texture.sunderGradientParts
assert(p.left:GetWidth()==50 and p.right:GetWidth()==300 and p.center:IsShown())
assert(p.left.gradient[2].a==0 and p.left.gradient[3].a==.6)
assert(p.right.gradient[2].a==.6 and p.right.gradient[3].a==0)
assert(texture.color[4]==0 and p.center.color[4]==.6)
Core.db.profile.backgroundFadeLeftPercent=80;Core.db.profile.backgroundFadeRightPercent=80
Core.Components.PaintGradientTexture(texture,color,0,true)
assert(p.left:GetWidth()==250 and p.right:GetWidth()==250 and not p.center:IsShown())
assert(p.right.gradient[2].a==0)
Core.Components.PaintGradientTexture(texture,color,.4,false)
assert(texture.color[4]==.4 and not p.left:IsShown() and not p.right:IsShown() and not p.center:IsShown())
''')
print('Shared surface fade checks passed: left/right proportions, overlapping fades, zero opacity, solid fallback and separate text layers.')

# Wire the production main header and container around a native dock/mover fixture.
lua.execute("strmatch=string.match")
for name in ["LibStub/LibStub.lua","AceHook-3.0/AceHook-3.0.lua"]:
    lua.execute((root.parent/"libs"/name).read_text(encoding="utf-8-sig"))

lua.execute("""
local m=getmetatable(UIParent).__index
function m:GetFrameStrata()return "MEDIUM"end
function m:GetFrameLevel()return self.level or 3 end
function m:SetFrameLevel(v)self.level=v end
function m:EnableMouse(v)self.mouseEnabled=v end
function m:StartDragging()self.dragging=true end
function m:StopDragging()self.dragging=false end
function m:FinishResize()self.finished=true end
function m:UpdateLayoutBounds()end
function m:AddBoundsRegion()end
function m:CreateStandardResizer(parent)return CreateFrame("Button",nil,parent)end
function m:UpdateTabOrder()end
function m:ScheduleTabOrder()self.tabOrderQueued=true end
function m:UpdateAutomaticVisibility()end
function m:QuickShow()self:Show()end
Core.Components.CreateMoverFrame=function(name,parent)
 local f=CreateFrame("Frame",name,parent);f.resizeHandle=CreateFrame("Button",nil,f);return f
end
Core.Components.CreateChatDock=function(parent)
 local d=CreateFrame("Frame",nil,UIParent);d:SetHeight(28);d.scrollFrame=CreateFrame("Frame",nil,d)
 d.scrollFrame.child=CreateFrame("Frame",nil,d.scrollFrame);d.scrollFrame.child:SetFrameLevel(32)
 d.overflowButton={list=CreateFrame("Frame",nil,d)};LibStub("AceHook-3.0"):Embed(d);return d
end
Core.Components.CreateSlidingMessageFramePool=function()return {}end
local subscribers={}
Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED="typing"
function Core:Subscribe(event,fn)subscribers[event]=subscribers[event] or {};table.insert(subscribers[event],fn)end
function Core:Dispatch(event,...)
 for _,fn in ipairs(subscribers[event] or {})do fn(...)end
end
Core.db.profile.positionAnchor={point="BOTTOMLEFT",xOfs=19,yOfs=41}
Core.db.profile.frameWidth=515;Core.db.profile.frameHeight=240
UIParent:SetSize(1600,950)
""")
for name in ["Components/MainContainerFrame.lua","Modules/UIManager.lua"]:
    lua.execute(root.joinpath(name).read_text(encoding="utf-8"),"Sunder",lua.globals().vars)
lua.execute("""
ui:CreateRootFrames()
assert(ui.slidingMessageFramePool and not ui.mainControls)
ui:InstallMainControls()
assert(ui.dock.tabOrderQueued)
local host=ui.mainControls
local root=ui.container
local lock=ui.dock.windowControls.lock
local collapse,maximize=host.hubActionButtons.CollapseTop,host.hubActionButtons.Maximize
local function click(b)b:GetScript("OnClick")(b,"LeftButton")end
assert(lock:GetFrameLevel()>ui.dock.scrollFrame.child:GetFrameLevel()+1)
ui.dock:SetWidth(100);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(ui.dock.windowActionWidth+ui.dock.windowTitleInset+Constants.DOCK_ROW_HEIGHT<100 and not lock:IsShown())
assert(host.hubActionButtons.Windows:IsShown() and host.hubActionButtons.Windows:GetWidth()==24)
assert(not host.hubActionButtons.Search:IsShown(),"compact header left no usable room for native tabs")
ui.dock:SetWidth(515);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(not lock:IsShown() and ui.dock.windowActionWidth==8+4*25 and collapse:GetHeight()==24)
assert(collapse.points.RIGHT.y==0 and collapse.icon:GetWidth()==12 and collapse.icon:GetHeight()==12
 and collapse.icon.points.CENTER.y==0 and collapse:GetWidth()==24,"native title action size or center")
assert(ui.dock.windowControls.points.RIGHT.y==0 and not ui.dock.windowControls.move)
assert(ui.dock.windowTitleInset==8 and ui.dock.mouseEnabled and ui.dock.scrollFrame.mouseEnabled==false
 and ui.dock.scrollFrame.child.mouseEnabled==false,"empty native title drag does not own input")
ui.dock:GetScript("OnDragStart")(ui.dock,"LeftButton");assert(ui.moverFrame.dragging)
ui.dock:GetScript("OnDragStop")(ui.dock,"LeftButton");assert(not ui.moverFrame.dragging)
local actions=host.hubActionButtons
assert(actions.Search:IsShown() and actions.Search.actionKey=="search")
local config=Core:GetModule("Config")
local target="guild"
function config:InspectWindow(id)target=id end
function config:OpenSettings()end
local fonts=Core:GetModule("Fonts")
local oldCreate,oldMenu=fonts.CreateContextMenu,MenuUtil
local commands,layout={},{}
local menu={CreateDivider=function()end,CreateTitle=function()end}
local sub={CreateButton=function(_,name,run)layout[name]=run end}
function menu:CreateButton(name,run)
 if name=="Arrange window" then return sub end
 commands[name]=run;return self
end
function menu:SetEnabled()end
MenuUtil={CreateContextMenu=function(owner,build)build(owner,menu)end}
function fonts:CreateContextMenu(owner,build)MenuUtil.CreateContextMenu(owner,build)end
click(actions.Windows)
assert(commands["Match size…"] and commands["Copy size to…"])
assert(commands["Window settings"])()
assert(target=="main","General settings retained another window as target")
local getModule,selected=Core.GetModule,GENERAL_CHAT_DOCK.selected
local opened
local search={ShowSearch=function(_,frame)opened=frame end,ShowAllSearch=function()opened="all" end}
function Core:GetModule(name,...)
 if name=="ChatCopy" then return search end
 return getModule(self,name,...)
end
GENERAL_CHAT_DOCK.selected=ChatFrame1
click(actions.Search);assert(opened=="all")
GENERAL_CHAT_DOCK.selected=ChatFrame2
click(actions.Search);assert(opened==ChatFrame2)
local wm=Core.Components.WindowManager
local pop,room=actions.PopOut,{inMain=true,roomController={frame={}}}
do
  local button=actions.Search
  local function hold(frame,mounted,expected)
    opened=nil
    button:GetScript("OnMouseDown")(button,"LeftButton")
    GENERAL_CHAT_DOCK.selected,wm.activeRoomTab=frame,mounted
    ui.dock.windowControls.fitMainActions()
    button:GetScript("OnMouseUp")(button,"LeftButton")
    click(button)
    assert(opened==expected,"held Search followed a tab transfer or lost its original source")
  end
  hold(ChatFrame2,nil,ChatFrame2)
  hold(ChatFrame1,nil,nil)
  hold(nil,nil,"all")
  hold(ChatFrame1,nil,"all")
  hold(ChatFrame2,nil,nil)
  hold(ChatFrame2,room,nil)
  hold(ChatFrame1,room,room.roomController.frame)
  hold(ChatFrame2,nil,nil)
  local function switch(update,expected)
    opened=nil
    button:GetScript("OnMouseDown")(button,"LeftButton")
    update()
    button:GetScript("OnMouseUp")(button,"LeftButton")
    click(button)
    assert(opened==expected,"Search followed a replacement receiver")
    click(button)
    assert(opened==wm.activeRoomTab.selected or
      wm.activeRoomTab.roomController and opened==wm.activeRoomTab.roomController.frame,"fresh click missed the new receiver")
  end
  wm.activeRoomTab=room
  switch(function()room.roomController.frame={} end)
  local whisper={inMain=true,selected={}}
  wm.activeRoomTab=whisper
  switch(function()whisper.selected={} end)
  local W=Core:GetModule("Whispers")
  local previous=W.records
  W.records={[whisper.selected]={}}
  switch(function()W.records[whisper.selected]={} end)
  -- With whisper management disabled, Blizzard can give the same
  -- temporary frame and the same pooled UI window to the next recipient.
  W.records={}
  local get=ui.GetChatWindow
  local frame,window={GetName=function()return "ChatFrame11" end},{temporary=true,searchIdentity={}}
  whisper.selected=frame
  function ui:GetChatWindow(selected)if selected==frame then return window end end
  switch(function()window.searchIdentity={} end)
  ui.GetChatWindow=get
  W.records=previous
  wm.activeRoomTab=nil
end
local priorPop,called=wm.PopOutRoomTab
function wm:PopOutRoomTab(value)called=value end
wm.activeRoomTab=room;ui.dock.windowControls.fitMainActions()
assert(pop==ui.dock.windowControls.popOut and pop:IsShown() and pop.actionKey=="detach")
click(actions.Search);assert(opened==room.roomController.frame,"room search targeted hidden Combat Log")
function room:WorkspaceName()return "Guild" end
function room:HubSettings()return {} end
local closed=0
room.hubActionButtons={Close={windowHost=room,windowAction="Close",windowCommand=function()closed=closed+1 end}}
local nativeCommands,nativeLayout=commands,layout
commands,layout={},{}
click(actions.Windows)
local closeRoom=assert(commands["Close room"])
closeRoom();assert(closed==1)
local receiver=room.roomController.frame
room.roomController.frame={};closeRoom()
assert(closed==1,"stale menu closed a replacement room receiver")
room.roomController.frame=receiver
commands,layout=nativeCommands,nativeLayout
combat=true;pop:GetScript("OnEvent")(pop);click(pop)
assert(pop.disabled and not called,"combat allowed a room to pop out")
combat=false;pop:GetScript("OnEvent")(pop)
ui.dock:SetWidth(200);ui.dock.windowControls.fitMainActions()
assert(pop:IsShown(),"compact main header lost pop out")
click(pop);assert(called==room)
wm.activeRoomTab=nil;wm.PopOutRoomTab=priorPop
closeRoom();assert(closed==1,"stale menu closed a room after switching tabs")
ui.dock:SetWidth(515);ui.dock.windowControls.fitMainActions()
assert(not pop:IsShown(),"native tab kept the room pop-out action")
Core.GetModule=getModule;GENERAL_CHAT_DOCK.selected=selected
assert(not actions.Settings:IsShown() and not maximize:IsShown() and actions.CollapseBottom:IsShown())
assert(actions.CollapseBottom.points.RIGHT.x-collapse.points.RIGHT.x==25)
assert(actions.Windows.points.RIGHT.x>actions.Search.points.RIGHT.x and collapse.points.RIGHT.x>actions.Windows.points.RIGHT.x)
assert(commands["Lock position and size"])()
assert(lock:IsShown() and lock:GetWidth()==24 and lock.points.RIGHT.y==0 and ui.dock.windowActionWidth==8+5*25)
assert(host:HubSettings().movementLocked and lock.actionSelected and maximize.disabled and ui.mainResize.finished)
ui.dock:GetScript("OnDragStart")(ui.dock,"LeftButton");assert(not ui.moverFrame.dragging)
assert(not ui.mainResize:IsShown() and not ui.moverFrame.resizeHandle:IsShown())
click(maximize);assert(root:GetWidth()==515)
click(lock);assert(not maximize.disabled and not lock:IsShown())
commands={};click(actions.Windows)
assert(not commands["Maximize window"] and layout["Maximize window"] and layout["Collapse upward"] and layout["Collapse downward"])
ui.dock:SetWidth(125);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(not collapse:IsShown() and not actions.CollapseBottom:IsShown(),"compact header split collapse pair")
click(actions.Windows)
assert(layout["Collapse upward"] and layout["Collapse downward"])
assert(commands["Search messages"] and not actions.Search:IsShown(),"compact layout dropped Search")
ui.dock:SetWidth(515);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(actions.Search:IsShown() and actions.Search:GetWidth()==24)
fonts.CreateContextMenu,MenuUtil=oldCreate,oldMenu
GENERAL_CHAT_DOCK.selected=ChatFrame2
click(collapse);local step=root:GetScript("OnUpdate")
assert(collapse:IsShown() and collapse.actionKey=="collapse-down" and not actions.CollapseBottom:IsShown())
step(root,.12);assert(root:GetHeight()>28 and root:GetHeight()<240 and root.clipsChildren)
step(root,.12);assert(root:GetHeight()==28 and root.mainBodyHidden and not root:GetScript("OnUpdate"))
assert(root.windowSurface.bodyFrame:IsShown()==false and ui.dock:IsShown() and not ui.mainResize:IsShown())
assert(Core.db.profile.frameHeight==240 and GENERAL_CHAT_DOCK.selected==ChatFrame2)
click(maximize)
assert(host.maximized and not host.minimized and root:GetWidth()==1100 and root:GetHeight()==720)
assert(maximize.actionKey=="restore-size" and ui.mainResize:IsShown() and not root.clipsChildren)
click(maximize)
local anchor=Core.db.profile.positionAnchor
assert(root:GetWidth()==515 and root:GetHeight()==240 and anchor.point=="BOTTOMLEFT" and anchor.xOfs==19 and anchor.yOfs==41)
local down=host.hubActionButtons.CollapseBottom
assert(down:IsShown() and collapse:IsShown())
layout["Collapse downward"]()
local tick=root:GetScript("OnUpdate")
tick(root,.12)
assert(root:GetPoint(1)=="BOTTOMLEFT" and root:GetHeight()>28 and root:GetHeight()<240)
assert(down:IsShown() and down.actionKey=="collapse-up" and not collapse:IsShown())
tick(root,.12)
Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(root.mainBodyHidden and not collapse:IsShown())
click(down)
tick=root:GetScript("OnUpdate");tick(root,.12)
assert(root:GetPoint(1)=="BOTTOMLEFT" and root:GetHeight()>28 and root:GetHeight()<240)
tick(root,.12)
assert(root:GetPoint(1)=="TOPLEFT" and down:IsShown() and collapse:IsShown())
local registry=Core.chatTransitions
Core.chatTransitions={}
click(down)
root:GetScript("OnUpdate")(root,.08)
local height=root:GetHeight()
click(down)
assert(root:GetHeight()==height and root:GetPoint(1)=="BOTTOMLEFT")
assert(collapse:IsShown() and down:IsShown(),"lost a direction during main restore")
local offset=select(5,root:GetPoint(1))+height
click(collapse)
assert(root:GetPoint(1)=="TOPLEFT" and math.abs(select(5,root:GetPoint(1))-offset)<.01,"General jumped edges")
root:GetScript("OnUpdate")(root,.12)
assert(math.abs(select(5,root:GetPoint(1))-((root.mainTopOffset or 0)+offset)/2)<.01)
assert(Core.chatTransitions[root])
Core:Dispatch(Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED,true,{sunderParent=root,HasFocus=function()return true end})
assert(not Core.chatTransitions[root],"automatic editor restore kept the collapse callback")
Core.chatTransitions=registry
assert(not host.minimized and not root:GetScript("OnUpdate") and root:GetHeight()==240)
click(maximize);Core.db.profile.frameWidth=600;Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameWidth"))
assert(not host.maximized and not Core.db.profile.mainChatRestore)
combat=true;root:GetScript("OnEvent")();assert(maximize.disabled and collapse.disabled and down.disabled)
combat=false;root:GetScript("OnEvent")();assert(not maximize.disabled and not collapse.disabled)
""")
print("Main dock controls passed: lock hit layer, collapse midpoints, maximize and exact restore, combat gating and native tab retention.")

# Exercise actual drag scripts with independent, scaled header geometry.
lua.execute((components/'DetachedChatDock.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute("""
local wm=Core.Components.WindowManager
assert(wm.BindGroupDrag,"window tabs have no drag adapter")
local ui=Core:GetModule("UIManager")
ui.dock.hovered=false
local source,target,nextTab={id="source"},{id="target"},{id="next"}
local header=CreateFrame("Frame",nil,UIParent)
header:SetSize(240,28)
function UIParent:GetEffectiveScale()return .5 end
local function tab(host,x)
 local button=CreateFrame("Button",nil,header)
 button.host=host
 button:SetWidth(80)
 function button:GetLeft()return x end
 return button
end
target.hubChrome=header
target.groupButtons={tab(target,100),tab(nextTab,180)}
target.tabGroup={active=target,members={target,nextTab}}
nextTab.tabGroup=target.tabGroup
function wm:GroupID(host)return host.id end
function wm:GroupHeader(host)return host.hubChrome end
function wm:GroupHosts()return {target} end
function wm:CanGroup(host)return not host.locked and not combat end
local joins,splits=0,0
function wm:JoinWindows(a,b,before,whole)
 assert(a==source and b==target and before==nextTab and not whole)
 joins=joins+1
 return true
end
function wm:SeparateTab(host,x,y)
 assert(host==source and x==800 and y==600)
 splits=splits+1
 return true
end
local b=tab(source,420)
b:SetParent(UIParent)
wm:BindGroupDrag(b,source)
local function start()
 mouseDown=true
 b:GetScript("OnDragStart")(b,"LeftButton")
 assert(wm.groupDragDriver:GetScript("OnUpdate"))
end
local function release()
 mouseDown=false
 b:GetScript("OnDragStop")(b,"LeftButton")
 assert(not wm.groupDragDriver:GetScript("OnUpdate") and not wm.groupDropHint:IsShown())
end
cursorX,cursorY,header.hovered=175,300,true
start()
assert(wm.groupDropHint.target==header and wm.groupDropHint.before==nextTab and joins==0)
assert(wm.groupDropHint.points.TOPLEFT.x==160,"insertion marker ignored header-to-parent scale")
release()
assert(joins==1 and splits==0)
-- Several unlocked windows can initially share a rectangle. Honor the
-- frontmost header regardless of host enumeration and never drop through it.
do
 local top=CreateFrame("Frame",nil,UIParent)
 local above={id="front",hubChrome=top}
 top.hovered=true;top:SetSize(240,28)
 top.level=header:GetFrameLevel()+8
 local hosts=wm.GroupHosts
 function wm:GroupHosts()return {target,above} end
 local chosen=wm:UpdateGroupDrop(source,true)
 assert(chosen and chosen.target==above,"drop targeted an obscured window")
 above.locked=true
 local rejected,blocked=wm:UpdateGroupDrop(source,true)
 assert(not rejected and blocked and not wm.groupDropHint:IsShown(),"dropped through a locked header")
 above.locked=nil
 function top:GetFrameStrata()return "LOW"end
 chosen=wm:UpdateGroupDrop(source,true)
 assert(chosen and chosen.target==target,"local level overrode window strata")
 function top:GetFrameStrata()return "MEDIUM"end
 local oldSecret=secret
 secret={}
 function top:GetFrameLevel()return secret end
 rejected,blocked=wm:UpdateGroupDrop(source,true)
 assert(not rejected and blocked,"unreadable stacking order was used")
 secret=oldSecret
 wm:ClearGroupDrop(source)
 wm.GroupHosts=hosts
end
start();header:Hide();release();header:Show()
start();target.locked=true;release();target.locked=nil
start();combat=true;release();combat=false
start();source.id="recycled";release();source.id="source"
start();local old=Core.db.profile;Core.db.profile={};release();Core.db.profile=old
start();target.id="recycled";wm.groupDragDriver:GetScript("OnUpdate")(wm.groupDragDriver);release();target.id="target"
start();header:Hide();wm.groupDragDriver:GetScript("OnUpdate")(wm.groupDragDriver);release();header:Show()
start();b:Hide();assert(not wm.groupDragDriver:GetScript("OnUpdate"));b:Show()
source.tabMinimized=true
wm:Settings("main").movementLocked=true
b:GetScript("OnDragStart")(b,"LeftButton")
assert(not wm.groupDragDriver:GetScript("OnUpdate"),"moved a room out of the locked main header")
wm:Settings("main").movementLocked=nil
source.tabMinimized=nil
assert(joins==1 and splits==0,"invalid drop changed window membership")
header.hovered,cursorX,cursorY=false,400,300
start();mouseDown=false
wm.groupDragDriver:GetScript("OnUpdate")(wm.groupDragDriver)
release()
assert(joins==1 and splits==1)
header.hovered,cursorX=true,175
local drop=wm:UpdateGroupDrop(source,true)
target.id="replacement"
assert(not wm:CommitGroupDrop(source,drop,true) and joins==1)
wm:ClearGroupDrop(source)
-- A docked native tab stays subscribed until release. A failed join
-- returns that same physical slot to General.
local detached,restored=0,0
local frame=CreateFrame("Frame","TestNativeDrag",UIParent)
frame.isDocked=true
local native={draggedFrame=frame,tab={chatFrame=frame},profile=Core.db.profile}
function wm:CanDetachGroupFrame(f)return f==frame and f.isDocked end
function wm:DetachGroupFrame(f)
 assert(f==frame)
 detached=detached+1
 f.isDocked=false
 return source
end
function wm:JoinWindows(a,b,before)
 assert(a==source and b==target and before==nextTab)
 return false
end
function wm:DockGroupFrame(host)
 assert(host==source)
 restored=restored+1
 frame.isDocked=true
end
drop=wm:UpdateGroupDrop(native,false)
assert(drop and detached==0)
assert(not wm:CommitGroupDrop(native,drop,false))
assert(detached==1 and restored==1 and frame.isDocked)
wm:ClearGroupDrop(native)
local dock=Mixin(CreateFrame("Frame",nil,UIParent),Core.Components.ChatDockMixin)
ui.dock=dock
dock:SetWidth(500)
dock.scrollFrame=CreateFrame("Frame",nil,dock)
dock.scrollFrame.child=CreateFrame("Frame",nil,dock.scrollFrame)
dock.insertHighlight=CreateFrame("Frame",nil,dock)
GENERAL_CHAT_DOCK.insertHighlight=dock.insertHighlight
local movable=tab(nil,275)
movable.chatFrame=frame
TestNativeDragTab=movable
function movable:StartMoving()end
function movable:StopMovingOrSizing()end
function movable:UnlockHighlight()end
function movable:LockHighlight()end
function dock:GetOrderedDockFrames()return {ChatFrame1,frame}end
function dock:LayoutDockedTabs(frames)
 assert(not (self.tabDrag and self.mainTabRanks),"mixed main order moved under the dragged tab")
 self.nativeTabFrames=frames
end
function dock:AutoScrollTabDrag()end
function dock:UpdateTabVisualStates()end
function dock:SaveTabOrder()error("native transfer wrote a stale dock order")end
Constants.ENV="retail"
local function move()
 mouseDown=true
 assert(dock:StartTabDrag(movable,"LeftButton"))
 mouseDown=false
 dock:StopTabDrag(movable)
 assert(not movable:GetScript("OnUpdate") and not dock.tabDrag and not wm.groupDropHint:IsShown())
end
move()
assert(detached==2 and restored==2)
header.hovered,dock.hovered=false,true
local reordered=false
function wm:ReorderMainTab(member)assert(member==frame);reordered=true;return true end
dock.mainTabRanks={}
move()
assert(reordered and detached==2)
dock.nativeTabFrames={frame}
dock.scrollFrame:SetWidth(100)
local clipped=wm:UpdateGroupDrop(source,false)
assert(clipped and not clipped.before,"clipped native tab accepted an insertion")
function wm:ReturnToMain(host,whole,before,explicit)
 assert(host==source and not whole and not before and explicit,"explicit end drop lost its insertion position")
 return true
end
assert(wm:CommitGroupDrop(source,clipped,false))
wm:ClearGroupDrop(source)
secret={}
cursorX=secret
reordered=false
move()
assert(not reordered and detached==2,"unavailable cursor coordinates triggered a drop")
cursorX=175
local function cancelNative()
 mouseDown=true
 assert(dock:StartTabDrag(movable,"LeftButton"))
 Core.db.char.nativeGroupSerials={TestNativeDrag=1}
 reordered=false
 dock:StopTabDrag(movable)
 assert(not reordered and detached==2 and not wm.groupDropHint:IsShown())
end
cancelNative()
combat=true
assert(dock:StartTabDrag(movable,"LeftButton") and not dock.tabDrag)
combat=false
local floating=Mixin(CreateFrame("Frame",nil,UIParent),Core.Components.DetachedChatDockMixin)
floating.tab,floating.collapseHost=movable,source
source.nativeHeader,source.tabGroup=floating,{active=source,members={source}}
frame.isDocked=false
function frame:IsMovable()return false end
function frame:IsProtected()return false end
function floating:QuickShow()end
function floating:UpdateAutomaticVisibility()end
local saved=0
function wm:GroupGeometryChanged()saved=saved+1 end
function FCF_SavePositionAndDimensions()saved=saved+1 end
mouseDown,dock.hovered=true,false
frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",80,-40)
assert(floating:StartWindowDrag(true))
frame:ClearAllPoints();frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",300,-80)
source.locked=true
floating.windowMoveDriver:GetScript("OnUpdate")()
assert(not floating.dragFrame and not frame.moving and saved==0 and select(4,frame:GetPoint(1))==80,
 "mid-drag lock moved a detached group")
source.locked=false
header.hovered=true
assert(floating:StartWindowDrag(true))
frame:ClearAllPoints();frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",310,-90)
floating.windowMoveDriver:GetScript("OnUpdate")()
assert(wm.groupDropHint.target==header)
header.hovered=false
floating:StopWindowDrag(true)
assert(saved==0 and select(4,frame:GetPoint(1))==80,"unacknowledged destination saved a native move")
assert(floating:StartWindowDrag(true))
source.id="new slot"
floating:StopWindowDrag(true)
assert(not floating.dragFrame and saved==0,"stale native slot committed a drag")
-- A protected frame cannot be stopped or reanchored after combat starts.
-- The independent driver must retire before any native write is attempted.
local driver=floating.windowMoveDriver
function driver:UnregisterEvent(event)self.events[event]=nil end
local stops,changes=0,0
function frame:IsProtected()return self.protected end
function frame:SetMovable(value)
 assert(not (self.protected and combat),"protected SetMovable during combat")
 self.movable=value
 changes=changes+1
end
function frame:StopMovingOrSizing()
 assert(not (self.protected and combat),"protected stop during combat")
 self.moving=false
 stops=stops+1
end
local function interrupt()
 frame.protected,header.hovered=true,true
 assert(floating:StartWindowDrag(true))
 frame:ClearAllPoints();frame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",360,-75)
 driver:GetScript("OnUpdate")()
 assert(frame.moving and wm.groupDropHint.target==header)
 combat=true
 driver:GetScript("OnUpdate")()
 assert(not driver:GetScript("OnUpdate") and not driver:IsVisible() and not wm.groupDropHint:IsShown())
 assert(not floating.dragFrame and not floating.windowMoveTarget and not frame.windowMoveStop)
 assert(driver.events.PLAYER_REGEN_ENABLED and driver:GetScript("OnEvent") and saved==0)
end
local function resume()
 combat=false
 driver:GetScript("OnEvent")(driver,"PLAYER_REGEN_ENABLED")
 assert(not driver.events.PLAYER_REGEN_ENABLED and not driver:GetScript("OnEvent"))
end
interrupt()
assert(stops==0 and frame.movable)
resume()
assert(stops==1 and not frame.movable and select(4,frame:GetPoint(1))==80 and saved==0)
interrupt()
source.id="reused during combat"
local held=changes
resume()
assert(stops==1 and changes==held and saved==0,"cleanup followed a replacement native slot")
frame.protected,header.hovered=false,false
assert(floating:StartWindowDrag(true))
floating:StopWindowDrag(true)
assert(stops==2 and saved==2 and not driver:GetScript("OnUpdate"),"ordinary detached move no longer saved")
""")
print("Window group drag passed: scaled insertion, release, stale identity, lock, combat, hide and tear-off.")
