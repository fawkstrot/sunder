from work.settings_fixture import settings_runtime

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
assert(table.concat(pages,",")=="Windows,Appearance,Messages,Visibility,Whispers,Guild,Party & Raid")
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
function FCF_StopAlertFlash()end
function IsShiftKeyDown()return shift end
function IsAltKeyDown()return alt end
function IsControlKeyDown()return control end
local accent={r=.2,g=.5,b=.8,a=1}
function Core:GetThemeColor() return accent end
Constants.COLORS={apache={r=.8,g=.6,b=.3}}
Constants.TEXT_RIGHT_PADDING=4
''')
source=(Path(os.environ['SUNDER_ADDON_ROOT']+'/Sunder/Components/ChatTab.lua')).read_text(encoding='utf-8')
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
assert(tab:GetWidth()<=102 and tab.Text:GetWidth()+tab.Text.points.LEFT.x+vars[2].TEXT_RIGHT_PADDING<=102,
 "detached title crossed the header actions")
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
local combat=makeTab(ChatFrame2);combat:UpdateTextLayout();assert(combat.titleIcon.texture:find("read.tga",1,true))
local wm=Core.Components.WindowManager
local oldCycle,oldModule=wm.CycleUnreadRooms,Core.GetModule
local cycles,selections,copies,drags=0,0,0,0
local available=true
function wm:CycleUnreadRooms()cycles=cycles+1;return available end
local dock={windowControls={},UpdateTabOrder=function()end,SaveSelectedTab=function()end}
function dock:GetScript(key)return function()drags=drags+1 end end
function Core:GetModule(name)
 if name=="UIManager" then return {SelectMessageInput=function()selections=selections+1 end} end
 if name=="ChatCopy" then return {Show=function()copies=copies+1 end} end
 if name=="Fonts" then return {StyleTooltip=function()end,ApplyLabel=function()end} end
 return oldModule(self,name)
end
local cursor=5
local function initTab(t)
 t.name=t.chatFrame:GetName().."Tab"
 t.subscriptions={}
 function t:SetPushedTextOffset()end
 function t.sunderHooks:IsHooked(_,key)return key~="OnClick" and key~="OnLeave" end
 function t.sunderHooks:SecureHookScript(owner,key,fn)owner:HookScript(key,fn)end
 function t:IsMouseOver(top,bottom,left,right)return cursor>=left and cursor<self:GetWidth()+right end
 t:Init({chatFrame=t.chatFrame},dock)
end
initTab(tab);initTab(combat)
local function click(t,button)t:GetScript("OnClick")(t,button or "LeftButton")end
click(tab)
assert(cycles==1 and selections==0,"General bubbles must cycle without reclaiming Enter")
available=false;click(tab);available=true
assert(cycles==2 and selections==1,"empty cycle must keep ordinary tab selection")
cursor=23;click(tab);cursor=5
shift=true;click(tab);shift=false
alt=true;click(tab);alt=false
control=true;click(tab);control=false
click(tab,"RightButton");click(combat)
Core.db.profile.chatTitleIcons=false;tab:UpdateTextLayout();click(tab)
assert(cycles==2 and selections==7 and copies==1,"ordinary tab actions changed")
Core.db.profile.chatTitleIcons=true;tab:UpdateTextLayout()
tab:GetScript("OnDragStart")(tab,"LeftButton");tab:GetScript("OnDragStop")(tab,"LeftButton")
assert(drags==2 and cycles==2)
local hint
function GameTooltip:AddLine(line)if line:find("unread",1,true)then hint=line end end
Core.db.profile.chatTabTooltips=true
tab:GetScript("OnEnter")(tab);assert(hint,"missing unread room hint")
GENERAL_CHAT_DOCK.selected=ChatFrame1
tab:GetScript("OnDoubleClick")(tab,"LeftButton")
available=false
tab:GetScript("OnDoubleClick")(tab,"LeftButton")
assert(cycles==4,"fast bubble clicks must stay on the shortcut after the last unread room")
Core.db.profile.chatTitleIconSize=18;tab:UpdateTextLayout()
cursor=21;click(tab);assert(cycles==5,"hit target lost the larger visible icon")
Core.db.profile.chatTitleIconSize=nil
wm.CycleUnreadRooms,Core.GetModule=oldCycle,oldModule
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
assert(not lock:IsShown() and ui.dock.windowActionWidth==8+3*25 and collapse:GetHeight()==24)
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
Core.GetModule=getModule;GENERAL_CHAT_DOCK.selected=selected
assert(not actions.Settings:IsShown() and not maximize:IsShown() and not actions.CollapseBottom:IsShown())
assert(actions.Windows.points.RIGHT.x>actions.Search.points.RIGHT.x and collapse.points.RIGHT.x>actions.Windows.points.RIGHT.x)
assert(commands["Lock position and size"])()
assert(lock:IsShown() and lock:GetWidth()==24 and lock.points.RIGHT.y==0 and ui.dock.windowActionWidth==8+4*25)
assert(host:HubSettings().movementLocked and lock.actionSelected and maximize.disabled and ui.mainResize.finished)
ui.dock:GetScript("OnDragStart")(ui.dock,"LeftButton");assert(not ui.moverFrame.dragging)
assert(not ui.mainResize:IsShown() and not ui.moverFrame.resizeHandle:IsShown())
click(maximize);assert(root:GetWidth()==515)
click(lock);assert(not maximize.disabled and not lock:IsShown())
commands={};click(actions.Windows)
assert(not commands["Maximize window"] and layout["Maximize window"] and layout["Collapse upward"] and layout["Collapse downward"])
ui.dock:SetWidth(100);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
click(actions.Windows)
assert(commands["Search messages"] and not actions.Search:IsShown(),"compact layout dropped Search")
ui.dock:SetWidth(515);Core.Components.WindowManager:ApplyNativeSurface(root,ui.dock)
assert(actions.Search:IsShown() and actions.Search:GetWidth()==24)
fonts.CreateContextMenu,MenuUtil=oldCreate,oldMenu
GENERAL_CHAT_DOCK.selected=ChatFrame2
click(collapse);local step=root:GetScript("OnUpdate")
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
assert(not down:IsShown() and collapse:IsShown())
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
assert(root:GetPoint(1)=="TOPLEFT" and down:IsShown() and not collapse:IsShown())
click(down);Core:Dispatch(Constants.EVENTS.EDIT_BOX_VISIBILITY_CHANGED,true,{sunderParent=root,HasFocus=function()return true end})
assert(not host.minimized and not root:GetScript("OnUpdate") and root:GetHeight()==240)
click(maximize);Core.db.profile.frameWidth=600;Core:Dispatch(Constants.ACTIONS.UpdateConfig("frameWidth"))
assert(not host.maximized and not Core.db.profile.mainChatRestore)
combat=true;root:GetScript("OnEvent")();assert(maximize.disabled and collapse.disabled and down.disabled)
combat=false;root:GetScript("OnEvent")();assert(not maximize.disabled and not collapse.disabled)
""")
print("Main dock controls passed: lock hit layer, collapse midpoints, maximize and exact restore, combat gating and native tab retention.")
