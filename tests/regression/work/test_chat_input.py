"""Drive Sunder's temporary chat bindings through native FrameXML activation."""
import os
from pathlib import Path
from xml.etree import ElementTree

from lupa.lua51 import LuaRuntime

lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
ui = {}
Core = {Components = {WindowManager = {}}}
Constants = {ENV = "retail", EVENTS = {}}
function Core:GetModule(name)
  if name == "UIManager" then return ui end
end

local combat = false
function InCombatLockdown() return combat end
function setCombat(value) combat = value end

local keyboardFocus
function GetCurrentKeyBoardFocus() return keyboardFocus end
function testFocus(value) keyboardFocus = value end
function GetCVar() return "im" end
function IsVoiceTranscription() return false end
function FCFClickAnywhereButton_UpdateState() end
function UIFrameFadeRemoveFrame() end

UIParent = {IsShown = function() return true end}
bound = {}
local keys = {OPENCHAT = {"ENTER", "NUMPADENTER"}, OPENCHATSLASH = {"/"}}
function GetBindingKey(action) return unpack(keys[action]) end
function rebind(action, ...) keys[action] = {...} end
function CreateFrame()
  local frame = {scripts = {}, events = {}}
  function frame:RegisterEvent(event) self.events[event] = true end
  function frame:UnregisterEvent(event) self.events[event] = nil end
  function frame:SetScript(script, handler) self.scripts[script] = handler end
  return frame
end
function SetOverrideBinding(owner, priority, key, action)
  assert(not combat and bindingActions[action])
  bound[key] = {owner = owner, action = action}
end
function ClearOverrideBindings(owner)
  assert(not combat)
  for key, binding in pairs(bound) do
    if binding.owner == owner then bound[key] = nil end
  end
end
function press(key)
  local binding = assert(bound[key], "missing binding for " .. key)
  bindingActions[binding.action]()
end

ChatFrameUtil = {}
local focusOverride
function ChatFrameUtil.GetChatFocusOverride() return focusOverride end
function ChatFrameUtil.ClearChatFocusOverride() focusOverride = nil end
function setFocusOverride(value) focusOverride = value end
function ChatFrameUtil.OpenChat(text)
  assert(focusOverride and (not text or focusOverride.supportsSlashCommands))
  focusOverride.opened = text or true
end
""")
native = Path("work/Blizzard-ChatFrameUtil.lua").read_text(encoding="utf-8")
lua.execute(native[native.index("function ChatFrameUtil.GetActiveWindow"):
                   native.index("function ChatFrameUtil.LinkItem")])
addon = Path(os.environ["SUNDER_ADDON_ROOT"])
bindings = ElementTree.parse(addon / "Bindings.xml").getroot()
lua.globals().bindingActions = lua.table_from({
    binding.attrib["name"]: lua.eval(f"function() {binding.text} end")
    for binding in bindings.findall("Binding")
})
source = addon / "Sunder" / "Modules" / "UIManager.lua"
lua.execute("""
Core.Libs = {}
Core.db = {profile = {}}
Core.Components.SlidingMessageFrameHelpers = {}
Core.Components.SlidingMessageFrameMixin = {}
""")
namespace = lua.table_from([lua.globals().Core, lua.globals().Constants])
components = addon / "Sunder" / "Components"
lua.execute((components / "SlidingMessageFrameLayout.lua").read_text(encoding="utf-8"), "Sunder", namespace)
for name, mixin in (("NativeCombatLog", "Adapter"), ("CombatLogBar", "CombatLogBarMixin")):
    component = (components / (name + ".lua")).read_text(encoding="utf-8")
    lua.globals()[mixin] = lua.execute(component + "\nreturn " + mixin, "Sunder", namespace)
lua.execute(source.read_text(encoding="utf-8"), "Sunder", namespace)
lua.execute("""
local bar=setmetatable({width=460},{__index=CombatLogBarMixin})
function bar:GetWidth()return self.width end
function Core.Components.WindowManager:TextWidth(label)return label:GetUnboundedStringWidth() end
local size=12
local theme=Core.GetThemeColor
function Core:GetThemeColor()return {} end
Core.db.profile.textLeftPadding=4
Constants.COMBAT_LOG_BAR_HEIGHT=20
local buttons={}
for i,caption in ipairs({"My actions","What happened to me?"}) do
  local label={width=43}
  function label:GetText()return caption end
  function label:GetStringWidth()return self.width end
  function label:GetUnboundedStringWidth()return #caption*size/2 end
  function label:SetWidth(width)self.width=width end
  function label:SetWordWrap(value)self.wrap=value end
  local button={label=label,scripts={}}
  function button:GetFontString()return label end
  function button:SetWidth(width)self.width=width end
  function button:IsShown()return true end
  function button:HookScript(key,script)self.scripts[key]=script end
  for _,name in ipairs({"SetAlpha","SetJustifyH","ClearAllPoints","SetPoint","SetNormalFontObject","SetHighlightFontObject"})do
    button[name]=function()end;label[name]=button[name]
  end
  _G["CombatLogQuickButtonFrameButton"..i]=button
  buttons[i]=button
