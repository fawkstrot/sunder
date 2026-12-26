from pathlib import Path
from lupa.lua51 import LuaRuntime

base = Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder'
lua = LuaRuntime(unpack_returned_tuples=True)
compile_lua = lua.eval('function(s,n) local f,e=loadstring(s,n); assert(f,e) end')
files = list(base.rglob('*.lua'))
for p in files: compile_lua(p.read_text(encoding='utf-8-sig'), str(p))
lua.execute('''
Core = {Components = {}, db = {profile = {chatAlwaysVisible = true}}}
Constants = {DOCK_HEIGHT = 28, DOCK_ROW_HEIGHT = 22, EVENTS = {}}
function Core:GetModule()return nil end
function MakeFrame()
 local f={scripts={}}
 function f:Show()self.shown=true end
 function f:Hide()self.shown=false end
 function f:SetScript(k,v)self.scripts[k]=v end
 return f
end
function CreateFrame(...) return MakeFrame(...) end
alt, combat, down, saves = false, false, true, 0
function IsAltKeyDown() return alt end
function InCombatLockdown() return combat end
function IsMouseButtonDown() return down end
function FCF_SavePositionAndDimensions(f) saves = saves + 1 end
''')
lua.execute(base.joinpath('Components/WindowManager.lua').read_text(), 'Sunder', lua.table_from([lua.globals().Core, lua.globals().Constants]))
lua.execute(base.joinpath('Components/RoomAccess.lua').read_text(encoding='utf-8'), 'Sunder', lua.table_from([lua.globals().Core, lua.globals().Constants]))
lua.execute(base.joinpath('Components/ResizeHandle.lua').read_text(), 'Sunder', lua.table_from([lua.globals().Core, lua.globals().Constants]))
lua.execute(base.joinpath('Components/DetachedChatDock.lua').read_text(), 'Sunder', lua.table_from([lua.globals().Core, lua.globals().Constants]))
lua.execute('''
local mixin = Core.Components.DetachedChatDockMixin
frame = {isLocked = true, moving = false, movable = false}
function frame:GetName()return "ChatFrame2"end
function frame:HookScript(key,fn)self.hooks=self.hooks or {};self.hooks[key]=fn end
function frame:SetClampedToScreen()end
function frame:IsProtected() return true end
function frame:IsMovable() return self.movable end
function frame:SetMovable(v) self.movable = v end
function frame:StartMoving() self.moving = true end
function frame:StopMovingOrSizing() self.moving = false end
dock = setmetatable({tab = {chatFrame = frame}, scripts = {}}, {__index = mixin})
function dock:QuickShow() end
function dock:UpdateMoverBounds() end
function dock:SetScript(k,v) self.scripts[k] = v end
dock.moverOverlay = dock
Core.db.char={}
Core.Components.WindowManager:Settings('ChatFrame2').movementLocked=true
function dock:SetShown(v) self.shown = v end
assert(not dock:StartWindowDrag(), 'locked window moved without Alt')
alt = true
assert(not dock:StartWindowDrag(), 'Alt bypassed edit lock')
Core.Components.WindowManager:Settings("ChatFrame2").movementLocked=false
dock:SetEditMode(true)
assert(dock.shown, 'edit overlay missing')
local positionChanges=0
local function changed() positionChanges=positionChanges+1 end
local inspector={inspector={mode="position"},WindowGeometryChanged=changed}
local previousModule=Core.GetModule
function Core:GetModule(name) if name=="Config" then return inspector end end
assert(dock:StartWindowDrag() and frame.moving)
down = false
dock.windowMoveDriver.scripts.OnUpdate()
assert(not frame.moving and not frame.movable and saves == 1)
dock:StopWindowDrag()
assert(saves == 1, 'double save')
assert(positionChanges==1,"native drag did not refresh the position inspector once")
Core.GetModule=previousModule
dock:SetEditMode(false)
assert(not dock.shown and dock:StartWindowDrag(),"header drag required edit mode")
dock:StopWindowDrag();saves=saves-1
dock:SetEditMode(true)
combat = true
assert(not dock:StartWindowDrag(), 'protected frame moved in combat')
combat = false
frame.isDocked = true
assert(not dock:StartWindowDrag(), 'docked frame moved')
frame.isDocked = false
frame.isTemporary = true
assert(dock:StartWindowDrag())
dock:StopWindowDrag()
assert(saves == 1, 'temporary window persisted as permanent')
''')
tab_source = base.joinpath('Components/ChatTab.lua').read_text()
handlers = tab_source[tab_source.index('  -- Pooled temporary tabs'):tab_source.index('  -- Override context menu')]
lua.execute('''
nativeStarts, nativeStops, reordered = 0, 0, 0
self = {scripts = {}}
function self:GetScript(k) return self.scripts[k] end
function self:SetScript(k,v) self.scripts[k] = v end
function self:RegisterForDrag() end
function self:HookScript(key,fn)
  local original=self.scripts[key]
  self.scripts[key]=function(...)original(...);fn(...)end
end
function self:IsSelected()return self.selected end
function IsControlKeyDown()return ctrl end
function IsShiftKeyDown()return shift end
nativeDouble=0
self.scripts.OnDoubleClick=function()nativeDouble=nativeDouble+1 end
function self:GetParent() return self.parent end
self.parent = dock
self.chatFrame = frame
self.scripts.OnDragStart = function() nativeStarts = nativeStarts + 1 end
self.scripts.OnDragStop = function() nativeStops = nativeStops + 1 end
GameTooltip = {IsOwned = function() return false end}
local header = dock
dock = {StartTabDrag = function() return false end,
        StopTabDrag = function() reordered = reordered + 1 end}
''')
lua.execute(handlers)
lua.execute(handlers)  # Reinitialization must not recursively capture wrappers.
lua.execute('''
alt = false
self.scripts.OnDragStart(self, "LeftButton")
self.scripts.OnDragStop(self, "LeftButton")
assert(nativeStarts == 0 and nativeStops == 0, 'detached tab used native dragging')
alt = true
self.scripts.OnDragStart(self, "LeftButton")
self.parent.windowMoveDriver.scripts.OnUpdate() -- Mouse release can be observed before OnDragStop.
self.scripts.OnDragStop(self, "LeftButton")
assert(nativeStops == 0, 'Alt drag called native docking stop')
dock.tabDrag = {tab = self}
self.scripts.OnDragStop(self, "LeftButton")
assert(reordered == 1 and nativeStops == 0)
dock.tabDrag=nil
frame.isDocked=true
local prefs=Core.Components.WindowManager:Settings("main")
prefs.movementLocked=true
self.scripts.OnDragStart(self,"LeftButton");self.scripts.OnDragStop(self,"LeftButton")
assert(nativeStarts==0 and nativeStops==0 and reordered==1,"locked docked tab fell through to native drag")
prefs.movementLocked=false
self.scripts.OnDragStart(self,"LeftButton");self.scripts.OnDragStop(self,"LeftButton")
assert(nativeStarts==1 and nativeStops==1)
local previousMain=ChatFrame1;ChatFrame1=frame
local mainStarts,mainStops=0,0
dock.windowControls={}
local titleScripts={OnDragStart=function()mainStarts=mainStarts+1 end,OnDragStop=function()mainStops=mainStops+1 end}
function dock:GetScript(key)return titleScripts[key]end
self.scripts.OnDragStart(self,"LeftButton");self.scripts.OnDragStop(self,"LeftButton")
assert(mainStarts==1 and mainStops==1 and nativeStarts==1 and nativeStops==1,"General title did not move its window")
local previousModule=Core.GetModule
local toggles=0
local manager={mainControls={},ToggleMainMaximized=function()toggles=toggles+1 end}
function manager:GetChatWindow()return self.window end
manager.window={tab=self}
function Core:GetModule(name)if name=="UIManager" then return manager end end
local double=self.scripts.OnDoubleClick
self.selected=true
alt=false
double(self,"LeftButton");double(self,"LeftButton")
assert(toggles==2 and nativeDouble==2,"General double click must toggle once and keep native callbacks")
double(self,"RightButton")
ctrl=true;double(self,"LeftButton");ctrl=false
shift=true;double(self,"LeftButton");shift=false
alt=true;double(self,"LeftButton");alt=false
combat=true;double(self,"LeftButton");combat=false
prefs.movementLocked=true;double(self,"LeftButton");prefs.movementLocked=false
self.selected=false;double(self,"LeftButton");self.selected=true
frame.isDocked=false;double(self,"LeftButton");frame.isDocked=true
ChatFrame1=previousMain
double(self,"LeftButton")
ChatFrame1=frame;manager.window=nil;double(self,"LeftButton");ChatFrame1=previousMain
assert(toggles==2 and nativeDouble==12,"modified, unavailable or secondary tab toggled General")
Core.GetModule=previousModule
nativeStarts,nativeStops=0,0
frame.isDocked=false
''')
lua.execute('''
-- Lock while the mouse is still held: stop, save, and remove the overlay.
frame.isTemporary = false
down = true
local header = self.parent
header:SetEditMode(true)
assert(header:StartWindowDrag())
local before = saves
header:SetEditMode(false)
assert(not frame.moving and not header.shown and saves == before + 1)
self.scripts.OnDragStart(self, "LeftButton")
self.scripts.OnDragStop(self, "LeftButton")
assert(not frame.moving and nativeStarts == 0 and nativeStops == 0)

-- Exercise the real overlay constructor with frame/texture stubs.
local function noop() end
function MakeFrame(_, _, parent)
  local o = {scripts = {}, parent = parent}
  setmetatable(o, {__index = function(_, key)
    if key == "resizeState" or key=="dragFrame" or key=="windowControls" or key=="roomResize" or key=="scrollFrame" or key=="settings" or key=="dock" or key=="windowSurface" then return nil end
    if key == "GetFrameLevel" then return function() return 2 end end
    if key == "GetHighlightTexture" then return function()return setmetatable({}, {__index=function()return noop end})end end
    if key == "CreateTexture" then return function() return setmetatable({}, {__index = function() return noop end}) end end
    if key:match("^[A-Z]") then return noop end
  end})
  function o:SetScript(k,v) self.scripts[k] = v end
  function o:SetEnabled(value) self.enabled = value end
  function o:RegisterEvent(event)
    self.events=self.events or {};self.events[event]=true
  end
  function o:IsShown() return self.shown ~= false end
  function o:SetSize(w,h) self.width,self.height=w,h end
  function o:GetWidth() return self.width or 0 end
  function o:Hide() self.shown = false end
  function o:SetShown(v) self.shown = v end
  return o
end

local parent = {GetFrameLevel = function() return 2 end, GetFrameStrata=function()return "MEDIUM"end}
local testDock=MakeFrame("Frame",nil,parent)
for k,v in pairs(Core.Components.DetachedChatDockMixin)do testDock[k]=v end
testDock.UpdateMoverBounds=function()end
Core.sunderMoverUnlocked = true
testDock:CreateMoverOverlay(parent)
testDock.width=400
function IsBuiltinChatWindow(f)return f==frame end
testDock:SetTab({chatFrame = frame, SetParent = noop, SetFrameStrata = noop,SetFrameLevel=noop,
  ClearAllPoints = noop, SetPoint = function(self,point,anchor,relative,x,y)self.anchorY=y end})
assert(testDock.moverOverlay.shown and testDock.moverOverlay.parent == parent)
local controls=testDock.windowControls
assert(type(controls)=="table" and controls.search.actionKey=="search" and testDock.windowTitleInset==8 and not controls.move)
local close=controls.close
local source=close.windowHost.nativeSource
assert(source()==frame and controls.menu:IsShown() and not controls.lock:IsShown())
assert(not close:IsShown() and not close.windowAvailable(),"builtin tab exposed Close")
local function checkWidth()
  local count=0
  for _,button in ipairs(controls.buttons)do if button:IsShown()then count=count+1 end end
  assert(testDock.windowActionWidth==8+25*count,"detached toolbar did not reserve visible actions")
end
checkWidth()
local popped,closed=0,0
function FCF_PopInWindow(f)assert(f==testDock.tab.chatFrame);popped=popped+1 end
function FCF_Close(f)assert(f==testDock.tab.chatFrame);closed=closed+1 end
close.scripts.OnClick()
local custom={GetName=function()return "ChatFrame5"end}
testDock.tab.chatFrame=custom
controls.fitMainActions()
assert(source()==custom and not close:IsShown() and controls.dock:IsShown() and close.windowAvailable() and close.windowEnabled())
checkWidth()
close.scripts.OnClick()
custom.isTemporary=true;custom.chatType="BN_WHISPER";close.scripts.OnClick()
custom.chatType="OTHER";close.scripts.OnClick()
assert(close.events and close.events.PLAYER_REGEN_DISABLED and close.events.PLAYER_REGEN_ENABLED)
combat=true;close.scripts.OnEvent(close,"PLAYER_REGEN_DISABLED")
assert(not close.windowEnabled() and close.enabled==false);close.scripts.OnClick()
combat=false;close.scripts.OnEvent(close,"PLAYER_REGEN_ENABLED")
assert(close.enabled==true and close.windowCommand,"leaving combat left the detached close disabled")
close.scripts.OnMouseDown(close,"LeftButton")
testDock.tab.chatFrame={GetName=function()return "ChatFrame6"end}
close.scripts.OnMouseUp(close,"LeftButton");close.scripts.OnClick(close)
assert(popped==2,"a pressed action closed the wrong replacement tab")
testDock.tab.chatFrame=custom
custom.isDocked=true;assert(not close.windowAvailable());close.scripts.OnClick();custom.isDocked=false
testDock:WindowSettings().movementLocked=true
controls.fitMainActions()
assert(controls.lock:IsShown() and not close:IsShown())
checkWidth()
close.scripts.OnClick()
testDock:WindowSettings().movementLocked=false
FCF_Close=nil;assert(not close.windowAvailable());close.scripts.OnClick()
assert(popped==2 and closed==1,"native Close did not guard or dispatch the correct frame")
testDock.tab.chatFrame=frame
controls.fitMainActions()
assert(testDock.tab.anchorY==0,"detached tab is offset from the title bar center")
local lock=testDock.windowControls.lock
lock.scripts.OnClick();assert(testDock:WindowSettings().movementLocked)
assert(not testDock:StartWindowDrag(),"native toolbar lock was ignored")
lock.scripts.OnClick();assert(not testDock:WindowSettings().movementLocked)
assert(Core.Components.WindowManager:CreateNativeHeader(testDock,{})==testDock.windowControls,"toolbar duplicated on reattach")
testDock:SetEditMode(false)
assert(not testDock.moverOverlay.shown)

-- The native Combat Log keeps its full height and selected frame throughout.
local host=close.windowHost
local up,downward=host.hubActionButtons.CollapseTop,host.hubActionButtons.CollapseBottom
assert(up and downward and up:IsShown() and downward:IsShown() and not host.isMainHeader and not host.hubActionButtons.Maximize)
local wm=Core.Components.WindowManager
local oldModule,oldSubscribe,oldDefaults=Core.GetModule,Core.Subscribe,Core.defaults
local root=MakeFrame()
root.height=228
function root:GetHeight()return self.height end
function root:SetHeight(value)self.height=value;self.scripts.OnSizeChanged()end
function root:HookScript(name,callback)self.scripts[name]=callback end
function root:SetClipsChildren(value)self.clipped=value end
function root:ClearAllPoints()self.first=nil end
function root:SetPoint(point,target,relative,x,y)
  assert(target==frame);self.first=self.first or point;self.last=point;self.anchorY=y
end
function testDock:GetParent()return root end
function frame:GetHeight()return 200 end
local logBar={sunderParent=root,UpdateVisibility=function(self)self.hidden=root.mainBodyClipped end}
local ui={combatLogBar=logBar}
function Core:GetModule(name)if name=="UIManager" then return ui end end
Core.defaults={profile={}}
Core.Subscribe=noop
wm:RegisterNativeSurface(root,testDock)
local body=root.windowSurface.bodyFrame
function body:SetHeight(height)self.height=height end
function root.windowSurface.body:SetColorTexture(_,_,_,alpha)body.alpha=alpha end
local editor={sunderParent=root,ClearFocus=function(self)self.cleared=true end}
function GetCurrentKeyBoardFocus()return editor end
Core.chatTransitions={}
combat=true
controls.scripts.OnEvent(controls,"PLAYER_REGEN_DISABLED")
assert(up.enabled==false and downward.enabled==false)
up.scripts.OnClick(up)
assert(not host.minimized)
combat=false
controls.scripts.OnEvent(controls,"PLAYER_REGEN_ENABLED")
assert(up.enabled and downward.enabled)
for _,b in ipairs({up,downward})do
  b.scripts.OnClick(b)
  assert(host.minimized and root.clipped and body:IsShown() and not testDock.roomResize:IsShown() and logBar.hidden)
  assert(root.first==(b==up and "TOPLEFT" or "BOTTOMLEFT"))
  root.scripts.OnUpdate(root,.12)
  assert(root.height==128 and body:IsShown() and body.height==100 and frame:GetHeight()==200)
  root.scripts.OnUpdate(root,.12)
  assert(root.height==28 and not body:IsShown() and b:IsShown() and up:IsShown()~=downward:IsShown())
  assert(b.actionKey==(b==up and "collapse-down" or "collapse-up"))
  b.scripts.OnClick(b)
  root.scripts.OnUpdate(root,.12)
  assert(root.height==128 and body:IsShown() and body.height==100 and body.alpha==.425 and root.clipped)
  root.scripts.OnUpdate(root,.12)
  assert(not host.minimized and not root.clipped and root.height==228 and not logBar.hidden)
  assert(root.first=="TOPLEFT" and root.last=="BOTTOMRIGHT" and testDock.roomResize:IsShown())
  assert(up:IsShown() and downward:IsShown())
end
assert(editor.cleared)
-- Recovery re-applies the active native tab's fold before the next draw.
for _,edge in ipairs({"TOP","BOTTOM"}) do
  testDock:SetDetachedMinimized(true,edge,true)
  assert(root.height==28 and root.mainBodyHidden and not body:IsShown()
    and not root.scripts.OnUpdate and not Core.chatTransitions[root],
    "instant group recovery exposed a "..root.height.."-unit shell on "..edge)
  assert(root.first==edge.."LEFT" and frame:GetHeight()==200 and root.clipped)
  local restore=edge=="TOP" and up or downward
  restore.scripts.OnClick(restore)
  root.scripts.OnUpdate(root,.24)
  assert(root.first=="TOPLEFT" and root.last=="BOTTOMRIGHT" and not root.clipped)
end
editor.sunderParent=nil;editor.cleared=nil
up.scripts.OnClick(up)
root.scripts.OnUpdate(root,.12)
up.scripts.OnClick(up)
root.scripts.OnUpdate(root,.12)
assert(root.height==178 and not host.minimized)
downward.scripts.OnClick(downward)
assert(host.collapsedEdge=="BOTTOM" and root.first=="BOTTOMLEFT")
assert(root.anchorY==50,"switching edges moved the visible Combat Log")
root.scripts.OnUpdate(root,.12)
assert(root.height==103 and root.anchorY==25,"the opposite edge must approach its new anchor")
downward.scripts.OnClick(downward)
assert(root.height==103 and root.anchorY==25,"second reversal lost the drawn offset")
root.scripts.OnUpdate(root,.12)
assert(root.height==165.5 and root.anchorY==12.5)
frame.isDocked=true
testDock:ResetDetachedCollapse()
assert(not editor.cleared and not root.clipped and not root.scripts.OnUpdate and not Core.chatTransitions[root])
frame.isDocked=false
Core.GetModule,Core.Subscribe,Core.defaults=oldModule,oldSubscribe,oldDefaults
GetCurrentKeyBoardFocus=nil
''')
print(f'Lua 5.1 syntax passed for {len(files)} files; unified lock, overlays, dragging, and tab lifecycle checks passed.')

