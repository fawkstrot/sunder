import runpy

from work.settings_fixture import enable_inputs, register_ellesmere, settings_runtime
from work.appearance_preview_cases import run as run_appearance_preview
from work.whisper_options_cases import run as run_whisper_options
from work.disclosure_cases import run as run_disclosure
from work.home_options_cases import run as run_home
from work.interface_locale_cases import LOCALES, check_locale, run as run_interface_locales
from work.option_action_cases import run as run_actions
from work.profile_options_cases import run as run_profiles

runpy.run_path("work/chat_settings_cases.py")
runpy.run_path("work/appearance_options_cases.py")
runpy.run_path("work/room_options_cases.py")
run_appearance_preview()
run_whisper_options()
run_disclosure()
run_home()
run_actions()
run_profiles()
run_interface_locales()

paired = settings_runtime()
paired.execute("""
local function field(name,order,disabled)
  return {type="input",name=name,order=order,arg="windowDimension",disabled=disabled,
    get=function() return "450" end,set=function() error("Disabled dimension was written") end}
end
options.args.chat.args.windows={type="group",name="Paired dimensions",args={
  width=field("Width",1,true),height=field("Height",2),
  x=field("Horizontal offset",3),y=field("Vertical offset",4)}}
""")
register_ellesmere(paired)
enable_inputs(paired)
paired.execute("""
local function checkPair(left,right,paired)
  local a,b=inputs[left].parent,inputs[right].parent
  assert(a.label:GetText()==left and b.label:GetText()==right)
  if paired then
    assert(a.point[5]==b.point[5] and a.point[4]+a.width<=b.point[4],"Inputs should share a row")
    assert(a.label.width>=a.label:GetStringWidth() and b.label.width>=b.label:GetStringWidth())
    assert(a.label.width+inputs[left].width+a.accept.width+40<a.width)
  else
    assert(a.point[5]-a.height>=b.point[5],"Stacked inputs overlapped")
  end
end
renderNative("chat","Paired dimensions",850)
checkPair("Width","Height",true)
checkPair("Horizontal offset","Vertical offset",true)
assert(inputs.Width.parent.alpha<1 and not inputs.Height.parent.alpha)
inputs.Width:SetText("700");inputs.Width:fire("OnEnterPressed")
renderNative("chat","Paired dimensions",470)
checkPair("Width","Height",false)
local long=string.rep("Long translated name ",4)
options.args.chat.args.windows.args.height.name=long
renderNative("chat","Paired dimensions",850)
checkPair("Width",long,false)
""")

