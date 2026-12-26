from contextlib import chdir
import os
import runpy
from pathlib import Path

from lupa.lua51 import LuaRuntime
from PIL import Image

from work.settings_fixture import settings_runtime

root = Path(os.environ['SUNDER_ADDON_ROOT']).resolve()
project = Path(__file__).resolve().parents[3]

# Measure the shipped alpha masks at the shared header size. Ignore faint
# resampling fringes when checking ink bounds, but count them in stroke mass.
header_icons = (
    'close', 'search', 'window-menu', 'collapse-up', 'collapse-down', 'dock',
    'lock', 'lock-filled', 'unlock', 'roster', 'info', 'archive', 'maximize',
    'restore-size', 'minimize', 'chat-title',
)
masks = {}
for name in header_icons:
    with Image.open(root / 'Media/Icons' / f'{name}.tga') as icon:
        assert icon.size == (32, 32) and icon.mode == 'RGBA', name
        mask = masks[name] = icon.getchannel('A')
        small = mask.resize((18, 18), Image.Resampling.LANCZOS)
        left, top, right, bottom = small.point(lambda a: 255 if a >= 128 else 0).getbbox()
        assert 13 <= max(right - left, bottom - top) <= 16, (name, right - left, bottom - top)
        minimum_mass = 28 if name == 'minimize' else 35 if name.startswith('collapse-') else 60
        assert sum(small.get_flattened_data()) >= minimum_mass * 255, f'{name} too thin'
        displayed = mask.resize((16, 16), Image.Resampling.LANCZOS)
        x1, y1, x2, y2 = displayed.point(lambda a: 255 if a >= 128 else 0).getbbox()
        assert 12 <= max(x2 - x1, y2 - y1) <= 14, name
        assert sum(displayed.get_flattened_data()) >= minimum_mass * 255 * (16 / 18) ** 2, name
        compact = mask.resize((12, 12), Image.Resampling.LANCZOS)
        x1, y1, x2, y2 = compact.point(lambda a: 255 if a >= 128 else 0).getbbox()
        assert 8 <= max(x2 - x1, y2 - y1) <= 11, name
        assert sum(compact.get_flattened_data()) >= minimum_mass * 255 * (12 / 18) ** 2, name
        if name == 'chat-title':
            # The front bubble is solid. Clear space separates it from the
            # second bubble on the right and below, even at title size.
            alpha = compact.getpixel
            assert min(alpha((x, y)) for x in range(3, 8) for y in (4, 5)) > 220, 'cut in front bubble'
            for before, gap, after in (((8, 4), (9, 4), (10, 4)), ((6, 6), (6, 7), (6, 8))):
                assert alpha(gap) < 100 and min(alpha(before), alpha(after)) > 150, 'bubbles merged'
            assert alpha((2, 8)) > 64 and alpha((2, 9)) < 60, 'missing left tail'
            assert alpha((9, 10)) > 64 and alpha((6, 10)) < 60, 'missing right tail'
        assert icon.convert('RGB').getextrema() == ((255, 255),) * 3, name
assert len({mask.tobytes() for mask in masks.values()}) == len(header_icons)
assert masks['collapse-up'].transpose(Image.Transpose.FLIP_TOP_BOTTOM).tobytes() == masks['collapse-down'].tobytes()
assert masks['lock'].getpixel((16, 21)) < 32 and masks['lock-filled'].getpixel((16, 21)) > 224
# The inward arrow must clear the top, bottom and spine of its receiving bracket.
dock = masks['dock'].resize((12, 12), Image.Resampling.LANCZOS).getpixel
for y in (2, 9):
    assert dock((2, y)) > 165 and dock((6, y)) < 85, 'dock bracket crowds arrowhead'
for y in (3, 8):
    assert max(dock((x, y)) for x in (6, 7)) > 150, 'missing dock arrow shoulder'
for y in (5, 6):
    assert dock((3, y)) < 70 and min(dock((x, y)) for x in (1, 4, 10)) > 150