end
for _,font in ipairs({12,18})do
  size=font
  bar:StyleButtons()
  for _,button in ipairs(buttons)do
    assert(button.label.width>=button.label:GetUnboundedStringWidth() and button.width>=button.label.width,
      "native filter caption retained its stock clipped width")
  end
end
bar.width=185
bar:StyleButtons()
assert(buttons[1].width+buttons[2].width<=160 and buttons[2].label.wrap==false)
local tooltip=GameTooltip
GameTooltip={SetOwner=function(self,b)self.owner=b end,SetText=function(self,t)self.text=t end,
  Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end,
  IsOwned=function(self,b)return self.owner==b end}
buttons[2].scripts.OnEnter(buttons[2])
assert(GameTooltip.visible and GameTooltip.text=="What happened to me?")
buttons[2].scripts.OnLeave(buttons[2])
assert(not GameTooltip.visible)
GameTooltip=tooltip
Core.GetThemeColor=theme
for i=1,2 do _G["CombatLogQuickButtonFrameButton"..i]=nil end
""")
lua.execute("""
ui:OnInitialize()
local function chat(name)
  local frame = {shown = true, GetName = function() return name end}
  function frame:IsShown() return self.shown end
  local box = {chatFrame = frame, header = {Show = function() end}, textValue = ""}
  function box:GetParent() return UIParent end
  function box:Show() self.shown = true end
  function box:IsShown() return self.shown end
  function box:Hide() self.shown = false end
  function box:GetChatType() return self.chatType end
  function box:SetChatType(kind) self.chatType = kind end
  function box:SetStickyType(kind) self.stickyType = kind end
  function box:GetText() return self.textValue end
  function box:SetText(value) self.textValue = value end
  function box:HasFocus() return GetCurrentKeyBoardFocus() == self end
  function box:IsProtected() return false end
  function box:SetFocus() testFocus(self) end
  function box:ClearFocus() if self:HasFocus() then testFocus(nil) end end
  function box:Deactivate() self:SetText(""); self:ClearFocus() end
  function box:SetFrameStrata() end
  function box:Raise() end
  function box:UpdateNewcomerEditBoxHint() end
  function box:SetFocusRegionsShown() end
  function box:SetAlpha() end
  function box:UpdateHeader() end
  local renderer = {IsShown = function() return true end, IsVisible = function() return true end}
  frame.editBox = box
  ui.state.windows[name] = {active = true, chatFrame = frame, editBox = box, slidingMessageFrame = renderer}
  return frame, box
end

local general, generalBox = chat("ChatFrame1")
local party, partyBox = chat("PartyChat")
local room = {channel = "PARTY", send = true, room = {hub = {IsShown = function() return true end}}}
function room:CanSend() return self.send end
function room:ApplyInputChannel(box)
  box:SetChatType(self.channel)
  box:SetStickyType(self.channel)
end
function Core.Components.WindowManager:GetChatRoom(frame)
  if frame == party then return room end