lua = settings_runtime()
register_ellesmere(lua)
lua.execute("""
assert(options.args.nameplates.args.advanced.args.distance.args.nameplateCheckDistanceForTarget)
for _,key in ipairs({"home","chat","whitelist","itemProtection","fishing","nameplates","auctions","stunMeters","profile","about"}) do
  assert(options.args[key],"Unregistered settings page "..key)
end
for id,module in pairs(nativeModules) do
  for _,page in ipairs(module.pages) do renderNative(id,page) end
end
assert(not (modules.GuildChat.room or modules.PartyChat.room),"Browsing options created a room")
local home = assert(nativeModules.home)
local whispers = core.db.profile.whispers
whispers.hubWidth=911
if home.onReset then home.onReset() end
assert(core.db.profile.whispers.hubWidth==911,"Home reset overwrote Whispers")
assert(not home.onReset and not nativeModules.profile.onReset and not nativeModules.about.onReset)
for id,module in pairs(nativeModules) do
  assert(not module.onReset,"A host-wide Reset & Reload bypasses scoped confirmation for "..id)
end
for _,id in ipairs({"itemProtection","auctions","fishing","stunMeters"}) do
  local option=options.args[id]
  local section=id=="stunMeters" and option.args.tracking or option
  local reset=assert(section.args.resetFeature,"Missing standalone reset for "..id)
  local manage=assert(section.args.manageSettings)
  assert(reset.hidden() and not renderNative(id)[reset.name],"Reset visible before opening maintenance")
  renderNative(id)[manage.name()].set()
  assert(not reset.hidden())
  local action=assert(renderNative(id)[reset.name],"Missing Ellesmere reset for "..id)
  local original=core.db.profile
  local info={}
  assert(reset.confirm(info) and type(reset.confirmText)=="string" and #reset.confirmText>20)
  popup=nil;action.set()
  assert(popup and popup.text==reset.confirmText)
  local replacement=copy(original)
  core.db.profile=replacement
  reset.func(info);popup.accept()
  assert(core.db.profile==replacement and not info.targetProfile,"Confirmation followed a profile switch")
  core.db.profile=original
end
""")
lua.execute("""
local db,defaults=core.db,core.defaults.profile
local list,gear,journal={item=true},{fishingSet=8,normalSet=17},{market={history={{price=10}}}}
db.char.protectedItems,db.char.fishingGear,db.char.auctionPilot=list,gear,journal
local P,F,A=modules.ItemProtection,modules.Fishing,modules.Auctions
-- Run the real reset handlers. Stub only the inventory and event refresh side effects.
local refresh,schedule,fishRefresh,auctionRefresh=P.Refresh,P.Schedule,F.Refresh,A.RefreshPreferences
local called={}
P.Refresh=function() called.items=true end
P.Schedule=function(_,discover) called.discover=discover end
F.Refresh=function() called.fishing=true end
A.RefreshPreferences=function() called.auctions=true end
db.profile.fishing.key="F8"; F.wanted=true
db.profile.fishing.autoLure=true
db.profile.itemProtection.enabled=false
db.profile.auctions.watchlist="2592"
db.profile.auctions.maxTradePercent=7
local originalKey=defaults.fishing.key
defaults.fishing.key="F9" -- The feature must follow the registered defaults.
for _,id in ipairs({"itemProtection","fishing","auctions"}) do
  local option=options.args[id].args.resetFeature
  local info={}
  assert(option.confirm(info))
  option.func(info)
  assert(db.profile[id]~=defaults[id],"Reset aliased the defaults")
  for k,v in pairs(defaults[id]) do assert(db.profile[id][k]==v,"Did not reset "..id.."."..k) end
  local after=db.profile[id]
  option.func(info)
  assert(db.profile[id]==after,"Reset confirmation was reusable")
end
assert(called.items and called.discover and called.fishing and called.auctions and not F.wanted)
assert(db.char.protectedItems==list and list.item and db.char.fishingGear==gear and gear.fishingSet==8 and gear.normalSet==17)
assert(db.char.auctionPilot==journal and journal.market.history[1].price==10 and db.profile.whispers.hubWidth==911)
defaults.fishing.key=originalKey;db.profile.fishing.key=originalKey
P.Refresh,P.Schedule,F.Refresh,A.RefreshPreferences=refresh,schedule,fishRefresh,auctionRefresh
db.char.protectedItems,db.char.fishingGear,db.char.auctionPilot=nil,nil,nil
""")
inspector = settings_runtime()
register_ellesmere(inspector)
enable_inputs(inspector)
inspector.execute("""
local profile=core.db.profile
profile.frameWidth=1250
local width=options.args.chat.args.windows.args.inspector.args.width
assert(width.arg=="windowDimension" and width.get()=="1250")
renderNative("chat","Windows")
local box=assert(inputs.Width)
assert(box:GetText()=="1250" and box.parent.point[5]==inputs.Height.parent.point[5])
box:SetText("1310");box:fire("OnEnterPressed")
assert(profile.frameWidth==1310 and width.get()=="1310")
local function edit(value)
  box:fire("OnEditFocusGained")
  box:SetText(value)
  box:fire("OnTextChanged",true)
end
edit("-4");box:fire("OnEnterPressed")
assert(notice==width.validate(nil,"-4") and box:GetText()=="1310","Invalid numeric draft stayed visible")
edit("1390")
core.Components.WindowManager:SetWindowLocked("main",true)
box:fire("OnEditFocusLost")
assert(width.disabled() and width.get()=="1310" and box:GetText()=="1310","Disabled numeric draft stayed visible")
core.Components.WindowManager:SetWindowLocked("main",false)
edit("1");box:fire("OnEditFocusLost")
assert(box:GetText()==width.get() and box:GetText()~="1","Clamped size did not replace the draft")
""")
lua.execute("""
local profile=core.db.profile
local whispers=profile.whispers
whispers.hubMatchChat=false; whispers.hubBackgroundOpacity=.36
local appearance=renderNative("chat","Appearance")
local opacity=assert(appearance["Background opacity (%)"])
assert(opacity.minimum==0 and opacity.maximum==100 and opacity.step==1 and opacity.value==36)
function SetCVar() end
opacity.set(71)
assert(whispers.hubBackgroundOpacity==.71 and opacity.get()==71)
options.args.chat.args.visibility.args.choose.func(nil,true)
local window=renderNative("chat","Visibility")
local reset=assert(window["Reset window opacity settings"])
local option=options.args.chat.args.visibility.args.reset
assert(type(option.confirm)=="function" and type(option.confirmText)=="string","Ace reset needs a profile-bound confirmation")
profile.chatOpacity.activeOpacity=.82
popup=nil;reset.set()
assert(popup and popup.text==option.confirmText and profile.chatOpacity.activeOpacity==.82)
popup.accept()
assert(profile.chatOpacity.activeOpacity==1 and whispers.hubBackgroundOpacity==.71)
""")
lua.execute('''
local feature = assert(options.args.stunMeters).args
local meters, defaults = modules.StunMeters, core.defaults.profile
core.db.profile.stunMeters = copy(defaults.stunMeters)
local settings = meters:GetSettings()
settings.spells = {}
assert(not settings.enabled and not settings.onlyMine and settings.categories.slow == false)
assert(feature.tracking.args.enabled.get({"enabled"}) == false)
feature.tracking.args.enabled.set({"enabled"}, true)
local filters = feature.filters.args
local kidney = assert(filters.ROGUE.args.spell408)
assert(core.StunMetersSpells[8643] == core.StunMetersSpells[408] and kidney.get())
kidney.set(nil, false)
assert(settings.spells["408"] == false and not kidney.get())
local stuns = filters.categories.args.stun
stuns.set(nil, false)
assert(kidney.disabled() and not stuns.get())
local display = feature.display.args
display.mineColor.set({"mineColor"}, .75, .5, .25)
local r, g, b = display.mineColor.get({"mineColor"})
assert(r == .75 and g == .5 and b == .25 and defaults.stunMeters.mineColor.r ~= r)
settings.position = {x = -120, y = 45}
local profileTransfer = modules.ProfileTransfer
local exported = assert(profileTransfer:Export({stunMeters = settings}))
local imported = assert(profileTransfer:Import(exported, defaults)).stunMeters
assert(imported.spells["408"] == false and imported.categories.stun == false)
assert(imported.position.x == -120 and imported.position.y == 45)
local filterReset=filters.categories.args.reset
local accepted={}
assert(filterReset.confirm(accepted))
filterReset.func(accepted)
assert(kidney.get() and stuns.get() and settings.categories.slow == false and settings.enabled)
display.resetPosition.func()
assert(settings.position.x == defaults.stunMeters.position.x and settings.position ~= defaults.stunMeters.position)
local nativeModule
for _, module in ipairs(modules.Ellesmere:BuildOptionModules(options)) do
  if module.key == "stunMeters" then nativeModule = module end
end
assert(nativeModule and table.concat(nativeModule.pages, ",") == "Tracking,Display,Filters,Enemy nameplates")
local mode = feature.nameplates.args.nameplateMode
assert(mode.get({"nameplateMode"}) == "off")
mode.set({"nameplateMode"}, "other")
assert(settings.nameplateMode == "other" and mode.values.all)
local reset=feature.tracking.args.resetFeature
local info={}
assert(reset.confirm(info))
local before=meters:GetSettings()
local inCombat=InCombatLockdown
InCombatLockdown=function() return true end
assert(reset.disabled())
reset.func(info)
assert(meters:GetSettings()==before and before.enabled,"Feature reset in combat")
InCombatLockdown=inCombat
reset.func(info)
assert(meters:GetSettings()==before,"Stale confirmation survived combat")
popup=nil;renderNative("stunMeters","Tracking")[reset.name].set()
assert(popup and before.enabled)
popup.accept()
assert(not meters:GetSettings().enabled and meters:GetSettings().mineColor.r == defaults.stunMeters.mineColor.r)
''')
lua.execute('''
local opacity=options.args.chat.args.visibility.args
local combat, idle, windows=opacity.combat.args, opacity.idle.args, opacity.windows
local standard=opacity.standardWindows.args
local profile, char=core.db.profile, core.db.char
assert(combat.combatEnabled.get() and combat.combatOpacity.get()==5)
assert(idle.activeOpacity.get()==100 and idle.idleOpacity.get()==35)
assert(idle.wakeOnHover.get() and idle.wakeOnMessage.get())
combat.combatEnabled.set(nil,false);assert(combat.combatOpacity.disabled())
combat.combatEnabled.set(nil,true);assert(not combat.combatOpacity.disabled())
combat.combatOpacity.set(nil,12)
idle.activeOpacity.set(nil,85)
assert(profile.chatOpacity.combatOpacity==.12 and profile.chatOpacity.activeOpacity==.85)
modules.UIManager.state={windows={}}
assert(windows.hidden(),"empty dynamic-window section is visible")
char.messageWorkspaces={group7={name="Fixture group"}}
local windowOptions=windows.values()
assert(not windows.hidden())
assert(standard.main.type=="toggle" and standard.messages.type=="toggle")
assert(standard.guild.type=="toggle" and standard.party.type=="toggle")
assert(windowOptions["workspace:group7"]=="Whisper group: Fixture group")
assert(not windowOptions["native:ChatFrame2"],"Combat Log is in the idle picker")
assert(standard.main.get() and standard.guild.get())
standard.main.set(nil,false);assert(not standard.main.get() and standard.guild.get())
standard.main.set(nil,true);assert(standard.main.get(),"idle toggle could not be re-enabled")
standard.guild.set(nil,false)
windows.set(nil,"workspace:group7",false)
assert(not standard.guild.get() and not windows.get(nil,"workspace:group7"))
local transfer=modules.ProfileTransfer
local encoded=assert(transfer:Export({chatOpacity=profile.chatOpacity}))
local imported=assert(transfer:Import(encoded,core.defaults.profile)).chatOpacity
assert(imported.windows.guild==false and imported.combatOpacity==.12 and imported.activeOpacity==.85)
assert(imported.windows["workspace:group7"]==nil,"character-only opacity setting was exported")
local geometry=profile.frameWidth
local info={}
assert(opacity.reset.confirm(info))
opacity.reset.func(info)
assert(combat.combatOpacity.get()==5 and idle.activeOpacity.get()==100 and idle.idleOpacity.get()==35)
assert(standard.guild.get() and windows.get(nil,"workspace:group7"))
assert(profile.frameWidth==geometry and char.messageWorkspaces.group7.name=="Fixture group")
''')
lua.execute('''
assert(not options.args.whispers and not options.args.appearance)
assert(options.args.chat.childGroups=="tree")
assert(options.args.chat.args.windows and options.args.chat.args.whispers and options.args.chat.args.appearance and options.args.chat.args.guild)
assert(not options.args.guildChat, "guild settings leaked outside Chat")
local function layoutCount(group)
 local count=group.args and group.args.layout and group.args.layout.name=="Edit layout" and 1 or 0
 for _,v in pairs(group.args or {}) do if v.type=="group" then count=count+layoutCount(v) end end
 return count
end
assert(layoutCount(options)==1 and options.args.chat.args.windows.args.inspector.args.layout)
local p=core:GetSettingsPath("whispers");assert(p[1]=="chat" and p[2]=="whispers")
p=core:GetSettingsPath("appearance");assert(p[1]=="chat" and p[2]=="appearance")
p=core:GetSettingsPath("opacity");assert(p[1]=="chat" and p[2]=="visibility")
modules.Ellesmere.skin=nil;modules.Ellesmere.optionsRegistered=false;EllesmereUI=nil
local dialog=core.Libs.AceConfigDialog
function dialog:Open(app)assert(app=="Sunder")end
function dialog:SelectGroup(app,...) selectedPath={...} end
modules.Config:OpenSettings("whispers")
assert(selectedPath[1]=="chat" and selectedPath[2]=="whispers","standalone deep link failed")
modules.Config:OpenSettings("guild");assert(selectedPath[1]=="chat" and selectedPath[2]=="guild")
modules.Config:OpenSettings("appearance", "windows");assert(selectedPath[2]=="appearance" and #selectedPath==2)
modules.Config:OnSlashCommand("opacity");assert(selectedPath[1]=="chat" and selectedPath[2]=="visibility")
modules.Config:OnSlashCommand("stuns")
assert(selectedPath[1]=="stunMeters","Stun Meters command did not open standalone settings")
modules.Ellesmere.optionsRegistered=true
EllesmereUI={OpenPlugin=function(id,section,page) nativeSection,nativePage=section,page;return true end}
modules.Config:OpenSettings("appearance")
assert(nativeSection=="chat" and nativePage=="Appearance","EUI deep link failed")
modules.Config:OpenSettings("appearance", "windows")
assert(nativeSection=="chat" and nativePage=="Appearance")
modules.Config:OpenSettings("windows")
assert(nativeSection=="chat" and nativePage==options.args.chat.args.windows.name)
modules.Config:OpenSettings("whispers")
assert(nativeSection=="chat" and nativePage==options.args.chat.args.whispers.name)
modules.Config:OpenSettings("guild");assert(nativeSection=="chat" and nativePage=="Guild")
modules.Config:OpenSettings("party");assert(nativeSection=="chat" and nativePage=="Party & Raid")
modules.Config:OnSlashCommand("opacity");assert(nativeSection=="chat" and nativePage=="Visibility")
modules.Config:OnSlashCommand("stuns")
assert(nativeSection=="stunMeters","Stun Meters command did not open Ellesmere settings")
EllesmereUI.OpenPlugin=function()error("optional integration failure")end
modules.Config:OpenSettings("whispers")
assert(selectedPath[2]=="whispers","failed EUI integration did not fall back")
-- Render both native pages with narrow widgets and verify that each is directly addressable.
local rendered,clicked={},0
local function label(text)
 return {IsObjectType=function(_,kind)return kind=="FontString"end,
 GetStringWidth=function()return #text*8 end,GetStringHeight=function(self)return math.ceil(#text*8/(self.width or 9999))*16 end,
 SetWidth=function(self,w)self.width=w end,SetWordWrap=function()end,SetMaxLines=function()end}
end
local function row(text)
 local l=label(text)
 local b={width=200,IsObjectType=function(_,kind)return kind=="Button"end,GetRegions=function()return l end,
 SetWidth=function(self,w)self.width=w end,GetWidth=function(self)return self.width end,SetHeight=function(self,h)self.height=h end}
 return {GetChildren=function()return b end,GetWidth=function()return 270 end,SetHeight=function(self,h)self.height=h end,button=b,label=l}
end
local widgets={}
function widgets:Button(parent,text,y,callback)local r=row(text);r.callback=callback;rendered[#rendered+1]=r;return r,50 end
function widgets:Dropdown()error("navigation must use named pages, not dropdowns")end
local synthetic={type="group",args={chat={type="group",name="Chat",childGroups="tree",args={
 windows={type="group",name="Chat windows",childGroups="tab",args={
  first={type="group",name="First",order=1,args={action={type="execute",name="A long action label that must wrap within the button",func=function()clicked=clicked+1 end}}},
  second={type="group",name="Second",order=2,args={action={type="execute",name="Second action",func=function()clicked=clicked+10 end}}}
 }}
}}}}
function core.Libs.AceConfigRegistry:GetOptionsTable()return synthetic end
EllesmereUI={Widgets=widgets,CONTENT_PAD=20,IsSearchPrebuild=function()return false end}
local modulesList=modules.Ellesmere:BuildOptionModules(synthetic)
local windows
for _,module in ipairs(modulesList) do if module.key=="chat_windows" then windows=module end end
assert(windows and table.concat(windows.pages,",")=="First,Second")
local parent={GetWidth=function()return 310 end}
windows.buildPage("First",parent,0)
assert(#rendered==1 and rendered[1].button.width<=230)
assert(rendered[1].button.height>32,"long native action did not wrap")
assert(rendered[1].label.width<rendered[1].button.width)
rendered[1].callback();assert(clicked==1)
windows.buildPage("Second",parent,0)
rendered[2].callback();assert(clicked==11,"page action not routed")
EllesmereUI.IsSearchPrebuild=function()return true end
for _,page in ipairs(windows.pages) do windows.buildPage(page,parent,0) end
assert(#rendered==4,"search omitted a page")

-- A dropdown label must resolve in both AceConfig and Ellesmere, even without a selection.
local access = options.args.whitelist.args
function modules.Config:Print(text) notice=text end
local person = access.person
function core.Libs.AceConfigRegistry:GetOptionsTable() return options end
local whitelist
for _,module in ipairs(modules.Ellesmere:BuildOptionModules(options)) do
 if module.key=="whitelist" then whitelist=module end
end
function widgets:SectionHeader() return nil,30 end
function widgets:Toggle() return nil,50 end
local labelText, menu, choose
function widgets:Dropdown(_,_,_,values,get,set,order)
 labelText, menu, choose = values[get()] or tostring(get()), order, set
 return nil,50
end
local function checkPicker(expected, keys, selected)
 labelText=nil
 whitelist.buildPage(whitelist.pages[1],parent,0)
 assert(labelText==expected,"Ellesmere displayed "..tostring(labelText))
 assert(person.values()[person.get()]==expected)
 assert(table.concat(menu,",")==keys and person.disabled()==(keys==""))
 assert(access.remove.disabled()==(not selected))
 assert(access.acceptInvite.disabled()==(not selected) and access.resetInstances.disabled()==(not selected))
end
checkPicker("No characters yet","",false)
assert(next(core.db.char.whitelist)==nil)
-- Saved character data survives a reload without an implicit editing target.
core.db.char.whitelist["zed-home"]={name="Zed-Home",grants={acceptInvite=true}}
checkPicker("Select a character","zed-home",false)
access.add.set(nil,"Ada-Home")
checkPicker("Ada-Home","ada-home,zed-home",true)
choose("zed-home")
checkPicker("Zed-Home","ada-home,zed-home",true)
assert(access.acceptInvite.get())
do
 local confirmation={}
 assert(access.remove.confirm(confirmation):find(person.values()[person.get()],1,true))
 access.remove.func(confirmation)
end
checkPicker("Select a character","ada-home",false)
choose("zed-home") -- stale click from the previous menu
checkPicker("Select a character","ada-home",false)
choose("ada-home")
do
 local confirmation={}
 assert(access.remove.confirm(confirmation):find(person.values()[person.get()],1,true))
 access.remove.func(confirmation)
end
checkPicker("No characters yet","",false)
assert(next(core.db.char.whitelist)==nil)
''')
print('Settings layout passed: Chat hierarchy, one layout owner, standalone/EUI deep links and failure fallback, narrow action wrapping, direct page routing, search widgets and whitelist picker states.')

