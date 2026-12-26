"""Measure fresh-profile visibility in the registered Chat tree."""

from collections import Counter

from work.settings_fixture import settings_runtime


VISIBLE_CONTROLS = r"""
return function(root)
  local leaves = {}
  local function visit(group, path, handler, inherited)
    for key, option in pairs(group.args) do
      local info = {unpack(path)}
      info[#info+1] = key
      info[0], info.appName, info.options = "Sunder", "Sunder", root
      info.uiType, info.uiName = "dialog", "AceConfigDialog-3.0"
      info.handler, info.option, info.type, info.arg = option.handler or handler, option, option.type, option.arg
      local hidden = option.hidden
      if hidden == nil then hidden = inherited end
      local skip = option.dialogHidden
      if skip == nil then skip = option.guiHidden end
      if skip == nil then skip = hidden end
      if type(skip) == "function" then skip = skip(info)
      elseif type(skip) == "string" then skip = info.handler[skip](info.handler, info) end
      if not skip then
        if option.type == "group" then
          visit(option, info, info.handler, hidden)
        elseif option.type ~= "header" and option.type ~= "description" then
          local name = option.name
          if type(name) == "function" then name = name(info) end
          leaves[table.concat(info, ".")] = name or key
        end
      end
    end
  end
  visit(root, {}, root.handler, root.hidden)
  return leaves
end
"""


def visible_controls(lua):
    return dict(lua.execute(VISIBLE_CONTROLS)(lua.globals().options).items())


