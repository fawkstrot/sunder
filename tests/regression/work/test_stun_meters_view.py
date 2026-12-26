"""Exercise the Stun Meters view and its anonymous, opaque native bar groups."""

import os
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(os.environ["SUNDER_ADDON_ROOT"]) / "Sunder"
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute("""
local function noop() end
local Data = {}
Data.__index = function(_, key) if key:match("^[A-Z]") then return noop end end
function CreateFrame(kind, name, parent, template)
  assert(kind ~= "ManagedAuraContainer", "The live client constructor accepts AuraContainer")
  local f = setmetatable({kind = kind, scripts = {}, hooks = {}, points = {}, parent = parent, shown = true}, Data)
  function f:SetScript(key, fn) self.scripts[key] = fn end
  function f:HookScript(key, fn) self.hooks[key] = fn end
  function f:SetShown(shown)
    if self.shown == shown then return end
    self.shown = shown
    local key = shown and "OnShow" or "OnHide"
    if self.scripts[key] then self.scripts[key](self) end
    if self.hooks[key] then self.hooks[key](self) end
  end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
  function f:Show() self:SetShown(true) end
  function f:Hide() self:SetShown(false) end
  function f:EnableMouse(value) self.mouse = value end
  function f:SetPoint(point, parent, relPoint, x, y)
    self.point = {point, parent, relPoint, x, y}
    self.points[point] = self.point
  end
  function f:ClearAllPoints() self.point, self.points = nil, {} end
  function f:SetSize(w, h) self.width, self.height = w, h end
  function f:SetWidth(w) self.width = w end
  function f:SetHeight(h) self.height = h end
  function f:GetWidth() return self.width or 0 end
  function f:GetHeight() return self.height or 0 end
  function f:GetCenter() return 800, 500 end
  function f:GetLeft() return 800 + self.point[4] end
  function f:GetTop() return 500 + self.point[5] + (self.point[1] == "BOTTOMLEFT" and self.height or 0) end
  function f:GetBottom() return self:GetTop() - self.height end
  function f:GetFrameLevel() return 1 end
  function f:GetHighlightTexture() return CreateFrame("Texture") end
  function f:CreateTexture() return CreateFrame("Texture") end
  function f:CreateFontString() return CreateFrame("FontString") end
  function f:SetTexture(texture) self.texture = texture end
  function f:SetAtlas(atlas) self.atlas = atlas end
  function f:SetColorTexture(...) self.color = {...} end
  function f:SetVertexColor(...) self.color = {...} end
  function f:SetText(value) self.value = value end
  function f:SetValue(value) self.value = value end
  function f:SetMinMaxValues(_, max) self.max = max end
  function f:StartMoving() self.moving = true end
  function f:StopMovingOrSizing() self.moving = false end
  if kind == "StatusBar" then
    f.fill = CreateFrame("Texture", nil, f)
    function f:GetStatusBarTexture() return self.fill end
    function f:GetWidth()
      assert(self.parent.kind ~= "AuraButton", "native aura fill geometry may be restricted")
      local left, right = self.points.TOPLEFT, self.points.BOTTOMRIGHT
      if left and right then return self.parent:GetWidth() + right[4] - left[4] end
      return self.width or 0
    end
    function f:SetStatusBarTexture(texture)
      if type(texture) == "table" then self.fill = texture else self.fill:SetTexture(texture) end
    end
    function f:SetStatusBarColor(...) self.fill.color = {...} end
    function f:GetValue() error("a native aura fill value may be restricted") end
  end
  if kind == "AuraButton" then
    function f:SetDurationBar(bar, options) self.timerBar, self.timerBarOptions = bar, options end
    function f:SetDurationText(clock, options) self.clock, self.clockOptions = clock, options end
  end
  if kind == "AuraContainer" then
    assert(template == "CustomAuraContainerTemplate", "Use the public custom aura template")
    f.groups = {}
    function f:GetWidth() error("native width is restricted") end
    function f:GetHeight() error("native height is restricted") end
    function f:GetAuraGroupFrameCount() error("native aura membership is restricted") end
    function f:SetEditModePreviewEnabled(value) self.editPreview = value end
    function f:SetUnit(unit)
      if not self.unit then
        assert(self.groups.player and self.groups.other, "Bind the unit after configuring both source groups")
      end
      self.unit = unit
    end
    function f:SetEnabled(enabled)
      if enabled then assert(self.unit and self:IsVisible(), "Enable live events after binding and showing the container") end
      self.enabled = enabled
    end
    function f:AddAuraGroup(key, filter, options)
      assert(not self.groups[key])
      self.groups[key] = {enabled = true, filter = filter, options = options}
      options.initializeFrame(CreateFrame("AuraButton", nil, self))
    end
    function f:SetAuraGroupEnabled(key, value) self.groups[key].enabled = value end
    function f:SetAuraGroupMaxFrameCount(key, value) self.groups[key].options.maxFrameCount = value end
    function f:SetAuraGroupFilterString(key, filter) self.groups[key].filter = filter end
    function f:SetAuraGroupLayout(key, layout) self.groups[key].options.layout = layout end
    function f:UpdateAllAuras() self.updates = (self.updates or 0) + 1 end
  end
  return f
end
UIParent = CreateFrame("Frame"); UIParent:SetSize(1600, 1000)
local modules = {Fonts = {ApplyLabel = function(_, label, size) label.size = size end}, StunMeters = {}}
local background = {r = .04, g = .04, b = .05, a = .9}
Core = {Components = {}, db = {profile = {windowFrameStyle = "current"}}, defaults = {profile = {headerBackgroundColor = background}}}
function Core:GetModule(name) return modules[name] end
function Core:GetThemeColor() return {r = .9, g = .75, b = .3} end
function Core:Subscribe() end
Constants = {DOCK_HEIGHT = 28, DOCK_ROW_HEIGHT = 22, EVENTS = {UPDATE_CONFIG = "update"}}
Enum = {
  StatusBarTimerDirection = {RemainingTime = 1},
  DurationTextBindingProperty = {RemainingDuration = 0},
  NumericRuleFormatRounding = {Nearest = 0, Up = 1, Down = 2},
}
C_StringUtil = {}
function C_StringUtil.CreateNumericRuleFormatter()
  local formatter, state = newproxy(true), {breakpoints = {}}
  function state:AddBreakpoint(config) state.breakpoints[#state.breakpoints + 1] = config end
  function state:SetBreakpoints(config) state.breakpoints = config end
  getmetatable(formatter).__index = state
  return formatter
end
C_DurationUtil = {}
function C_DurationUtil.CreateDurationTextBinding()
  local binding, state = newproxy(true), {}
  function state:SetFormatter(formatter) state.formatter = formatter end
  function state:SetUpdateInterval(interval) state.updateInterval = interval end
  getmetatable(binding).__index = state
  return binding
end
C_Texture = {GetAtlasInfo = function(atlas)
  if atlas == "ui-castingbar-frame" or atlas == "ui-castingbar-pip" then return {} end
end}
AuraContainerSortMethod = {AuraInstanceIDOnly = 1, NameOnly = 2, ExpirationOnly = 3}
AuraContainerSortDirection = {Normal = 0, Reverse = 1}
AnchorUtil = {FlowLayoutAxis = {Vertical = 1}, FlowDirection = {Right = 1, Up = 1, Down = -1}}
function CopyTable(original)
  local copy = {}; for key, value in pairs(original) do copy[key] = value end; return copy
end
now, down, combat = 50, false, false
function GetTime() return now end
function IsMouseButtonDown() return down end
function InCombatLockdown() return combat end
""")
args = lua.table_from([lua.globals().Core, lua.globals().Constants])
for module in ("Components/WindowManager.lua", "Modules/StunMeters.lua", "Modules/StunMetersView.lua"):
    lua.execute((root / module).read_text(encoding="utf-8"), "Sunder", args)
