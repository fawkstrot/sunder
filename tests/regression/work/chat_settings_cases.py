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