end
ChatFrame1, DEFAULT_CHAT_FRAME = general, general
general.shown = false
ChatFrameUtil.SetLastActiveWindow(partyBox)
assert(ChatFrameUtil.ChooseBoxForSend() == partyBox, "native sticky input fixture")

ui:InstallChatInputBindings()
assert(bound.ENTER and bound.NUMPADENTER and bound["/"], "configured native keys were not bound")
assert(bound.ENTER.action == "SUNDER_OPEN_CHAT" and bound["/"].action == "SUNDER_OPEN_CHAT_SLASH")
press("ENTER")
assert(ChatFrameUtil.GetActiveWindow() == generalBox, "stale native last-active beat General")
ChatFrameUtil.DeactivateChat(generalBox)

partyBox:SetText("Pending party draft")
assert(ui:SelectMessageInput(party))
assert(not partyBox:HasFocus() and partyBox:GetText() == "Pending party draft")
for attempt, channel in ipairs({"PARTY", "PARTY", "RAID", "INSTANCE_CHAT"}) do
  room.channel = channel
  partyBox:SetChatType("SAY")
  partyBox:SetStickyType("YELL")
  press("NUMPADENTER")
  assert(ChatFrameUtil.GetActiveWindow() == partyBox)
  assert(partyBox.chatType == channel and partyBox.stickyType == channel, "room used stale channel")
  if attempt == 1 then
    assert(partyBox:GetText() == "Pending party draft")
  end
  ChatFrameUtil.DeactivateChat(partyBox)
end

press("/")
assert(ChatFrameUtil.GetActiveWindow() == generalBox and generalBox.text == "/" and generalBox.setText == 1)
ChatFrameUtil.DeactivateChat(generalBox)
press("ENTER"); assert(ChatFrameUtil.GetActiveWindow() == partyBox, "slash changed room selection")
partyBox:SetText("Focused draft")
press("ENTER"); press("/")
assert(ChatFrameUtil.GetActiveWindow() == partyBox and partyBox:GetText() == "Focused draft")
ChatFrameUtil.DeactivateChat(partyBox)

local external = {}
testFocus(external)
press("ENTER"); press("/")
assert(GetCurrentKeyBoardFocus() == external and ChatFrameUtil.GetActiveWindow() == nil)
testFocus(nil)

setFocusOverride(external)
press("ENTER"); assert(external.opened == true and ChatFrameUtil.GetActiveWindow() == nil)
external.supportsSlashCommands = true
press("/"); assert(external.opened == "/" and ChatFrameUtil.GetActiveWindow() == nil)
external.supportsSlashCommands = false
external.opened = nil
press("/")
assert(not external.opened and ChatFrameUtil.GetActiveWindow() == generalBox)
ChatFrameUtil.DeactivateChat(generalBox)

room.send = false
press("ENTER"); assert(ChatFrameUtil.GetActiveWindow() == generalBox, "read-only room received input")
ChatFrameUtil.DeactivateChat(generalBox)
room.send = true
room.room.minimized = true
press("ENTER"); assert(ChatFrameUtil.GetActiveWindow() == generalBox, "minimized room received input")
ChatFrameUtil.DeactivateChat(generalBox)
room.room.minimized = false
assert(ui:SelectMessageInput(party))
ui:ReleaseMessageInput(party)
press("ENTER"); assert(ChatFrameUtil.GetActiveWindow() == generalBox, "released room received input")
ChatFrameUtil.DeactivateChat(generalBox)

-- Keep native receiver selection and history while a peer room owns the body.
local wm=Core.Components.WindowManager
ui.container={}
local combatFrame=chat("ChatFrame2")
ChatFrame2=combatFrame
general.isDocked,combatFrame.isDocked=true,true
GENERAL_CHAT_DOCK={selected=general,DOCKED_CHAT_FRAMES={general,combatFrame}}
local function bind(frame,adapter)
  local smf=ui:GetSlidingMessageFrame(frame)
  setmetatable(smf,{__index=adapter})
  function smf:GetParent()return ui.container end
  function smf:SetShown(v)self.shown=v end
  function smf:IsShown()return self.shown end
  smf.chatFrame=frame
  return smf