lua = settings_runtime()
lua.execute("""
local saved=core.db.profile
local blocked=true
local args={a={type="toggle"},b={type="select",hidden=function(info)return blocked or info.flag end}}
local reveal=core:AddDisclosure(args,"show",2,"More options…","Hide options",{"a","b"})
assert(args.show.name()=="More options…" and args.a.hidden() and args.b.hidden())
args.show.func()
assert(args.show.name()=="Hide options" and not args.a.hidden() and args.b.hidden({}))
blocked=false
assert(not args.b.hidden({}) and args.b.hidden({flag=true}))
reveal(false);assert(args.a.hidden() and args.b.hidden())
assert(saved==core.db.profile)
local expected={"windows","appearance","messages","visibility","whispers","guild","party","trade"}
local pages=options.args.chat.args
local count=0
for key,p in pairs(pages) do
  count=count+1
  assert(expected[p.order]==key and p.type=="group","Unexpected Chat destination "..key)
  for _,child in pairs(p.args) do
    assert(child.type~="group" or child.inline,"Nested chat page under "..key)
  end
end
assert(count==#expected)
local function check(section,sub,a,b)
  local path=core:GetSettingsPath(section,sub)
  assert(#path==2 and path[1]==a and path[2]==b,table.concat(path,"/"))
  assert(options.args[a].args[b].type=="group")
end
check("chat",nil,"chat","windows")
check("chat","overview","chat","windows")
check("windows","general","chat","windows")
check("windows","tabs","chat","windows")
check("windows","combatLog","chat","windows")
check("windows","messages","chat","messages")
check("windows","fading","chat","visibility")
check("opacity",nil,"chat","visibility")
check("appearance","windows","chat","appearance")
check("whispers","routing","chat","whispers")
check("whispers","preview","about","practice")
check("guildChat",nil,"chat","guild")
check("partyChat",nil,"chat","party")
check("tradeChat",nil,"chat","trade")
assert(pages.windows.args.inspector and not pages.windows.args.general)
assert(not pages.messages.args.section1.args.iconTextureYOffset,"legacy offset still displayed")
assert(options.args.about.args.practice.args.practice and options.args.about.args.practice.args.preview)
""")
options_lua = settings_runtime()
options_lua.globals().visibleControls = options_lua.execute(VISIBLE_CONTROLS)
options_lua.execute("""
local p=core.db.profile
function core:Dispatch() end
local a=options.args.chat.args.messages.args
local more=a.section6
local t=a.section1.args
local b=a.section5.args
local group=assert(a.filters,"Expected a separate Message filters group")
assert(group.type=="group" and group.inline and group.name=="Message filters")
assert(a.extra.order<group.order and group.order==4.5 and group.order<more.order)
assert(not b.messageBlacklistEnabled and not b.messageBlacklist and not b.filterStatus)
local f=group.args
local label="Hide messages by phrase"
assert(f.messageBlacklistEnabled.name==label)
local function checkFilters(visible,enabled)
  assert(not group.hidden()==visible)
  assert(not f.messageBlacklist.hidden()==enabled and not f.filterStatus.hidden()==enabled)
  assert(f.messageBlacklistEnabled.get()==enabled)
  local controls=visibleControls(options)
  local title="Phrase filters and recent messages"
  assert(controls["chat.messages.extra"]==(more.hidden() and title.."…" or title), "Message disclosure should name both sections")
  assert((controls["chat.messages.filters.messageBlacklistEnabled"]==label)==visible)
  assert((controls["chat.messages.filters.messageBlacklist"]~=nil)==(visible and enabled))
end
p.messageBlacklist="TEST FILTER"
checkFilters(false,false)
a.extra.func()
assert(not more.hidden() and not p.messageBlacklistEnabled and p.messageBlacklist=="TEST FILTER")
checkFilters(true,false)
f.messageBlacklistEnabled.set(nil,true)
a.extra.func()
assert(more.hidden() and f.messageBlacklist.get()=="TEST FILTER")
checkFilters(true,true)
f.messageBlacklistEnabled.set(nil,false)
checkFilters(false,false)
assert(p.messageBlacklist=="TEST FILTER")
local r=more.args.resetIcons
assert(r.hidden())
local default=p.iconTextureYOffset
p.iconTextureYOffset=default+3
assert(not r.hidden() and p.iconTextureYOffset==default+3)
r.func()
assert(r.hidden() and p.iconTextureYOffset==default)
p.timestampAllWindows=true
assert(t.timestamps.hidden() and t.whisperFormat.hidden() and t.timestampFrames.hidden())
p.timestampsEnabled=false
assert(t.timestampFormat.hidden() and t.timestampColor.hidden())
p.timestampAllWindows=false
p.whispers.timestamps=true
assert(not t.timestamps.hidden() and not t.whisperFormat.hidden())
p.whispers.timestamps=false
assert(t.whisperFormat.hidden())
p.emojisEnabled=false
assert(b.emoteStyle.hidden())
local pages=options.args.chat.args
local edge=pages.windows.args.inspector.args.edge.values
for _,item in ipairs({pages.guild.args.collapse,pages.party.args.collapse,pages.trade.args.collapse,pages.whispers.args.visibility.args.collapse}) do
  assert(item.values.TOP==edge.TOP and item.values.BOTTOM==edge.BOTTOM, "collapse choices disagree across windows")
end
local v=pages.visibility.args
-- A window keeps its name when switching from sizing to visibility.
local idle=v.standardWindows.args
local chooser=pages.windows.args.inspector.args.target.values()
for id,label in pairs({main="General", messages="Whispers", guild="Guild", party="Party & Raid", trade="Trade"}) do
  assert(idle[id].name==label, id.." changes names in Visibility")
  assert(not chooser[id] or chooser[id]==label)
end
assert(v.standardWindows.hidden())
v.choose.func()
assert(not v.standardWindows.hidden())
local controls=visibleControls(options)
for _,id in ipairs({"main","messages","guild","party","trade"}) do
  assert(controls["chat.visibility.standardWindows."..id]==idle[id].name)
end
v.choose.func()
assert(v.standardWindows.hidden())
local timer=pages.whispers.args.visibility.args.fallback.args
p.whispers.visibility="timer"
local old=p.whispers.fadeTime
v.timing.func()
assert(not v.animation.hidden() and not v.editor.hidden() and not timer.fadeTime.hidden())
for _,mode in ipairs({"reduced","off"}) do
  v.motion.set(nil,mode)
  assert(v.motion.get()==mode and v.timing.hidden() and v.animation.hidden() and v.editor.hidden())
  assert(timer.fadeTime.hidden() and not timer.holdTime.hidden() and old==p.whispers.fadeTime)
end
local transfer=modules.ProfileTransfer
local payload=assert(transfer:Export({chatMotion=p.chatMotion}))
assert(transfer:Import(payload,core.defaults.profile).chatMotion=="off")
v.motion.set(nil,"normal")
assert(not v.editor.hidden() and not timer.fadeTime.hidden() and old==p.whispers.fadeTime)
p.chatOpacity.activeOpacity=.25
p.chatOpacity.combatEnabled=false
assert(v.summary.name():find("Idle 25%%") and v.combat.args.combatOpacity.hidden())
p.chatAlwaysVisible=true
assert(v.fading.args.chatHoldTime.hidden() and v.fading.args.chatShowWhileTyping.hidden())
local sample=options.args.about.args.practice.args.preview.args
assert(sample.previewInterval.hidden())
sample.customize.func(nil,true)
p.whispers.previewAutoNotify=false
assert(sample.previewInterval.hidden())
p.whispers.previewAutoNotify=true
assert(not sample.previewInterval.hidden())
""")
controls = visible_controls(lua)
chat = [path for path in controls if path.startswith("chat.")]
assert 0 < len(chat) <= 106, f"{len(chat)} visible Chat controls, expected at least 40% below 177"
assert not any('previewAutoNotify' in key or 'messageBlacklist' in key for key in chat)
print(f"Fresh Chat controls {len(chat)}/177, by page {dict(Counter(p.split('.')[1] for p in chat))}")