# A detached chat window must keep its live native owner while only the
# presentation is parked. Grouping never creates another native dock.
groups = LuaRuntime(unpack_returned_tuples=True)
groups.execute("""
Core={Components={WindowManager={}},db={profile={tabUnreadCount=true}}}
Constants={DOCK_HEIGHT=28}
WM=Core.Components.WindowManager
function InCombatLockdown() return combat end
function WM:GetChatRoom() end
function WM:Settings(key) return {movementLocked=locked==key} end
function WM:CanMove(settings) return not settings.movementLocked end
function WM:IsOpenDetachedWindow(w) return w.active and not w.chatFrame.isDocked end
function WM:ClampNativeWindowSize(w,h) return w,h end
function WM:NativeCombatBlocked() return false end
function WM:IsParked(h) return h.tabGroup and h.tabGroup.active~=h end
function WM:GroupRefresh() refreshed=true end
function WM:ApplyNativeWindowMinimums() end
function WM:RemoveGroupMember(h) h.tabGroup=nil end
function WM:ForgetGroupID(id)forgotten=id end
function WM:ScheduleGroupRestore() end
function MakeNative(id)
  local f={isDocked=true}
  function f:GetName() return "ChatFrame"..id end
  function f:GetID() return id end
  function f:GetEffectiveScale() return 2 end
  function f:GetWidth() return self.width or 350 end
  function f:GetHeight() return self.height or 200 end
  function f:SetSize(w,h) self.width,self.height=w,h end
  function f:ClearAllPoints() self.cleared=true end
  function f:SetPoint(anchor,parent,relative,x,y) self.x,self.y=x,y end
  _G[f:GetName()]=f
  return f
end
UIParent={GetEffectiveScale=function()return 1 end}
ChatFrame1=MakeNative(1)
local f=MakeNative(2)
local tab={chatFrame=f,Text={GetText=function()return 'Combat Log' end}}
ChatFrame2Tab=tab
function tab:SetUnreadCount(n) self.sunderUnreadCount=n end
function tab:Show()self.hidden=false end
function tab:Hide()self.hidden=true end
function tab:IsShown()return not self.hidden end
function tab:SetShown(v)self.hidden=not v end
local root={GetWidth=function()return 720 end,GetHeight=function()return 428 end}
function root:ClearAllPoints()self.anchors={} end
function root:SetPoint(point,parent,relative,x,y)
  assert(parent==f and relative==point)
  self.anchors[point]=y or 0
end
function root:IsShown()return true end
function root:IsVisible()return true end
local dock={tab=tab,GetParent=function()return root end}
function tab:GetParent()return dock end
host={nativeHeader=dock,nativeSource=function()return f end}
dock.collapseHost=host
local smf={chatFrame=f,detachedContainer=root,GetParent=function()return root end}
window={active=true,chatFrame=f,tab=tab,slidingMessageFrame=smf,detachedLayout={container=root,dock=dock}}
tab.slidingMessageFrame=smf
ui={state={windows={ChatFrame2=window}}}
function ui:GetChatWindow(frame) if frame==f and window.active then return window end end
function ui:RefreshChatFrameLayout(frame) assert(frame==f) end
function ui:RefreshDetachedLayoutSize(w,x,y) assert(w==window) end
function WM:ForgetWindowSize() end
function ui:ScheduleChatFrameLayout()end
function FCF_SelectDockFrame(frame)selectedDock=frame end
function ui:SelectMessageInput(frame)self.input=frame end
UIManager=ui
window.editBox={sunderParent=root,text="draft",cursor=3,shown=true}
function window.editBox:GetText()return self.text end
function window.editBox:SetText(t)self.text=t end
function window.editBox:GetCursorPosition()return self.cursor end
function window.editBox:SetCursorPosition(c)self.cursor=c end
function window.editBox:IsShown()return self.shown end
function window.editBox:Hide()self.shown=false end
function ui:GetLayoutEditBox(w)return w.editBox end
ChatFrameUtil={GetActiveWindow=function()return window.editBox end,
  DeactivateChat=function(input)input:SetText("");input:SetCursorPosition(0)end}
function Core:GetModule(name)
  if name=='UIManager' then return ui end
  if name=='Whispers' then return {records={},IsWhisper=function()return false end} end
end
function FCF_GetChatWindowInfo(id) return "Combat Log",nil,nil,nil,nil,nil,true end
function FCF_UnDockFrame(frame) assert(frame==f) frame.isDocked=nil end
function FCF_DockFrame(frame) assert(frame==f) frame.isDocked=true end
function FCF_SetLocked() end
""")
ui_source = base.joinpath('Modules/UIManager.lua').read_text()
groups.execute(ui_source[ui_source.index('local function readable(value)'):
                         ui_source.index('-- Keep the native receiver and selected dock frame intact.')])