lua.execute("""
local profile=core.db.profile
profile.timestampsEnabled=false;profile.timestampAllWindows=false;profile.timestampAllWindowsPolicyVersion=nil
modules.Config:RefreshConfig()
assert(profile.timestampsEnabled and profile.timestampAllWindows and profile.timestampAllWindowsPolicyVersion==1)
profile.timestampsEnabled=false;modules.Config:RefreshConfig()
assert(not profile.timestampsEnabled,"reload normalization re-enabled clocks after user turned them off")
""")

groups = settings_runtime()
register_ellesmere(groups)
enable_inputs(groups)
groups.execute("""
local W,api,dialog=modules.Whispers,EllesmereUI,core.Libs.AceConfigDialog
local whispers=options.args.chat.args.whispers.args
local page=whispers.workspaces
whispers.groupsButton.func(nil,true)
local ace={appName="Sunder",uiName="AceConfigDialog-3.0"}
local aceShown,nativeShown=true,true
dialog.OpenFrames={Sunder={frame={IsShown=function() return aceShown end}}}
function dialog:Close(app) assert(app=="Sunder");aceShown=false end
function api.GetPluginModuleKey(_,key) return key end
function api:GetActiveModule() return "chat" end
function api:GetActivePage() return "Whispers" end
function api:IsShown() return nativeShown end
function api:Hide() nativeShown=false end
-- Keep real group creation, opening and retirement. Stand in for the WoW room frames.
function GetTime() return 42 end
function W:LayoutHub() end
function W:SetMinimized(value) self.minimized=value end
function W:EnsureHub()
  if self.hub then return end
  self.hub=makeFrame("Frame")
  function self.hub:Show() self.visible=true end
  function self.hub:Hide() self.visible=false end
  function self.hub:IsShown() return self.visible end
  function self.hub:ClearAllPoints() end
end
page.args.name.set(nil,"Fishing")
page.args.create.func()
local host=assert(W.workspaces.group1)
local cfg=core.db.profile.whispers
local function checkOpen(window,name)
  local entry=page.args.workspace_group1
  assert(entry.name==name)
  local args=entry.args
  local rows=renderNative("chat","Whispers")
  window:CloseMessages()
  cfg.enabled=false
  assert(args.open.disabled())
  args.open.func(ace);rows[args.open.name].set()
  assert(aceShown and nativeShown and not window.hub:IsShown(),"Disabled group launch dismissed settings")
  cfg.enabled=true
  args.open.func(ace)
  assert(window.hub:IsShown() and not aceShown and nativeShown,"Open group did not dismiss only standalone settings")
  aceShown=true
  window:CloseMessages()
  rows[args.open.name].set()
  assert(window.hub:IsShown() and aceShown and not nativeShown,"Open group did not dismiss only Ellesmere settings")
  nativeShown=true
  assert(args.keep.width=="full" and args.collapse.width=="relative","Group rebuild lost control sizing")
end
checkOpen(host,"Fishing")
host:RenameWorkspace("Friends")
checkOpen(host,"Friends")
local saved=host:HubSettings()
local args=page.args.workspace_group1.args
local rows=renderNative("chat","Whispers")
local keep,collapse,open=rows[args.keep.name],rows[args.collapse.name],rows[args.open.name]
host.collapseAnimation=true
host.finishCollapse=function() host.collapseAnimation=nil;host.minimized=true;host.finishCollapse=nil end
host.hubOpenedAt=0
keep.set(false);collapse.set("BOTTOM")
assert(not saved.keepMessagesOpen and saved.minimizeEdge=="BOTTOM" and host.hubOpenedAt==42)
assert(host.collapseAnimation and host.finishCollapse,"A preference interrupted the current transition")
host.finishCollapse()
assert(host.minimized,"Changing a future preference restored the group")
assert(not args.keep.get() and args.collapse.get()=="BOTTOM")
args.keep.set(nil,true);args.collapse.set(nil,"TOP")
assert(keep.get() and collapse.get()=="TOP")
local function rejectStale(window)
  local target=window:HubSettings()
  target.keepMessagesOpen,target.minimizeEdge=true,"TOP"
  window:CloseMessages()
  window.minimized,window.hubOpenedAt=true,0
  args.keep.set(nil,false);args.collapse.set(nil,"BOTTOM");args.open.func(ace)
  keep.set(false);collapse.set("BOTTOM");open.set()
  assert(target.keepMessagesOpen and target.minimizeEdge=="TOP","Old settings edited "..window.hostId)
  assert(window.minimized and window.hubOpenedAt==0 and window.windowManuallyClosed,"Old controls reopened "..window.hostId)
  assert(aceShown and nativeShown and args.open.disabled(),"Stale launch dismissed settings or stayed enabled")
  target.minimizeEdge="BOTTOM"
  assert(not args.keep.get() and args.collapse.get()=="TOP","Old getters exposed "..window.hostId)
end
assert(W:RemoveWorkspace("group1") and not page.args.workspace_group1)
rejectStale(W)
local replacement=W:CreateWorkspace("Friends")
assert(replacement.hostId=="group1" and replacement:HubSettings()~=saved)
rejectStale(replacement)
checkOpen(replacement,"Friends")
assert(W:RemoveWorkspace("group1"))
core.db.char.messageWorkspaces.group1={name="Saved",keepMessagesOpen=true,minimizeEdge="BOTTOM"}
W:WorkspaceSettingsChanged()
local restored=page.args.workspace_group1.args
local cached=renderNative("chat","Whispers")
assert(restored.keep.get() and restored.collapse.get()=="BOTTOM")
assert(cached[restored.keep.name].get() and cached[restored.collapse.name].get()=="BOTTOM")
assert(not W.workspaces.group1,"Browsing settings reactivated a retired group shell")
restored.keep.set(nil,false);cached[restored.collapse.name].set("TOP")
assert(not restored.keep.get() and restored.collapse.get()=="TOP" and not W.workspaces.group1)
whispers.visibility.args.collapse.set(nil,"TOP")
assert(cfg.minimizeEdge=="TOP" and W.minimized and W.windowManuallyClosed,"A collapse preference reopened Whispers")
whispers.routing.args.open.func(ace)
assert(W.hub:IsShown() and not aceShown,"Rebuilding Groups broke the original Whispers action")

local savedGroups={group1={name="Messages 1"},group2={},group3={name="  "},group4={name=false},
  group5={name="Messages2026"},group6={name="after hours"},group7={name="After hours"},
  favorites={name="Retired"},guild={name="Reserved"},party={name="Reserved"},bad=false}
core.db.char.messageWorkspaces=savedGroups
W:WorkspaceSettingsChanged()
local choices=options.args.chat.args.visibility.args.windows.values()
local previous=0
for _,pair in ipairs({{"group6","after hours"},{"group7","After hours"},{"group5","Messages2026"},
    {"group1","Whispers 1"},{"group2","Whispers 2"},{"group3","Whispers 3"},{"group4","Whispers 4"}}) do
  local id,expected=unpack(pair)
  local entry=assert(page.args["workspace_"..id])
  assert(entry.name==expected and choices["workspace:"..id]=="Whisper group: "..expected,
    "Group and opacity settings disagree about "..id..": "..tostring(entry.name))
  assert(entry.order>previous,"Group settings lost deterministic label order")
  previous=entry.order
  assert(not W.workspaces[id],"Label lookup instantiated "..id)
end
for _,id in ipairs({"favorites","guild","party","bad"}) do
  assert(not page.args["workspace_"..id] and not choices["workspace:"..id],"Invalid group offered in settings")
end
assert(savedGroups.group1.name=="Messages 1" and not savedGroups.group2.name,"Browsing rewrote saved names")
""")