end
local native=bind(general,Core.Components.SlidingMessageFrameMixin)
local log=bind(combatFrame,Adapter)
log.nativeCombatLog=true
function log:UpdateScrollRail()end
combatFrame.FontStringContainer={SetShown=native.SetShown}
local bar=setmetatable({sunderParent=ui.container},{__index=CombatLogBarMixin})
function bar:UpdateVisibility()self.visible=self:IsCombatLogVisible()end
ui.combatLogBar=bar
generalBox.sunderParent=ui.container
function wm:LeaveRoomTab()
  self.activeRoomTab=nil
  room.room.inMain=nil
  ui:RefreshRoomTabPresentation()
end
local function mount()
  room.room.inMain,room.room.tabMinimized=true,true
  wm.activeRoomTab=room.room
  ui:RefreshRoomTabPresentation()
end
press("ENTER");generalBox:SetText("General draft")
mount()
native:SetSunderShown(true)
assert(not native:IsShown() and not generalBox:IsShown() and generalBox:GetText()=="General draft")
assert(ui:IsMessageInputAvailable(party) and ui:ClaimMessageInput(party))
press("ENTER")
assert(ChatFrameUtil.GetActiveWindow()==partyBox and generalBox:GetText()=="General draft")
partyBox:SetText("Draft in tab")
ui:ReleaseMessageInput(party)
press("/")
assert(not wm.activeRoomTab and native:IsShown() and ChatFrameUtil.GetActiveWindow()==generalBox)
assert(partyBox:GetText()=="Draft in tab","switching from the room erased its draft")
ChatFrameUtil.DeactivateChat(generalBox)
assert(not ui:IsMessageInputAvailable(party))
GENERAL_CHAT_DOCK.selected=combatFrame
mount()
log:ApplyCombatLogVisibility()
assert(not log:IsShown() and not combatFrame.FontStringContainer.shown and not bar.visible and combatFrame:IsShown())
wm:LeaveRoomTab()
assert(log:IsShown() and combatFrame.FontStringContainer.shown and bar.visible and not native:IsShown())
mount()
GENERAL_CHAT_DOCK.selected=general
wm:LeaveRoomTab()
assert(native:IsShown() and not log:IsShown() and not combatFrame.FontStringContainer.shown,
  "native visibility lag restored a second transcript")

local owner = bound.ENTER.owner
assert(owner.events.UPDATE_BINDINGS and owner.scripts.OnEvent)
rebind("OPENCHAT", "F9")
setCombat(true)
owner.scripts.OnEvent(owner, "UPDATE_BINDINGS")
assert(bound.ENTER and not bound.F9, "binding updates should wait for combat to end")
setCombat(false)
assert(owner.events.PLAYER_REGEN_ENABLED)
owner.scripts.OnEvent(owner, "PLAYER_REGEN_ENABLED")
assert(not bound.ENTER and not bound.NUMPADENTER and bound.F9 and bound["/"])
press("F9"); assert(ChatFrameUtil.GetActiveWindow() == generalBox)
""")
print("Chat input bindings passed: General fallback, room-channel resets, slash commands, focused inputs, focus overrides and combat-safe rebinding.")

# Exercise the shared transcript path and dispatch without global link overrides.
web = LuaRuntime(unpack_returned_tuples=True)
web.execute("""
local gui = {}
strfind, strsub = string.find, string.sub
modules = {TextProcessing={}, Hyperlinks={}, ChatCopy={}, Ellesmere={SkinWindow=function() end}}
modules.Fonts={StyleTooltip=function() end}
GameTooltip={SetOwner=function() end,AddLine=function(self,label)self.label=label end,
  Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end}