groups.execute(ui_source[ui_source.index('function UIManager:DockWindow('):
                         ui_source.index('function UIManager:CreateChatWindow(')])
groups.execute(base.joinpath('Components/NativeGroups.lua').read_text(), 'Sunder',
               groups.table_from([groups.globals().Core, groups.globals().Constants, groups.eval('{chatWindowLabel=function(f)return _G[f:GetName().."Tab"].Text:GetText() end}')]))
groups.execute("""
assert(WM:GroupFrameID(ChatFrame1)=="native:ChatFrame1:0" and not WM:CanDetachGroupFrame(ChatFrame1))
combat=true
assert(not WM:DetachGroupFrame(ChatFrame2))
combat=false
locked="main"
assert(not WM:CanDetachGroupFrame(ChatFrame2))
locked=nil
assert(WM:DetachGroupFrame(ChatFrame2)==host)
assert(WM:NativeGroupHosts()[1]==host and WM:NativeGroupID(host))
assert(WM:NativeGroupInfo(host).label=="Combat Log")
assert(WM:PlaceGroupFrame(host,{left=80,top=600,width=720,height=428}))
assert(ChatFrame2.x==40 and ChatFrame2.y==286 and ChatFrame2.width==360 and ChatFrame2.height==200)
local anchors=window.detachedLayout.container.anchors
assert(anchors.TOPLEFT==28 and anchors.BOTTOMRIGHT==0,"detached shell still anchored to its former dock")
host.tabGroup={active={}}
local owner={host=host,SetID=function(self,id)self.id=id end}
function FCF_Tab_OnClick(button,mouse)menuOwner=button;menuMouse=mouse end
WM:ClickNativeGroupTab(host,owner,"RightButton")
assert(menuOwner==owner and menuOwner.id==2 and menuMouse=="RightButton")
menuOwner=nil
combat=true
WM:ClickNativeGroupTab(host,owner,"RightButton")
assert(not menuOwner,"combat forwarded a native movable menu")
combat=false
WM:SetNativeGroupTabs(host,true)
assert(window.tab.hidden)
WM:ParkGroupFrame(host,true)
assert(not window.editBox.shown and window.editBox.text=="draft" and window.editBox.cursor==3 and not ui.input)
host.tabGroup.active=host
WM:ParkGroupFrame(host,false)
assert(not ui.input)
WM:ReadGroupFrame(host)
assert(ui.input==ChatFrame2)
host.tabGroup=nil
WM:SetNativeGroupTabs(host,false)
assert(not window.tab.hidden)
window.tab.chatFrame=ChatFrame1
assert(not WM:NativeGroupValid(host) and not WM:DockGroupFrame(host))
window.tab.chatFrame=ChatFrame2
assert(WM:DockGroupFrame(host) and ChatFrame2.isDocked)
assert(not selectedDock,"returning a group selected a background tab")
assert(not WM:NativeGroupValid(host))
""")