profiles = settings_runtime()
profiles.execute("""
local host=modules.Ellesmere
EllesmereUI={RegisterPlugin=function()error("optional plugin unavailable") end}
assert(pcall(host.RegisterOptions,host) and not host.optionsRegistered,
  "Throwing plugin registration prevented standalone fallback")
""")
register_ellesmere(profiles)
profiles.execute("""
local home=renderNative("home")
assert(#dualRows==4,"Search prebuild missed the paired Home shortcuts")
for _,action in ipairs({"whispers","favorites","guild","party","search","history"}) do
  assert(home[options.args.home.args[action].name])
end
""")
enable_inputs(profiles)
profiles.execute("""
local cfg,W=core.db.profile.whispers,modules.Whispers
local home=options.args.home.args
local api=EllesmereUI
local active="home"
local shown=true
function api.GetPluginModuleKey(id,key) return id.."/"..key end
function api:GetActiveModule() return "Sunder/"..active end
function api:IsShown() return shown end
function api:Hide() shown=false end
local panel=renderNative("home")
local previous=W.SetPeopleFilter
local filtered=0
function W:SetPeopleFilter() filtered=filtered+1 end
cfg.enabled=false
assert(not W:OpenFavoritesView() and not W.hub and filtered==0,"Disabled Whispers modified its favorites filter")
assert(dualRows[1][1].disabled() and dualRows[1][2].disabled())
panel[home.whispers.name].set();panel[home.favorites.name].set()
assert(shown and not W.hub and filtered==0)
cfg.enabled=true;cfg.conversationLayout="tabs"
assert(not W:OpenFavoritesView() and not W.hub and filtered==0,"Conversation tabs silently changed an invisible filter")
assert(not dualRows[1][1].disabled() and dualRows[1][2].disabled())
cfg.conversationLayout="list";W.SetPeopleFilter=previous
local opened=false
function W:OpenMessages() opened=true;return true end
panel[home.whispers.name].set()
assert(opened and not shown,"Native settings still cover Whispers")
shown=true;active="other"
panel[home.whispers.name].set()
assert(shown,"Stale shortcut dismissed another Ellesmere module")
active="home"
function modules.GuildChat:Open() return false end
panel[home.guild.name].set()
assert(shown,"Failed Guild open dismissed native settings")
local groups=options.args.chat.args
local function open(module,page,option)
  shown=true;active=module
  local rows=renderNative(module,page)
  rows[option.name].set()
  assert(not shown,"Native room button left settings covering "..page)
end
function modules.GuildChat:Open() return true end
function modules.PartyChat:Open(_,_,history) lastHistory=history;return true end
open("chat","Guild",groups.guild.args.open)
open("chat","Party & Raid",groups.party.args.open)
open("chat","Party & Raid",groups.party.args.history)
assert(lastHistory)
-- Opening an already active practice session should reveal it, not end it.
local practice=core.Components.ChatPractice
practice.active=true
open("about","Practice",options.args.about.args.practice.args.practice)
assert(practice.active,"opening practice in settings ended the current session")
local dialog=core.Libs.AceConfigDialog
local closed
dialog.OpenFrames={Sunder={frame={IsShown=function()return true end}}}
function dialog:Close(app)closed=app end
options.args.about.args.practice.args.practice.func({appName="Sunder",uiName="AceConfigDialog-3.0"})
assert(closed=="Sunder" and practice.active,"standalone settings still cover practice")
local ace={appName="Sunder",uiName="AceConfigDialog-3.0"}
local available=false
local view={IsShown=function()return available end,IsVisible=function()return available end}
function modules.Auctions:ShowView() self.window={frame=view} end
core.db.profile.auctions.enabled=true
C_EquipmentSet={GetEquipmentSetIDs=function()return {} end,GetEquipmentSetInfo=function()end}
PaperDollFrame={EquipmentManagerPane=view,IsShown=function()return true end}
PAPERDOLL_SIDEBARS={{}}
function ToggleCharacter() end
function GetPaperDollSideBarFrame() return view end
function PaperDollFrame_SetSidebar() end
options.args.fishing.args.gearSetup.func(nil,true)
for _,pair in ipairs({{"auctions",options.args.auctions.args.open},{"fishing",options.args.fishing.args.equipment}}) do
  local key,option=unpack(pair)
  closed=nil;active=key;shown=true;available=false
  local row=assert(renderNative(key)[option.name])
  row.set();option.func(ace)
  assert(not closed and shown,"unavailable destination dismissed settings")
  available=true
  row.set();option.func(ace)
  assert(closed=="Sunder" and not shown,"settings still cover "..key)
end
closed=nil;shown=true;active="fishing"
local combat=InCombatLockdown;InCombatLockdown=function()return true end
options.args.fishing.args.equipment.func(ace)
assert(not closed and shown,"combat lockout dismissed settings")
InCombatLockdown=combat
C_EquipmentSet=nil
dialog.OpenFrames,dialog.Close=nil,nil
practice:Stop()
open("chat","Whispers",groups.whispers.args.routing.args.open)
api.GetPluginModuleKey=nil;api.GetActiveModule=nil;api.Hide=nil;api.IsShown=nil
""")
profiles.execute("""
local api=EllesmereUI
local host=modules.Ellesmere
local active="home"
function api.GetPluginModuleKey(_,key) return key end
function api:GetActiveModule() return active end
local home=renderNative("home")
assert(pcall(host.ScheduleOptionsRefresh,host,true),"Partial host without RefreshPage broke settings")
local rebuilt,refreshed,dropped=0,0,0
local previous,tasks=C_Timer.After,{}
function C_Timer.After(_,fn) tasks[#tasks+1]=fn end
local function tick()
  local callbacks=tasks
  tasks={}
  for _,fn in ipairs(callbacks) do fn() end
end
function api:RefreshPage(force)
  if force then rebuilt=rebuilt+1 else refreshed=refreshed+1 end
end
function api:InvalidateModulePageCache() dropped=dropped+1 end
local opened=0
function modules.Whispers:OpenMessages() opened=opened+1 end
home[options.args.home.args.whispers.name].set();tick()
assert(opened==1 and rebuilt==0 and refreshed==0 and dropped==0,"Navigation discarded cached settings")
local function restore(key,page)
  active=key
  local module=nativeModules[key]
  module.onPageCacheRestore(page or module.pages[1])
  tick()
end
restore("home")
active="chat"
local page="Visibility"
options.args.chat.args.visibility.args.choose.func(nil,true)
local panel=renderNative(active,page)
restore(active,page)
assert(rebuilt==0 and refreshed==0 and dropped==0,"Unchanged page rebuilt on cache restore")
local opacity=options.args.chat.args.visibility.args
local combat=opacity.combat.args
local standard=opacity.standardWindows.args
panel[standard.guild.name].set(false);tick()
assert(refreshed==1 and rebuilt==0 and dropped==0,
  "Value-only toggle discarded its page "..refreshed.."/"..rebuilt.."/"..dropped)
panel[combat.combatEnabled.name].set(false);tick()
assert(rebuilt==1 and dropped==0 and combat.combatOpacity.disabled(),"Disabled state went stale after a toggle")
renderNative(active,page)
core.db.char.messageWorkspaces={one={name="Original name"}}
restore(active,page)
assert(rebuilt==2,"New workspace was missing on cached opacity page")
local changed=renderNative(active,page)
assert(changed["Whisper group: Original name"])
core.db.char.messageWorkspaces.one.name="Renamed"
restore(active,page)
assert(rebuilt==3,"Workspace label stayed stale on cached opacity page")
renderNative(active,page)
restore(active,page)
assert(rebuilt==3 and dropped==0,"Unchanged dynamic choices forced another rebuild")
core.db.char.messageWorkspaces={}
restore(active,page)
assert(rebuilt==4,"Removing the final workspace left an obsolete control")
renderNative(active,page)
core.db.profile.chatOpacity.combatEnabled=true
restore(active,page)
assert(rebuilt==5,"Cached page retained disabled controls")
active="profile"
renderNative("profile")
restore("profile")
assert(rebuilt==5,"Unchanged profile choices required a rebuild")
active="home"
renderNative("home")
core.db:SetProfile("Profile created elsewhere")
core.db:SetProfile("Default")
tick()
assert(rebuilt==5 and dropped==0,"An unrelated profile change discarded the Home page")
restore("profile")
assert(rebuilt==6,"Profile list or disabled controls stayed stale after switching pages")
core.db:DeleteProfile("Profile created elsewhere")
tick()
active="chat"
local pageName="Windows"
local windowPage=options.args.chat.args.windows.args
assert(windowPage.section3.hidden())
windowPage.inspector.args.advanced.func()
assert(not windowPage.section3.hidden())
renderNative(active,pageName)
local width=options.args.chat.args.windows.args.section3.args.minimumWidth
local minimum=width.min
width.min=minimum+1
local previousBuilds=rebuilt
restore(active,pageName)
assert(rebuilt==previousBuilds+1,"Window bounds stayed stale on a cached slider")
width.min=minimum
windowPage.inspector.args.advanced.func()
C_Timer.After=previous
api.GetPluginModuleKey=nil
""")
profiles.execute("""
local opt=options.args.home.args
local home=renderNative("home",nil,1005)
assert(#dualRows==4 and dualRows[3][2].width<=417)
assert(dualRows[1][1].text==opt.whispers.name and dualRows[1][2].text==opt.favorites.name)
assert(dualRows[2][1].text==opt.guild.name and dualRows[2][2].text==opt.party.name)
assert(dualRows[3][1].text==opt.search.name and dualRows[3][2].text==opt.history.name)
assert(dualRows[4][1].text==opt.windows.name and dualRows[4][2].text==opt.appearance.name)
local opened={}
function modules.Whispers:OpenMessages() opened[#opened+1]="messages" end
function modules.Whispers:OpenFavoritesView() opened[#opened+1]="favorites" end
home[opt.whispers.name].set(); home[opt.favorites.name].set()
assert(table.concat(opened,",")=="messages,favorites","Paired handlers targeted the wrong command")
opt.whispers.disabled=true
assert(dualRows[1][1].disabled() and not dualRows[1][2].disabled())
home[opt.whispers.name].set()
assert(#opened==2)
opt.whispers.disabled=nil
local narrow=renderNative("home",nil,430)
assert(#dualRows==0 and narrow[opt.search.name] and narrow[opt.history.name])
EllesmereUI.Widgets.DualRow=nil
local legacy=renderNative("home")
assert(#dualRows==0 and legacy[opt.whispers.name] and legacy[opt.favorites.name])
""")
profiles.execute("""
local db=core.db
local profile=options.args.profile
local args=profile.args
local previous=0
for _,key in ipairs({"current","choose","new","copyfrom","transfer","manage","delete","reset"}) do
  assert(args[key].order>previous,"Profile action out of order: "..key)
  previous=args[key].order
end
assert(args.new.name=="Create profile" and args.transfer.args.newProfileName.name=="Name for imported profile")
assert(args.current.width=="full" and args.current.name({handler=profile.handler}):match("^Current profile:"))
assert(args.choose.name=="Switch profile" and args.copyfrom.name=="Copy from")
assert(args.delete.name=="Delete profile" and args.reset.name=="Reset profile")
assert(args.delete.hidden() and args.reset.hidden())
args.manage.func(nil,true)
for _,key in ipairs({"choose","new","copyfrom","delete"}) do
  assert(args[key].width=="relative" and args[key].relWidth==.49)
end
function selectProfileName(picker,name)
  local selected
  for _,key in ipairs(picker.order) do
    if picker.values[key]==name then
      assert(not selected,"Duplicate profile label "..name)
      selected=key
    end
  end
  picker.set(assert(selected,"Missing profile "..name))
end
renderNative("profile",nil,410)
local narrow=inputs[args.new.name]
assert(narrow.width+narrow.accept.width+52<=narrow.parent.width and narrow.parent.height>50,
  "New profile input overflows the narrow layout")
EllesmereUI.WB_COLOURS={}
function EllesmereUI.MakeStyledButton(button,text,_,colours,onClick)
  assert(colours==EllesmereUI.WB_COLOURS and text=="Accept")
  button.styled=true; button:SetScript("OnClick",onClick)
end
EllesmereUI.PanelPP={CreateBorder=function(container) container.border=true end}
local panel=renderNative("profile")
local new=assert(inputs[args.new.name])
local paste=inputs[args.transfer.args.importText.name]
assert(paste.horizontal=="LEFT" and paste.vertical=="TOP" and (paste.height or 0)>=42,
  "An empty multiline editor needs an initial visible area")
local scroll=paste.parent
local function innerHeight(child, parentHeight)
  return parentHeight+child.anchors.TOPLEFT[3]-child.anchors.BOTTOMRIGHT[3]
end
local box=scroll.parent
local page=innerHeight(scroll,innerHeight(box,box.parent.height))
assert(paste.height<=page, "An empty editor must not show an overflow thumb")
function paste:HasFocus() return self.focus end
function scroll:GetHeight() return 60 end
function scroll:GetVerticalScroll() return self.offset or 0 end
function scroll:SetVerticalScroll(n) self.offset=n end
paste:fire("OnCursorChanged",0,-110,0,14)
assert(not scroll.offset,"A synthetic cursor change must not scroll a passive field")
paste.focus=true
paste:fire("OnCursorChanged",0,-110,0,14)
assert(scroll.offset==64)
paste:fire("OnCursorChanged",0,-20,0,14)
assert(scroll.offset==20)
paste.focus=nil
assert(new.accept.styled and inputs[args.transfer.args.importText.name].parent.parent.border,
  "Input rows did not use the available Ellesmere button and panel styling")
new:SetText("Partly typed");new:ClearFocus()
assert(db:GetCurrentProfile()=="Default" and not db.profiles["Partly typed"],"Leaving New created a profile")
for _,key in ipairs({"copyfrom","delete"}) do
  local picker=panel[args[key].name]
  assert(picker.values[picker.value]=="No other profiles" and #picker.order==0,"Missing empty profile label")
end
local name="Width Chat Lock Frame"
new:SetText(name); new:fire("OnEnterPressed")
assert(db:GetCurrentProfile()==name)
db.profile.bodyPadding=22
local original=args.reset.name
args.reset.name="Reset"
renderNative("profile")
assert(db.profile.bodyPadding==22,"A label matching a profile method executed while rendering")
args.reset.name=original
panel=renderNative("profile")
for _,key in ipairs({"copyfrom","delete"}) do
  local picker=panel[args[key].name]
  assert(picker.values[picker.value]=="Select a profile" and #picker.order==1 and picker.values[picker.order[1]]=="Default")
end
new=inputs[args.new.name]
new:SetText("Default");new.accept:fire("OnClick")
assert(db:GetCurrentProfile()==name and notice,"Accept silently switched to an existing profile")
new:SetText("Another");new:fire("OnTextChanged",true);new.accept:fire("OnClick")
assert(db:GetCurrentProfile()=="Another")
db.profile.bodyPadding=14
panel=renderNative("profile")
popup=nil;selectProfileName(panel[args.copyfrom.name],name)
assert(popup and popup.text:find(name,1,true) and popup.text:find("Another",1,true))
assert(db.profile.bodyPadding==14,"Copy ran before confirmation")
db:SetProfile("Default");db.profile.bodyPadding=18
popup.accept()
assert(db.profile.bodyPadding==18,"Copy targeted a different profile after opening the prompt")
panel=renderNative("profile")
selectProfileName(panel[args.copyfrom.name],name);popup.accept()
assert(db.profile.bodyPadding==22)
popup=nil;panel[args.reset.name].set()
assert(popup and popup.text:find("Default",1,true) and db.profile.bodyPadding==22)
db:SetProfile(name);popup.accept()
assert(db.profile.bodyPadding==22,"Reset changed a different profile")
panel=renderNative("profile")
panel[args.reset.name].set();popup.accept()
assert(db.profile.bodyPadding==8)
popup=nil;selectProfileName(panel[args.delete.name],"Another")
assert(popup and popup.text:find("Another",1,true) and db.profiles.Another)
db:DeleteProfile("Another");db:SetProfile("Another");db.profile.bodyPadding=17;db:SetProfile(name)
popup.accept()
assert(db.profiles.Another and db.profiles.Another.bodyPadding==17,"Delete targeted a replacement profile")
panel=renderNative("profile")
selectProfileName(panel[args.delete.name],"Another");popup.accept()
assert(not db.profiles.Another)
local transfer=args.transfer.args
local encoded=assert(modules.ProfileTransfer:Export({frameWidth=1300}))
transfer.importText.set(nil,encoded)
local tooLong=string.rep("x",51)
transfer.newProfileName.set(nil,"Previous")
assert(not transfer.importNew.disabled())
assert(type(transfer.newProfileName.validate(nil,tooLong))=="string")
assert(transfer.importNew.disabled(),"Invalid name left the previous import name active")
transfer.newProfileName.set(nil,tooLong)
assert(transfer.importNew.disabled(),"AceDB cannot create an overlong import name")
transfer.importNew.func()
assert(db:GetCurrentProfile()==name)
panel=renderNative("profile")
local replace=panel[transfer.replaceProfile.name]
popup=nil;replace.set()
assert(popup and popup.text:find(name,1,true) and db.profile.frameWidth~=1300)
db:SetProfile("Default");local width=db.profile.frameWidth;popup.accept()
assert(db.profile.frameWidth==width,"Replace targeted a different active profile")
local standalone={}
assert(transfer.replaceProfile.confirm(standalone):find("Default",1,true))
transfer.importText.set(nil,assert(modules.ProfileTransfer:Export({frameWidth=1410})))
transfer.replaceProfile.func(standalone)
assert(db.profile.frameWidth==width,"Replace targeted a different import after confirmation")
replace.set();popup.accept()
assert(db.profile.frameWidth==1410)
assert(type(transfer.importText.validate(nil,"invalid"))=="string")
assert(transfer.replaceProfile.disabled() and transfer.importNew.disabled(),"Invalid import left the previous payload active")
""")
profiles.execute("""
local reset=options.args.chat.args.visibility.args.reset
local clear=options.args.chat.args.whispers.args.display.args.clear
local db=core.db
local opacityInfo,historyInfo={},{}
assert(reset.confirm(opacityInfo) and clear.confirm(historyInfo))
db:SetProfile("Other")
local archive={retained=true}
db.char.whisperArchive=archive
db.profile.keepWhisperTabs=true
db.profile.chatOpacity.activeOpacity=.6
reset.func(opacityInfo);clear.func(historyInfo)
assert(db.profile.chatOpacity.activeOpacity==.6,"Standalone reset followed a profile switch")
assert(db.char.whisperArchive==archive and db.profile.keepWhisperTabs,"Standalone history removal followed a profile switch")
options.args.chat.args.whispers.args.display.args.more.func(nil,true)
local history=renderNative("chat","Whispers")
popup=nil; history[clear.name].set()
assert(popup and popup.text==clear.confirmText)
db:SetProfile("Default");popup.accept()
assert(db.char.whisperArchive==archive,"Ellesmere history removal followed a profile switch")
db.profile.chatOpacity.activeOpacity=.63
reset.func(opacityInfo)
assert(db.profile.chatOpacity.activeOpacity==.63,"Rejected confirmation could be replayed on return")
db:SetProfile("Other");popup.accept()
assert(db.char.whisperArchive==archive,"Ellesmere replayed a rejected confirmation on return")
db.profile.keepWhisperTabs=true
local accepted={}
assert(clear.confirm(accepted))
clear.func(accepted)
assert(not db.char.whisperArchive and not db.profile.keepWhisperTabs)
db.char.whisperArchive=archive
clear.func(accepted)
assert(db.char.whisperArchive==archive,"A stale confirmation could run twice")
""")
profiles.execute("""
local profile=options.args.profile
local args=profile.args
local db=core.db
local names={"MAGE","Mage","---Raid","_noLoc","profile:---Raid"}
for i,name in ipairs(names) do db:SetProfile(name);db.profile.bodyPadding=i end
db:SetProfile("Default")
local panel=renderNative("profile")
for _,option in ipairs({args.choose,args.copyfrom,args.delete}) do
  local picker=panel[option.name]
  assert(picker.values._noLoc==true,"Profile name masks dropdown metadata")
  for _,key in ipairs(picker.order) do
    assert(type(key)~="string" or not key:match("^%-%-%-"),"Ellesmere renders this profile as a divider")
  end
  local info={handler=profile.handler,arg=option.arg}
  local labels=type(option.values)=="function" and option.values(info) or profile.handler:ListProfiles(info)
  for _,name in ipairs(names) do assert(labels[name]==name,"Standalone renamed profile "..name) end
end
for _,name in ipairs(names) do
  selectProfileName(panel[args.choose.name],name)
  assert(db:GetCurrentProfile()==name)
  local current=renderNative("profile")[args.choose.name]
  assert(current.values[current.get()]==name)
end
db:SetProfile("Default")
selectProfileName(panel[args.copyfrom.name],"---Raid")
assert(popup.text:find("'---Raid'",1,true));popup.accept()
assert(db.profile.bodyPadding==3)
selectProfileName(panel[args.delete.name],"_noLoc")
assert(popup.text:find("_noLoc",1,true));popup.accept()
assert(not db.profiles._noLoc and db.profiles["---Raid"] and db.profiles["profile:---Raid"])
""")

