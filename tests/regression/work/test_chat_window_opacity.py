from pathlib import Path
import os

from lupa.lua51 import LuaRuntime


lua = LuaRuntime()
root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua.execute("""
Core = {Components={}, db={profile={}, char={}}, modules={}}
Constants = {ACTIONS={UpdateConfig=function(key)return key end}}
function Core:GetModule(name) return self.modules[name] end
function Core:Dispatch(key) self.updated=key end

local methods = {}
function methods:SetScript(event, callback) self.scripts[event]=callback end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:HookScript(event, callback)
  local previous=self.scripts[event]
  self.scripts[event]=function(...) if previous then previous(...) end;callback(...) end
end
function methods:SetAlpha(alpha) self.alpha=alpha;self.alphaWrites=self.alphaWrites+1 end
function methods:GetAlpha() return self.alpha end
function methods:IsVisible() return self.visible end
function methods:GetParent() return self.parent end
function methods:GetRect() return self.x,20,100,100 end
function methods:GetEffectiveScale() return 1 end
function methods:Show() self.visible=true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() self.visible=false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function CreateFrame(_,_,parent)
  return setmetatable({scripts={},events={},visible=true,alpha=1,alphaWrites=0,parent=parent},{__index=methods})
end
UIParent=CreateFrame()
WorldFrame=CreateFrame(nil,nil,UIParent)
cursor=1000
function GetCursorPosition() return cursor,30 end
function GetMouseFoci() return mouseFocus and {mouseFocus} or {} end
function GetCurrentKeyBoardFocus() return keyboardFocus end
function InCombatLockdown() return combat end
""")
lua.execute(
    (root / "Components/WindowManager.lua").read_text(encoding="utf-8"),
    "Sunder",
    lua.eval("{Core,Constants}"),
)
lua.execute("""
local wm = Core.Components.WindowManager
function wm:GetChatRoom(native) return self.rooms and self.rooms[native] end
local main = CreateFrame(nil,nil,UIParent); main.x=0
local party = CreateFrame(nil,nil,UIParent); party.x=120
local guild = CreateFrame(nil,nil,UIParent); guild.x=240
local hub = CreateFrame(nil,nil,UIParent); hub.x=360
local detached = CreateFrame(nil,nil,UIParent); detached.x=480
local combatLog = CreateFrame(nil,nil,UIParent); combatLog.x=600
ChatFrame2 = {}
local native = {isDocked=true}
local nativeParty = {}
local nativeGuild = {}
local nativeWhisper = {}
local nativeDetached = {}
local dockCombatSelected, preview = false,false
wm:RegisterChatOpacity(main,"main",function() return dockCombatSelected end)
wm:RegisterChatOpacity(party,"party")
wm:RegisterChatOpacity(guild,"guild")
wm:RegisterChatOpacity(hub,"messages",function() return preview end)
wm:RegisterChatOpacity(detached,"native:ChatFrame3")
wm:RegisterChatOpacity(combatLog,wm:NativeChatOpacityID(ChatFrame2))
local events=wm.chatOpacityEvents
assert(events.events.PLAYER_REGEN_DISABLED and events.events.GLOBAL_MOUSE_DOWN)
local function enterCombat()
  combat=true; events.scripts.OnEvent(events,"PLAYER_REGEN_DISABLED")
end
local function leaveCombat()
  combat=false; events.scripts.OnEvent(events,"PLAYER_REGEN_ENABLED")
end
local function alpha(frame,expected)
  assert(math.abs(frame:GetAlpha()-expected)<.001, tostring(frame:GetAlpha()).." ~= "..tostring(expected))
end
local function sample() wm:SampleChatOpacity() end
local function setCursor(x)
  cursor=x
  sample()
end
local partyHost = {hub=party}
local guildHost = {hub=guild}
local whisperHost = {hub=hub}
wm.rooms = {[nativeParty]={room=partyHost},[nativeGuild]={room=guildHost}}
Core.modules.UIManager={container=main,GetChatWindow=function(_,frame)
  if frame==nativeDetached then return {detachedLayout={container=detached}} end
end}
Core.modules.Whispers={records={[nativeWhisper]={placement="hub"}},HubFor=function()return whisperHost end}
Core.modules.TextProcessing={ownLineIDs={[22]=true}}
ChatTypeInfo={WHISPER_INFORM={id=9}}
assert(wm:GetChatOpacityRoot(native)==main and wm:GetChatOpacityRoot(nativeDetached)==detached)
assert(wm:GetChatOpacityRoot(nativeParty)==party and wm:GetChatOpacityRoot(nativeGuild)==guild)
assert(wm:GetChatOpacityRoot(nativeWhisper)==hub and not wm:GetChatOpacityRoot(ChatFrame2))
for _,root in ipairs({main,party,guild,hub,detached}) do alpha(root,.35) end
alpha(combatLog,1)
setCursor(10);alpha(main,1);alpha(party,.35)
setCursor(1000);alpha(main,.35)
wm:OnLiveChatMessage(native)
alpha(main,1);alpha(party,.35)
setCursor(10);setCursor(1000);alpha(main,1)
mouseFocus=CreateFrame(nil,nil,main)
events.scripts.OnEvent(events,"GLOBAL_MOUSE_DOWN")
mouseFocus=nil;sample();alpha(main,.35)
wm:OnLiveChatMessage(native,9);wm:OnLiveChatMessage(native,1,22);alpha(main,.35)

wm:OnLiveChatMessage(nativeGuild);alpha(guild,1)
enterCombat()
for _,root in ipairs({main,party,guild,hub,detached}) do alpha(root,.05) end
alpha(combatLog,1)
wm:OnLiveChatMessage(nativeParty)
setCursor(125);alpha(party,1);alpha(main,.05)
setCursor(1000);alpha(party,.05)
keyboardFocus=CreateFrame(nil,nil,detached);sample()
alpha(detached,1);alpha(party,.05)
keyboardFocus=nil;sample();alpha(detached,.05)
dockCombatSelected=true;sample();alpha(main,1)
dockCombatSelected=false;sample();alpha(main,.05)
leaveCombat();alpha(party,.35);alpha(guild,1)
wm:AcknowledgeChatOpacity(CreateFrame(nil,nil,guild));alpha(guild,.35)

wm:SetChatIdleDim("main",false)
assert(wm:GetChatOpacitySettings().windows.main==false)
alpha(main,1);alpha(party,.35)
enterCombat();alpha(main,.05)
leaveCombat()
wm:SetChatIdleDim("main",true);alpha(main,.35)
local options=wm:GetChatOpacitySettings()
options.activeOpacity=.8;options.idleOpacity=.6;options.combatOpacity=.12
wm:RefreshChatOpacity()
alpha(main,.6);setCursor(20);alpha(main,.8);setCursor(1000)
enterCombat();alpha(main,.12)
options.combatEnabled=false;wm:RefreshChatOpacity();alpha(main,.6)
leaveCombat()
options.wakeOnHover=false;options.wakeOnMessage=false;wm:RefreshChatOpacity()
setCursor(20);alpha(main,.6);wm:OnLiveChatMessage(native);alpha(main,.6)
Core.sunderMoverUnlocked=true;sample();alpha(main,.8)
Core.sunderMoverUnlocked=nil;setCursor(1000)
options.wakeOnHover=true;options.wakeOnMessage=true;wm:RefreshChatOpacity()

hub:Hide()
wm:OnLiveChatMessage(nativeWhisper)
assert(not hub.chatOpacityState.attention,"hidden workspace accepted attention")
hub:Show();alpha(hub,.6)
Core.modules.Whispers.records[nativeWhisper].placement=nil
wm:OnLiveChatMessage(nativeWhisper)
assert(Core.modules.Whispers.records[nativeWhisper].opacityAttention)
Core.modules.Whispers.records[nativeWhisper].placement="hub"
wm:WakeChatOpacity(wm:GetChatOpacityRoot(nativeWhisper));alpha(hub,.8)
preview=true;wm:SetChatWindowBaseAlpha(hub,.4);alpha(hub,.4)
preview=false;sample();alpha(hub,.8)
assert(wm:GetChatWindowBaseAlpha(hub)==1)
wm:AcknowledgeChatOpacity(hub);alpha(hub,.6)
partyHost.tabMinimized=true;wm:OnLiveChatMessage(nativeParty);alpha(main,.8);alpha(party,.6)
wm:AcknowledgeChatOpacity(main)

wm:OnLiveChatMessage(nativeDetached);alpha(detached,.8)
detached:Hide();wm:RegisterChatOpacity(detached,"native:ChatFrame6");detached:Show();alpha(detached,.6)
wm:RegisterChatOpacity(detached);alpha(detached,1)
wm:SetChatIdleDim("detached-whispers",false)
assert(not wm:GetChatIdleDim("whisper:WHISPER:synthetic"))
wm:SetChatIdleDim("whisper:WHISPER:synthetic",true)
assert(wm:GetChatIdleDim("whisper:WHISPER:synthetic"))
assert(not options.windows["whisper:WHISPER:synthetic"])
wm:SetChatIdleDim("workspace:group1",false)
assert(not wm:GetChatIdleDim("workspace:group1") and not options.windows["workspace:group1"])
wm:SetChatIdleDim("workspace:group1",true)
assert(wm:GetChatIdleDim("workspace:group1") and not Core.db.char.whisperOpacity["workspace:group1"])
-- Mounted content inherits General's surface and alpha, including when the
-- last native selection was Combat Log. Detached roots stay independent.
wm.activeRoomTab=partyHost
partyHost.inMain,partyHost.inMainSidebar,partyHost.inMainListTop=true,158,44
wm:RegisterChatOpacity(party,nil)
dockCombatSelected=true
wm:SetChatWindowBaseAlpha(party,.4);sample()
assert(party:GetAlpha()==1,"mounted room multiplied General opacity")
alpha(main,.6)
assert(wm:IsChatIdleDimEnabled(main),"background Combat Log overrode active room dimming")
local methods=getmetatable(main).__index
local oldSurface=wm.ApplySurface
function wm:ApplySurface(root,opts)return opts end
function methods:GetFrameLevel()return 2 end
function methods:GetFrameStrata()return "MEDIUM" end
function methods:SetFrameLevel()end
function methods:SetFrameStrata()end
local header=CreateFrame()
local opts=wm:ApplyNativeSurface(main,header)
assert(opts.sidebarWidth==158 and opts.listTop==44,"mounted list geometry missing")
assert(not wm:ApplyNativeSurface(detached,header).sidebarWidth,"sidebar leaked into detached surface")
partyHost.inMain=nil;wm.activeRoomTab=nil
assert(not wm:ApplyNativeSurface(main,header).sidebarWidth,"sidebar survived native selection")
wm.ApplySurface=oldSurface
dockCombatSelected=false;sample()
local writes=main.alphaWrites
sample();sample()
assert(main.alphaWrites==writes,"steady opacity kept mutating a frame")
""")
print("Chat opacity checks passed for supported roots, combat, input, live attention, and saved overrides.")
