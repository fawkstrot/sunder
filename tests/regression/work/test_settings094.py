import runpy

from work.settings_fixture import enable_inputs, root, settings_runtime
from work.appearance_preview_cases import run as run_appearance_preview
from work.whisper_options_cases import run as run_whisper_options
from work.disclosure_cases import run as run_disclosure
from work.home_options_cases import run as run_home
from work.interface_locale_cases import LOCALES, check_locale, run as run_interface_locales
from work.option_action_cases import run as run_actions
from work.profile_options_cases import run as run_profiles
from work.profile_dialog_cases import run as run_profile_dialogs
from work.shortcut_cases import run as run_shortcut

runpy.run_path("work/chat_settings_cases.py")
runpy.run_path("work/appearance_options_cases.py")
runpy.run_path("work/room_options_cases.py")
run_appearance_preview()
run_whisper_options()
run_disclosure()
run_home()
run_actions()
run_profiles()
run_profile_dialogs()
run_shortcut()
run_interface_locales()

# A wide name can be clipped by the menu even when IsTruncated returns false.
lua = settings_runtime()
enable_inputs(lua)
lua.execute("""
local gui=core.Libs.AceGUI
gui.WidgetRegistry={Dropdown=function() end}
function gui:RegisterWidgetType(key,constructor) self.WidgetRegistry[key]=constructor end
gui.WidgetRegistry["Dropdown-Item-Toggle"]=function()
  local row=makeFrame()
  function row:GetWidth() return 190 end
  row:SetScript("OnEnter",function() row.highlight=true end)
  row:SetScript("OnLeave",function() row.highlight=false end)
  local label=row:CreateFontString()
  function label:IsTruncated() return false end
  return {frame=row,text=label}
end
function gui.WidgetRegistry.LSM30_Font()
  return {frame={dropButton=makeFrame()}}
end
UIParent=makeFrame()
function UIParent:GetHeight() return 720 end
function UIParent:GetEffectiveScale() return 1 end
GameTooltip=makeFrame()
function GameTooltip:SetOwner(owner,anchor) self.owner,self.anchor=owner,anchor end
function GameTooltip:IsOwned(owner) return self.owner==owner end
function GameTooltip:SetText(name,r,g,b,a,wrap) self.name,self.wrap=name,wrap end
function GameTooltip:Show() self.visible=true end
function GameTooltip:Hide() self.visible=false end
core.Components=core.Components or {}
core.Components.WindowManager={
  HideOwnedTooltip=function(_,owner) if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end end,
  TextWidth=function(_,label) return label:GetStringWidth() end,
}
""")
component = "Sunder/Components/OptionText.lua"
lua.execute((root / component).read_text(encoding="utf-8"), "Sunder", lua.globals().vars, name=component)
lua.execute("""
local item=core.Libs.AceGUI.WidgetRegistry[core.OptionChoice]()
local row=item.frame
local menu=makeFrame()
function menu:GetCenter() return 415,610 end
function menu:GetEffectiveScale() return 1 end
item.pullout={frame=menu}
item.text:SetText(string.rep("W",21).."|A")
row:fire("OnEnter")
assert(row.highlight and GameTooltip.visible and GameTooltip:IsOwned(row),"Missing full choice on hover")
local function outside(frame,edge,relative)
  local p=GameTooltip.point
  assert(GameTooltip.anchor=="ANCHOR_NONE" and p and p[2]==frame and p[1]==edge and p[3]==relative,
    "A clamped wide tooltip can land behind the menu")
  assert(GameTooltip.wrap,"Long labels should wrap at the native tooltip width")
end
outside(menu,"TOP","BOTTOM")
assert(GameTooltip.name==string.rep("W",21).."||A")
row:fire("OnLeave")
assert(not row.highlight and not GameTooltip.visible)
row:fire("OnEnter")
GameTooltip:SetOwner({})
row:fire("OnHide")
assert(GameTooltip.visible,"Dismissed another control's tooltip")
row:fire("OnEnter")
row:fire("OnHide")
assert(not GameTooltip.visible)
item.text:SetText("Default")
row:fire("OnEnter")
assert(row.highlight and not GameTooltip.visible,"Reused row showed a stale name")

local font=core.Libs.AceGUI.WidgetRegistry[core.OptionFont]()
local choice=makeFrame()
choice.obj=font
choice.text=choice:CreateFontString()
function choice:GetWidth() return 270 end
function choice.text:IsTruncated() return true end
local long=string.rep("W",30).." font"
choice.text:SetText(long)
font.dropdown={contentRepo={choice},GetCenter=function() return 415,400 end,
  GetEffectiveScale=function()return .8 end}
font.frame.dropButton:fire("OnClick")
choice:fire("OnEnter")
assert(GameTooltip:IsOwned(choice) and GameTooltip.name==long)
outside(font.dropdown,"BOTTOM","TOP")
GameTooltip:SetOwner(row)
choice:fire("OnHide")
assert(GameTooltip.visible and GameTooltip:IsOwned(row))
assert(not choice:GetScript("OnEnter") and not choice:GetScript("OnLeave") and not choice:GetScript("OnHide"))
""")

