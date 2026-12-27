"""Exercise the player-facing entry points without opening a client."""
import os
from pathlib import Path
from xml.etree import ElementTree

from lupa.lua51 import LuaRuntime

addon = Path(os.environ["SUNDER_ADDON_ROOT"])
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
strmatch = string.match
modules = {}
dialog = {OpenFrames={},BlizOptions={}}
core = {db={global={minimap={}},profile={whispers={enabled=true}}}, defaults={profile={}},
  Components={}, Libs={AceConfigDialog=dialog,AceGUI={}}, DisplayName="Sunder", Version="fixture"}
local pending={}
C_Timer={After=function(_,callback) pending[#pending+1]=callback end}
function tick()
  local tasks=pending; pending={}
  for _,fn in ipairs(tasks) do fn() end
end
function visibleFrame()
  return {shown=true,IsShown=function(self)return self.shown end,IsVisible=function(self)return self.shown end,
    Hide=function(self)self.shown=false end,Show=function(self)self.shown=true end}
end
function dialog:Close(name)
  assert(name=="Sunder","Closed another addon")
  C_Timer.After(0,function() self.OpenFrames[name].frame:Hide() end)
end
function core:GetModule(name)
  modules[name] = modules[name] or {}
  return modules[name]
end
function core:Localize(s) return s end
function GetCVar(key) assert(key=="chatStyle"); return "im" end
vars = {core, {}, {}}
""")
for library in ("LibStub/LibStub.lua", "AceConsole-3.0/AceConsole-3.0.lua"):
    lua.execute((addon / "libs" / library).read_text(encoding="utf-8-sig"))
lua.execute("""
setmetatable(core,{__tostring=function() return "Sunder" end})
local c=core:GetModule("Config")
setmetatable(c,{__tostring=function() return "Sunder_Config" end})
LibStub("AceConsole-3.0"):Embed(c)
""")
for name in ("constants", "utils", "Features", "Modules/UIManager", "Modules/Config", "Modules/ConfigSupportPages",
             "Modules/Minimap", "Modules/ItemProtection", "Modules/NewsData", "Modules/Hyperlinks"):
    lua.execute((addon / "Sunder" / (name + ".lua")).read_text(encoding="utf-8"),
                "Sunder", lua.globals().vars)

# Forever looks up the category as a global, separate from HEADER spacer actions.
for node in ElementTree.parse(addon / "Bindings.xml").getroot():
    name = node.attrib["name"]
    assert lua.globals()[node.get("category", "")] == "Sunder", name
    label = lua.globals()["BINDING_NAME_" + name]
    assert label and "_" not in label, name
    assert not node.get("header"), "synthetic header leaks into unclassified actions"

lua.execute("""
local config = modules.Config
do
  local hooks,reported={},0
  local links=modules.Hyperlinks
  local function blocked(link) return link=="addon:Sunder:opennews" end
  local restricted=false
  function canaccessvalue(value) return not (restricted and blocked(value)) end
  function hooksecurefunc(name,hook) assert(name=="SetItemRef");hooks[name]=hook end
  function core:Subscribe(event,handler) hooks[event]=handler end
  function core:Dispatch(event)
    assert(event==vars[2].EVENTS.OPEN_NEWS)
    reported=reported+1
  end
  links:OnInitialize()
  links:OnEnable()
  assert(links.NewsLink,"No safe update link for this client")
  local fallback=links:NewsLink()
  assert(fallback:find("|Hgarrmission:Sunder:opennews|h",1,true))
  LinkUtil={IsLinkHandlerRegistered=function(kind) return kind=="addon" end}
  local current=links:NewsLink()
  assert(current:find("|Haddon:Sunder:opennews|h",1,true))
  hooks.SetItemRef("addon:Other:opennews")
  hooks.SetItemRef("addon:Sunder:opennews:other")
  hooks.SetItemRef("garrmission:123:0000000000000000")
  restricted=true;hooks.SetItemRef("addon:Sunder:opennews")
  assert(reported==0,"Unrelated or inaccessible link opened news")
  restricted=false
  for _,text in ipairs({fallback,current}) do
    hooks.SetItemRef(text:match("|H([^|]+)|h"))
  end
  assert(reported==2,"A previous or current update link failed to open news")
  do
    local savedChat,savedLog,open=DEFAULT_CHAT_FRAME,core.Components.ConversationLog,config.OpenSettings
    local messages,destinations={},{}
    DEFAULT_CHAT_FRAME={AddMessage=function(_,v)messages[#messages+1]=v end}
    core.Components.ConversationLog={Open=function()destinations[#destinations+1]="log" end}
    function config:OpenSettings(key)destinations[#destinations+1]=key end
    for i,name in ipairs({"Conversation log","Group","Whispers"}) do
      for j=1,2 do vars[3].warnHistorySize(4194304,name,"Review when ready.") end
      assert(#messages==i and #destinations==i-1,"a history warning opened a window or repeated")
      local link=assert(messages[i]:match("|H([^|]+)|h"),"missing review action")
      assert(link:match("^addon:Sunder:history:"),"review bypassed native addon links")
      hooks.SetItemRef(link..":extra",nil,"LeftButton")
      hooks.SetItemRef(link,nil,"RightButton")
      hooks.SetItemRef(link,nil,"LeftButton")
    end
    assert(table.concat(destinations,",")=="log,party,whispers","wrong history review destination")
    DEFAULT_CHAT_FRAME,core.Components.ConversationLog,config.OpenSettings=savedChat,savedLog,open
  end
  -- Drive the actual upgrade check, including multiple builds within one release.
  local ui,utils=modules.UIManager,vars[3]
  local notices={}
  local notify=utils.notify
  utils.notify=function(text) notices[#notices+1]=text end
  function ui:GetChatWindow() return {editBox={}} end
  ui.moverFrame={AddBoundsRegion=function() end, SetLayoutRegions=function() end}
  core.db.global.version="0.10.0-alpha.3"
  local function update(version,expectedCount)
    core.Version=version
    ui:ConfigureNativeChat()
    assert(#notices==expectedCount,"Unexpected update count for "..version..": "..#notices)
  end
  update("0.10.0-alpha.4",1)
  assert(core.db.global.version==core.Version and notices[1]:find(current,1,true))
  update("0.10.0-alpha.4",1)
  update("0.10.0-alpha.12",2)
  update("0.10.0-alpha.8",2)
  update("0.10.0-beta.1",3)
  update("0.10.0-rc.1",4)
  update("0.10.0",5)
  update("0.10.0-rc.9",5)
  update("0.10.1-alpha.1",6)
  assert(core.db.global.version==core.Version)
  utils.notify,core.Version,core.db.global.version=notify,"fixture",nil
  hooksecurefunc,canaccessvalue,LinkUtil=nil,nil,nil
  core.Subscribe,core.Dispatch=nil,nil
end
local chat = {AddMessage=function(_,text) feedback=text end}
DEFAULT_CHAT_FRAME=chat
config:Print(chat,"Saved.")
assert(feedback:find("Sunder|r: Saved.",1,true),feedback)
local openSettings=config.OpenSettings
function config:OpenSettings(section) destination = section or "home" end
local launcher = modules.Minimap
launcher:OpenMenu({})
assert(destination == "home" and not core.sunderMoverUnlocked)
local buttons,items = {},{}
local menu,layout = {},nil
function menu:CreateButton(name, callback)
  table.insert(self,name)
  buttons[name]=callback
  if not callback then
    local child=setmetatable({},{__index=menu})
    if name=="Chat windows" then layout=child end
    return child
  end
  local entry={}
  function entry:SetEnabled(enabled) self.disabled=not enabled end
  function entry:SetTooltip(show) self.tooltip=show end
  items[name]=entry
  return entry
end
function menu:CreateTitle(name) table.insert(self,"title:"..name) end
function menu:CreateDivider() table.insert(self,"divider") end
MenuUtil = {CreateContextMenu=function(owner, build) build(owner,menu) end}
core:GetModule("Fonts").CreateContextMenu = function(_, ...) MenuUtil.CreateContextMenu(...) end
core.Components.WindowManager = {
  standardWindowNames={main="General"},
  RoomGlyph=function(_,id,owner)
    assert(id=="party" and owner==modules.PartyChat)
    return owner.raid and "raid" or "party"
  end,
  AddApplyWindowSizeAction=function(_,parent,source)
    assert(source==nil,"Minimap actions must target the default main window")
    table.insert(parent,"window actions")
  end,
}
local whispers=core:GetModule("Whispers")
function whispers:IsConversationList() return core.db.profile.whispers.conversationLayout~="tabs" end
function whispers:OpenMessages() destination = "messages";return true end
function whispers:OpenFavoritesView() destination="favorites";return true end
core:GetModule("PartyChat").Open = function() destination = "party";return true end
launcher:OpenMenu({})
assert(buttons["Open Whispers"]()==nil and destination=="messages","Room success leaked into MenuResponse")
assert(buttons["Open Party Chat"]()==nil and destination=="party")
assert(buttons["Edit chat layout"])
local function checkLayout(edit)
  assert(table.concat(layout,"|")=="Show all windows|"..edit.."|divider|title:General|window actions",
    "Separate shared commands from General actions: "..table.concat(layout,"|"))
end
checkLayout("Edit chat layout")
core.sunderMoverUnlocked = true
launcher:OpenMenu({}); assert(buttons["Finish editing layout"])
checkLayout("Finish editing layout")
-- The Ellesmere editor owns the entire session even if one optional method disappears.
local dispatched,finished=0,0
function core:Dispatch() dispatched=dispatched+1 end
core.sunderMoverUnlocked,core.sunderEllesmereEditing=nil,true
EllesmereUI={ToggleUnlockMode=function() finished=finished+1 end}
buttons,items={},{}
launcher:OpenMenu({})
assert(buttons["Finish editing layout"] and not buttons["Edit chat layout"],"Edit UI presented as inactive")
buttons["Finish editing layout"]()
assert(finished==1 and dispatched==0)
EllesmereUI.ToggleUnlockMode=nil
launcher:OpenMenu({})
assert(items["Finish editing layout"].disabled and items["Finish editing layout"].tooltip)
feedback=nil;config:OnSlashCommand("lock")
assert(dispatched==0 and feedback:find("Ellesmere",1,true),"Unavailable Edit UI opened a second editor")
EllesmereUI.ToggleUnlockMode=function() error("optional addon unavailable") end
feedback=nil;config:OnSlashCommand("lock")
assert(dispatched==0 and feedback:find("Ellesmere",1,true))
core.sunderEllesmereEditing=nil
config:OnSlashCommand("lock");assert(dispatched==1)
local status=config.Pages.compatibility().args.ellesmereStatus.name
local integration=core:GetModule("Ellesmere")
function integration:IsActive() return false end
assert(not status():find("turned off",1,true) and status():find("font",1,true))
function integration:IsActive() return true end
assert(not status():find("default font follow",1,true) and status():find("font",1,true))
EllesmereUI=nil
config.Pages.profile = function() return {type="group",args={}} end
local options = core:BuildOptions().args
local home=options.home.args
local settings=visibleFrame()
dialog.OpenFrames.Sunder={frame=settings}
local info={appName="Sunder",uiName="AceConfigDialog-3.0",uiType="dialog"}
local unrelated=visibleFrame()
dialog.OpenFrames.Other={frame=unrelated}
local function launch(key,expected)
  settings:Show();destination=nil
  home[key].func(info)
  assert(destination==expected and settings:IsShown(),"Released the Ace widget inside its own callback")
  tick()
  assert(not settings:IsShown() and unrelated:IsShown(),"A successful "..key.." launch left the destination covered")
end
launch("whispers","messages");launch("favorites","favorites");launch("party","party")
core:GetModule("ChatCopy").ShowAllSearch=function() destination="search";return true end
core.Components.ConversationLog={Open=function()destination="history";return true end}
launch("search","search");launch("history","history")
local guild=core:GetModule("GuildChat")
function guild:Open() destination="guild" end
settings:Show()
home.guild.func(info);tick()
assert(settings:IsShown(),"A failed or deferred room open closed settings")
function guild:Open() destination="guild";return true end
launch("guild","guild")
settings:Show()
buttons["Open Whispers"]();tick()
assert(settings:IsShown() and destination=="messages","Minimap action dismissed settings")
config:OnSlashCommand("guild");tick()
assert(settings:IsShown() and destination=="guild","Slash command dismissed settings")
local cfg=core.db.profile.whispers
cfg.enabled=false
assert(home.whispers.disabled() and home.favorites.disabled())
local function helpText()
  return type(home.shortcuts.name)=="function" and home.shortcuts.name() or home.shortcuts.name
end
assert(not helpText():find("Shift%-click") and helpText():find("Guild Chat"),"Do not promise disabled Whispers")
assert(not home.whisperHelp.hidden() and home.whisperHelp.name():find("Enable whisper manager",1,true))
launcher:OpenMenu({})
local disabled=items["Open Whispers"]
assert(disabled.disabled and disabled.tooltip,"Unavailable Whispers offered by the launcher")
local hint
disabled.tooltip({SetText=function(_,text)hint=text end})
assert(hint==home.whisperHelp.name())
feedback=nil;buttons["Open Whispers"]();tick()
assert(destination=="guild" and feedback:find("Enable whisper manager",1,true) and settings:IsShown())
cfg.enabled=true;cfg.conversationLayout="tabs"
assert(not home.whispers.disabled() and home.favorites.disabled() and not home.whisperHelp.hidden())
assert(helpText():find("Shift%-click"),"Minimap opens Whispers even if Favorites is unavailable")
feedback=nil;config:OnSlashCommand("favorites")
assert(destination=="guild" and cfg.conversationLayout=="tabs" and feedback:find("People list",1,true))
cfg.conversationLayout="list"
launcher:OpenMenu({})
assert(not items["Open Whispers"].disabled)
assert(home.whisperHelp.hidden())
for _,key in ipairs({"whispers","favorites","guild","party","search","history","windows","appearance"}) do
  -- The compact panel has approximately 440 px in its Ace Flow column.
  local option=home[key]
  assert(option.width=="relative" and option.relWidth*440>=180 and 2*option.relWidth<1,
    "Keep Home shortcuts paired at compact and default widths")
  local name=type(option.name)=="function" and option.name() or option.name
  assert(#name<=16,"Keep the English Home action labels concise")
  if key=="party" then
    assert(name=="Open Party Chat")
    modules.PartyChat.raid=true
    assert(option.name()=="Open Raid Chat" and #option.name()<=16)
    modules.PartyChat.raid=false
  end
end
-- Ace lends the same top-level widget to other addons. Restrict resizing only
-- during our use, without assuming the original dimensions were Ace defaults.
local settingsWidget=dialog.OpenFrames.Sunder
settingsWidget.status={width=400,height=400}
settings.width,settings.bounds=400,{420,210,1520,980}
function settings:GetWidth()return self.width end
function settings:GetResizeBounds()return unpack(self.bounds) end
function settings:SetResizeBounds(...)self.bounds={...}end
function settings:HookScript(event,fn)
  assert(event=="OnHide" and not self.restore,"duplicate hook")
  self.restore=fn
end
function settingsWidget:SetWidth(width)self.frame.width=width end
local requested={"profile","chat","profile","home"}
local selected
function dialog:Open()
  assert(selected==table.remove(requested,1),"Ace built the previous page before navigating")
  selected=nil
end
function dialog:SelectGroup(_,section) selected=section end
core.Components.WindowManager.PresentDialogBacking=function()end
local bridge=core:GetModule("Ellesmere")
function bridge:IsActive()return false end
UIParent={GetWidth=function()return 1600 end}
openSettings(config,"profile");openSettings(config,"opacity")
assert(settings.bounds[1]>=620 and settings.width>=settings.bounds[1],"Overlapping labels in a narrow tree")
assert(settingsWidget.status.width==settings.width and settings.bounds[3]==1520)
settings:restore()
assert(table.concat(settings.bounds,",")=="420,210,1520,980","Sunder changed another addon's resize limits")
settingsWidget.status.width,settings.width=900,900
openSettings(config,"profile")
assert(settings.width==900,"Dialog already had room")
settings:restore()
-- A kept skin window is repainted after an Ace callback. Hide it on the next frame.
settings:Hide()
local integration=core:GetModule("Ellesmere")
function integration:IsActive() return true end
function integration:SkinWindow() end
function modules.Fonts:StyleTree() end
UISpecialFrames={}
local kept=visibleFrame()
function core.Libs.AceGUI:Create()
  return {frame=kept,SetCallback=function()end,ReleaseChildren=function()end,
    Show=function()kept:Show() end,Hide=function()kept:Hide() end}
end
openSettings(config)
home.whispers.func(info);kept:Show();tick()
assert(not kept:IsShown(),"Skinned settings still cover the destination")
SettingsPanel=visibleFrame()
config.blizzardOptions=visibleFrame()
function HideUIPanel(frame) assert(frame==SettingsPanel);frame:Hide() end
home.search.func(info);tick()
assert(not SettingsPanel:IsShown(),"Blizzard settings still cover the search field")
SettingsPanel:Show();config.blizzardOptions:Hide()
home.party.func(info);tick()
assert(SettingsPanel:IsShown(),"Dismissed another Blizzard settings category")
assert(options.home.args.minimap.width == "full")
assert(options.itemProtection.args.protect.relWidth or options.itemProtection.args.protect.width=="full")
local labels = {}
local function collect(node)
  if type(node.name)=="string" then labels[#labels+1]=node.name end
  for _, child in pairs(node.args or {}) do collect(child) end
end
collect(options.about.args.commands)
local matchHelp=options.about.args.about.args.matching.name
assert(matchHelp:find("Match size",1,true) and matchHelp:find("Copy once",1,true)
  and matchHelp:find("in sync",1,true) and not matchHelp:find("Keep matched",1,true),
  "Start here describes an unavailable window matching action")
local help = table.concat(labels," ")
for _, command in ipairs({"messages","favorites","raid","protect","fish options","fish macro","fish key","fish lure","preview","stuns move","auctions options"}) do
  assert(help:find("/sunder "..command,1,true), "Missing command "..command)
end
config:OnSlashCommand("raid"); assert(destination == "party")
config:OnSlashCommand("auctions options"); assert(destination == "auctions")
assert(core.NewsEntries[1].name=="Sunder 0.10.0-alpha.11 (2026-12-27)")
assert(core.NewsEntries[2].name=="Sunder 0.10.0-alpha.10 (2026-12-26)")
assert(core.NewsEntries[3].name=="Sunder 0.10.0-alpha.8 (2026-12-25)")
assert(core.NewsEntries[4].name=="Sunder 0.10.0-alpha.7 (2026-12-24)")
assert(core.NewsEntries[5].name=="Sunder 0.10.0-alpha.6 (2026-12-22)")
assert(core.NewsEntries[6].name=="Sunder 0.10.0-alpha.5 (2026-12-22)")
for _,release in ipairs(core.NewsEntries) do
  for _,item in ipairs(release.items) do
    assert(not item:find("+-",1,true) and not item:match("%+%s*$"))
  end
end
""")