# A native tab can start life parked before it ever draws grouped controls.
groups.execute("ChatTabMixin={}")
groups.execute(tab_source[tab_source.index('function ChatTabMixin:AddUnreadMessage()'):
                          tab_source.index('function ChatTabMixin:UpdateVisualState()')])
groups.execute("""
local tab=window.tab
tab.AddUnreadMessage=ChatTabMixin.AddUnreadMessage
tab.IsSelected=ChatTabMixin.IsSelected
ChatFrame2.isDocked=false
SELECTED_CHAT_FRAME=ChatFrame2
host.tabGroup={active={}}
WM:ParkGroupFrame(host,true)
tab:AddUnreadMessage()
assert(tab.sunderUnreadCount==1,"parked native tab lost unread")
host.tabGroup.active=host
WM:ParkGroupFrame(host,false)
WM:ReadGroupFrame(host)
tab:AddUnreadMessage()
assert(tab.sunderUnreadCount==0,"visible native tab accrued unread")
host.tabGroup=nil
ChatFrame3,ChatFrame3Tab=MakeNative(3),tab
ChatFrame3.isDocked=false
function host.nativeSource()return ChatFrame3 end
window.chatFrame,tab.chatFrame,window.slidingMessageFrame.chatFrame=ChatFrame3,ChatFrame3,ChatFrame3
function ui:GetChatWindow(f)if f==ChatFrame3 then return window end end
local old=assert(WM:NativeGroupID(host))
Core.db.char={}
WM:CloseNativeGroupFrame(window.chatFrame)
assert(forgotten==old and assert(WM:NativeGroupID(host))~=old,"reused native slot kept stale saved identity")
""")

