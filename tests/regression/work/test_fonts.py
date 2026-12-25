"""Actual shared typography: cascade, families, native menu pools and bubble ownership."""
import os
from pathlib import Path
from lupa.lua51 import LuaRuntime
lua=LuaRuntime(unpack_returned_tuples=True)
lua.execute(r'''
F={};E={}; subscriptions={};timers={};hooks={}
profile={font="Saved",messageFont="Message",tabFont="",editBoxFont="",messageFontSize=13,tabFontSize=13,editBoxFontSize=13,messageLeading=2,bubbleFontSize=15}
media={Saved="saved.ttf",Message="message.ttf",Menu="menu.ttf",Bubble="bubble.ttf"}
Core={Components={},db={profile=profile},Libs={LSM={Fetch=function(_,_,name) return media[name] end}}}
function Core.Libs.LSM.RegisterCallback(_,event,fn)hooks[event]=fn end
function Core:GetModule(name) if name=="Fonts" then return F elseif name=="Ellesmere" then return E else return {RefreshHubStyle=function()end} end end
function Core:GetThemeColor() return {r=1,g=1,b=1} end
function Core:Subscribe(_,fn) subscriptions[#subscriptions+1]=fn end
function Core:SelectDefaultFont() for _,fn in ipairs(subscriptions) do fn("font") end end
Constants={DOCK_ROW_HEIGHT=22,EVENTS={UPDATE_CONFIG="config"},ACTIONS={UpdateConfig=function()end},COLORS={apache={r=1,g=1,b=1}}};vars={Core,Constants}
function font(path,size)
 local f={path=path,size=size or 12,flags="",color={.2,.3,.4,1},h="RIGHT",v="TOP"}
 function f:GetFont()return self.path,self.size,self.flags end
 function f:SetFont(p,s,flags) if p=="bad.ttf" then self.path=nil;return false end self.path=p;self.size=s;self.flags=flags;return true end
 function f:SetFontObject(o) self.object=o; self.h="LEFT";self.v="MIDDLE" end
 function f:GetFontObject()return self.object end
 function f:SetTextColor(...)self.color={...}end
 function f:GetTextColor()return unpack(self.color)end
 function f:SetShadowColor(...)self.shadow={...}end
 function f:SetShadowOffset(...)self.offset={...}end
 function f:SetJustifyH(h)self.h=h end;function f:GetJustifyH()return self.h end
 function f:SetJustifyV(v)self.v=v end;function f:GetJustifyV()return self.v end
 function f:SetSpacing(s)self.spacing=s end
 return f
end
function CreateFont(name) local f=font("native.ttf");_G[name]=f;return f end
function family(members)
 local f=font("native.ttf");f.members=members
 function f:GetFontObjectForAlphabet(a)return self.members[a]end
 return f
end
local members={}
for _,a in ipairs({"roman","korean","simplifiedchinese","traditionalchinese","russian"})do members[a]=font(a..".ttf")end
ChatFontNormal=family(members);GameFontNormal=font("native.ttf")
function CreateFontFamily(name,spec)
 local members={};for _,m in ipairs(spec)do members[m.alphabet]=font(m.file,m.height)end
 local f=family(members);_G[name]=f;return f
end
function CreateFrame()
 local f={events={},scripts={}}
 function f:RegisterEvent(e)self.events[e]=true end
 function f:UnregisterAllEvents()self.events={}end
 function f:SetScript(e,fn)self.scripts[e]=fn end
 function f:HookScript(e,fn)self.scripts[e]=fn end
 return f
end
C_Timer={After=function(_,fn)timers[#timers+1]=fn end}
function drain()local q=timers;timers={};for _,fn in ipairs(q)do fn()end end
function hooksecurefunc(t,k,fn)hooks[k]=fn end
function IsInInstance()return instance end
bubbles={};C_ChatBubbles={GetAllChatBubbles=function()return bubbles end}
function face(f) return f:GetFontObjectForAlphabet("roman"):GetFont() end
''')
root=Path(os.environ['SUNDER_ADDON_ROOT'])/'Sunder'
lua.execute((root/'Modules/Ellesmere.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute((root/'Components/WindowManager.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute((root/'Modules/Fonts.lua').read_text(encoding='utf-8'),'Sunder',lua.globals().vars)
lua.execute(r'''
local updates=0
local previous=Core.Dispatch
function Core:Dispatch()updates=updates+1 end
EllesmereUI={RenderedLook=function()return "forever" end}
E:OnInitialize()
assert(E.frameLookEvents.events.PLAYER_ENTERING_WORLD)
E.frameLookEvents.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD")
drain()
assert(E.renderedWindowLook=="forever" and updates==1 and not E:IsActive())
E.frameLookEvents.scripts.OnEvent(nil,"PLAYER_ENTERING_WORLD")
drain()
assert(updates==1)
EllesmereUI.RenderedLook=function()return false end
EllesmereUI._ModuleNS={EllesmereUIDamageMeters={DMForever=function()return true end}}
E:RefreshFrameLook()
assert(E.renderedWindowLook=="forever" and updates==1)
EllesmereUI._ModuleNS=nil
E:RefreshFrameLook()
assert(E.renderedWindowLook==nil and updates==2)
EllesmereUI.BlizzStyle={Forever=function(key)return key=="minimap" end}
E.frameLookEvents.scripts.OnEvent(nil,"ADDON_LOADED","UnrelatedAddon")
assert(#timers==0)
E.frameLookEvents.scripts.OnEvent(nil,"ADDON_LOADED","EllesmereUIOptions")
drain()
assert(E.renderedWindowLook=="forever" and updates==3)
EllesmereUI.BlizzStyle=nil
EllesmereUI.RenderedLook=function()error("provider unavailable")end
E:RefreshFrameLook()
assert(E.renderedWindowLook==nil and updates==4)
-- Optional skin failures must preserve a usable standalone dialog.
local function unavailable() error("optional skin unavailable") end
EllesmereUI.RegisterSkin=unavailable
E:OnInitialize()
assert(not E:IsActive())
local backing={SetPoint=function()end,SetColorTexture=function()end,
 Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end}
local window={frame={CreateTexture=function()return backing end,GetChildren=function()end}}
local registered
EllesmereUI.RegisterSkin=function(name,fn)assert(name=="Sunder");registered=fn end
E:OnInitialize()
E:SkinWindow(window)
assert(backing.visible)
registered({IsEnabled=unavailable,Shell=unavailable,OnLooksChanged=unavailable})
assert(not E:IsActive() and backing.visible and #E.pendingWindows==0)
registered({GetAccentColor=unavailable,Shell=unavailable})
assert(E:IsActive() and E:GetAccentColor()==nil and E:GetActiveAccent()==nil)
backing:Hide()
E:SkinWindow(window)
assert(backing.visible,"failed skin lost standalone backing")
E.skin.GetAccentColor=function()return .2,.5,nil end
assert(E:GetAccentColor()==nil)
E.skin.Shell=function()end
E:SkinWindow(window)
assert(not backing.visible,"successful skin left duplicate backing")
E.skin.IsEnabled=function()return false end
E:SkinWindow(window)
assert(backing.visible and not E:IsActive())
E.skin=nil
Core.Dispatch=previous
EllesmereUI=nil
''')
lua.execute(r'''
assert(F:ResolvePath("messageFont")=="message.ttf")
assert(F:ResolvePath("windowTitleFont")=="message.ttf","title must follow the message face")
assert(F:ResolvePath("memberListFont")=="message.ttf","member list must follow the message face")
assert(F:ResolvePath("tabFont")=="saved.ttf")
EllesmereUI={GetFontPath=function()return "external-unregistered.ttf"end,InvalidateFontCache=function()end}
local path,provider=F:ResolvePath("messageFont")
assert(not E:IsActive() and path=="external-unregistered.ttf" and provider=="Ellesmere",
 "an external font must identify its provider even when window skinning is inactive")
assert(profile.messageFont=="Message" and profile.font=="Saved")
profile.followEllesmereFont=false
path,provider=F:ResolvePath("messageFont")
assert(path=="message.ttf" and provider=="Sunder")
profile.followEllesmereFont=true
profile.tabTextColor={r=1,g=1,b=1};profile.tabHighlightTextColor={r=1,g=1,b=1}
Core.Libs.AceConfigDialog={FeedGroup=function()end}
F:OnInitialize();F:OnEnable()
do
 local owner="Sunder"
 local row={text=font("tree.ttf"),IsShown=function()return true end}
 row.text.h="CENTER"
 local tree={type="TreeGroup",buttons={row},RefreshTree=function()end,OnRelease=function()end,
   GetUserData=function(_,key)if key=="appName" then return owner end end}
 local root={children={tree}}
 local function feed(isRoot)hooks.FeedGroup(nil,"Sunder",{},root,root,{},isRoot)end
 feed(false)
 assert(row.text.h=="CENTER","Nested tree inherited root alignment")
 feed(true)
 assert(row.text.h=="LEFT","Root navigation remained centered")
 row.text.h="CENTER"
 tree.buttons[2]={text=font("child.ttf"),IsShown=row.IsShown}
 hooks.RefreshTree(tree)
 assert(row.text.h=="LEFT" and tree.buttons[2].text.h=="LEFT","Refreshed rows lost alignment")
 hooks.OnRelease(tree)
 assert(row.text.h=="CENTER" and tree.buttons[2].text.h=="RIGHT","Released alignment leaked")
 owner="Other"
 hooks.RefreshTree(tree)
 assert(row.text.h=="CENTER","Pooled tree was restyled")
end
assert(face(F.fonts.SunderMessageFont)=="external-unregistered.ttf")
assert(F.fonts.SunderMessageFont:GetFont()=="external-unregistered.ttf")
assert(F.fonts.SunderMessageFont:GetFontObjectForAlphabet("russian"):GetFont()=="russian.ttf")
local title=F.fonts.SunderWindowTitleFont
local function checkFilters()
  for _,key in ipairs({"SunderCombatLogNormalFont","SunderCombatLogHighlightFont","SunderCombatLogActiveFont"}) do
    local font=F.fonts[key]
    assert(face(font)==face(title) and select(2,face(font))==select(2,face(title)),
           key.." must keep the same title face and size before, during and after hover")
  end
end
checkFilters()
local name,caption=font("old.ttf"),font("old.ttf")
F:ApplyLabel(name,14,"memberListFont");F:ApplyLabel(caption,13,"windowTitleFont")
local member=name.object
assert(face(title)=="external-unregistered.ttf" and face(member)==face(title))
profile.tabFontSize=32
for _,fn in ipairs(subscriptions)do fn("tabFontSize")end
assert(select(2,face(title))==13,"tab size changed window titles")
checkFilters()
profile.messageFontSize=16
for _,fn in ipairs(subscriptions)do fn("messageFontSize")end
assert(select(2,face(title))==16)
checkFilters()
profile.windowTitleFontSize=32
Core:SelectDefaultFont()
assert(select(2,face(F.fonts.SunderWindowTitleFont))==18,"title text outgrew its fixed row")
checkFilters()
assert(select(2,face(F.fonts.SunderChatDockFont))==32 and profile.tabFontSize==32,"title cap overwrote shared type settings")
profile.tabFontSize=13
for _,fn in ipairs(subscriptions)do fn("tabFontSize")end
profile.windowTitleFontSize=0;profile.messageFontSize=13
profile.windowTitleFont="Menu";profile.memberListFont="Late"
profile.messageFontFlags="SHADOWOUTLINE"
Core:SelectDefaultFont()
assert(face(title)=="menu.ttf" and face(caption.object)==face(title) and select(2,face(title))==13)
checkFilters()
assert(face(member)=="external-unregistered.ttf" and select(2,face(member))==14)
assert(select(3,face(title))=="OUTLINE" and select(3,face(member))=="OUTLINE" and member.shadow[4]==1)
media.Late="list.ttf";hooks.LibSharedMedia_Registered(nil,"font");drain()
assert(name.object==member and face(member)=="list.ttf" and face(title)=="menu.ttf")
assert(member:GetFontObjectForAlphabet("korean"):GetFont()=="korean.ttf")
media.Late="bad.ttf";Core:SelectDefaultFont()
assert(face(member)==face(F.fonts.SunderMessageFont),"rejected list face lost Ellesmere")
EllesmereUI.GetFontPath=function()return "bad.ttf"end
Core:SelectDefaultFont();assert(face(F.fonts.SunderMessageFont)=="message.ttf")
assert(face(member)=="message.ttf" and face(title)=="menu.ttf")
profile.windowTitleFont="";profile.messageFontFlags=""
EllesmereUI.GetFontPath=function()error("optional provider failed")end
assert(F:ResolvePath("messageFont")=="message.ttf")
EllesmereUI=nil;media.Message="bad.ttf";Core:SelectDefaultFont();assert(face(F.fonts.SunderMessageFont)=="saved.ttf");media.Message="message.ttf"
assert(face(member)=="saved.ttf" and face(title)=="saved.ttf","failed role retained stale message face")
profile.memberListFont=""
profile.messageFont="Missing";assert(F:ResolvePath("messageFont")=="saved.ttf")
profile.font="Missing"
path,provider=F:ResolvePath("messageFont")
assert(path=="native.ttf" and provider=="Game")
profile.font="Saved";profile.messageFont="Message"
-- Settings changes update shared objects, retaining role sizes and non-Roman members.
local label=font("old.ttf",18);F:ApplyLabel(label,18,"interfaceFont")
profile.whispers={headerFont="Message",headerFontFlags="OUTLINE"}
local header=font("old.ttf",20);F:ApplyLabel(header,20,"headerFont");assert(face(header.object)=="message.ttf")
local applied=label.object;assert(face(applied)=="saved.ttf" and label.h=="RIGHT" and label.v=="TOP" and label.color[1]==.2)
media.Saved="changed.ttf";Core:SelectDefaultFont();assert(label.object==applied and face(applied)=="changed.ttf")
-- Actual wrapper styles every submenu after the generator; native pool resets remain native.
function description()
 local d={children={},initializers={}}
 function d:AddInitializer(fn)self.initializers[#self.initializers+1]=fn end
 function d:EnumerateElementDescriptions()return ipairs(self.children)end
 return d
end
MenuUtil={CreateContextMenu=function(owner,fn) lastMenu=description();fn(owner,lastMenu);return lastMenu end}
profile.menuFont="Menu"
local menu=F:CreateContextMenu({},function(_,root)local sub=description();root.children[1]=sub;sub.children[1]=description()end)
local button=CreateFrame();button.fontString=font("stock.ttf",12)
function button:GetRegions()return self.fontString end
for _,fn in ipairs(menu.children[1].children[1].initializers)do fn(button)end
assert(face(button.fontString.object)=="menu.ttf")
button.fontString:SetFontObject(GameFontNormal);assert(button.fontString.object==GameFontNormal)
-- Bubble reuse, bounded event scheduling, restricted frames, external ownership and disable restore.
local bubble=CreateFrame();local text=font("bubble-native.ttf",12);text.object=GameFontNormal
function bubble:GetRegions()return text end
bubbles={bubble};profile.bubbleFont="Bubble";F:RefreshBubbles()
assert(face(text.object)=="bubble.ttf" and text.object:GetFontObjectForAlphabet("roman").size==15)
assert(bubble.scripts.OnShow and not bubble.scripts.OnUpdate)
instance=true;text.object=GameFontNormal;bubble.scripts.OnShow(bubble);assert(text.object==GameFontNormal)
instance=false;function bubble:IsForbidden()return true end
F:ScanBubbles();assert(text.object==GameFontNormal)
function bubble:IsForbidden()return false end
F:ScanBubbles();profile.styleBubbleFonts=false;F:RefreshBubbles()
assert(text.object==GameFontNormal and text.path=="bubble-native.ttf" and next(F.bubbleEvents.events)==nil)
profile.styleBubbleFonts=true;EllesmereUI={ChatBubbles={DB=function()return {enabled=true}end}}
F:RefreshBubbles();assert(text.object==GameFontNormal and next(F.bubbleEvents.events)==nil)
local cfg={enabled=true,font="__global",fontSize=12,outline="__global"}
local refreshed=0
EllesmereUI.ChatBubbles.DB=function()return cfg end
EllesmereUI.ChatBubbles.RefreshStyle=function()refreshed=refreshed+1 end
EllesmereUI.BuildFontDropdownData=function()return {Face={text="Display face",font="face.ttf"}}end
assert(F:ExternalBubbleFonts().Face=="Display face")
F:SetExternalBubbleSetting("font","Face");F:SetExternalBubbleSetting("fontSize",18)
assert(cfg.font=="Face" and cfg.fontSize==18 and refreshed==2 and profile.bubbleFont=="Bubble")
EllesmereUI=nil;F:RefreshBubbles()
local n=#timers;F.bubbleEvents.scripts.OnEvent();F.bubbleEvents.scripts.OnEvent();assert(#timers==n+2)
drain()
-- Shared tooltip restoration is exact and cannot repaint a different owner's font.
local tip=CreateFrame();local tipText=font("tooltip-native.ttf",11);tipText.object=GameFontNormal
function tip:GetRegions()return tipText end
F:StyleTooltip(tip);assert(face(tipText.object)=="changed.ttf")
tip.scripts.OnHide();assert(tipText.object==GameFontNormal and tipText.path=="tooltip-native.ttf")
F:StyleTooltip(tip);tipText.object=ChatFontNormal;tip.scripts.OnHide();assert(tipText.object==ChatFontNormal)
-- Late provider hookup and coalesced refresh; no idle driver.
EllesmereUI={GetFontPath=function()return "late.ttf"end,InvalidateFontCache=function()end}
F:WatchEllesmere();hooks.InvalidateFontCache();hooks.InvalidateFontCache();assert(#timers==1)
drain();assert(face(F.fonts.SunderMessageFont)=="late.ttf")
assert(face(member)=="late.ttf" and face(title)=="late.ttf" and face(caption.object)=="late.ttf")
assert(profile.font=="Saved" and profile.messageFont=="Message" and not F.typographyEvents.scripts.OnUpdate)
''')
print('Typography passed: title and member inheritance and overrides, cascade, unregistered/missing/broken provider, family glyph fallback, live refresh, nested pooled menus, scoped tooltip restore, bubble restrictions/reuse/ownership and bounded events.')