lua = settings_runtime()
lua.execute("""
assert(options.args.nameplates.args.advanced.args.distance.args.nameplateCheckDistanceForTarget)
for _,key in ipairs({"home","chat","whitelist","itemProtection","fishing","nameplates","auctions","stunMeters","profile","about"}) do
  assert(options.args[key],"Unregistered settings page "..key)
end
local dialog=core.Libs.AceConfigDialog
local opened={}
function dialog:SelectGroup(app,...) assert(app=="Sunder");self.selected={...} end
function dialog:Open(app) assert(app=="Sunder");opened[table.concat(self.selected,"/")]=true end
for key,group in pairs(options.args) do
  modules.Config:OpenSettings(key)
  assert(dialog.selected[1]==key)
  if group.childGroups=="tab" or group.childGroups=="tree" then
    for page,child in pairs(group.args) do
      if child.type=="group" and not child.inline then
        modules.Config:OpenSettings(key,page)
        assert(dialog.selected[1]==key and dialog.selected[2]==page)
      end
    end
  end
end
local friendly=options.args.nameplates.args.friendly.args
local cfg=core.db.profile.nameplates
assert(cfg.enabled and cfg.mode=="group" and cfg.instanceMode=="inherit")
assert(friendly.instanceMode.values.group and friendly.instanceMode.values.subgroup and friendly.instanceMode.values.bars)
assert(friendly.check.type=="execute" and friendly.check.name=="Check bars")
assert(not friendly.check.hidden or not friendly.check.hidden())
assert(friendly.barWidth.name=="Bar width" and friendly.barHeight.name=="Bar height")
for key,value in pairs({barWidth=142,barHeight=11}) do
  local control=friendly[key]
  assert(control.type=="range" and not control.hidden())
  control.set({key},value)
  assert(cfg[key]==value and control.get({key})==value)
end
local paths={
  home={},chat={"windows","appearance","messages","visibility","whispers","guild","party","trade"},
  itemProtection={},fishing={},nameplates={"friendly","advanced","world"},auctions={},
  stunMeters={"tracking","display","filters","nameplates"},whitelist={},profile={},
  about={"shortcuts","commands","practice","compatibility","about"},
}
for key,pages in pairs(paths) do
  if #pages==0 then assert(opened[key],key) end
  for _,page in ipairs(pages) do
    local path=key.."/"..page
    assert(opened[path],"Settings skipped "..path)
  end
end
assert(not modules.GuildChat.room and not modules.PartyChat.room and not modules.TradeChat.room,"Browsing options created a room")
core.db.profile.whispers.hubWidth=911
for _,id in ipairs({"home","profile","about"}) do
  assert(not options.args[id].args.resetFeature)
end
for _,id in ipairs({"itemProtection","auctions","fishing","stunMeters"}) do
  local option=options.args[id]
  local section=id=="stunMeters" and option.args.tracking or option
  local reset=assert(section.args.resetFeature,"Missing standalone reset for "..id)
  assert(reset.arg=="destructive" and reset.dialogControl=="SunderAction")
  local manage=assert(section.args.manageSettings)
  assert(reset.hidden(),"Reset visible before opening maintenance")
  manage.func(nil,true)
  assert(not reset.hidden())
  local original,info=core.db.profile,{}
  assert(reset.confirm(info) and type(reset.confirmText)=="string" and #reset.confirmText>20)
  local replacement=copy(original)
  core.db.profile=replacement
  reset.func(info)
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
inspector.execute("""
local profile=core.db.profile
profile.frameWidth=1250
local width=options.args.chat.args.windows.args.inspector.args.width
assert(width.arg=="windowDimension" and width.get()=="1250")
local fields=options.args.chat.args.windows.args.inspector.args
for _,field in ipairs({width,fields.height,fields.x,fields.y}) do
  assert(field.arg=="windowDimension" and field.width=="relative" and field.relWidth>0)
end
assert(fields.x.relWidth==.49 and fields.y.relWidth==.49)
assert(width.relWidth==fields.height.relWidth and fields.target.relWidth+width.relWidth+fields.height.relWidth<=1)
assert(width.validate(nil,"1310"))
width.set(nil,"1310")
assert(profile.frameWidth==1310 and width.get()=="1310")
assert(type(width.validate(nil,"-4"))=="string" and width.get()=="1310")
core.Components.WindowManager:SetWindowLocked("main",true)
width.set(nil,"1390")
assert(width.disabled() and width.get()=="1310","A locked dimension accepted a stale edit")
core.Components.WindowManager:SetWindowLocked("main",false)
width.set(nil,"1")
assert(tonumber(width.get())==profile.frameWidth and profile.frameWidth>1,"Unclamped width")
""")
lua.execute("""
local profile=core.db.profile
local whispers=profile.whispers
whispers.hubMatchChat=false; whispers.hubBackgroundOpacity=.36
local opacity=options.args.chat.args.appearance.args.windows.args.surfaces.args.opacity
assert(opacity.isPercent and opacity.min==0 and opacity.max==1 and opacity.step==.01 and opacity.get()==.36)
function SetCVar() end
opacity.set(nil,.71)
assert(whispers.hubBackgroundOpacity==.71 and opacity.get()==.71)
local visibility=options.args.chat.args.visibility.args
assert(visibility.choose.name()=="Choose which windows dim…" and visibility.standardWindows.hidden())
assert(visibility.fallback.name:find("whole window") and visibility.fallback.name:find("idle"))
local fading=visibility.fading.args
assert(fading.intro.name:find("Turn off idle dimming") and fading.intro.name:find("individual messages"))
assert(fading.intro.name:find("Combat Log") and fading.intro.name:find("fade timer"))
visibility.choose.func(nil,true)
assert(not visibility.standardWindows.hidden() and visibility.choose.name()=="Hide window choices")
local option=options.args.chat.args.visibility.args.reset
local info={}
assert(option.confirm(info) and option.confirmText and option.name=="Reset window opacity settings")
profile.chatOpacity.activeOpacity=.82
option.func(info)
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
assert(filterReset.arg=="destructive" and filterReset.dialogControl=="SunderAction")
local accepted={}
assert(filterReset.confirm(accepted))
filterReset.func(accepted)
assert(kidney.get() and stuns.get() and settings.categories.slow == false and settings.enabled)
display.resetPosition.func()
assert(settings.position.x == defaults.stunMeters.position.x and settings.position ~= defaults.stunMeters.position)
local labels={}
for _,page in pairs(feature) do labels[page.order]=page.name end
assert(table.concat(labels,",")=="Tracking,Display,Filters,Enemy nameplates")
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
local retry={}
assert(reset.confirm(retry) and before.enabled)
reset.func(retry)
assert(not meters:GetSettings().enabled and meters:GetSettings().mineColor.r == defaults.stunMeters.mineColor.r)
''')
lua.execute('''
local opacity=options.args.chat.args.visibility.args
local combat, idle, windows=opacity.combat.args, opacity.idle.args, opacity.windows
local standard=opacity.standardWindows.args
local profile, char=core.db.profile, core.db.char
assert(combat.combatEnabled.get() and combat.combatOpacity.get()==5)
assert(idle.activeOpacity.get()==100 and idle.idleOpacity.get()==85)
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
do
 local info=FCF_GetChatWindowInfo
 local titles={[4]="Trade (2)",[5]="Trade",[6]="Trade"}
 for slot in pairs(titles) do
   local id="ChatFrame"..slot
   modules.UIManager.state.windows[id]={active=true,detachedLayout={},chatFrame={GetName=function()return id end}}
 end
 function FCF_GetChatWindowInfo(slot) return titles[slot],nil,nil,nil,nil,nil,true end
 char.messageWorkspaces.group8={name="Fixture group"}
 local choices=windows.values()
 assert(choices["native:ChatFrame5"]=="Detached: Trade" and choices["native:ChatFrame6"]=="Detached: Trade (3)")
 assert(choices["workspace:group7"]=="Whisper group: Fixture group" and
   choices["workspace:group8"]=="Whisper group: Fixture group (2)")
 windows.set(nil,"native:ChatFrame6",false)
 assert(windows.get(nil,"native:ChatFrame5") and not windows.get(nil,"native:ChatFrame6") and standard.trade.get())
 windows.set(nil,"native:ChatFrame6",true)
 local manager=core.Components.WindowManager
 local function checkPair(first,second)
   local labels=windows.values()
   local seen={}
   for _,win in ipairs(manager:SizeWindows()) do
     if win.kind=="native" then
       assert(not seen[win.name:lower()])
       seen[win.name:lower()]=win.opacityID
       assert(labels[win.opacityID]==win.name or labels[win.opacityID]=="Detached: "..win.name,win.id.." has "..win.name.." vs "..labels[win.opacityID])
     end
   end
   assert(seen[first]=="native:ChatFrame5" and seen[second]=="native:ChatFrame6")
   for _,name in ipairs({first,second}) do
     local id=seen[name]
     windows.set(nil,id,false)
     local target=manager:SizeWindow(id:match("native:(.*)"))
     assert(target.name:lower()==name and target.frame==modules.UIManager.state.windows[target.id].chatFrame)
     assert(not windows.get(nil,target.opacityID) and windows.get(nil,seen[name==first and second or first]))
     windows.set(nil,target.opacityID,true)
     assert(windows.get(nil,id) and windows.values()[id]==target.name)
   end
 end
 checkPair("detached: trade","detached: trade (3)")
 assert(manager:SizeWindow("ChatFrame4").name=="Detached: Trade (2)",
   "the literal suffix looks like a second Trade board")
 titles[4],titles[5],titles[6]="Detached: Ore (2)","Ore","ore"
 checkPair("detached: ore","detached: ore (3)")
 modules.UIManager.state.windows.ChatFrame4=nil
 checkPair("detached: ore","detached: ore (2)")
 titles[5],titles[6]="Ore","Detached: Ore"
 checkPair("detached: ore","detached: ore (2)")
 titles[7]="Ore (2)"
 modules.UIManager.state.windows.ChatFrame7={active=true,detachedLayout={},chatFrame={GetName=function()return "ChatFrame7" end}}
 checkPair("detached: ore","detached: ore (3)")
 -- A caption may be shorter in one picker, but it must never select a
 -- different owner in another. Resolve the inspector's opaque keys by click.
 local inspector=options.args.chat.args.windows.args.inspector.args
 local groups=options.args.chat.args.whispers.args.workspaces
 local saved=char.messageWorkspaces
 local conflicts={}
 local function compareChoices(native,names)
   titles=native
   modules.UIManager.state.windows={}
   for slot in pairs(native) do
     local id="ChatFrame"..slot
     modules.UIManager.state.windows[id]={active=true,detachedLayout={},chatFrame={GetName=function()return id end}}
   end
   char.messageWorkspaces={}
   for i,name in ipairs(names) do char.messageWorkspaces["group"..(6+i)]={name=name,minimizeEdge="BOTTOM"} end
   modules.Whispers:WorkspaceSettingsChanged()
   local owners,targets={},{}
   local function claim(label,id)
     local previous=owners[label:lower()]
     if previous and previous~=id then conflicts[#conflicts+1]=label.." selects both "..previous.." and "..id end
     owners[label:lower()]=id
   end
   for id,toggle in pairs(standard) do claim(toggle.name,id) end
   for key,label in pairs(inspector.target.values()) do
     if key~="" then
       inspector.target.set(nil,key)
       assert(inspector.target.get()==key)
       local target=assert(manager:SizeWindow(modules.Config.inspector.id))
       claim(label,target.opacityID)
       targets[target.opacityID]=key
     end
   end
   local dim=windows.values()
   for id,label in pairs(dim) do
     claim(label,id)
     inspector.target.set(nil,assert(targets[id]))
     windows.set(nil,id,false)
     assert(not inspector.idle.get() and not windows.get(nil,id))
     for other in pairs(dim) do assert(other==id or windows.get(nil,other)) end
     inspector.idle.set(nil,true)
     assert(windows.get(nil,id))
   end
   for slot in pairs(native) do assert(dim["native:ChatFrame"..slot]) end
   for i,name in ipairs(names) do
     local id="group"..(6+i)
     local group=assert(char.messageWorkspaces[id])
     assert(group.name==name and group.minimizeEdge=="BOTTOM")
     local entry=assert(groups.args["workspace_"..id])
     assert(dim["workspace:"..id])
     claim(entry.name,"workspace:"..id)
     entry.args.collapse.set(nil,"TOP")
     assert(group.minimizeEdge=="TOP")
     entry.args.collapse.set(nil,"BOTTOM")
     for _,other in pairs(char.messageWorkspaces) do assert(other.minimizeEdge=="BOTTOM") end
   end
 end
 compareChoices({[5]="Ore"},{"Detached: Ore","Other"})
 compareChoices({[5]="Whisper group: Ore"},{"Ore","Other"})
 compareChoices({[5]="Other"},{"Ore","Whisper group: Ore"})
 compareChoices({[5]="Ore (2)"},{"Ore","Ore","Whisper group: Ore (2)"})
 compareChoices({},{"Ore","Ore","Whisper group: Ore (2)"})
 compareChoices({[5]="Detached whispers (default)"},{"Unnamed group","Chat window 5"})
 for _,name in ipairs({"Trade","Ore","General","Guild","Whispers","Party & Raid"}) do
   compareChoices({[4]=name.." (2)",[5]=name,[6]=name:lower()},
     {name,name:upper(),name.." (2)","Detached: "..name,"Whisper group: "..name.." (2)"})
 end
 -- A saved group card survives a native detach and rename. Its caption
 -- must never acquire a different target in the newly opened picker.
 compareChoices({},{"Ore","Quartz","Detached: Quartz"})
 local current=groups.args.workspace_group7
 modules.UIManager.state.windows.ChatFrame5={
   active=true,detachedLayout={},chatFrame={GetName=function()return "ChatFrame5" end}}
 for _,title in ipairs({"Ore","Quartz"}) do
   titles[5]=title
   local visible=windows.values()
   local sizing=manager:SizeWindows()
   for id,definition in pairs(char.messageWorkspaces) do
     local entry=groups.args["workspace_"..id]
     local name=entry.name:lower()
     for other,caption in pairs(visible) do
       assert(other=="workspace:"..id or caption:lower()~=name,"dimming reused "..entry.name)
     end
     for _,win in ipairs(sizing) do
       assert(win.id==id or win.name:lower()~=name,"sizing reused "..entry.name)
     end
     assert(manager:SizeWindow(id,sizing).name==entry.name)
     entry.args.collapse.set(nil,"TOP")
     for other,check in pairs(char.messageWorkspaces) do
       assert(check.minimizeEdge==(other==id and "TOP" or "BOTTOM"))
     end
     entry.args.collapse.set(nil,"BOTTOM")
     assert(definition.minimizeEdge=="BOTTOM")
   end
 end
 assert(current==groups.args.workspace_group7)
 char.messageWorkspaces=saved
 assert(#conflicts==0,table.concat(conflicts,", "))
 modules.Whispers:WorkspaceSettingsChanged()
 modules.Config.inspector=nil
 modules.UIManager.state.windows={}
 FCF_GetChatWindowInfo=info
 char.messageWorkspaces.group8=nil
end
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
assert(opacity.reset.arg=="destructive" and opacity.reset.dialogControl=="SunderAction")
opacity.reset.func(info)
assert(combat.combatOpacity.get()==5 and idle.activeOpacity.get()==100 and idle.idleOpacity.get()==85)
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
assert(layoutCount(options)==1 and options.args.chat.args.windows.args.section3.args.layout)
local p=core:GetSettingsPath("whispers");assert(p[1]=="chat" and p[2]=="whispers")
p=core:GetSettingsPath("appearance");assert(p[1]=="chat" and p[2]=="appearance")
p=core:GetSettingsPath("opacity");assert(p[1]=="chat" and p[2]=="visibility")
local dialog=core.Libs.AceConfigDialog
local redirects=0
local api={OpenPlugin=function() redirects=redirects+1 end}
for _,installed in ipairs({false,true}) do
  EllesmereUI=installed and api or nil
  for _,key in ipairs({"appearance","windows","whispers","guild","party","trade","messages","visibility"}) do
    modules.Config:OpenSettings(key)
    assert(table.concat(dialog.selected,"/")=="chat/"..key)
  end
  modules.Config:OpenSettings("appearance", "windows")
  assert(table.concat(dialog.selected,"/")=="chat/appearance")
  modules.Config:OnSlashCommand("opacity")
  assert(table.concat(dialog.selected,"/")=="chat/visibility")
  modules.Config:OnSlashCommand("stuns")
  assert(dialog.selected[1]=="stunMeters")
end
assert(redirects==0,"An optional host intercepted direct navigation")
EllesmereUI=nil
local access = options.args.whitelist.args
local suggestions = assert(access.acceptSuggestions, "Missing Whitelist invite suggestion permission")
local help = assert(access.acceptSuggestionsHelp)
assert(suggestions.type=="toggle" and suggestions.name=="Auto-accept party invite suggestions")
assert(help.type=="description" and access.acceptInvite.order<suggestions.order
 and suggestions.order<help.order and help.order<access.resetInstances.order)
function modules.Config:Print(text) notice=text end
local person = access.person
local function choose(key) person.set(nil,key) end
local function checkPicker(expected,keys,selected)
 local menu=person.sorting()
 assert(person.values()[person.get()]==expected)
 assert(table.concat(menu,",")==keys and person.disabled()==(keys==""))
 assert(person.hidden and person.hidden()==(keys==""), "Show the saved character picker only when there are names to choose")
 assert(not access.add.hidden and not access.add.disabled and access.add.type=="input")
 assert(access.grants.hidden()==(not selected) and access.remove.hidden()==(not selected))
 assert(access.remove.disabled()==(not selected))
 assert(access.acceptInvite.disabled()==(not selected) and access.resetInstances.disabled()==(not selected))
 assert(suggestions.disabled()==(not selected) and suggestions.hidden()==(not selected))
 assert(help.hidden()==(not selected))
end
checkPicker("No characters yet","",false)
assert(next(core.db.char.whitelist)==nil)
-- Saved character data survives a reload without an implicit editing target.
core.db.char.whitelist["zed-home"]={name="Zed-Home",grants={acceptInvite=true}}
checkPicker("Select a character","zed-home",false)
suggestions.set(nil,true) -- no implicit recipient
assert(not core.Whitelist:Allows("Zed-Home","acceptSuggestions"))
access.add.set(nil,"Ada-Home")
checkPicker("Ada-Home","ada-home,zed-home",true)
assert(not suggestions.get() and next(core.db.char.whitelist["ada-home"].grants)==nil)
suggestions.set(nil,true)
assert(suggestions.get() and core.Whitelist:Allows("Ada-Home","acceptSuggestions"))
assert(not access.acceptInvite.get() and not access.resetInstances.get())
choose("zed-home")
checkPicker("Zed-Home","ada-home,zed-home",true)
assert(access.acceptInvite.get())
assert(not suggestions.get())
access.resetInstances.set(nil,true)
assert(not suggestions.get())
suggestions.set(nil,true)
assert(suggestions.get() and access.acceptInvite.get() and access.resetInstances.get())
suggestions.set(nil,false)
assert(not core.Whitelist:Allows("Zed-Home","acceptSuggestions"))
assert(access.acceptInvite.get() and access.resetInstances.get())
do
 local confirmation={}
 assert(access.remove.confirm(confirmation):find(person.values()[person.get()],1,true))
 access.remove.func(confirmation)
end
checkPicker("Select a character","ada-home",false)
choose("zed-home") -- stale click from the previous menu
checkPicker("Select a character","ada-home",false)
choose("ada-home")
assert(suggestions.get() and not access.acceptInvite.get() and not access.resetInstances.get())
do
 local confirmation={}
 assert(access.remove.confirm(confirmation):find(person.values()[person.get()],1,true))
 access.remove.func(confirmation)
end
checkPicker("No characters yet","",false)
assert(next(core.db.char.whitelist)==nil)
assert(not core.Whitelist:Allows("Ada-Home","acceptSuggestions"))
''')
print("Shared settings, direct navigation, confirmed resets and Whitelist picker passed.")

lua.execute("""
local profile=core.db.profile
profile.timestampsEnabled=false;profile.timestampAllWindows=false;profile.timestampAllWindowsPolicyVersion=nil
modules.Config:RefreshConfig()
assert(profile.timestampsEnabled and profile.timestampAllWindows and profile.timestampAllWindowsPolicyVersion==1)
profile.timestampsEnabled=false;modules.Config:RefreshConfig()
assert(not profile.timestampsEnabled,"reload normalization re-enabled clocks after user turned them off")
""")

groups = settings_runtime()
enable_inputs(groups)
groups.execute("""
local W,dialog=modules.Whispers,core.Libs.AceConfigDialog
local whispers=options.args.chat.args.whispers.args
local page=whispers.workspaces
whispers.groupsButton.func(nil,true)
local ace={appName="Sunder",uiName="AceConfigDialog-3.0"}
local aceShown=true
dialog.OpenFrames={Sunder={frame={IsShown=function() return aceShown end}}}
function dialog:Close(app) assert(app=="Sunder");aceShown=false end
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
  window:CloseMessages()
  cfg.enabled=false
  assert(args.open.disabled())
  args.open.func(ace)
  assert(aceShown and not window.hub:IsShown(),"Disabled group launch dismissed settings")
  cfg.enabled=true
  args.open.func(ace)
  assert(window.hub:IsShown() and not aceShown,"Open group did not dismiss settings")
  aceShown=true
  assert(args.keep.width=="full" and args.collapse.width=="relative","Group rebuild lost control sizing")
end
checkOpen(host,"Fishing")
host:RenameWorkspace("Friends")
checkOpen(host,"Friends")
local saved=host:HubSettings()
local args=page.args.workspace_group1.args
host.collapseAnimation=true
host.finishCollapse=function() host.collapseAnimation=nil;host.minimized=true;host.finishCollapse=nil end
host.hubOpenedAt=0
args.keep.set(nil,false);args.collapse.set(nil,"BOTTOM")
assert(not saved.keepMessagesOpen and saved.minimizeEdge=="BOTTOM" and host.hubOpenedAt==42)
assert(host.collapseAnimation and host.finishCollapse,"A preference interrupted the current transition")
host.finishCollapse()
assert(host.minimized,"Changing a future preference restored the group")
assert(not args.keep.get() and args.collapse.get()=="BOTTOM")
args.keep.set(nil,true);args.collapse.set(nil,"TOP")
assert(args.keep.get() and args.collapse.get()=="TOP")
local function rejectStale(window)
  local target=window:HubSettings()
  target.keepMessagesOpen,target.minimizeEdge=true,"TOP"
  window:CloseMessages()
  window.minimized,window.hubOpenedAt=true,0
  args.keep.set(nil,false);args.collapse.set(nil,"BOTTOM");args.open.func(ace)
  assert(target.keepMessagesOpen and target.minimizeEdge=="TOP","Old settings edited "..window.hostId)
  assert(window.minimized and window.hubOpenedAt==0 and window.windowManuallyClosed,"Old controls reopened "..window.hostId)
  assert(aceShown and args.open.disabled(),"Stale launch dismissed settings or stayed enabled")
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
assert(restored.keep.get() and restored.collapse.get()=="BOTTOM")
assert(not W.workspaces.group1,"Browsing settings reactivated a retired group shell")
restored.keep.set(nil,false);restored.collapse.set(nil,"TOP")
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
  local groupLabel=expected..(id=="group7" and " (2)" or "")
  local opacityLabel="Whisper group: "..expected..(id=="group7" and " (2)" or "")
  assert(entry.name==groupLabel,"Wrong group label for "..id..": "..tostring(entry.name))
  assert(choices["workspace:"..id]==opacityLabel,"Wrong opacity label for "..id)
  assert(entry.order>previous,"Group settings lost deterministic label order")
  previous=entry.order
  assert(not W.workspaces[id],"Label lookup instantiated "..id)
end
for _,id in ipairs({"favorites","guild","party","bad"}) do
  assert(not page.args["workspace_"..id] and not choices["workspace:"..id],"Invalid group offered in settings")
end
assert(savedGroups.group1.name=="Messages 1" and not savedGroups.group2.name,"Browsing rewrote saved names")
assert(savedGroups.group6.name=="after hours" and savedGroups.group7.name=="After hours")
""")

shortcuts = settings_runtime()
shortcuts.execute("""
local cfg,W=core.db.profile.whispers,modules.Whispers
local home=options.args.home.args
local closed
local dialog=core.Libs.AceConfigDialog
local ace={appName="Sunder",uiName="AceConfigDialog-3.0"}
dialog.OpenFrames={Sunder={frame={IsShown=function()return true end}}}
function dialog:Close(app) closed=app end
local previous=W.SetPeopleFilter
local filtered=0
function W:SetPeopleFilter() filtered=filtered+1 end
cfg.enabled=false
assert(not W:OpenFavoritesView() and not W.hub and filtered==0,"Disabled Whispers modified its favorites filter")
assert(home.whispers.disabled() and home.favorites.disabled())
home.whispers.func(ace);home.favorites.func(ace)
assert(not closed and not W.hub and filtered==0)
cfg.enabled=true;cfg.conversationLayout="tabs"
assert(not W:OpenFavoritesView() and not W.hub and filtered==0,"Conversation tabs silently changed an invisible filter")
assert(not home.whispers.disabled() and home.favorites.disabled())
cfg.conversationLayout="list";W.SetPeopleFilter=previous
local opened=false
function W:OpenMessages() opened=true;return true end
home.whispers.func(ace)
assert(opened and closed=="Sunder","Settings still cover Whispers")
closed=nil
function modules.GuildChat:Open() return false end
home.guild.func(ace)
assert(not closed,"Failed Guild open dismissed settings")
local groups=options.args.chat.args
local function open(option)
  closed=nil
  option.func(ace)
  assert(closed=="Sunder","Settings still cover the destination")
end
function modules.GuildChat:Open() return true end
function modules.PartyChat:Open(_,_,history) lastHistory=history;return true end
open(groups.guild.args.open)
open(groups.party.args.open)
open(groups.party.args.history)
assert(lastHistory)
-- Opening an already active practice session should reveal it, not end it.
local practice=core.Components.ChatPractice
practice.active=true
open(options.args.about.args.practice.args.practice)
assert(practice.active,"opening practice in settings ended the current session")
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
  closed=nil;available=false
  option.func(ace)
  assert(not closed,"Unavailable destination dismissed settings")
  available=true
  option.func(ace)
  assert(closed=="Sunder","Settings still cover "..key)
end
closed=nil
local combat=InCombatLockdown;InCombatLockdown=function()return true end
options.args.fishing.args.equipment.func(ace)
assert(not closed,"Combat lockout dismissed settings")
InCombatLockdown=combat
C_EquipmentSet=nil
practice:Stop()
open(groups.whispers.args.routing.args.open)
""")

dynamic = settings_runtime()
dynamic.execute("""
local opacity=options.args.chat.args.visibility.args
opacity.choose.func(nil,true)
local combat=opacity.combat.args
local standard=opacity.standardWindows.args
standard.guild.set(nil,false)
assert(not standard.guild.get())
combat.combatEnabled.set(nil,false)
assert(combat.combatOpacity.disabled(),"Disabled state went stale after a toggle")
core.db.char.messageWorkspaces={one={name="Original name"}}
local windows=opacity.windows
assert(not windows.hidden() and windows.values()["workspace:one"]=="Whisper group: Original name")
core.db.char.messageWorkspaces.one.name="Renamed"
assert(windows.values()["workspace:one"]=="Whisper group: Renamed")
core.db.char.messageWorkspaces={}
assert(windows.hidden() and not windows.values()["workspace:one"])
core.db.profile.chatOpacity.combatEnabled=true
assert(not combat.combatOpacity.disabled())
local profile=options.args.profile
local info={handler=profile.handler,option=profile.args.choose,arg=profile.args.choose.arg,"profile","choose"}
local choices=profile.args.choose.values
core.db:SetProfile("Profile created elsewhere")
core.db:SetProfile("Default")
assert(choices(info)["Profile created elsewhere"])
core.db:DeleteProfile("Profile created elsewhere")
assert(not choices(info)["Profile created elsewhere"])
local windowPage=options.args.chat.args.windows.args
local position=windowPage.inspector.args
assert(windowPage.shared and windowPage.section3.hidden() and position.reset.hidden())
position.advanced.func()
assert(windowPage.section3.hidden() and not position.reset.hidden())
windowPage.layouts.func()
assert(not windowPage.section3.hidden() and not position.reset.hidden())
position.advanced.func()
assert(not windowPage.section3.hidden() and position.reset.hidden())
windowPage.layouts.func()
assert(windowPage.section3.hidden() and position.reset.hidden())
""")

# Confirmations must still identify the profile the player selected.
for locale in LOCALES:
    localized = settings_runtime(locale)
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
    local path=core:GetSettingsPath("windows")
    assert(path[1]=="chat" and path[2]=="windows")
    local picker=profile.args.choose
    local info={"profile","choose",handler=profile.handler,option=picker,arg=picker.arg}
    assert(picker.values(info)[profile.handler[picker.get](profile.handler,info)]==name)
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
current.whispers.peoplePaneWidth=190.25
current.whispers.dockedPeoplePaneWidth=160.75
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
assert(imported.whispers.peoplePaneWidth==190.25,"main Whispers name pane width lost on import")
assert(imported.whispers.dockedPeoplePaneWidth==160.75,"docked Whispers name pane width lost on import")
assert(not roundtrip({whispers={dockedPeoplePaneWidth="wide"}}),"non-numeric docked name width accepted")
assert(not roundtrip({whispers={peoplePaneWidth="wide"}}),"non-numeric name width accepted")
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
assert(current.whispers.peoplePaneWidth==190.25)
assert(not current.timestampsEnabled and not current.timestampAllWindows and not current.partyChat.autoOpen)
assert(current.itemProtection.bagControls==false and current.itemProtection.alwaysShowControls)
assert(current.nameplates.overrides.nameplateShowEnemies=="1" and not next(defaults.nameplates.overrides))
assert(distance=="38","Imported settings did not reach the active nameplate module")
args.importText.set(nil,assert(transfer:Export({bodyPadding=11,nameplates={advancedEnabled=false}})))
local info={}
assert(args.replaceProfile.confirm(info))
args.replaceProfile.func(info)
assert(db.profile.bodyPadding==11 and distance=="25","Replacement did not notify the active nameplate module")
assert(db.profile.whispers.peoplePaneWidth==nil,"profile without a saved width retained a stale override")
assert(db.profile.whispers.dockedPeoplePaneWidth==nil,"profile kept a stale docked width")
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

# Geometry changes refresh the active dialog and the Blizzard category in place.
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
local dialog=core.Libs.AceConfigDialog
local visible=true
local function widget(option)
  return {frame={IsVisible=function() return visible end},
    GetUserDataTable=function() return {option=option} end,
    SetText=function(self,value) self.text=value end}
end
local field,label,other=widget(fields.width),widget(fields.preview),widget(fields.draft)
local panelField=widget(fields.width)
local skinned=widget(fields.width)
dialog.BlizOptions={Sunder={Sunder={children={panelField}},SunderSettingsWindow={children={skinned}}}}
dialog.OpenFrames={Sunder={children={{children={field,label,other}}}}}
local pending
function C_Timer.After(_,callback) assert(not pending,"Duplicate timer");pending=callback end
size="620";modules.Config:WindowGeometryChanged()
size="630";modules.Config:WindowGeometryChanged()
local run=pending;pending=nil;run()
assert(field.text=="630" and panelField.text=="630" and label.text=="630" and not other.text)
assert(skinned.text=="630")
C_Timer.After=function(_,callback) callback() end
fields.width.set(nil,"640")
assert(size=="640","Next edit discarded after a geometry refresh")
-- AceGUI retains pending edits after focus moves to another control.
field.button={IsShown=function() return true end};field.text="765"
modules.Config:WindowGeometryChanged()
assert(field.text=="765","An unrelated geometry notification discarded an AceGUI draft")
local registry=core.Libs.AceConfigRegistry
local notify=registry.NotifyChange
function registry:NotifyChange() error("Match resize rebuilt a pending AceGUI draft") end
modules.Config.inspector={mode="match"}
modules.Config:WindowGeometryChanged()
modules.Config.inspector=nil
registry.NotifyChange=notify
field.button=nil;field.text="640"
visible=false;size="650";modules.Config:WindowGeometryChanged()
assert(field.text=="640","Hidden Ace widgets updated")
visible=true
field.editbox={HasFocus=function() return true end}
size="660";modules.Config:WindowGeometryChanged()
assert(field.text=="640" and panelField.text=="660" and label.text=="660" and skinned.text=="660")
skinned.frame.IsVisible=function()return false end
size="670";modules.Config:WindowGeometryChanged()
assert(skinned.text=="660" and label.text=="670")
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
for _,key in ipairs({"bodyPadding","font","whispers","tabFontSize","windowTitleFontSize","memberListFontSize",
    "messageFontSize","messageLeading","messageLinePadding","editBoxFontSize","editBoxVerticalPadding","editBoxAnchor"}) do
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
