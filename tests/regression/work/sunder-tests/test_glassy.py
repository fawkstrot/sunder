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
ChatFrame1=previousMain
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
testDock:SetTab({chatFrame = frame, SetParent = noop, SetFrameStrata = noop,SetFrameLevel=noop,
  ClearAllPoints = noop, SetPoint = function(self,point,anchor,relative,x,y)self.anchorY=y end})
assert(testDock.moverOverlay.shown and testDock.moverOverlay.parent == parent)
local controls=testDock.windowControls
assert(type(controls)=="table" and controls.search.actionKey=="search" and testDock.windowTitleInset==8 and not controls.move)
assert(testDock.windowActionWidth==8+22*#controls.buttons,"detached toolbar did not reserve space for search")
assert(testDock.tab.anchorY==0,"detached tab is offset from the title bar center")
local lock=testDock.windowControls.lock
lock.scripts.OnClick();assert(testDock:WindowSettings().movementLocked)
assert(not testDock:StartWindowDrag(),"native toolbar lock was ignored")
lock.scripts.OnClick();assert(not testDock:WindowSettings().movementLocked)
assert(Core.Components.WindowManager:CreateNativeHeader(testDock,{})==testDock.windowControls,"toolbar duplicated on reattach")
testDock:SetEditMode(false)
assert(not testDock.moverOverlay.shown)
''')
print(f'Lua 5.1 syntax passed for {len(files)} files; unified lock, overlays, dragging, and tab lifecycle checks passed.')