# Forever's IM OnHide runs synchronously when a presentation ancestor is
# hidden. The active native editor must already have yielded by then.
groups.execute(ui_source[ui_source.index('function UIManager:ReleaseMessageInput('):
                         ui_source.index('function UIManager:DockWindow(')])
group_source = base.joinpath('Components/WindowGroups.lua').read_text()
groups.execute('Manager=WM\n' + group_source[group_source.index('local function park(host,'):
                                          group_source.index('local function expand(host)')] + '\nparkWindow=park')
groups.execute("""
local input,root=window.editBox,window.detachedLayout.container
local active
function WM:GroupRoot(h)return h.nativeHeader:GetParent() end
WM.groupParking={}
function root:GetParent()return self.parent or UIParent end
function input:HasFocus()return active==self end
function ChatFrameUtil.GetActiveWindow()return active end
function ChatFrameUtil.DeactivateChat(editor)
  active=nil
  editor:SetText("")
  editor:SetCursorPosition(0)
end
local function nativeOnHide()
  if active==input then ChatFrameUtil.DeactivateChat(input) end
end
function root:SetParent(parent)
  self.parent=parent
  if parent==WM.groupParking then nativeOnHide() end
end
function FCF_DockFrame(frame)
  nativeOnHide()
  frame.isDocked=true
end
function ui:RefreshChatFrameLayout(frame) assert(frame==ChatFrame3) end
local function startIM(text)
  active,input.shown,input.text,input.cursor=input,true,text,2
  ui.inputFrame=window.chatFrame
end
startIM("parked draft")
host.tabGroup={active={}}
parkWindow(host,true)
assert(input.text=="parked draft" and input.cursor==2 and not active,"native OnHide cleared the parked IM draft")
host.tabGroup.active=host
parkWindow(host,false)
startIM("returned draft")
assert(WM:DockGroupFrame(host))
assert(input.text=="returned draft" and input.cursor==2 and not active,"native OnHide cleared the redocked IM draft")
assert(not ui.inputFrame and not selectedDock,"passive docking retained invisible input ownership")

-- A room can own the active reply from a different native editor.
local room={selected=ChatFrame3,hub=root}
function WM:GroupRoot(h)return h.hub end
function ui:GetLayoutEditBox(w)return w.replyEditBox or w.editBox end
window.replyEditBox,window.editBox=input,{text="unrelated"}
startIM("room draft")
parkWindow(room,true)
assert(input.text=="room draft" and input.cursor==2 and not active,"native OnHide cleared the room draft")
assert(not ui.inputFrame and window.editBox.text=="unrelated","parking a room changed an unrelated draft")
""")
