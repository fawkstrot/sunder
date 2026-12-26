"""Trade entry points share the live controller and the ordinary chat settings tree."""
from lupa.lua51 import LuaRuntime

from work.settings_fixture import root, settings_runtime

# A partial host may expose commands before there is a room controller.
partial = LuaRuntime()
partial.execute("""
config = {Print=function(_,text) feedback=text end}
core = {Libs={}, db={profile={tradeChat={enabled=true}}}}
function core:GetModule(name) if name=="Config" then return config end end
function core:Localize(text) return text end
vars={core,{ACTIONS={},EVENTS={}}}
""")
for file in ("Features.lua", "Modules/Config.lua"):
    partial.execute((root / "Sunder" / file).read_text(encoding="utf-8"), "Sunder", partial.globals().vars)
partial.execute("""
assert(config:CommandAction("trade"), "Missing Trade action")
assert(table.concat(core:GetSettingsPath("trade"),"/")=="chat/trade", "Missing Chat > Trade route")
assert(config:OnSlashCommand("trade")==false and feedback)
""")

lua = settings_runtime()
lua.execute("""
local config, trade = modules.Config, modules.TradeChat
local path = core:GetSettingsPath("trade")
local action = config:CommandAction("trade")
assert(action and table.concat(path,"/")=="chat/trade", "Trade command and Chat > Trade route required")
assert(trade and core.features.tradeChat, "TradeChat module and settings provider must be registered")
assert(not trade.room and not options.args.tradeChat)
local page = assert(options.args.chat.args.trade)
assert(page.args.enabled and page.args.moveToTrade)
assert(page.args.intro and page.args.intro.name:find("/sunder trade",1,true))
assert(page.args.routingHelp and page.args.routingHelp.name:find("General",1,true))
assert(page.args.posting and page.args.posting.name:find("Press Enter in Trade",1,true))
assert(not page.args.moveToTrade.disabled())
local guildIntro=options.args.chat.args.guild.args.intro.name
assert(guildIntro:find("Overview",1,true) and guildIntro:find("Members",1,true)
  and guildIntro:find("Activity",1,true) and not guildIntro:find("book",1,true))
assert(page.args.intro.name:find("15 minutes",1,true) and page.args.intro.name:find("right-click",1,true))
assert(page.args.intro.name:find("Other",1,true),"Trade should explain where to find conversation")
assert(table.concat(core:GetSettingsPath("tradeChat"),"/")=="chat/trade")
local home = options.args.home.args
local button = assert(home.trade)
assert(button.relWidth==home.guild.relWidth and button.arg=="openWindow")
assert(core.optionActionIcons[button]=="trade")
assert(home.tradeSettings.relWidth==button.relWidth and home.tradeSettings.arg=="navigation")
local target = options.args.chat.args.windows.args.inspector.args.target
assert(target.values().trade=="Trade")
target.set(nil,"trade")
assert(target.get()=="trade" and not trade.room)
target.set(nil,"main")
assert(target.get()=="main")
for _,option in ipairs({button,home.tradeSettings}) do
  assert(option.width=="relative" and option.relWidth*440>=180 and 2*option.relWidth<1)
  assert(#option.name<=16 and option.order>home.party.order and option.order<home.find.order)
end
local idle = options.args.chat.args.visibility.args.standardWindows.args.trade
assert(idle.name=="Trade" and idle.get())
idle.set(nil,false)
assert(not idle.get())
assert(options.args.about.args.commands.args.commands1.name:find("/sunder trade|r",1,true))
local opened = 0
function trade:Open(passive) assert(not passive); opened=opened+1; return true end
local menu, entries = {}, {}
function menu:CreateTitle() end
function menu:CreateDivider() end
function menu:CreateButton(name,run)
  local entry=setmetatable({run=run},{__index=menu})
  entries[name]=entry
  return entry
end
function menu:SetEnabled(value) self.enabled=value end
MenuUtil={CreateContextMenu=function(_,build) build(nil,menu) end}
function modules.Fonts:CreateContextMenu(owner,build) MenuUtil.CreateContextMenu(owner,build) end
function core.Components.WindowManager:AddApplyWindowSizeAction() end
modules.Minimap:OpenMenu({})
local click = assert(entries[action.label].run)
assert(not button.disabled() and opened==0)
assert(config:OnSlashCommand("  trade ") and click()==nil)
button.func()
assert(opened==3)
core.db.profile.tradeChat.enabled=false
assert(button.disabled() and button.desc())
assert(page.args.moveToTrade.disabled() and page.args.routingHelp.hidden())
assert(not target.values().trade and page.args.open.disabled())
target.set(nil,"trade")
assert(target.get()=="main", "Stale choice selected a disabled room")
local route
function config:OpenSettings(id) route=id end
home.tradeSettings.func()
assert(route=="trade")
click()
button.func()
assert(config:OnSlashCommand("trade")==false and opened==3 and notice==button.desc())
modules.Minimap:OpenMenu({})
assert(entries[action.label].enabled==false)
core.db.profile.tradeChat.enabled=true
assert(not button.disabled())
button.func()
page.args.open.func()
assert(opened==5)
""")
