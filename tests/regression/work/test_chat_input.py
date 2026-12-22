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