# Rebuild in memory only, including when validating a staged addon snapshot.
generator = runpy.run_path(str(project / 'tools/build_action_states.py'))
assert set(generator['HEADERS']) == set(header_icons)
build_icon = generator['header_icon']
for name, mask in masks.items():
    assert build_icon(name).getchannel('A').tobytes() == mask.tobytes(), f'Stale {name}.tga'

# Look at the actual small silhouettes. In particular a miniature floating
# window alone cannot stand in for the arrow leading out of its corner.
small_icons = (
    'detach', 'guild', 'party', 'raid', 'whispers', 'combat-log', 'unread',
    'left', 'right', 'reply', 'settings', 'inbox', 'pin', 'pin-filled',
    'favorite', 'favorite-filled', 'guild-book', 'trade', 'windows', 'read',
)
assert set(generator['SMALL_ICONS']) == set(small_icons)
compact_masks = {}
for name in small_icons:
    with Image.open(root / 'Media/Icons' / f'{name}.tga') as icon:
        assert icon.mode == 'RGBA' and icon.size == (32, 32)
        assert icon.convert('RGB').getextrema() == ((255, 255),) * 3, name
        alpha = icon.getchannel('A')
        for size in (10, 12, 15, 16):
            scaled = alpha.resize((size, size), Image.Resampling.LANCZOS)
            bounds = scaled.point(lambda a: 255 if a >= 128 else 0).getbbox()
            assert bounds, name
            x0, y0, x1, y1 = bounds
            assert max(x1 - x0, y1 - y0) >= size * (.55 if name == 'unread' else .74), (name, bounds)
            minimum = 19 if name in ('left', 'right') else 28
            assert sum(scaled.get_flattened_data()) >= minimum * 255 * (size / 12) ** 2, (name, size)
            if size == 12:
                compact_masks[name] = scaled
        assert generator['small_icon'](name).getchannel('A').tobytes() == alpha.tobytes(), name
assert len({m.tobytes() for m in compact_masks.values()}) == len(small_icons)
assert compact_masks['left'].transpose(Image.Transpose.FLIP_LEFT_RIGHT).tobytes() == compact_masks['right'].tobytes()
# Window settings has a front pane with a title bar and a separate rear pane.
windows = compact_masks['windows'].getpixel
assert min(windows(p) for p in ((1, 8), (4, 5), (4, 10), (7, 8), (7, 1), (10, 5))) > 155
assert max(windows(p) for p in ((4, 8), (6, 3), (9, 5))) < 70
# Preserve the leading tick and a gap between the two rising strokes.
read = compact_masks['read'].getpixel
assert min(read(p) for p in ((1, 6), (3, 8), (6, 5), (9, 5))) > 150
assert read((7, 5)) < 85
# The market stall has a solid awning and counter around an open window at 12px.
market = compact_masks['trade'].getpixel
assert min(market((6, y)) for y in (1, 4, 10)) > 165
assert max(market((x, 7)) for x in range(4, 8)) < 55
assert min(market((x, 7)) for x in (2, 9)) > 140
# Both facing pages must stay readable across a clear fold at native size.
book = compact_masks['guild-book'].getpixel
for y in range(3, 9):
    assert max(book((x, y)) for x in (5, 6)) < 95
    assert min(book((x, y)) for x in (2, 4, 7, 9)) > 180
arrow = compact_masks['detach'].getpixel
assert min(arrow((x, 11-x)) for x in range(5, 11)) > 155
assert min(arrow((x, y)) for x, y in [(7, 1), (10, 4), (1, 6), (5, 10)]) > 180
for shape in ('pin', 'favorite'):
    assert compact_masks[shape].getpixel((6, 5)) < 48
    assert compact_masks[shape+'-filled'].getpixel((6, 5)) > 220