local core = {db={profile={whispers={}, emojisEnabled=true}}, Libs={AceGUI=gui}}
function core:GetModule(name) return modules[name] end
function core:Subscribe(event, fn) self[event]=fn end
function core:Localize(text) return text end
args = {core, {ACTIONS={}, EVENTS={HYPERLINK_CLICK="click", HYPERLINK_ENTER="enter", HYPERLINK_LEAVE="leave"}}, {}}
function hooksecurefunc() end
function SetItemRef(link) nativeLink=link end
function canaccessvalue(value) return value~=secret or value==nil end
function gui:Create(kind)
  local widget = {frame={}}
  function widget:SetText(value) self.text=value end
  function widget:SetFocus() focused=self end
  function widget:HighlightText() self.selected=self.text end
  function widget:Show() self.visible=true end
  function widget:Hide() self.visible=false end
  function widget:SetCallback(event, fn) self[event]=fn end
  local function noop() end
  for _,name in ipairs({"SetTitle","SetWidth","SetHeight","SetLayout","SetStatusText",
      "AddChild","DisableButton","EnableResize","SetFullWidth","SetLabel"}) do widget[name]=noop end
  return widget
end
""")
for module in ("TextProcessing", "ChatCopy", "Hyperlinks"):
    web.execute((addon / "Sunder" / "Modules" / (module + ".lua")).read_text(encoding="utf-8"),
                "Sunder", web.globals().args)
web.execute("""
local tp, copy = modules.TextProcessing, modules.ChatCopy
modules.Hyperlinks:OnInitialize()
modules.Hyperlinks:OnEnable()
local function render(raw)
  local result, source = tp:ProcessText(raw)
  assert(source==raw)
  return result
end
local function markup(url) return "|cff66ccff|Hsunderweb:"..url.."|h"..url.."|h|r" end
local first, second = "HtTpS://example.org:8443/a_(b)?q=2&v=7#x", "DiScOrD.gg/A-b"
assert(render("("..first.."), "..second.."!")=="("..markup(first).."), "..markup(second).."!")
local query="https://example.org/path?q[]=1&b[]"
assert(render("["..query.."].")=="["..markup(query).."].","a query lost its closing bracket")
assert(render("[www.example.org]")=="["..markup("www.example.org").."]")
for _,url in ipairs({"http://example.org","WWW.Example.org","discord.com/invite/Code","discordapp.com/invite/XYZ"}) do
  assert(render(url)==markup(url))
end
local protected = "|Hplayer:A|h[www.test.org]|h |Hitem:5|h[discord.gg/xyz]|h |Hurl:x|hhttp://test.org|h |K https://test.org |k |A www.test.org |a"
assert(render(protected.." "..first)==protected.." "..markup(first))
local sender = "|cffffffff|Hplayer:A|h|cffaa0022[A]|r|h|r: "
assert(render(sender..first)==sender..markup(first))
local formatted = "|cffffffffwww.test.org|r |Hitem:x|h|cffcccccc www.test.org |r|h "
assert(render(formatted..first)==formatted..markup(first))
assert(render(markup(first))==markup(first))
for _,bad in ipairs({"|Hitem:5|h https://test.org","foo@www.example.org","discord.gg/",
  "ftp://www.example.org", "https://user@example.org","https://bad..org","https://bad.org:99999",
  "https://bad.org/"..string.rep("a",2049)}) do assert(render(bad)==bad, bad) end
secret="https://secret.org"
assert(render(secret)==secret and not focused and not copy.webFrame)
local function click(link,text) args[1].click({link,text,"LeftButton",{}}) end
args[1].enter({"sunderweb:"..first,markup(first)})
assert(GameTooltip.visible and GameTooltip.label=="Copy web address" and not focused and not copy.webFrame)
args[1].leave("sunderweb:"..first)
assert(not GameTooltip.visible)
args[1].enter({"sunderweb:"..first,markup(second)})
assert(not GameTooltip.visible)
click("sunderweb:javascript:abc", "javascript:abc")
click("sunderweb:"..first,markup(second))
click("sunderweb:"..first,secret)
assert(not focused and not nativeLink)
click("sunderweb:"..first, markup(first))
local window=copy.webFrame
assert(window.visible and focused.selected==first and not nativeLink)
window:OnClose()
assert(not window.visible)
click("sunderweb:"..second, second)
assert(copy.webFrame==window and window.visible and focused.selected==second)
for _,link in ipairs({"player:A","item:5","url:x"}) do click(link,"test"); assert(nativeLink==link) end
""")
print("Web address presentation, protected markup, copy selection and native dispatch passed.")
