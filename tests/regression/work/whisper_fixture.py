"""Shared native window and Whispers setup. No simulated conversations."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime
root=Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder'


def create_whispers():
    lua=LuaRuntime(unpack_returned_tuples=True)
    lua.execute('''
now, mouseDown, cursorX, cursorY = 10, true, 100, 100
function GetTime() return now end
function GetCursorPosition() return cursorX,cursorY end
function IsMouseButtonDown() return mouseDown end
function IsShiftKeyDown() return false end
function InCombatLockdown() return combat or false end
function UnitIsDND() return dnd or false end
function canaccessvalue(v) return v ~= secret end
function clone(t) if type(t) ~= "table" then return t end local o={};for k,v in pairs(t) do o[k]=clone(v) end;return o end
local methods={}
local function noop() end
for _,k in ipairs({"SetFrameStrata","SetFrameLevel","SetClampedToScreen","SetMovable","EnableMouse",
"RegisterForClicks","RegisterForDrag","SetNormalTexture","SetPushedTexture",
"SetHighlightTexture","SetColorTexture","SetVertexColor","SetTextColor","SetJustifyH","SetFontObject",
"SetTexture","EnableMouseWheel","AddLine","SetOwner"}) do methods[k]=noop end
function object(kind,name,parent)
  local o={kind=kind,name=name,parent=parent,shown=true,alpha=1,points={},scripts={},text=""}
  setmetatable(o,{__index=methods});return o
end
function CreateFrame(kind,name,parent) local f=object(kind,name,parent); if name then _G[name]=f end; return f end
function methods:GetName() return self.name end
function methods:RegisterEvent(event)self.events=self.events or {};self.events[event]=true end
function methods:SetToplevel() end
function methods:SetWordWrap() end
function methods:SetJustifyV(value)self.justifyV=value end
function methods:GetFont()return unpack(self.font or {"Fonts/FRIZQT__.TTF",12,""})end
function methods:SetFont(path,size,flags)self.font={path,size,flags};return true end
function methods:SetNormalFontObject(font) self.normalFont=font end
function methods:SetHighlightFontObject(font) self.highlightFont=font end
function methods:SetDisabledFontObject(font) self.disabledFont=font end
function methods:SetPushedTextOffset(x,y) self.pushedX,self.pushedY=x,y end
function methods:SetTextColor(...)self.textColor={...}end
function methods:GetTextColor()return unpack(self.textColor or {1,1,1,1})end
function methods:IsEnabled()return not self.disabled end
function methods:SetEnabled(value) self.disabled=not value;local f=self.scripts[value and "OnEnable" or "OnDisable"];if f then f(self) end end
function methods:Enable() self:SetEnabled(true) end
function methods:Disable() self:SetEnabled(false) end
function methods:SetVerticalScroll(value) self.verticalScroll=value end
function methods:GetVerticalScroll() return self.verticalScroll or 0 end
function methods:GetObjectType() return self.kind end
function methods:GetChildren() return end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent=p end
function methods:SetScript(k,fn) self.scripts[k]=fn end
function methods:GetScript(k) return self.scripts[k] end
function methods:HookScript(k,fn) local old=self.scripts[k];self.scripts[k]=function(...) if old then old(...) end;fn(...) end end
function methods:Show() local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:SetAlpha(v) self.alpha=v end
function methods:GetAlpha() return self.alpha end
function methods:IsMouseOver() return self.hovered or false end
function methods:GetFrameLevel() return 2 end
function methods:SetFrameStrata(value)self.strata=value end
function methods:GetFrameStrata()return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function methods:GetEffectiveScale() return 1 end
function methods:SetSize(w,h) local change=w~=self.width or h~=self.height;self.width,self.height=w,h;if change and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end end
function methods:SetWidth(w) self:SetSize(w,self:GetHeight()) end
function methods:SetHeight(h) self:SetSize(self:GetWidth(),h) end
function methods:GetWidth() return self.width or (self.parent and self.parent:GetWidth()) or 500 end
function methods:GetHeight()
  if self.height then return self.height end
  local parent=self.parent and self.parent:GetHeight() or 300
  local t,b=self.points.TOPLEFT,self.points.BOTTOMRIGHT
  return math.max(1,parent+(t and t.y or 0)-(b and b.y or 0))
end
function methods:SetClipsChildren(value) self.clipsChildren=value end
function methods:ClearAllPoints() self.points={} end
function methods:SetPoint(point,relative,rpoint,x,y)
  if type(relative)=="number" then x,y=relative,rpoint;relative=self.parent;rpoint=point end
  self.points[point]={relative=relative,rpoint=rpoint or point,x=x or 0,y=y or 0};self.firstPoint=point
end
function methods:GetPoint() local p=self.points[self.firstPoint] or {};return self.firstPoint or "CENTER",p.relative,p.rpoint or "CENTER",p.x or 0,p.y or 0 end
function methods:SetAllPoints(p) self.parent=p or self.parent end
function methods:GetLeft() return 100 end
function methods:GetTop() return 800 end
function methods:GetBottom() return self:GetTop()-self:GetHeight() end
function methods:GetRect() return self:GetLeft(),self:GetBottom(),self:GetWidth(),self:GetHeight() end
function methods:GetCenter() return 350,500 end
function methods:CreateTexture(_, layer)
  local texture = object("Texture",nil,self)
  if layer=="BACKGROUND" then
    self.backgroundRegions = self.backgroundRegions or {}
    table.insert(self.backgroundRegions, texture)
  end
  return texture
end
C_Texture={GetAtlasInfo=function(name) if name=="BonusChest-CircleGlow" then return {} end end}
function methods:SetAtlas(name,autoSize) self.atlas=name;self.autoSize=autoSize end
function methods:CreateFontString() return object("FontString",nil,self) end
function methods:GetFontString() if not self.fs then self.fs=self:CreateFontString() end;return self.fs end
function methods:SetText(t) self.text=t;if self.kind=="Button" then self:GetFontString():SetText(t) end end
function methods:GetText() return self.text end
function methods:GetHighlightTexture()
 if not self.highlightTexture then self.highlightTexture=self:CreateTexture() end
 return self.highlightTexture
end
function methods:SetVertexColor(...)self.tint={...}end
function methods:SetScrollChild(child) self.child=child end
function methods:SetHorizontalScroll(x) self.scroll=x end
function methods:GetHorizontalScroll() return self.scroll or 0 end
function methods:StartMoving() self.moving=true end
function methods:StopMovingOrSizing() self.moving=false end
function methods:HasFocus() return self.focus or false end
function methods:SetChatType(kind) self.inputType=kind end
function methods:SetStickyType(kind) self.stickyType=kind end
function methods:SetTellTarget(target) self.inputTarget=target end
function methods:IsProtected() return false end
UIParent=CreateFrame("Frame","UIParent");UIParent:SetSize(1920,1080)
GameTooltip=CreateFrame("GameTooltip")
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:IsOwned(owner) return self.owner==owner end
timers={}
C_Timer={After=function(_,fn) timers[#timers+1]=fn end,NewTicker=function(_,fn) return {fn=fn} end}
function drain() local safety=0;while #timers>0 do local q=timers;timers={};for _,fn in ipairs(q) do fn() end;safety=safety+1;assert(safety<20,"timer cycle") end end
W={hooks={}}
function W:SecureHook(name,fn) self.hooks[name]=fn end
ui={state={windows={}}}
config={Print=function(_,text) printMessage=text end}
eui={SkinWindow=function() end,IsActive=function() return false end,GetAccentColor=function() end}
Core={defaults={profile={}},Components={},features={},Libs={LSM={HashTable=function() return {} end,
Fetch=function(_,_,name) return name end}}, db={profile={editBoxAnchor={position="BELOW",yOfs=-2}},char={},global={}}}
fontAdapter={ResolvePath=function(_,_,selected) return selected and selected~="INHERIT" and selected or "Fonts/FRIZQT__.TTF" end,
 ApplyLabel=function(_,label,size,role)
  label:SetFont("Fonts/FRIZQT__.TTF",size,"")
  label.role=role
  return tostring(role)..":"..tostring(size)
 end,
 StyleMenu=function()end,StyleTree=function()end,StyleTooltip=function()end,
 CreateContextMenu=function(_,...) return MenuUtil.CreateContextMenu(...) end}
function Core:GetModule(name) return ({Whispers=W,UIManager=ui,Config=config,Ellesmere=eui,Fonts=fontAdapter})[name] end
callbacks={}
function Core.db.RegisterCallback(_,event,fn) callbacks[event]=fn end
function Core:RegisterFeature(id,spec) self.features[id]=spec end
function Core:Subscribe() end
function Core:Dispatch() end
Constants={DOCK_HEIGHT=28,DOCK_ROW_HEIGHT=22,EVENTS={UNLOCK_MOVER="unlock",LOCK_MOVER="lock",UPDATE_CONFIG="config"},
  ACTIONS={UpdateConfig=function(key) return "config",key end}}
vars={Core,Constants,{}}
ChatTypeInfo={WHISPER={id=1},BN_WHISPER={id=2},WHISPER_INFORM={id=3}}
filters={}
ChatFrameUtil={AddMessageEventFilter=function(event,fn) filters[event]=fn end,
SetLastActiveWindow=function(box) lastInput=box end,OpenChat=function(_,frame) repliedTo=frame end}
cvars={whisperMode="inline"}
C_CVar={GetCVar=function(k) return cvars[k] end,SetCVar=function(k,v) cvars[k]=v end}
function PlaySoundFile(path,channel) soundsPlayed=(soundsPlayed or 0)+1;lastSoundPath=path;return true end
GENERAL_CHAT_DOCK={DOCKED_CHAT_FRAMES={},selected={}}
function FCF_UnDockFrame(frame)
  frame.isDocked=false
  for i=#GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES,1,-1 do if GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[i]==frame then table.remove(GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES,i) end end
end
function FCF_DockFrame(frame,_,selected)
  frame.isDocked=true;GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[#GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES+1]=frame
  if selected then GENERAL_CHAT_DOCK.selected=frame end
end
function FCF_SelectDockFrame(frame) GENERAL_CHAT_DOCK.selected=frame end
function FCF_Close(frame)
  FCF_UnDockFrame(frame);frame.inUse=false
  ui.state.windows[frame:GetName()].active=false
  if W.hooks.FCF_Close then W.hooks.FCF_Close(frame) end
end
ui.container=CreateFrame("Frame",nil,UIParent);ui.container:SetSize(600,250)
ui.dock=CreateFrame("Frame",nil,ui.container)
ui.dock.scrollFrame=CreateFrame("ScrollFrame",nil,ui.dock)
ui.dock.scrollFrame.child=CreateFrame("Frame",nil,ui.dock.scrollFrame)
function ui.dock:UpdateTabOrder() end
function ui.dock:UpdateTabVisualStates() self.visualRefreshes=(self.visualRefreshes or 0)+1 end
''')
    lua.execute('Core:GetModule("Config").Pages={messages=function() return {args={section1={args={}}}} end}')
    for name in ['utils.lua','Components/WindowManager.lua','Components/RoomAccess.lua','Components/GroupTabs.lua','Components/GroupDrag.lua','Components/WindowGroups.lua','Components/NativeGroups.lua','Components/PeopleDivider.lua','Components/WindowSizing.lua','Components/WindowMatching.lua','Components/WindowPosition.lua','Components/ResizeHandle.lua','Modules/Whispers.lua','Modules/WhisperWorkspace.lua','Modules/WhisperHub.lua','Modules/WhispersOptions.lua','Modules/UIManager.lua']:
        lua.execute(root.joinpath(name).read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
    lua.execute('''
Core.db.profile.whispers=clone(Core.defaults.profile.whispers)
cfg=Core.db.profile.whispers
assert(cfg.mode=="hub", "fresh profiles must use the Whispers window")
assert(cfg.favoritesSeparate==nil,"retired separate Favorites setting returned")

cfg.mode="tabs" -- Exercise the explicitly selected legacy routing below.
cfg.idleWhisperAction="hide";cfg.hubMatchChat=false;cfg.singleRowHeader=false
-- This fixture exercises the legacy timed hide/minimize fallback. The
-- default whole-window idle opacity has its own coverage.
Core.Components.WindowManager:SetChatIdleDim("messages",false)
function ui:CreateDetachedLayout(window)
  local c=CreateFrame("Frame",nil,UIParent);c:SetSize(480,280)
  local dock=CreateFrame("Frame",nil,c)
  function dock:SetTab(tab) tab:SetParent(self) end
  dock:SetTab(window.tab)
  window.detachedLayout={container=c,dock=dock};return window.detachedLayout
end
function conversation(name,target,chatType)
  local frame=CreateFrame("ScrollingMessageFrame",name,UIParent)
  frame.inUse,frame.isTemporary,frame.isDocked,frame.chatType,frame.chatTarget=true,true,true,chatType or "WHISPER",target
  frame:SetSize(480,260)
  local tab=CreateFrame("Button",name.."Tab",ui.container)
  tab.Text=tab:GetFontString();tab.Text:SetText(tostring(target))
  function tab:SetUnreadCount(n) self.count=n end
  local edit=CreateFrame("EditBox",name.."EditBox",ui.container);edit:SetHeight(24)
  function edit:SetSunderParent(parent) self:SetParent(parent);self.sunderParent=parent end
  local smf=CreateFrame("Frame",nil,ui.container);smf.state={scrollAtBottom=true}
  function smf:SetLayout(parent,width,height,editBox) self:SetParent(parent);self.input=editBox;self.layoutWidth=width;self.layoutHeight=height end
  function smf:RefreshLayout() end
  function smf:SetSunderShown(shown) self:SetShown(shown) end
  function smf:UpdateAlwaysVisible() end
  frame.editBox=edit
  local window={active=true,chatFrame=frame,tab=tab,editBox=edit,slidingMessageFrame=smf}
  ui.state.windows[name]=window
  GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES[#GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES+1]=frame
  return frame,window
end
W:OnEnable()
''')
    return lua


def install_preview_widgets(lua):
    lua.execute(Path('work/FontableFrameMixin.lua').read_text(encoding='utf-8'))
    lua.execute('''
local methods=getmetatable(UIParent).__index
function methods:SetFading(value) self.fading=value end
function methods:SetMaxLines(value) self.maxLines=value end
function methods:Clear() self.rows={} end
function methods:AddMessage(text) self.rows=self.rows or {};self.rows[#self.rows+1]=text end
function methods:ScrollUp() end
function methods:ScrollDown() end
function GetServerTime() return 100000+now end
function date(_,time) return "["..time.."]" end
function CreateFont()
 return {CopyFontObject=function(self,source) assert(type(source)=="table");self.copied=true end,
 GetTextColor=function() return 1,1,1,1 end, SetJustifyH=function() end}
end
SunderMessageFont={GetFontObjectForAlphabet=function() return CreateFont() end}
local original=CreateFrame
function CreateFrame(kind,...)
 local frame=original(kind,...)
 if kind=="ScrollingMessageFrame" then
  for key,value in pairs(FontableFrameMixin) do frame[key]=value end
  frame.OnFontObjectUpdated=function(self) self:GetTextColor() end
 end
 return frame
end
''')