# Translating fragments of an unknown sentence or a user name makes the
# two hosts show a different target from the one a confirmation acts on.
for locale in LOCALES:
    localized = settings_runtime(locale)
    register_ellesmere(localized)
    enable_inputs(localized)
    check_locale(localized)
    localized.execute("""
    local name="Width Chat Lock Frame"
    core.db:SetProfile(name)
    local profile=options.args.profile
    local ace=core.Libs.AceDBOptions:GetOptionsTable(core.db)
    assert(profile.args.new.name==ace.args.new.name and profile.args.new.name~="Create profile")
    local label=profile.args.transfer.args.newProfileName.name
    assert(label==core:Localize("Name for imported profile") and label~="Name for imported profile")
    local current=profile.args.current.name({handler=profile.handler})
    assert(current:find(name,1,true),locale.." changed the profile label to "..current)
    assert(core:Localize("FrameRate and Widths")=="FrameRate and Widths",locale.." translated part of an unknown label")
    assert(core:Localize("Width")~="Width")
    local width=options.args.chat.args.windows.args.inspector.args.width
    assert(width.name==core:Localize("Width"))
    local description=core:Localize("Sets the width of the chat frame in pixels.\\nDefault: 600")
    assert(description:find("600") and not description:find("Sets the width",1,true))
    assert(core:Localize("|cffffd100Width|r")=="|cffffd100"..width.name.."|r")
    local module,page=modules.Ellesmere:GetOptionsDestination(core:GetSettingsPath("windows"))
    assert(module=="chat" and page==options.args.chat.args.windows.name)
    renderNative(module,page)
    assert(inputs[width.name]:GetText()==width.get(),"Localized link does not open width settings")
    local picker=renderNative("profile")[profile.args.choose.name]
    assert(picker.values[picker.value]==name and picker.values._noLoc,"Ellesmere can translate a profile name")
    """)