# LibStub is the versioned registry for every Ace module Sunder loads.
# Upstream tests use loadfile("../LibStub.lua") and fresh globals. Only the
# library ships, so verify those exact bytes before running the source fixtures.
libstub = project / 'addon/Sunder/libs/LibStub'
assert (root / 'libs/LibStub/LibStub.lua').read_bytes() == (libstub / 'LibStub.lua').read_bytes(), (
    'Target LibStub differs from the runtime loaded by its upstream tests'
)
with chdir(libstub / 'tests'):
    cases = sorted(Path().glob('test*.lua'))
    assert {'test.lua', 'test2.lua', 'test3.lua', 'test4.lua'} <= {case.name for case in cases}, 'Missing vendored LibStub tests'
    for case in cases:
        LuaRuntime().execute(case.read_text(encoding='utf-8-sig'), name=str(case))

lua = LuaRuntime(unpack_returned_tuples=True)
# The CLI checks syntax and resolves all manifest resources once per run.

lua.execute('''
modules = {}
core = {NewModule = function(self,name) modules[name] = {}; return modules[name] end,
  GetModule = function(self,name) return assert(modules[name],name) end}
function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}; for k,v in pairs(t) do out[k] = copy(v) end; return out
end
libs = {
  ["AceAddon-3.0"] = {NewAddon = function() return core end},
  ["LibSharedMedia-3.0"] = {GetDefault = function() return "Game default" end},
  ["AceDB-3.0"] = {New = function(_,name,defaults)
    _G[name] = _G[name] or {profiles = {Default = copy(defaults.profile)}, global = {}}
    return {profile = _G[name].profiles.Default, global = _G[name].global}
  end},
}
function LibStub(name) return libs[name] or {} end
C_AddOns = {GetAddOnMetadata = function() return "0.1.0" end}
vars = {}
''')
lua.execute((root/'Sunder/init.lua').read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
# Geometry/settings fixtures use a typography boundary; dedicated test_fonts runs the real implementation.
lua.execute('modules.Fonts.StyleTree=function()end;modules.Fonts.StyleTooltip=function()end;modules.Fonts.ApplyLabel=function()end;modules.Fonts.BubbleOwner=function()end;modules.Fonts.ResolvePath=function()return "Native.ttf","Game"end')
lua.execute((root/'Sunder/Migration.lua').read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
lua.execute((root/'Sunder/constants.lua').read_text(encoding='utf-8'), 'Sunder', lua.globals().vars)
lua.execute('''
GlassyDB = {profiles = {Default = {frameWidth = 559, nested = {value = 1}}},
  global = {version = "1.9.7"}, profileKeys = {Character = "Default"}}
core:OnInitialize()
assert(core.db.profile.nameplates.enabled==false and SunderDB.global.groupBarsDefaults)
assert(SunderDB.global.migratedFromGlassy and core.db.profile.frameWidth == 559)
core.db.profile.nested.value = 2
assert(GlassyDB.profiles.Default.nested.value == 1, 'migration shared a nested table')
core.db.profile.frameWidth = 700
core:OnInitialize()
assert(core.db.profile.frameWidth == 700, 'second launch overwrote settings')
local seenOwner
core:Subscribe("input", function(visible, owner) assert(visible); seenOwner = owner end)
local owner = {}
core:Dispatch("input", true, owner)
assert(seenOwner == owner, 'editor ownership dropped by event dispatch')
SunderDB, GlassyDB = nil, nil
core:OnInitialize()
assert(core.db.profile.nameplates.enabled and core.db.profile.nameplates.mode=="group")
assert(core.db.profile.frameWidth == 600 and core.db.global.minimap.angle == 225)

function core:Localize(text) return text end
''')

# Test optional skinning on the real integration module, including the absence case.
lua.execute('''
function core:SelectDefaultFont() self.fontRefreshed = true end
function CreateFrame()
  return {RegisterEvent=function()end,SetScript=function()end}
end
''')
lua.execute((root/'Sunder/Modules/Ellesmere.lua').read_text(), 'Sunder', lua.globals().vars)
lua.execute('''
local e = modules.Ellesmere
e:OnInitialize()
assert(not e:IsActive() and e:GetFontPath() == nil)
EllesmereUI = {RegisterSkin = function(name, fn)
  assert(name == "Sunder")
  fn({GetFont = function() return "EUIFont.ttf" end,
      GetAccentColor = function() return 0.2,0.5,0.8 end,
      IsEnabled = function() return true end})
end}
e:OnInitialize()
assert(e:IsActive() and e:GetFontPath() == "EUIFont.ttf" and core.fontRefreshed)
''')

# Register the extension with shipped AceConfig and resolve its tab through Sunder.
registry = settings_runtime()
registry.execute('''
core:RegisterFeature("example", {name = "Example", order = 10, buildOptions = function()
  return {type = "group", args = {
    last = {type = "group",name = "Last",order = 4,args = {}},
    first = {type = "group",name = "First",order = 1,args = {}},
    third = {type = "group",name = "Third",order = 3,args = {}},
    second = {type = "group",name = "Second",order = 2,args = {}},
    about = {},profile = {},
  }}
end})
local registry=core.Libs.AceConfigRegistry
registry:RegisterOptionsTable("Sunder",core:BuildOptions())
local tree=registry:GetOptionsTable("Sunder","dialog","AceConfigDialog-3.0")
assert(tree.name == "Sunder" and tree.args.home and tree.args.example)
assert(not tree.args.example.args.about and not tree.args.example.args.profile)
assert(tree.args.example.childGroups == "tab")
assert(not pcall(function() core:RegisterFeature("example", {}) end), 'duplicate feature accepted')
core:RegisterFeature("future", {name = "Future", buildOptions = function() return {type = "group",args = {}} end})
assert(core:BuildOptions().args.future, 'new feature missing from config')
local tabs=tree.args.example.args
local names={"first","second","third","last"}
for order,id in ipairs(names) do
  assert(tabs[id].order==order and tabs[id].name:lower()==id)
end

local dialog=core.Libs.AceConfigDialog
local openedApp,openedGroup,openedPage
function dialog:Open(app) openedApp=app end
function dialog:SelectGroup(app,group,page)
  assert(app=="Sunder")
  openedGroup,openedPage=group,page
end
local C=modules.Config
local e=modules.Ellesmere
EllesmereUI=nil
e:RegisterOptions()
assert(not e.shortcutAPI)
local function open(section,subsection,group,page)
  openedApp,openedGroup,openedPage=nil,nil,nil
  C:OpenSettings(section,subsection)
  assert(openedApp=="Sunder" and openedGroup==group and openedPage==page)
end
open("chat",nil,"chat","windows")
local redirects=0
EllesmereUI={OpenPlugin=function() redirects=redirects+1; return true end}
e:RegisterOptions()
assert(not e.shortcutAPI)
open("example","third","example","third")
local registrations,pluginID,plugin=0
function EllesmereUI.RegisterPlugin(id,spec)
  registrations=registrations+1
  pluginID,plugin=id,spec
  return true
end
e:RegisterOptions()
e:RegisterOptions()
assert(e.shortcutAPI==EllesmereUI and registrations==1,"Expected one shortcut registration")
assert(pluginID=="Sunder" and #plugin.modules==1)
local shortcut=plugin.modules[1]
assert(shortcut.key=="settings" and shortcut.title=="Settings")
assert(#shortcut.pages==1 and shortcut.pages[1]=="Quick access")
open(nil,nil,"home")
open("example","first","example","first")
assert(redirects==0,"Opening Sunder settings redirected to Ellesmere")
''')

# Launcher: settings click, no-menu fallback, round/square positioning and persisted drag.
lua.execute('''
function CreateFrame()
  local f = {scripts = {}}
  local noop = function() end
  setmetatable(f, {__index = function(_,k) return noop end})
  function f:CreateTexture() return setmetatable({}, {__index = function() return noop end}) end
  function f:SetScript(k,v) self.scripts[k] = v end
  function f:GetScript(k) return self.scripts[k] end
  function f:SetPoint(_,_,_,x,y) self.x,self.y = x,y end
  function f:SetShown(v) self.shown = v end
  function f:GetParent() return Minimap end
  return f
end
Minimap = {GetWidth = function() return 140 end, GetHeight = function() return 140 end,
  GetCenter = function() return 300,300 end, GetEffectiveScale = function() return 1 end,
  GetFrameLevel = function() return 3 end, HookScript = function() end}
shape = "ROUND"
function GetMinimapShape() return shape end
function GetCursorPosition() return 400,300 end
function IsMouseButtonDown() return true end
C_Timer = {After = function(_,fn) fn() end}
GameTooltip = setmetatable({}, {__index = function() return function() end end})
modules.Config.OpenSettings = function() configClicks = (configClicks or 0) + 1 end
modules.Config.OnSlashCommand = function(_,text) lastCommand = text end
''')
lua.execute((root/'Sunder/Modules/Minimap.lua').read_text(), 'Sunder', lua.globals().vars)
lua.execute('''
local launcher = modules.Minimap
launcher:OnEnable()
local b = launcher.button
local unavailable,owner,hints
local whispers=modules.Whispers
whispers.ready,whispers.records=true,{{unread=3},{unread=1}}
function modules.Config:CommandAction(key)
  assert(key=="messages")
  return {unavailable=function()return unavailable end}
end
function modules.Fonts:StyleTooltip()end
function GameTooltip:SetOwner(target)owner,hints=target,{} end
function GameTooltip:AddLine(text)hints[#hints+1]=text end
function GameTooltip:Hide()owner=nil end
core.Components.WindowManager={HideOwnedTooltip=function(_,button)
  if owner==button then GameTooltip:Hide()end
end}
b.scripts.OnEnter(b)
assert(owner==b and table.concat(hints):find("Shift%-left%-click"))
assert(table.concat(hints):find("Unread whispers: 4"),"Enabled whisper count")
owner=Minimap; b.scripts.OnLeave(b)
assert(owner==Minimap,"Launcher hid another tooltip")
unavailable="Whispers disabled"
b.scripts.OnEnter(b)
assert(not table.concat(hints):find("Shift%-left%-click"),"Disabled Whispers shortcut")
assert(not table.concat(hints):find("Unread whispers"),"Disabled Whispers count")
b.scripts.OnHide(b)
assert(not owner,"Hiding launcher left the owned tooltip up")
b.scripts.OnClick(b,"LeftButton")
b.scripts.OnClick(b,"RightButton")
assert(configClicks == 2 and not lastCommand, "missing menu API should open settings without changing layout")
IsShiftKeyDown = function() return true end
b.scripts.OnClick(b,"LeftButton"); assert(lastCommand=="messages")
IsShiftKeyDown = function() return false end
IsControlKeyDown = function() return true end
b.scripts.OnClick(b,"LeftButton"); assert(lastCommand=="guild")
IsControlKeyDown = function() return false end
launcher:SetHidden(true); assert(not b.shown and core.db.global.minimap.hide)
launcher:SetHidden(false); assert(b.shown)
shape = "ROUND"; core.db.global.minimap.angle = 45; launcher:UpdatePosition()
assert(math.abs(b.x*b.x + b.y*b.y - 75*75) < 0.01)
shape = "SQUARE"; launcher:UpdatePosition()
assert(math.abs(b.x - 75) < 0.01 and math.abs(b.y - 75) < 0.01)
b.scripts.OnDragStart()
b.scripts.OnUpdate()
assert(core.db.global.minimap.angle == 0)
b.scripts.OnClick(b,"LeftButton"); assert(configClicks == 2, 'drag opened config')
b.scripts.OnDragStop()
assert(not b.scripts.OnUpdate)
''')
print('Platform checks passed: migration, event ownership, feature schema, settings navigation and optional shortcut, minimap controls.')