# Ace replaces the whole tree on NotifyChange and recycles buttons on scroll.
lua.execute("""
local function widget(w)
  w.events={}
  function w:SetCallback(event,func) self.events[event]=func end
  function w:release()
    if self.events.OnRelease then self.events.OnRelease(self) end
    if self.OnRelease then self:OnRelease() end
    self.events={}
  end
  return w
end
local function row(level)
  local button={level=level,text={align="LEFT",height=14}}
  function button.text:GetHeight() return self.height end
  function button.text:SetHeight(value) self.height=value end
  function button.text:GetText() return "Appearance" end
  function button.text:SetText(text) self.measured=text end
  function button.text:SetJustifyH(value) self.align=value end
  function button.text:GetJustifyH() return self.align end
  function button:SetNormalFontObject(font) self.normal=font; self.text.align="CENTER" end
  function button:SetHighlightFontObject(font) self.hover=font end
  function button:GetNormalFontObject() return self.normal end
  function button:GetHighlightFontObject() return self.hover end
  return button
end
GameFontNormal,GameFontHighlight="GameFontNormal","GameFontHighlight"
function CreateFont()
  local font={}
  function font:CopyFontObject(source) self.source=source end
  function font:SetJustifyH(value) self.align=value end
  return font
end
local function refresh(self,level)
  if level then self.buttons[2].level=level end
  for _,button in ipairs(self.buttons) do
    button.normal=button.level==1 and "GameFontNormal" or "GameFontHighlightSmall"
    button.hover=button.level==1 and "GameFontHighlight" or "GameFontHighlightSmall"
  end
end
local function add(self,tree) self.children={tree}; tree:RefreshTree() end
local tree=widget({type="TreeGroup",buttons={row(1),row(2)},RefreshTree=refresh})
-- AceConfigDialog's InjectInfo always installs CleanUserData on the tree.
local cleaned,released=0,0
local function clean() cleaned=cleaned+1 end
local function release() released=released+1 end
tree:SetCallback("OnRelease",clean)
tree.OnRelease=release
local host=widget({children={},frame={},AddChild=add})
host:AddChild(tree)
-- Ace styles selected tabs as disabled buttons and reapplies the small font
-- both when switching and when rebuilding the tab strip during resize.
GameFontDisable="GameFontDisable"
local function small(self)
  self.off=self.disabled and "GameFontDisableSmall" or "GameFontHighlightSmall"
end
local function selectTab(self,v) self.selected=v;small(self) end
local function disableTab(self,v) self.disabled=v;small(self) end
local function tab()
  local b=row(1)
  b.normal,b.hover="GameFontNormalSmall","GameFontHighlightSmall"
  b.SetSelected,b.SetDisabled=selectTab,disableTab
  function b:GetDisabledFontObject() return self.off end
  function b:SetDisabledFontObject(font) self.off=font end
  function b:GetFontString() return self.text end
  function b.text:IsTruncated() return self.clipped or false end
  b:SetDisabled(false)
  return b
end
local function build(group)
  for _,b in ipairs(group.tabs) do
    b.measured=(b.selected or b.disabled) and b.off or b.normal
    b:SetDisabled(b.disabled)
  end
end
local function addPage(self,page) self.children={page};page:BuildTabs() end
tree.AddChild=addPage
local tabs=widget({type="TabGroup",BuildTabs=build,tabs={tab(),tab()},OnRelease=function()end})
local first,second=unpack(tabs.tabs)
first:SetSelected(true)
tree:AddChild(tabs)
local dialog=core.Libs.AceConfigDialog
local tip={lines=1}
local function tabEnter(_,_,_,button) tip.shown=true;tip.owner=button end
tabs:SetCallback("OnTabEnter",tabEnter)
dialog.tooltip=tip
function tip:GetOwner() return self.owner end
function tip:NumLines() return self.lines end
function tip:Hide() self.shown=false end
local child=tree.buttons[2]
function child.text:IsTruncated() return self.clipped or false end
tree:SetCallback("OnButtonEnter",function(_,_,_,button) tip.shown=true;tip.owner=button end)
dialog.OpenFrames={Sunder=host}
function dialog:SelectGroup() end
function dialog:Open() end
function modules.Ellesmere:IsActive() return false end
function core.Components.WindowManager:PresentDialogBacking() end
modules.Config:OpenSettings("windows")
modules.Config:OpenSettings("windows")
assert(tree.buttons[1].normal.source=="GameFontNormal" and tree.buttons[2].normal.source=="GameFontHighlight")
for _,button in ipairs(tree.buttons) do
  assert(button.normal.align=="LEFT" and button.hover.align=="LEFT")
  assert(button.text.height>=15 and button.text.height<=18 and button.text.measured=="Appearance")
end
assert(tree.buttons[2].text.align=="LEFT")
assert(first.measured==GameFontHighlight and second.measured==GameFontNormal,
  "settings subtabs measured at small rather than regular size")
assert(first.hover==GameFontHighlight)
first:SetSelected(false)
second:SetSelected(true)
assert(second.off==GameFontHighlight)
first:SetDisabled(true)
tabs:BuildTabs()
assert(first.off==GameFontDisable and second.off==GameFontHighlight)
local function hoverTab() tabs.events.OnTabEnter(tabs,"OnTabEnter","commands",second) end
hoverTab()
assert(not tip.shown,"Redundant floating tab caption")
second.text.clipped=true
hoverTab()
assert(tip.shown,"Clipped caption needs help")
second.text.clipped=false
tip.lines=2
hoverTab()
assert(tip.shown,"Descriptive help must survive")
tip.lines=1
tabs:release()
assert(tabs.BuildTabs==build and first.SetSelected==selectTab and first.SetDisabled==disableTab)
assert(first.normal=="GameFontNormalSmall" and first.hover=="GameFontHighlightSmall" and first.off=="GameFontHighlightSmall")
-- Selecting another tree node creates a new group after the initial binding.
tabs:SetCallback("OnTabEnter",tabEnter)
tree:AddChild(tabs)
assert(second.measured==GameFontHighlight)
tabs:release()
tree.children={}
local function enter() tree.events.OnButtonEnter(tree,"OnButtonEnter","windows",child) end
enter()
assert(not tip.shown,"A repeated title blocks the adjacent settings")
child.text.clipped=true
enter()
assert(tip.shown,"A clipped title still needs its tooltip")
child.text.clipped=false
tip.lines=2
enter()
assert(tip.shown,"Help text must remain available")
tree:RefreshTree(1)
assert(tree.buttons[2].normal.source=="GameFontNormal")
tree:RefreshTree(2)
assert(tree.buttons[2].hover.source=="GameFontHighlight")
tree:release()
assert(tree.OnRelease==release and cleaned==1 and released==1 and tree.AddChild==addPage)
assert(tree.RefreshTree==refresh and tree.buttons[2].normal=="GameFontHighlightSmall")
assert(tree.buttons[2].text.height==14)
assert(tree.buttons[2].text.align=="LEFT")
tree:SetCallback("OnRelease",clean)
host:AddChild(tree)
assert(tree.buttons[2].normal.source=="GameFontHighlight")
host:release()
tree:release()
assert(tree.OnRelease==release and cleaned==2 and released==2)
assert(host.AddChild==add and tree.RefreshTree==refresh)
host:AddChild(tree)
assert(tree.buttons[2].hover=="GameFontHighlightSmall")
""")