# Exercise the exported profile through AceDB reset, merge and normalizers.
lua.execute("""
local transfer,db=modules.ProfileTransfer,core.db
local defaults=core.defaults.profile
local function roundtrip(data)
  return transfer:Import(assert(transfer:Export(data)),defaults)
end
local current=db.profile
modules.PartyChat:InitializeOpenPolicy()
options.args.chat.args.party.args.automatic.set(nil,true)
current.whispers.movementLocked=true
current.whispers.name="À bientôt · 友達"
db.char.messageWorkspaces={group1={name="Local group"}}
current.itemProtection.bagControls=false;current.itemProtection.alwaysShowControls=true
current.bodyPadding=12;current.timestampsEnabled=false;current.timestampAllWindows=false
current.nameplates.overrides={nameplateShowEnemies="1",nameplateMaxDistance="38",nameplateMinScale="default"}
current.nameplates.advancedEnabled=true
current.chatTabIconOverrides={ChatFrame1="favorite"}
current.tabOrder={"ChatFrame1","ChatFrame2"}
local encoded=assert(transfer:Export(current))
current.nameplates.advancedEnabled=false
local distance="25"
C_CVar={
  GetCVar=function(key) if key=="nameplateMaxDistance" then return distance end end,
  SetCVar=function(key,value) if key=="nameplateMaxDistance" then distance=value;return true end end,
}
modules.Nameplates:OnEnable()
local imported=assert(transfer:Import(encoded,defaults))
assert(imported.nameplates.overrides.nameplateMaxDistance=="38" and imported.nameplates.overrides.nameplateMinScale=="default")
assert(imported.chatTabIconOverrides.ChatFrame1=="favorite" and imported.tabOrder[2]=="ChatFrame2")
assert(imported.itemProtection.bagControls==false and imported.itemProtection.alwaysShowControls)
assert(imported.whispers.movementLocked)
assert(imported.whispers.name=="À bientôt · 友達","main Whispers title lost on export")
assert(not imported.messageWorkspaces and not encoded:find("Local group",1,true))
assert(not roundtrip({whispers={name=3}}),"non-string title accepted")
assert(imported.partyChat.autoOpenConfigured and imported.partyChat.autoOpenPolicyVersion==1)
assert(imported.settingsVersion==current.settingsVersion and imported.timestampAllWindowsPolicyVersion==1)
local args=options.args.profile.args.transfer.args
assert(args.importText.validate(nil,encoded)==true)
args.importText.set(nil,encoded);args.newProfileName.set(nil,"Chat History")
local observer={}
db.RegisterCallback(observer,"OnProfileChanged",function(_,database) observer.width=database.profile.bodyPadding end)
assert(not args.importNew.disabled());args.importNew.func()
current=db.profile
modules.PartyChat:InitializeOpenPolicy()
assert(observer.width==12,"Profile change subscribers saw defaults while importing")
assert(db:GetCurrentProfile()=="Chat History" and current.bodyPadding==12)
assert(current.whispers.name=="À bientôt · 友達" and db.char.messageWorkspaces.group1.name=="Local group")
assert(not current.timestampsEnabled and not current.timestampAllWindows and not current.partyChat.autoOpen)
assert(current.itemProtection.bagControls==false and current.itemProtection.alwaysShowControls)
assert(current.nameplates.overrides.nameplateShowEnemies=="1" and not next(defaults.nameplates.overrides))
assert(distance=="38","Imported settings did not reach the active nameplate module")
args.importText.set(nil,assert(transfer:Export({bodyPadding=11,nameplates={advancedEnabled=false}})))
local info={}
assert(args.replaceProfile.confirm(info))
args.replaceProfile.func(info)
assert(db.profile.bodyPadding==11 and distance=="25","Replacement did not notify the active nameplate module")
local legacy=assert(roundtrip({bodyPadding=12,timestampsEnabled=false,partyChat={autoOpen=false}}))
assert(legacy.settingsVersion==nil and legacy.timestampAllWindowsPolicyVersion==nil)
assert(legacy.partyChat.autoOpenPolicyVersion==nil and legacy.partyChat.autoOpenConfigured==nil)
for _,invalid in ipairs({
  {tabOrder={name="ChatFrame1"}}, {nameplates={overrides={nameplateMaxDistance=30}}},
  {nameplates={overrides={"unknown"}}}, {chatTabIconOverrides={ChatFrame1={"favorite"}}},
  {itemProtection={alwaysShowControls="yes"}}, {settingsVersion="9"},
  {timestampAllWindowsPolicyVersion=true}, {partyChat={autoOpenConfigured=1}}
}) do
  assert(not roundtrip(invalid),"Malformed profile data passed validation")
end
local clean=assert(roundtrip({bodyPadding=7,private=true,partyChat={unknown=true},itemProtection={protectedItems={}}}))
assert(clean.bodyPadding==7 and not clean.private and not clean.partyChat.unknown and not clean.itemProtection.protectedItems)
""")

