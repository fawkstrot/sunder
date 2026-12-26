"""Drive Sunder's temporary chat bindings through native FrameXML activation."""
import os
from pathlib import Path
from xml.etree import ElementTree

from lupa.lua51 import LuaRuntime

from work.channel_command_cases import check_channel_commands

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
namespace = lua.table_from([lua.globals().Core, lua.globals().Constants, lua.table()])
lua.execute((addon / "Sunder" / "utils.lua").read_text(encoding="utf-8"), "Sunder", namespace)
components = addon / "Sunder" / "Components"
lua.execute((components / "RosterRoom.lua").read_text(encoding="utf-8"), "Sunder", namespace)
lua.execute((components / "SlidingMessageFrameLayout.lua").read_text(encoding="utf-8"), "Sunder", namespace)
for name, mixin in (("NativeCombatLog", "Adapter"), ("CombatLogBar", "CombatLogBarMixin")):
    component = (components / (name + ".lua")).read_text(encoding="utf-8")
    lua.globals()[mixin] = lua.execute(component + "\nreturn " + mixin, "Sunder", namespace)
lua.execute(source.read_text(encoding="utf-8"), "Sunder", namespace)
lua.execute("""
local bar=setmetatable({width=460},{__index=CombatLogBarMixin})
function bar:GetWidth()return self.width end
local size=12
function Core.Components.WindowManager:WindowTitleSize()return size end
function Core.Components.WindowManager:HideOwnedTooltip(button)
  if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end
function Core.Components.WindowManager:RefreshOwnedTooltip(button,show)
  if GameTooltip and GameTooltip:IsOwned(button) and GameTooltip.visible then show(button) end
end
function Core.Components.WindowManager:ApplyWindowTitle(label)
  label:SetWordWrap(false)
  label.titleSize=self:WindowTitleSize()
end
function Core.Components.WindowManager:FitPlainLabel(label,text,width)
  label.fullCaption,label.fittedWidth=text,width
end
function Core.Components.WindowManager:TextWidth(label,text,fontSize)
  self.measuredSize=fontSize
  return label:GetUnboundedStringWidth()
end
local theme=Core.GetThemeColor
function Core:GetThemeColor()return {r=1,g=.8,b=.4,a=1} end
Blizzard_CombatLog_Filters={currentFilter=3}
Blizzard_CombatLog_CurrentSettings={}
Core.db.profile.textLeftPadding=4
Constants.COMBAT_LOG_BAR_HEIGHT=20
local buttons={}
for i,caption in ipairs({"My actions","What happened to me?"}) do
  local label={width=43}
  function label:SetShown(value)self.shown=value end
  function label:GetText()return self.caption or caption end
  function label:GetStringWidth()return self.width end
  function label:GetUnboundedStringWidth()return #self:GetText()*size/2 end
  function label:SetWidth(width)self.width=width end
  function label:SetWordWrap(value)self.wrap=value end
  local button={label=label,scripts={}}
  function button:GetFontString()return label end
  function button:SetWidth(width)self.width=width end
  function button:IsShown()return not self.hidden end
  function button:CreateFontString()
    local short={}
    function short:SetShown(value)self.shown=value end
    function short:SetTextColor(r,g,b,a)self.color={r,g,b,a} end
    function short:SetWidth(width)self.width=width end
    function short:SetPoint()end
    function short:SetJustifyH()end
    function short:SetWordWrap(value)self.wrap=value end
    return short
  end
  function button:GetID()return i+2 end
  function button:SetHighlightTexture(line)self.highlight=line end
  function button:RuleAlpha(hover)
    if not self:IsShown() or not self.highlight or not (self.locked or hover) then return 0 end
    return self.highlight.alpha
  end
  function button:CreateTexture()
    return {
      ClearAllPoints=function()end,
      SetPoint=function()end,
      SetHeight=function(self,h)self.height=h end,
      SetWidth=function(self,w)self.width=w end,
      SetColorTexture=function(self,r,g,b,a)self.alpha=a end,
    }
  end
  function button:HookScript(key,script)self.scripts[key]=script end
  for _,name in ipairs({"SetAlpha","SetJustifyH","ClearAllPoints","SetPoint","SetNormalFontObject","SetHighlightFontObject"})do
    button[name]=function()end;label[name]=button[name]
  end
  _G["CombatLogQuickButtonFrameButton"..i]=button
  buttons[i]=button
end
buttons[1].locked=true
for _,font in ipairs({12,18})do
  size=font
  bar:StyleButtons()
  assert(Core.Components.WindowManager.measuredSize==size,"filter measurement ignored shared title size")
  for _,button in ipairs(buttons)do
    assert(button.label.width>=button.label:GetUnboundedStringWidth() and button.width>=button.label.width,
      "native filter caption retained its stock clipped width")
  end
end
bar.width=280
bar:StyleButtons()
assert(not buttons[1].sunderClipped and buttons[2].sunderClipped,
  "narrow bar cut a caption which fits in its share")
local short=buttons[2].sunderShortTitle
assert(short and short.shown and short.fittedWidth==short.width and not short.wrap,
  "clipped filter needs a fitted caption")
assert(short.fullCaption=="What happened to me?" and not buttons[2].label.shown)
assert(short.titleSize==18, "compact filter used an old font size")
size=16
bar:StyleButtons()
assert(short.titleSize==16 and short.shown, "shortened title did not follow font change")
size=18
bar.width=185
bar:StyleButtons()
local line=buttons[1].highlight
assert(line and buttons[1]:RuleAlpha()>0 and line.height==1 and line.width==buttons[1].label.width,
  "current native filter needs a visible rule within the clipped label width")
assert(buttons[1].width+buttons[2].width<=160 and buttons[2].label.wrap==false)
local tooltip=GameTooltip
GameTooltip={SetOwner=function(self,b)self.owner=b end,SetText=function(self,t)self.text=t end,
  Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end,
  IsOwned=function(self,b)return self.owner==b end}
-- The callback must style the supplied receiver even if it was bound
-- while iterating an older button. No dependency on a loop variable.
buttons[1].scripts.OnEnter(buttons[2])
assert(buttons[1]:RuleAlpha()>buttons[2]:RuleAlpha(true) and buttons[2]:RuleAlpha(true)>0,
  "hover mimicked or replaced native selection")
assert(GameTooltip.visible and GameTooltip.text=="What happened to me?")
local filter=buttons[2]
filter.label.caption="Damage from other players"
bar:StyleButtons()
assert(GameTooltip.visible and GameTooltip.text==filter.label.caption,"reflow left old filter caption")
bar.width=460
bar:StyleButtons()
assert(not GameTooltip.visible and filter.sunderHovered,"full caption kept a redundant tooltip")
assert(filter.label.shown and not short.shown,"roomy bar retained the shortened caption")
bar.width=185
filter.label.caption=nil
bar:StyleButtons()
filter.scripts.OnEnter(filter)
assert(GameTooltip.visible)
assert(filter.scripts.OnHide,"hidden filter has no hover cleanup")(filter)
assert(not GameTooltip.visible and not filter.sunderHovered,"parent hide retained filter feedback")
filter.scripts.OnEnter(filter)
local other={}
GameTooltip:SetOwner(other)
GameTooltip:SetText("Other help")
bar:StyleButtons()
filter.scripts.OnHide(filter)
assert(GameTooltip.visible and GameTooltip:IsOwned(other) and GameTooltip.text=="Other help",
  "filter reflow or hide interfered with another tooltip")
filter.scripts.OnEnter(filter)
-- Native click calls a local refresh, bypassing the global post-hook.
Blizzard_CombatLog_Filters.currentFilter=4
buttons[1].locked,buttons[2].locked=false,true
assert(buttons[1]:RuleAlpha()==0 and buttons[2]:RuleAlpha(true)>0)
-- The local Blizzard update also overwrites both widths. Let native
-- selection finish before Sunder restores the measured layout.
local beforeFirst,beforeSecond=buttons[1].width,buttons[2].width
buttons[1].width,buttons[2].width=70,135
if filter.scripts.OnClick then filter.scripts.OnClick(filter,"LeftButton") end
assert(buttons[1].width==beforeFirst and filter.width==beforeSecond,"native click moved filter captions")
assert(filter:RuleAlpha(true)==line.alpha,"selected filter retained the faint hover cue")
buttons[2].scripts.OnLeave(buttons[2])
assert(not GameTooltip.visible)
assert(buttons[2]:RuleAlpha()==line.alpha)
Blizzard_CombatLog_CurrentSettings.isTemp=true
buttons[2].locked=false
bar:StyleButtons()
assert(buttons[2]:RuleAlpha(true)==0)
Blizzard_CombatLog_CurrentSettings.isTemp=nil
buttons[2].hidden=true
bar:StyleButtons()
assert(buttons[2]:RuleAlpha()==0 and buttons[1]:RuleAlpha()==0)
Blizzard_CombatLog_Filters,Blizzard_CombatLog_CurrentSettings=nil,nil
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
room.frame=party
Core.Components.InstallRosterRoom(room,{isolated=true,title=function()return "Party" end,
    inputChannel=function(controller) return controller.channel end})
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

do
  local secret = {}
  function canaccessvalue(value) return value ~= secret end
  function BNet_GetBNetIDAccount(name) if name=="Fixture" then return 72 end end
  function partyBox:GetTellTarget() return self.target end
  for _,kind in ipairs({"WHISPER","BN_WHISPER","GUILD"}) do
    partyBox:SetText("manual override")
    partyBox:SetChatType(kind)
    partyBox.target = kind=="BN_WHISPER" and "Fixture" or "Other Person"
    assert(ui:SelectMessageInput(party))
    assert(partyBox.chatType==kind, "room selection overwrote parked destination")
    press("ENTER")
    assert(partyBox:HasFocus() and partyBox.chatType==kind and partyBox:GetText()=="manual override")
    ChatFrameUtil.DeactivateChat(partyBox)
  end
  partyBox:SetChatType("WHISPER")
  partyBox.target="Other Person"
  assert(ui:InputMatchesDestination(partyBox,"WHISPER","other person"))
  assert(not ui:InputMatchesDestination(partyBox,"WHISPER","Other Person-Elsewhere"))
  partyBox:SetFocus()
  ui:SelectMessageInput(party)
  assert(partyBox.chatType=="WHISPER","focused manual /w was lost before typing")
  partyBox:ClearFocus()
  partyBox:SetText("keep")
  for _,field in ipairs({"textValue","target","chatType"}) do
    local previous=partyBox[field]
    partyBox[field]=secret
    assert(not ui:ClaimMessageInput(party) and not ui:OpenMessageInput(party))
    assert(partyBox[field]==secret and not partyBox:HasFocus())
    partyBox[field]=previous
  end
  partyBox:SetText("")
  assert(ui:ClaimMessageInput(party) and partyBox.chatType==room.channel)
  local activate=ChatFrameUtil.ActivateChat
  ChatFrameUtil.ActivateChat=function(box)
    activate(box)
    box:SetChatType("SAY")
  end
  press("ENTER")
  assert(partyBox:HasFocus() and partyBox.chatType==room.channel,"native activation reset the room address")
  ChatFrameUtil.DeactivateChat(partyBox)
  ChatFrameUtil.ActivateChat=activate
  activate(generalBox)
  generalBox:SetText("active draft")
  assert(not ui:OpenMessageInput(party) and generalBox:HasFocus() and generalBox:GetText()=="active draft",
    "direct room reply displaced an active draft")
  ChatFrameUtil.DeactivateChat(generalBox)
  -- Real instant-message deactivation resets the audience to sticky.
  local deactivate=partyBox.Deactivate
  function partyBox:SetTellTarget(name) self.target=name end
  function partyBox:Deactivate()
    deactivate(self)
    self:SetChatType(self.stickyType)
    self:SetTellTarget(nil)
  end
  for _,channel in ipairs({"WHISPER","BN_WHISPER","GUILD","PARTY","SAY"}) do
    local recipient=channel=="BN_WHISPER" and "Fixture" or "Mira Dawn"
    partyBox:SetStickyType("RAID")
    partyBox:SetChatType(channel)
    partyBox:SetTellTarget(recipient)
    activate(partyBox)
    partyBox:SetText("still private")
    ui:ParkWindowEditor(ui:GetChatWindow(party))
    assert(partyBox:GetText()=="still private" and partyBox:GetChatType()==channel,
      "parking restored text into the wrong audience")
    if channel=="WHISPER" or channel=="BN_WHISPER" then
      assert(partyBox:GetTellTarget()==recipient,"parking lost private addressee")
    end
    assert(ui:SelectMessageInput(party))
    press("ENTER")
    assert(partyBox:GetChatType()==channel and partyBox:GetText()=="still private",
      "reactivating sent a manual draft to the room instead of "..channel)
    ChatFrameUtil.DeactivateChat(partyBox)
  end
  partyBox.Deactivate=deactivate
  partyBox:SetChatType(room.channel)
  local setLast=ChatFrameUtil.SetLastActiveWindow
  ui.chatInputBindingsInstalled=false
  ChatFrameUtil.SetLastActiveWindow=function(box)
    setLast(box)
    box:SetChatType("SAY")
  end
  partyBox:SetText("room draft")
  assert(ui:ClaimMessageInput(party) and partyBox.chatType==room.channel and partyBox:GetText()=="room draft")
  partyBox:SetChatType("WHISPER")
  ui:ClaimMessageInput(party)
  assert(partyBox.chatType=="WHISPER" and partyBox:GetText()=="room draft")
  room:ApplyInputChannel(partyBox)
  assert(partyBox.chatType=="WHISPER","reconfiguration replaced a private draft")
  partyBox:SetText("")
  ChatFrameUtil.SetLastActiveWindow=setLast
  ui.chatInputBindingsInstalled=true
  local attrs={chatType="BN_WHISPER",tellTarget="Fixture"}
  function attrs:GetAttribute(key) return self[key] end
  assert(ui:InputMatchesDestination(attrs,"BN_WHISPER",72))
  assert(not ui:InputMatchesDestination(attrs,"BN_WHISPER",73))
  for _,value in ipairs({"","Unknown","|Kopaque|k",secret}) do
    attrs.tellTarget=value
    assert(not ui:InputMatchesDestination(attrs,"BN_WHISPER",value))
  end
  BNet_GetBNetIDAccount,canaccessvalue=nil,nil
  function issecretvalue(value) return value==secret end
  attrs.chatType="WHISPER"
  attrs.tellTarget,partyBox.target=secret,secret
  partyBox:SetText("restricted destination")
  assert(not ui:ClaimMessageInput(party) and not ui:InputMatchesDestination(attrs,"WHISPER",secret))
  partyBox:SetText("")
  assert(not ui:ClaimMessageInput(party),"claimed a restricted native target")
  issecretvalue=nil
  partyBox.target="Other Person"
end

ChatFrameUtil.ActivateChat(generalBox)
function generalBox:GetTellTarget()return self.target end
generalBox:SetChatType("WHISPER")
generalBox.target="Mira Dawn"
generalBox:SetText("Unsent private draft")
ui:ParkWindowEditor(ui:GetChatWindow(general))
assert(ui:SelectMessageInput(party))
press("/")
assert(generalBox:HasFocus() and not generalBox.setText and generalBox:GetText()=="Unsent private draft"
  and generalBox:GetChatType()=="WHISPER" and generalBox.target=="Mira Dawn",
  "slash would replace an existing General draft")
ChatFrameUtil.DeactivateChat(generalBox)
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
UIParent={}
function ShowUIPanel() end
BattlePetTooltip={Hide=function(self) self.visible=false end}
function BattlePetToolTip_ShowLink(text) BattlePetTooltip.visible=text return true end
GameTooltip={SetOwner=function(self,row) self.owner=row end,IsOwned=function(self,row)return self.owner==row end,
  SetHyperlink=function(self,link) self.link=link end,AddLine=function(self,label)self.label=label end,
  Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end}
local core = {db={profile={whispers={}, emojisEnabled=true}}, Libs={AceGUI=gui}}
function core:GetModule(name) return modules[name] end
function core:Subscribe(event, fn) self[event]=fn end
function core:Localize(text) return text end
args = {core, {ACTIONS={}, EVENTS={HYPERLINK_CLICK="click", HYPERLINK_ENTER="enter", HYPERLINK_LEAVE="leave"}}, {}}
function hooksecurefunc() end
function SetItemRef(link,text,button,source) nativeLink,nativeButton,nativeSource=link,button,source end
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
web.execute("""
local function noop() end
local core=args[1]
core.Components={FadingFrameMixin={Init=noop}, GradientBackgroundMixin={Init=noop}}
core.db.profile.chatBackgroundColor={a=0}
core.db.profile.mouseOverTooltips=true
function core:Dispatch(event,payload) self[event](payload) end
args[2].ACTIONS={
  HyperlinkClick=function(payload)return "click",payload end,
  HyperlinkEnter=function(payload)return "enter",payload end,
  HyperlinkLeave=function(payload)return "leave",payload end,
}
function Mixin(row,...)
  for _,mixin in ipairs({...})do for k,v in pairs(mixin) do row[k]=v end end
  return row
end
function CreateFrame()
  return {SetScript=function(self,k,v)self[k]=v end,SetWidth=noop,EnableMouse=noop,SetHyperlinksEnabled=noop,
    text={SetIndentedWordWrap=noop,ClearText=noop,SetText=noop},SetGradientBackground=noop,
    GetAlpha=function()return 1 end,DisableDrawLayer=noop}
end
""")
web.execute((addon / "Sunder" / "Components" / "MessageLine.lua").read_text(encoding="utf-8"),
            "Sunder", web.globals().args)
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
local function newRow()
  return args[1].Components.CreateMessageLine(nil,{GetLayoutWidth=function() return 240 end})
end
local row, other = newRow(), newRow()
local function allowBounds(target)
  function target:CreateTexture(_,layer)
    return {
      layer=layer,SetColorTexture=function(self,r,g,b,a)self.opacity=a end,ClearAllPoints=function()end,
      SetPoint=function(self,_,owner,_,x,y)self.owner,self.x,self.y=owner,x,y end,
      SetSize=function(self,w,h)self.width,self.height=w,h end,
      Show=function(self)self.visible=true end,Hide=function(self)self.visible=false end,
    }
  end
  function target.text:GetFont()return "Default.ttf",self.size or 13,"" end
  function target.text:GetWidth()return self.width or 220 end
  function target.text:GetHeight()return self.height or 48 end
end
allowBounds(row)
allowBounds(other)
row:OnHyperlinkEnter("item:1","item")
other:OnHyperlinkEnter("item:1","item")
row:OnHyperlinkLeave("item:1")
assert(GameTooltip.visible,"a stale leave hid another row's tooltip")
assert(GameTooltip:IsOwned(other))
other:OnHyperlinkEnter("spell:2","spell")
other:OnHyperlinkLeave("item:1")
assert(GameTooltip.visible and GameTooltip.link=="spell:2")
GameTooltip:SetOwner(row)
other:OnHide()
assert(GameTooltip.visible,"row hide retired a foreign tooltip")
GameTooltip:Hide()
row:OnHyperlinkEnter("item:3","item")
row:SetDisplayText("replacement")
assert(not GameTooltip.visible)
row:SetDisplayText("|Hitem:3|hitem|h")
row:OnHyperlinkEnter("item:3","item")
row:SetDisplayText("|Hitem:3|hitem|h")
assert(GameTooltip.visible,"unchanged reflow lost the hint")
row:OnHide()
assert(not GameTooltip.visible)
row:OnHyperlinkEnter("battlepet:4","pet")
assert(BattlePetTooltip.visible=="pet")
row:OnHyperlinkLeave()
assert(not BattlePetTooltip.visible)
row:OnHyperlinkEnter("item:4",secret)
row:OnHyperlinkEnter(secret,"test")
assert(not GameTooltip.visible)
local hints=modules.Hyperlinks
assert(not hints:ShowLinkHint(row,"item:4",secret))
assert(not hints:ShowLinkHint(row,"sunderweb:"..first,markup(second)))
assert(hints:ShowLinkHint(row,"item:4","item"))
hints:HideLinkHint(row,"item:3")
assert(GameTooltip.visible)
hints:HideLinkHint(row)
assert(not GameTooltip.visible)
args[1].db.profile.mouseOverTooltips=false
assert(not hints:ShowLinkHint(row,"item:4","item"))
row:OnHyperlinkEnter("item:4","test")
assert(not GameTooltip.visible)
do
  row:OnHyperlinkEnter("player:A","[A]",row.text,9,2,30,14)
  local mark=assert(row.linkHighlight,"player link lacked hover with tooltips disabled")
  assert(mark.visible and mark.owner==row.text and mark.width==30 and mark.height==14 and mark.x==9 and mark.y==2)
  assert(mark.layer=="BORDER" and mark.opacity>0 and mark.opacity<.25,"hover ink must stay behind text")
  row:OnHyperlinkEnter("player:A","[A]",row.text,9,-30,30,14)
  assert(mark.visible and mark.height==14 and mark.y==18,"wrapped link offset from top")
  row:OnHyperlinkEnter("player:A","[A]",row.text,9,41,30,14)
  assert(mark.visible and mark.height==14 and mark.y==34,"hover escaped the label")
  for _,y in ipairs({secret,0/0,math.huge,-49,50}) do
    row:OnHyperlinkEnter("player:A","[A]",row.text,9,y,30,14)
    assert(not mark.visible,"invalid bounds retained the old highlight")
  end
  for _,h in ipairs({secret,0/0,math.huge,0,1}) do
    row:OnHyperlinkEnter("player:A","[A]",row.text,9,2,30,h)
    assert(not mark.visible,"invalid height produced a stroke")
  end
  row:OnHyperlinkEnter("player:A","[A]",row.text,9,2,30,14)
  other:OnHyperlinkEnter("spell:4","[Spell]",other.text,26,1,38,14)
  assert(not mark.visible and other.linkHighlight.visible,"hover belongs only to the last link")
  row:OnHyperlinkLeave("player:A")
  assert(other.linkHighlight.visible)
  other:OnHide()
  assert(not other.linkHighlight.visible)
  row:OnHyperlinkEnter("item:4","[Item]",row.text,205,0,48,14)
  assert(mark.visible and mark.width==15 and not GameTooltip.visible,"highlight crossed the visible line")
  row:OnHyperlinkEnter("item:5","[Item]",row.text,10,0,48,14)
  row:OnHyperlinkLeave("item:4")
  assert(mark.visible and mark.width==48 and mark.x==10)
  row:SetDisplayText("new text")
  assert(not mark.visible)
  row:OnHyperlinkEnter("item:4","[Item]",other.text,4,0,48,14)
  assert(not mark.visible,"accepted unrelated label")
  row:OnHyperlinkEnter("item:4","[Item]",row.text,secret,0,48,14)
  assert(not mark.visible,"used restricted coordinates")
  row:OnHyperlinkEnter("sunderweb:"..first,markup(second),row.text,4,0,48,14)
  assert(not mark.visible,"decorated mismatched URL")
  row:OnHyperlinkEnter("sunderweb:"..second,markup(second),row.text,4,0,48,14)
  assert(mark.visible and row.linkHighlight==mark)
  hints:RefreshLinkHint(row)
  assert(mark.visible)
  row.text.size=18
  hints:RefreshLinkHint(row)
  assert(not mark.visible,"changed font retained stale bounds")
  row:OnHyperlinkEnter("item:4","[Item]",row.text,12,0,48,14)
  row.text.width=90
  hints:RefreshLinkHint(row)
  assert(not mark.visible,"changed width retained stale bounds")
end
row.sourceFrame={}
IsShiftKeyDown=function() return true end
row:OnHyperlinkClick("item:4","test","LeftButton")
assert(nativeLink=="item:4" and nativeSource==row.sourceFrame and not focused)
IsShiftKeyDown=function()return false end
row:OnHyperlinkClick("enchant:5","test","RightButton")
assert(nativeLink=="enchant:5" and nativeButton=="RightButton" and not nativeSource and not focused)
nativeLink=nil
args[1].db.profile.mouseOverTooltips=true
row:OnHyperlinkEnter("sunderweb:"..first,markup(first))
assert(GameTooltip.visible and GameTooltip.label=="Copy web address" and not focused and not copy.webFrame)
row:OnHyperlinkLeave("sunderweb:"..first)
assert(not GameTooltip.visible)
row:OnHyperlinkEnter("sunderweb:"..first,markup(second))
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
check_channel_commands()