lua.execute("""
local view = Core.StunMetersView
local function aura(name, unit, source, expiration)
  return {name = name, icon = 1, unit = unit, unitName = "Training target", source = source, duration = 4, expirationTime = expiration}
end
local function checkSpark(row)
  assert(row.spark:IsShown() and row.spark.height <= 2 and row.spark.point[5] == 2 - row.frame.height / 2,
    "Keep the spark on the lower rim below the label")
end
local settings = {width = 270, maxBars = 1, showHeader = true, colorMode = "source", trackFocus = true, position = {x = 200, y = 120}}
local rows = {aura("Steady", "target", "other", 53), aura("Opening", "target", "player", 52),
  aura("Overflow", "target", "player", 54), aura("Focus", "focus", "other", 53)}
view:Render(rows, settings, "preview")
assert(view.title.value == "Stun Meters · Preview" and view.rowCount == 3)
local first, second, focus = view.rows[1], view.rows[2], view.rows[3]
assert(first.name.value == "Opening" and first.clock.value == "2.0" and first.bar.value == 2)
assert(first.frame.point[5] == -31 and second.frame.point[5] == -58 and focus.frame.point[4] == 278)
assert(not first.frame.mouse and not first.bar.mouse and not view.root.mouse)
assert(first.rim:IsShown() and first.clockBack:IsShown() and first.spark:IsShown())
assert(first.rim.atlas == "ui-castingbar-frame" and first.spark.atlas == "ui-castingbar-pip")
assert(first.fill.color[1] > .6 and first.fill.color[1] > first.fill.color[3], "Own fill should read as amber")
assert(second.fill.color[3] > .6 and second.fill.color[3] > second.fill.color[1], "Other fill should read as blue")
assert(first.name.point[5] == 0 and first.detail:IsShown() and first.detail.point[5] == 0)
assert(first.detail.point[1] == "RIGHT" and not first.detail.value:find("Training", 1, true))
assert(first.detail.size == 12 and first.name.size == 14, "Readable inline caption below the spell size")
assert(second.detail.value == "Other · Target" and focus.detail.value == "Other · Focus")
-- Readable live auras can lack both sourceUnit and ownership data.
local unknown = {aura("Kidney Shot", "target", "unknown", 53), aura("Sap", "focus", "unknown", 53)}
for _, style in ipairs({"compact", "framed"}) do
  for _, dimensions in ipairs({{270, 18, 13}, {205, 38, 20}, {380, 18, 13}}) do
    local width, height, size = unpack(dimensions)
    view:Render(unknown, {width = width, barHeight = height, barStyle = style, fontSize = size, trackFocus = true}, "live")
    for i, unit in ipairs({"Target", "Focus"}) do
      local caption = view.rows[i].detail
      assert(caption:IsShown() and caption.value:find(unit, 1, true))
      if width == 380 then assert(caption.value == "Unknown caster · " .. unit) end
      assert(caption.value == unit or caption.width >= 12 * caption.size,
        caption.value .. " risks clipping the unit at width " .. caption.width .. " and font " .. caption.size)
    end
  end
end
for _, style in ipairs({"compact", "framed"}) do
  settings.barStyle, settings.barHeight = style, 18
  view:Render(rows, settings, "preview")
  assert(focus.detail.value == "Other · Focus", "Keep both labels when there is space")
  settings.width, settings.fontSize = 160, 20
  view:Render(rows, settings, "preview")
  assert(view.title.value == "Stun preview" and view.close:IsShown() and view.close.width == Core.Components.WindowManager:HeaderButtonSize(),
    "Compact preview title must fit beside the full close target")
  if style == "framed" then
    checkSpark(first)
    checkSpark(focus)
    settings.showIcon, settings.showTimer = false, false
    view:Render(rows, settings, "preview")
    local offset = first.spark.point[4]
    settings.barHeight = 19
    view:Render(rows, settings, "preview")
    assert(first.spark.point[4] == offset)
    checkSpark(first)
    settings.barHeight, settings.showIcon, settings.showTimer = 18, nil, nil
    view:Render(rows, settings, "preview")
  end
  assert(first.detail.value == "Target" and focus.detail.value == "Focus")
  local nameRight = settings.width + first.name.points.RIGHT[4]
  local detailRight = settings.width + first.detail.point[4]
  assert(nameRight - first.name.points.LEFT[4] >= 40)
  assert(nameRight - first.name.points.LEFT[4] >= first.name.size * 5.6, "Reserve a short two-word spell")
  assert(nameRight + 4 <= detailRight - first.detail.width and first.detail.width >= first.detail.size * 3.5)
  assert(detailRight < settings.width + first.clock.point[4] - first.clock.width)
  assert(first.clock.value == "2.0" and first.clock.width >= first.clock.size * 2.9)
  settings.showUnit = false
  view:Render(rows, settings, "preview")
  assert(first.detail.value == "You" and second.detail.value == "Other")
  settings.width, settings.fontSize, settings.showUnit = 270, nil, nil
end
settings.barStyle, settings.barHeight = nil, nil
view:Render(rows, settings, "preview")
checkSpark(first)
checkSpark(focus)
assert(view.title.value == "Stun Meters · Preview", "Restore full title on wider bars")
assert(first.spark.point[2] == first.bar and first.spark.point[3] == "LEFT")
assert(math.abs(first.spark.point[4] - first.bar:GetWidth() / 2) < .01, "Preview spark should reach the visible fill edge")
now = 51
view:Tick()
assert(first.clock.value == "1.0" and math.abs(first.spark.point[4] - first.bar:GetWidth() / 4) < .01)
now = 50
settings.barHeight = 30
view:Render(rows, settings, "preview")
assert(first.name.point[5] > 0 and first.detail.point[5] < 0 and first.detail.value:find("Training", 1, true))
settings.barHeight = 24
settings.showSpark = false
view:Render(rows, settings, "preview")
assert(first.rim:IsShown() and not first.spark:IsShown())
settings.showSpark = true
settings.barStyle = "compact"
view:Render(rows, settings, "preview")
assert(not first.rim:IsShown() and not first.clockBack:IsShown() and not first.spark:IsShown() and first.rule:IsShown())
settings.barStyle = "framed"
settings.showTimer = false
view:Render(rows, settings, "preview")
assert(first.spark:IsShown() and not first.clock:IsShown() and not first.clockBack:IsShown())
settings.showTimer = true
settings.growDirection = "UP"
view:Render(rows, settings, "preview")
assert(view.root.point[1] == "BOTTOMLEFT" and view.root.point[5] == 120)
assert(first.frame.point[5] == 31 and second.frame.point[5] == 58 and view.rows[1] == first)
now = 55; view:Tick()
assert(not first.frame:IsShown() and not view.root.scripts.OnUpdate)

view:Render({}, settings, "move")
assert(view.message:IsShown())
down = true; view.header.scripts.OnDragStart()
assert(view.root.moving and view.windowMoveDriver.scripts.OnUpdate)
view.root.point[4], view.root.point[5] = 95, 70
down = false; view.windowMoveDriver.scripts.OnUpdate()
assert(settings.position.x == 230 and settings.position.y == 70 and not view.root.moving)
local controller = Core:GetModule("StunMeters")
Core.db.profile.stunMeters = settings
Core.db.RegisterCallback = function() end
controller:OnEnable()
assert(controller:SetPositioning(true))
down = true; view.header.scripts.OnDragStart()
view.root.point[4], view.root.point[5] = 73, 28
settings.movementLocked = true
controller:RefreshSettings()
assert(not view.root:IsShown() and not view.root.moving and not view.windowMoveDriver.scripts.OnUpdate and view.mode~="move",
  "a lock during a drag left positioning active")
assert(settings.position.x == 230 and settings.position.y == 70, "a canceled drag overwrote saved placement")
down = false
view:Render({}, settings, "move")
view.header.scripts.OnDragStart(); assert(not view.root.moving and not view.header.mouse)

view:Hide()
local specs = {target = {unit = "target", filter = "HARMFUL|CROWD_CONTROL", serial = 1},
  focus = {unit = "focus", filter = "HARMFUL|CROWD_CONTROL", serial = 1}}
settings.maxBars = 12
settings.position.y = 440 -- Only a small amount of screen space above the stack.
view:Render({}, settings, "live", specs)
assert(not view.NativeError, tostring(view.NativeError))
assert(not view.root.scripts.OnUpdate and view.rowCount == 0)
local container = view.native.target.container
assert(container.editPreview == false and not container.mouse and container.enabled and container:IsVisible())
assert(container.groups.player.options.maxFrameCount < settings.maxBars)
assert(container.groups.player.filter == "HARMFUL|CROWD_CONTROL|PLAYER")
assert(container.groups.other.filter == "HARMFUL|CROWD_CONTROL|!PLAYER")
assert(view.native.focus.container.point[4] == 278)
local nativeRow = view.native.target.groups.player.rows[1]
assert(nativeRow.detail.size == 12 and nativeRow.detail.value == "You · Target")
assert(view.native.focus.groups.other.rows[1].detail.value == "Other · Focus")
local binding = assert(nativeRow.frame.clockOptions.binding, "Bind a native formatter for the readable countdown")
local rules = binding.formatter.breakpoints
assert(binding.updateInterval == .1 and rules[1].threshold == 0 and rules[1].step == .1 and rules[1].format == "%.1f")
assert(rules[2].threshold == 5 and rules[2].step == 1 and rules[2].format == "%.0f")
assert(rules[1].rounding == Enum.NumericRuleFormatRounding.Up and rules[2].rounding == Enum.NumericRuleFormatRounding.Up)
assert(nativeRow.frame.timerBar == nativeRow.bar and nativeRow.frame.timerBarOptions.direction == Enum.StatusBarTimerDirection.RemainingTime)
assert(nativeRow.frame.clock == nativeRow.clock and nativeRow.spark.point[2] == nativeRow.fill and nativeRow.spark.point[3] == "RIGHT")
checkSpark(nativeRow)
settings.showSpark = false
view:Render({}, settings, "live", specs)
assert(view.native.target.groups.player.rows[1] == nativeRow and not nativeRow.spark:IsShown())
settings.showSpark = true
local function assertTall(row, unit)
  local left, right = row.name.points.LEFT[4], settings.width + row.name.points.RIGHT[4]
  assert(right - left >= row.name.size * 6.2, "reserve room for Kidney Shot")
  assert(row.clock.width >= row.clock.size * 2.9 and right < settings.width + row.clock.point[4] - row.clock.width)
  local caption = row.detail
  assert(caption:IsShown() and caption.size >= 10 and caption.width >= caption.size * 3.6)
  assert(row.name.size >= caption.size and row.name.size + caption.size + 3 <= settings.barHeight)
  if caption.value ~= unit then
    assert(caption.value:match(" · " .. unit .. "$") and caption.width >= caption.size * 7.5)
  end
  assert(caption.point[4] + caption.width <= right and caption.point[5] < 0)
  if row.caster then
    assert(row.casterFrame:IsShown() and row.caster.points.LEFT[4] >= caption.point[4] + caption.width + 4)
    assert(right - row.caster.points.LEFT[4] >= 34 and row.caster.points.RIGHT[4] == row.name.points.RIGHT[4])
  end
end
settings.width = 160
for _, style in ipairs({"framed", "compact"}) do
  settings.barStyle = style
  for height = style == "framed" and 30 or 23, 38 do
    settings.barHeight = height
    for _, size in ipairs({13, 20}) do
      settings.fontSize = size
      view:Render(rows, settings, "preview")
      assertTall(first, "Target"); assertTall(focus, "Focus")
      view:Render({}, settings, "live", specs)
      assertTall(view.native.target.groups.other.rows[1], "Target")
      assertTall(view.native.focus.groups.player.rows[1], "Focus")
    end
  end
end
C_AuraContainerUtil = {ProcessCustomAuraButtonCasterNameOptions = function() end}
settings.barStyle = "framed"
settings.colorMode = "accent"
specs.target.serial = 2
view:Render({}, settings, "live", specs)
assert(container.groups.all.enabled and not container.groups.player.enabled and not container.groups.other.enabled)
assert(container.groups.all.filter == "HARMFUL|CROWD_CONTROL" and container.updates == 1)
local casterRow = view.native.target.groups.all.rows[1]
assert(casterRow.caster)
for height = 30, 38 do
  settings.barHeight = height
  for _, size in ipairs({13, 20}) do
    settings.fontSize = size
    view:Render({}, settings, "live", specs)
    assertTall(casterRow, "Target"); assertTall(view.native.focus.groups.all.rows[1], "Focus")
  end
end
settings.showSource = false
view:Render({}, settings, "live", specs)
assert(not casterRow.casterFrame:IsShown() and casterRow.detail.value == "Target")
settings.width, settings.fontSize, settings.showSource = 270, nil, nil
view:Render({}, settings, "live", specs)
assert(casterRow.casterFrame:IsShown() and casterRow.detail.value == "Target")
settings.barHeight = 24
settings.onlyMine = true
specs.target.filter, specs.focus.filter = "HARMFUL|CROWD_CONTROL|PLAYER", "HARMFUL|CROWD_CONTROL|PLAYER"
view:Render({}, settings, "live", specs)
assert(container.groups.player.enabled and not container.groups.all.enabled)
view:Render({}, settings, "live")
assert(not container.enabled and not container:IsShown() and not view.root:IsShown() and not view.root.scripts.OnUpdate)

local holder = CreateFrame("Frame", nil, UIParent)
local lane = view:CreateNativeColumn(holder)
local plateSettings = {growDirection = "DOWN", colorMode = "source", showUnit = false, showSource = false}
local plateSpec = {unit = "nameplate4", filter = "HARMFUL|CROWD_CONTROL", serial = 1}
view:LayoutPlateColumn(lane, holder, plateSpec, plateSettings, 146, 19, 2, 1)
assert(lane.unit == "nameplate4" and lane.container.enabled and lane.container.point[2] == holder)
assert(lane.container.groups.player.options.maxFrameCount == 1 and not lane.groups.player.rows[1].detail:IsShown())
local pooledRow = lane.groups.player.rows[1]
local standardLeft, standardClock = pooledRow.name.points.LEFT[4], pooledRow.clock.width
for _, style in ipairs({"framed", "compact"}) do
  plateSettings.barStyle, plateSettings.fontSize = style, 12
  view:LayoutPlateColumn(lane, holder, plateSpec, plateSettings, 100, 16, 2, 1)
  local left, right = pooledRow.name.points.LEFT[4], 100 + pooledRow.name.points.RIGHT[4]
  local clock = pooledRow.clock
  assert(left >= pooledRow.icon.point[4] + pooledRow.icon.width + 2)
  assert(right - left >= 48 and pooledRow.name.size >= 10, "reserve a readable spell prefix at minimum plate width")
  assert(clock.size >= 10 and clock.width >= clock.size * 3.05 and right < 100 + clock.point[4] - clock.width)
  assert(pooledRow.frame.clock == clock and pooledRow.frame.clockOptions.binding == binding)
  for height=16,26 do
    local last = 0
    for width=100,160 do
      view:LayoutPlateColumn(lane, holder, plateSpec, plateSettings, width, height, 2, 1)
      local available = width + pooledRow.name.points.RIGHT[4] - pooledRow.name.points.LEFT[4]
      assert(available >= last, "widening a plate reduced spell space at "..width.." x "..height)
      assert(clock.size >= 10 and clock.width >= clock.size * 3.05)
      if style == "compact" and height == 23 and width == 138 then
        assert(available >= 72 and pooledRow.name.size == 10, "keep the legible prefix beside the minute clock")
      end
      last = available
    end
  end
end
plateSettings.barStyle, plateSettings.fontSize = nil, nil
view:HideNativeColumn(lane)
assert(not lane.container.enabled and not lane.container:IsShown())
plateSpec.unit, plateSpec.serial = "nameplate9", 2
view:LayoutPlateColumn(lane, holder, plateSpec, plateSettings, 146, 19, 2, 1)
assert(lane.unit == "nameplate9" and lane.container.unit == "nameplate9" and lane.container:IsVisible())
assert(pooledRow == lane.groups.player.rows[1] and not view.root:IsShown())
assert(pooledRow.name.points.LEFT[4] == standardLeft and pooledRow.clock.width == standardClock)
view:HideNativeColumn(lane)
""")
print("Stun Meters view passed: framed source colors, leading-edge anchor, native tenths, pooled rows, filtering, and passive movement.")