# Mirror the same marked controls in AceConfigDialog's widget tree and an actual EUI page.
dimensions = settings_runtime()
dimensions.execute("""
size="610"
local function read() return size end
local function write(_,value) size=value end
fields={
  width={type="input",name="Dimension",arg="windowDimension",get=read,set=write},
  preview={type="description",name=read,arg="windowDimension"},
  draft={type="input",name="Draft",get=read,set=write},
}
options.args.chat.args.windows={type="group",name="Fixture dimensions",args=fields}
""")
register_ellesmere(dimensions)
enable_inputs(dimensions)
dimensions.execute("""
local api,dialog=EllesmereUI,core.Libs.AceConfigDialog
function api.GetPluginModuleKey(_,key) return key end
function api:GetActiveModule() return "chat" end
function api:IsShown() return true end
function api:RefreshPage() error("Geometry rebuilt the page") end
local original=makeFrame
local preview
function makeFrame(...)
  local f=original(...)
  if ...=="Label" then
    function f:SetText(value) self.text=value;if value=="610" then preview=self end end
  end
  return f
end
renderNative("chat","Fixture dimensions")
local width,draft=inputs.Dimension,inputs.Draft
assert(width:GetText()=="610" and preview:GetText()=="610")
draft:SetText("unfinished")
local visible=true
local function widget(option)
  return {frame={IsVisible=function() return visible end},
    GetUserDataTable=function() return {option=option} end,
    SetText=function(self,value) self.text=value end}
end
local field,label,other=widget(fields.width),widget(fields.preview),widget(fields.draft)
local panelField=widget(fields.width)
dialog.BlizOptions={Sunder={Sunder={children={panelField}}}}
dialog.OpenFrames={Sunder={children={{children={field,label,other}}}}}
local pending
function C_Timer.After(_,callback) assert(not pending,"Duplicate timer");pending=callback end
size="620";modules.Config:WindowGeometryChanged()
size="630";modules.Config:WindowGeometryChanged()
local run=pending;pending=nil;run()
assert(field.text=="630" and panelField.text=="630" and label.text=="630" and not other.text)
assert(width:GetText()=="630" and preview:GetText()=="630" and draft:GetText()=="unfinished")
C_Timer.After=function(_,callback) callback() end
width:SetText("640");width:fire("OnEnterPressed")
assert(size=="640","Next edit discarded after a geometry refresh")
-- AceGUI retains pending edits after focus moves to another control.
field.button={IsShown=function() return true end};field.text="765"
modules.Config:WindowGeometryChanged()
assert(field.text=="765","An unrelated geometry notification discarded an AceGUI draft")
local registry=core.Libs.AceConfigRegistry
local notify=registry.NotifyChange
function registry:NotifyChange() error("Match resize rebuilt a pending AceGUI draft") end
modules.Config.inspector={mode="match"}
local refresh=api.RefreshPage
function api:RefreshPage() end
modules.Config:WindowGeometryChanged()
api.RefreshPage=refresh
modules.Config.inspector=nil
registry.NotifyChange=notify
field.button=nil;field.text="640"
visible=false;size="650";modules.Config:WindowGeometryChanged()
assert(field.text=="640","Hidden Ace widgets updated")
visible=true
field.editbox={HasFocus=function() return true end}
function width:HasFocus() return true end
width:SetText("unfinished")
size="660";modules.Config:WindowGeometryChanged()
assert(width:GetText()=="unfinished" and field.text=="640" and panelField.text=="660")
assert(preview:GetText()=="660" and label.text=="660")
function api:IsShown() return false end
size="670";modules.Config:WindowGeometryChanged()
assert(preview:GetText()=="660" and label.text=="670")
function api:IsShown() return true end
local builds=0
function api:RefreshPage(rebuild) if rebuild then builds=builds+1 end end
width:fire("OnEditFocusGained")
modules.Ellesmere:ScheduleOptionsRefresh(true)
assert(builds==0,"A layout update dropped an active numeric draft")
function width:HasFocus() return false end
width:fire("OnEditFocusLost")
assert(builds==1 and width:GetText()=="670" and size=="670","Deferred refresh lost or stale text committed")
-- The same delivery must catch up once an unchanged Ace input loses focus.
local activeField={HasFocus=function(self)return self.focused end,
  HookScript=function(self,event,callback)
    assert(event=="OnEditFocusLost" and not self.hook,"Added a second blur hook")
    self.hook=callback
  end}
local fieldInfo={option=fields.width}
function field:GetUserDataTable() return fieldInfo end
field.editbox=activeField
activeField.focused=true
size="680";modules.Config:WindowGeometryChanged()
size="690";modules.Config:WindowGeometryChanged()
assert(field.text=="640")
activeField.focused=false
assert(activeField.hook,"A focused Ace field never subscribed to catch up")(activeField)
assert(field.text=="690","An unchanged Ace dimension did not catch up on blur")
-- A draft created after the resize still belongs to the user.
activeField.focused=true
size="700";modules.Config:WindowGeometryChanged()
field.text="725";field.button={IsShown=function()return true end}
activeField.focused=false;activeField.hook(activeField)
assert(field.text=="725")
field.button=nil
-- The old callback must not touch a pooled replacement.
activeField.focused=true;size="710";modules.Config:WindowGeometryChanged()
local delayed
function C_Timer.After(_,cb)assert(not delayed);delayed=cb end
activeField.focused=false;activeField.hook(activeField)
for k in pairs(fieldInfo) do fieldInfo[k]=nil end
fieldInfo.option=fields.width
field.text="880"
assert(delayed)()
assert(field.text=="880","A delayed refresh crossed AceGUI ownership")
""")

from work import window_inspector_cases
window_inspector_cases.run()

constraints = settings_runtime()
constraints.execute("""
local changes = 0
function core.Components.WindowManager:WindowGeometryChanged() changes=changes+1 end
for _,key in ipairs({"bodyPadding","font","whispers"}) do
  local before = changes
  core:Dispatch(vars[2].ACTIONS.UpdateConfig(key))
  assert(changes>before,"no match refresh when content limits changed through "..key)
end
local before = changes
core:Dispatch(vars[2].ACTIONS.UpdateConfig("frameWidth"))
assert(changes==before,"own width notification re-entered match resolution")
modules.Config.inspector={id="main",mode="position"}
local refresh=0
function modules.Config:WindowGeometryChanged() refresh=refresh+1 end
core:Dispatch(vars[2].ACTIONS.SaveFramePosition({point="TOPLEFT",xOfs=45,yOfs=-60}))
assert(refresh==1 and core.db.profile.positionAnchor.xOfs==45,"General drag left position fields stale")
""")
