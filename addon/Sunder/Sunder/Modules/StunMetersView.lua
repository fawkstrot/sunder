local Core, Constants = unpack(select(2, ...))
local WM = Core.Components.WindowManager
local View = {rows = {}, native = {}, hubActionButtons = {}}
Core.StunMetersView = View

local SOURCE_COLOR = {
  player = {r = .91, g = .65, b = .29},
  other = {r = .35, g = .69, b = .89},
  unknown = {r = .59, g = .63, b = .72},
}
local SOURCE_TEXT = {player = "You", other = "Other", unknown = "Unknown caster"}
local DEFAULT_X, DEFAULT_Y = 260, 130
local COLUMN_GAP = 8
local TENTHS_LIMIT = 5
local MIN_STACK_WIDTH, TIMER_SPAN = 160, 3.05
local FRAMED_DETAIL_HEIGHT, COMPACT_DETAIL_HEIGHT = 30, 23
local SOLID = "Interface\\Buttons\\WHITE8X8"
local CAST_FILL = "Interface\\TargetingFrame\\UI-StatusBar"
local FRAME_ATLAS = "ui-castingbar-frame"
local SPARK_ATLAS = "ui-castingbar-pip"
local APPEARANCE_KEYS = {
  font = true, messageFontSize = true, tabFontSize = true, tabHighlightTextColor = true,
  windowFrameStyle = true, chatBackgroundColor = true, headerBackgroundColor = true,
}
local UNITS = {"target", "focus"}
local PREVIEW_UNITS = {"target", "focus", "nameplate"}
local PREVIEW_PLATE_HEIGHT = 22

local function tracker()
  return Core:GetModule("StunMeters")
end

local function canDrag(settings)
  return tracker():CanPosition(settings)
end

local function number(value, fallback, minimum, maximum)
  if type(value) ~= "number" or value ~= value then value = fallback end
  return math.max(minimum, math.min(maximum, value))
end

local function clean(value)
  if type(value) == "string" then return (value:gsub("|", "||")) end
end

local function describe(unit, source, settings)
  local detail
  if settings.showUnit ~= false then
    detail = unit == "focus" and "Focus" or "Target"
  end
  if settings.showSource ~= false and source then
    local name = SOURCE_TEXT[source] or SOURCE_TEXT.unknown
    detail = detail and (name .. " · " .. detail) or name
  end
  return detail
end

local function rowColor(settings, source)
  if settings.colorMode == "accent" then return Core:GetThemeColor("tabHighlightTextColor") end
  if source == "player" then return settings.mineColor or SOURCE_COLOR.player end
  if source == "other" then return settings.otherColor or SOURCE_COLOR.other end
  return SOURCE_COLOR.unknown
end

local function label(frame)
  local text = frame:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
  text:SetWordWrap(false)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("MIDDLE")
  text:SetShadowColor(0, 0, 0, .92)
  text:SetShadowOffset(1, -1)
  return text
end

local function tryAtlas(texture, atlas)
  if not (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)) then return false end
  texture:SetAtlas(atlas, false)
  return true
end

local function createRow(frame, native)
  local row = {frame = frame, native = native}
  frame:EnableMouse(false)
  row.back = frame:CreateTexture(nil, "BACKGROUND")
  row.back:SetAllPoints()
  row.bar = CreateFrame("StatusBar", nil, frame)
  row.bar:SetAllPoints()
  row.bar:EnableMouse(false)
  row.bar:SetStatusBarTexture(SOLID)
  row.fill = row.bar:GetStatusBarTexture()
  row.overlay = CreateFrame("Frame", nil, frame)
  row.overlay:SetAllPoints()
  row.overlay:EnableMouse(false)
  row.overlay:SetFrameLevel(row.bar:GetFrameLevel() + 1)
  row.rim = row.overlay:CreateTexture(nil, "OVERLAY", nil, -2)
  row.rim:SetAllPoints()
  row.hasRimAtlas = tryAtlas(row.rim, FRAME_ATLAS)
  row.iconBack = row.overlay:CreateTexture(nil, "BACKGROUND")
  row.clockBack = row.overlay:CreateTexture(nil, "ARTWORK")
  row.icon = row.overlay:CreateTexture(nil, "ARTWORK")
  row.icon:SetTexCoord(.075, .925, .075, .925)
  row.rule = row.overlay:CreateTexture(nil, "OVERLAY")
  row.rule:SetPoint("BOTTOMLEFT")
  row.rule:SetPoint("BOTTOMRIGHT")
  row.rule:SetHeight(1)
  row.name = label(row.overlay)
  row.detail = label(row.overlay)
  row.clock = label(row.overlay)
  row.clock:SetJustifyH("RIGHT")
  row.spark = row.overlay:CreateTexture(nil, "OVERLAY", nil, -1)
  row.hasSparkAtlas = tryAtlas(row.spark, SPARK_ATLAS)
  if row.hasSparkAtlas then row.spark:SetBlendMode("ADD") end
  return row
end

local function layoutBar(row, settings, width, height, color, leftInset, clockWidth, showIcon, iconSize)
  local framed = settings.barStyle ~= "compact"
  local opacity = number(settings.opacity, .96, .35, 1)
  local r, g, b = color.r, color.g, color.b
  local strength = framed and .78 or .42
  row.back:SetColorTexture(.022, .027, .038, opacity)
  if row.framed ~= framed then
    if row.fill then row.fill:SetTexture(framed and CAST_FILL or SOLID) end
    row.framed = framed
  end
  row.bar:SetStatusBarColor(r * strength, g * strength, b * strength, opacity * .93)
  row.bar:ClearAllPoints()
  row.rim:SetShown(framed and row.hasRimAtlas)
  row.rim:SetAlpha(opacity)
  row.rule:SetShown(not framed or not row.hasRimAtlas)
  row.rule:SetColorTexture(r, g, b, opacity * .60)
  if framed then
    row.bar:SetPoint("TOPLEFT", row.frame, "TOPLEFT", leftInset, -3)
    row.bar:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", -clockWidth - 4, 3)
    row.clockBack:ClearAllPoints()
    row.clockBack:SetPoint("TOPRIGHT", row.overlay, "TOPRIGHT", -3, -3)
    row.clockBack:SetPoint("BOTTOMRIGHT", row.overlay, "BOTTOMRIGHT", -3, 3)
    row.clockBack:SetWidth(math.max(1, clockWidth))
    row.clockBack:SetColorTexture(.016, .020, .028, opacity)
    row.iconBack:SetColorTexture(.06, .057, .05, opacity)
  else
    row.bar:SetAllPoints()
  end
  row.clockBack:SetShown(framed and clockWidth > 0)
  row.iconBack:SetShown(framed and showIcon)
  row.icon:SetShown(showIcon)
  row.icon:SetSize(iconSize, iconSize)
  row.icon:ClearAllPoints()
  row.icon:SetPoint("LEFT", row.overlay, "LEFT", framed and 4 or 2, 0)
  row.iconBack:ClearAllPoints()
  row.iconBack:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -1, 1)
  row.iconBack:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 1, -1)
  -- Mark the lower rim without shining through labels. Only the public
  -- row height determines the offset, even on a duration-bound native fill.
  row.spark:SetSize(row.hasSparkAtlas and 8 or 2, 2)
  local sparkY = 2 - height / 2
  if row.sparkY ~= sparkY then
    row.sparkY, row.sparkOffset = sparkY, nil
    if row.native and row.fill then
      row.spark:SetPoint("CENTER", row.fill, "RIGHT", 0, sparkY)
    end
  end
  local sparkR, sparkG, sparkB = .75 + r * .25, .75 + g * .25, .75 + b * .25
  if row.hasSparkAtlas then
    row.spark:SetVertexColor(sparkR, sparkG, sparkB, opacity * .92)
  else
    row.spark:SetColorTexture(sparkR, sparkG, sparkB, opacity * .92)
  end
  row.sparkWidth = width - leftInset - clockWidth - 4
  row.showSpark = framed and (not row.native or row.fill ~= nil) and settings.showSpark ~= false
  row.spark:SetShown(row.showSpark)
end

local function captionWidth(detail, size)
  -- "Unknown caster" needs more room than "Other" before the unit suffix.
  local scale = detail:find(SOURCE_TEXT.unknown .. " · ", 1, true) and 12.5 or 7.5
  return math.ceil(size * scale) + 4
end

local function layoutRow(row, settings, width, height, color, detail, showIcon, fonts, unitName)
  row.frame:SetSize(width, height)
  local framed = settings.barStyle ~= "compact"
  local iconSize = math.min(25, height - (framed and 8 or 4))
  local fontSize = number(settings.fontSize, 13, 10, 20)
  local clockSize = math.min(fontSize + (framed and 1 or 0), height - (framed and 6 or 4))
  local hasDetailRoom = height >= (framed and FRAMED_DETAIL_HEIGHT or COMPACT_DETAIL_HEIGHT)
  local showCaster = row.caster ~= nil and settings.showSource ~= false and hasDetailRoom
  local showDetail = (detail ~= nil or showCaster) and hasDetailRoom
  local compactDetail = detail ~= nil and not hasDetailRoom
  local left = showIcon and iconSize + (framed and 11 or 7) or 7
  local clockScale = framed and TIMER_SPAN or 2.9
  -- At size 10 reserve 56 for a short spell, a 4-unit gap and 36 for the unit.
  local shortSpell = 56
  if compactDetail and settings.showTimer ~= false then
    clockSize = math.min(clockSize, math.max(10, math.floor((width - left - 11 - shortSpell - 40) / clockScale)))
  end
  -- Reserve a typical two-word spell without inspecting any bound aura text.
  local narrowPlate = width < MIN_STACK_WIDTH and not detail and not showCaster
  local clockFit
  if hasDetailRoom and settings.showTimer ~= false then
    clockFit = (width - left - 11) / (clockScale + 6.3)
    clockSize = math.min(clockSize, math.max(10, math.floor(clockFit)))
  end
  local clockWidth = settings.showTimer == false and 0 or math.ceil(clockSize * clockScale) + 4
  if narrowPlate and clockFit then
    -- Grow the timer's padding continuously between whole font sizes.
    -- Otherwise a one-unit resize can take three units back from the spell.
    local span = math.max(math.ceil(clockSize * TIMER_SPAN), math.floor(clockFit * TIMER_SPAN))
    clockWidth = math.min(clockWidth, span)
  end
  local right = 7 + clockWidth
  local clockInset = 6
  -- Tight plates give up padding gradually. Leave the native timer at
  -- least 31 units at size 10 without querying a bound spell or duration.
  local shortage = shortSpell - (width - left - right)
  if narrowPlate and clockWidth > 0 and shortage > 0 then
    if showIcon then left = left - math.min(shortage, framed and 4 or 3) end
    local minimumClock = math.ceil(10 * TIMER_SPAN)
    local budget = math.max(minimumClock + 5, width - left - shortSpell)
    clockInset = math.max(4, math.min(clockInset, budget - clockWidth - 1))
    clockWidth = math.min(clockWidth, budget - clockInset - 1)
    clockSize = math.min(clockSize, math.floor(clockWidth / TIMER_SPAN))
    right = clockInset + clockWidth + 1
  end
  local secondarySize = math.min(12, math.max(10, fontSize - 1))
  local available = width - left - right
  local compactWidth = 0
  local textHeight = height - (framed and 8 or 3)
  if compactDetail then
    -- Only size public captions. Spell names and live timer values belong to Blizzard.
    secondarySize = math.min(secondarySize, math.max(10, math.floor((available - shortSpell - 4) / 3.6)))
    local unit = detail:match(" · (.+)$")
    local fullWidth = captionWidth(detail, secondarySize)
    if (unit or detail == SOURCE_TEXT.unknown) and available >= fullWidth + clockSize * 6 then
      compactWidth = fullWidth
    else
      detail = unit or (detail == SOURCE_TEXT.unknown and "?" or detail)
      compactWidth = math.max(0, math.min(available - 40, math.ceil(secondarySize * 3.6) + 4))
    end
  elseif showDetail then
    secondarySize = math.min(secondarySize, math.max(10, math.floor(textHeight / 2)))
    if showCaster and detail then
      -- Split only after reserving the unit label and a useful caster field.
      secondarySize = math.min(secondarySize, math.max(10, math.floor((available - 4) / 7.2)))
      showCaster = available >= 2 * math.ceil(secondarySize * 3.6) + 4
    elseif detail then
      if available < captionWidth(detail, secondarySize) then
        detail = detail:match(" · (.+)$") or (detail == SOURCE_TEXT.unknown and "?" or detail)
      elseif settings.showUnit ~= false and unitName and unitName ~= "" and available >= secondarySize * 12 then
        detail = detail .. " · " .. clean(unitName)
      end
    end
  end
  local primarySize = clockSize
  if compactDetail then
    primarySize = math.min(clockSize, math.max(10, math.floor((available - compactWidth) / 5.6)))
  elseif hasDetailRoom then
    primarySize = math.min(clockSize, math.max(10, math.floor(available / 6.3)),
      showDetail and textHeight - secondarySize or height)
  end
  layoutBar(row, settings, width, height, color, showIcon and iconSize + 7 or 3, clockWidth, showIcon, iconSize)

  row.name:ClearAllPoints()
  row.name:SetPoint("LEFT", row.overlay, "LEFT", left, showDetail and (secondarySize + 1) / 2 or 0)
  row.name:SetPoint("RIGHT", row.overlay, "RIGHT", -right - compactWidth, showDetail and (secondarySize + 1) / 2 or 0)
  row.name:SetHeight(primarySize + 2)
  row.name:SetTextColor(.99, .98, .95)
  fonts:ApplyLabel(row.name, primarySize)

  row.detail:ClearAllPoints()
  local detailY = compactDetail and 0 or -(primarySize + 1) / 2
  local detailWidth = compactDetail and compactWidth - 4
    or showCaster and detail and math.ceil(secondarySize * 3.6) or available
  if compactDetail then
    row.detail:SetPoint("RIGHT", row.overlay, "RIGHT", -right, 0)
    row.detail:SetJustifyH("RIGHT")
  else
    row.detail:SetPoint("LEFT", row.overlay, "LEFT", left, detailY)
    row.detail:SetJustifyH("LEFT")
  end
  row.detail:SetWidth(math.max(1, detailWidth))
  row.detail:SetHeight(secondarySize + 2)
  row.detail:SetTextColor(.83, .87, .94)
  row.detail:SetText(detail or "")
  row.detail:SetShown((showDetail or compactWidth > 8) and detail ~= nil)
  fonts:ApplyLabel(row.detail, secondarySize)
  if row.caster then
    row.casterFrame:SetShown(showCaster)
    row.caster:ClearAllPoints()
    row.caster:SetPoint("LEFT", row.overlay, "LEFT", detail and left + math.max(0, detailWidth) + 4 or left, detailY)
    row.caster:SetPoint("RIGHT", row.overlay, "RIGHT", -right, detailY)
    row.caster:SetHeight(secondarySize + 2)
    row.caster:SetTextColor(.83, .87, .94)
    fonts:ApplyLabel(row.caster, secondarySize)
  end

  row.clock:ClearAllPoints()
  row.clock:SetPoint("RIGHT", row.overlay, "RIGHT", -clockInset, 0)
  row.clock:SetSize(math.max(1, clockWidth), clockSize + 3)
  row.clock:SetTextColor(.99, .96, .89)
  row.clock:SetShown(settings.showTimer ~= false)
  fonts:ApplyLabel(row.clock, clockSize)
end

local function displayTime(seconds)
  if seconds < TENTHS_LIMIT then return ("%.1f"):format(math.ceil(seconds * 10) / 10) end
  if seconds < 60 then return tostring(math.ceil(seconds)) end
  seconds = math.ceil(seconds)
  return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function createClockOptions()
  local rounding = Enum and Enum.NumericRuleFormatRounding
  if not (rounding and C_StringUtil and C_StringUtil.CreateNumericRuleFormatter
    and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding) then return end
  local formatter = C_StringUtil.CreateNumericRuleFormatter()
  formatter:AddBreakpoint({threshold = 0, step = .1, rounding = rounding.Up, format = "%.1f"})
  formatter:AddBreakpoint({threshold = TENTHS_LIMIT, step = 1, rounding = rounding.Up, format = "%.0f"})
  formatter:AddBreakpoint({threshold = 60, step = 1, rounding = rounding.Up, format = "%.0f:%02.0f",
    components = {{div = 60, step = 1, rounding = rounding.Down}, {mod = 60}}})
  local binding = C_DurationUtil.CreateDurationTextBinding()
  binding:SetFormatter(formatter)
  binding:SetUpdateInterval(.1)
  return {binding = binding}
end

local clockOptions
local function bindNativeClock(frame, clock)
  if clockOptions == nil then
    local ok, options = pcall(createClockOptions)
    clockOptions = ok and options or false
  end
  if clockOptions and pcall(frame.SetDurationText, frame, clock, clockOptions) then return end
  clockOptions = false
  frame:SetDurationText(clock)
end

function View:Tick()
  local now, active = GetTime(), false
  for index = 1, self.rowCount do
    local row = self.rows[index]
    local remaining = row.expires - now
    if remaining > 0 then
      active = true
      local fill = math.min(row.duration, remaining)
      row.bar:SetValue(fill)
      if row.showSpark then
        local offset = math.floor(2 * row.sparkWidth * fill / row.duration + .5) / 2
        if row.sparkOffset ~= offset then
          row.spark:SetPoint("CENTER", row.bar, "LEFT", offset, row.sparkY)
          row.sparkOffset = offset
        end
      end
      if self.settings.showTimer ~= false then
        local time = displayTime(remaining)
        if row.displayTime ~= time then row.clock:SetText(time); row.displayTime = time end
      end
    else
      row.frame:Hide()
    end
  end
  if not active then self.root:SetScript("OnUpdate", nil) end
end

function View:StopMove()
  if not self.windowMoveTarget then return end
  local root = self.root
  WM:StopNativeMove(self, root)
  local left = root:GetLeft()
  local parentX, parentY = UIParent:GetCenter()
  local y = self.up and root:GetBottom() or root:GetTop()
  if left and y and parentX and parentY and canDrag(self.settings) then
    self.settings.position = {x = left + self.width / 2 - parentX, y = y - parentY}
  end
end

function View:HubSettings() return self.settings end

function View:Create()
  local root = CreateFrame("Frame", "SunderStunMeters", UIParent)
  self.root = root
  self.hub = root
  root:SetClampedToScreen(true)
  root:EnableMouse(false)
  root:Hide()
  root:SetScript("OnHide", function() root:SetScript("OnUpdate", nil) end)
  root:SetScript("OnShow", function()
    if (self.rowCount or 0) > 0 then root:SetScript("OnUpdate", self.tick); self:Tick() end
  end)

  local headerPaint = CreateFrame("Frame", nil, root)
  self.headerPaint = headerPaint
  local header = CreateFrame("Frame", nil, root)
  self.header = header
  header:SetFrameLevel(headerPaint:GetFrameLevel() + 2)
  headerPaint:SetAllPoints(header)
  header:SetSize(1, WM:HeaderHeight())
  WM:BindDrag(header, function()
    if not canDrag(self.settings) then return end
    WM:StartNativeMove(self, root, nil, function() self:StopMove() end)
  end, function() self:StopMove() end)

  local title = header:CreateFontString(nil, "OVERLAY", "SunderWindowTitleFont")
  self.title = title
  title:SetPoint("LEFT", header, "LEFT", WM:HeaderTitleInset(), 0)
  title:SetJustifyH("LEFT")
  title:SetWordWrap(false)
  WM:CenterHeaderLabel(title)

  self.hubActionButtons.Settings = WM:CreateWindowAction(header, "Settings", self, function()
    Core:GetModule("Config"):OpenSettings("stunMeters")
  end)
  self.close = WM:CreateAction(header, "close", function()
    return self.mode == "move" and "Finish positioning" or "Stop preview"
  end, function()
    if self.mode == "move" then tracker():SetPositioning(false) else tracker():SetPreview(false) end
  end)
  WM:StyleHeaderAction(self.close)
  self.message = label(root)
  self.message:SetJustifyH("CENTER")
  self.message:SetTextColor(.78, .81, .88)
  self.fonts = Core:GetModule("Fonts")

  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function(key)
    if self.root:IsShown() and APPEARANCE_KEYS[key] then tracker():Render() end
  end)
end

function View:LayoutHeader(show, width)
  local header = self.header
  header:SetShown(show)
  self.headerPaint:SetShown(show)
  if not show then return end
  local edge = self.up and "BOTTOM" or "TOP"
  header:ClearAllPoints()
  header:SetPoint(edge .. "LEFT", self.root, edge .. "LEFT")
  header:SetWidth(width)
  header:EnableMouse(canDrag(self.settings))
  local title = self.mode == "preview" and "Stun Meters · Preview" or self.mode == "move" and "Stun Meters · Move" or "Stun Meters"
  self.title:SetText(title)
  WM:ApplyWindowTitle(self.title)
  self.close:SetShown(self.mode ~= "live")
  local right = 4
  if self.close:IsShown() then
    self.close:ClearAllPoints()
    self.close:SetPoint("RIGHT", header, "RIGHT", -right, 0)
    self.close:SetSize(WM:HeaderButtonSize(), WM:HeaderRowHeight())
    right = right + WM:HeaderButtonSize() + WM:HeaderButtonGap()
  end
  self.hubActionButtons.Settings:SetShown(self.mode == "live" or width >= 210)
  right = WM:LayoutHeaderActions(self, header, right)
  self.title:SetPoint("RIGHT", header, "RIGHT", -right, 0)
  if self.mode ~= "live" and WM:TextWidth(self.title, title, 12) > width - right - WM:HeaderTitleInset() then
    self.title:SetText(self.mode == "preview" and "Stun preview" or "Move meters")
  end
  WM:ApplySurface(self.headerPaint, {bodyVisible = false, opacity = self.settings.opacity, headerOpacity = self.settings.opacity})
end

function View:LayoutAnchor(width, height, rightExtent)
  local root = self.root
  root:SetSize(width + rightExtent, height)
  self.width = width
  if self.windowMoveTarget then return self.availableHeight or height end
  local position = self.settings.position or {}
  local xLimit = math.max(0, (UIParent:GetWidth() - width) / 2)
  local half = UIParent:GetHeight() / 2
  local low = self.up and -half or height - half
  local high = self.up and half - height or half
  local x = number(position.x, DEFAULT_X, -xLimit, math.max(-xLimit, xLimit - rightExtent))
  local y = number(position.y, DEFAULT_Y, low, high)
  root:ClearAllPoints()
  root:SetPoint(self.up and "BOTTOMLEFT" or "TOPLEFT", UIParent, "CENTER", x - width / 2, y)
  self.availableHeight = self.up and half - y or half + y
  return self.availableHeight
end

function View:Hide()
  if not self.root then return end
  self:StopMove()
  self.mode = nil
  if self.previewPlate then self.previewPlate:Hide() end
  self.root:Hide()
  self.root:SetScript("OnUpdate", nil)
  self.rowCount = 0
  self:HideNative()
end

local function nativeSort(sort)
  if sort == "newest" then return AuraContainerSortMethod.AuraInstanceIDOnly, AuraContainerSortDirection.Reverse end
  if sort == "ability" then return AuraContainerSortMethod.NameOnly, AuraContainerSortDirection.Normal end
  return AuraContainerSortMethod.ExpirationOnly, AuraContainerSortDirection.Normal
end

function View:HideNativeColumn(column)
  if not column or not column.enabled then return end
  column.container:SetEnabled(false)
  column.container:Hide()
  column.enabled = false
end

function View:HideNative()
  for _, column in pairs(self.native) do self:HideNativeColumn(column) end
end

function View:CreateNativeColumn(parent)
  local container = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
  assert(container and container.AddAuraGroup and container.SetUnit, "Custom aura containers unavailable")
  container:Hide()
  -- Start with a renderable rect so the native layout can assign the first aura.
  container:SetSize(1, 1)
  container:EnableMouse(false)
  if container.SetEditModePreviewEnabled then container:SetEditModePreviewEnabled(false) end
  container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Vertical)
  return {container = container, groups = {}}
end

local function appearanceStamp(settings, color, width, height, detail)
  return table.concat({width, height, settings.opacity or .96, settings.fontSize or 13,
    tostring(settings.showIcon ~= false), tostring(settings.showTimer ~= false), tostring(settings.showSource ~= false),
    settings.barStyle or "framed", tostring(settings.showSpark ~= false), color.r, color.g, color.b, detail or ""}, ":")
end

local function configureGroup(column, spec, settings, source, filter, width, height, spacing, limit)
  local container = column.container
  local method, direction = nativeSort(settings.sort)
  local details = describe(spec.unit, source ~= "all" and source or nil, settings)
  local color = rowColor(settings, source)
  local style = appearanceStamp(settings, color, width, height, details)
  local layout = {elementSpacing = spacing, groupSpacing = spacing, elementWidth = width, elementHeight = height}
  local candidateFilters = {includeSpellIDs = spec.include, excludeSpellIDs = spec.reject}
  local group = column.groups[source]
  if not group then
    group = {rows = {}}
    local function initialize(frame)
      local row = createRow(frame, true)
      if frame.SetMouseClickEnabled then frame:SetMouseClickEnabled(false) end
      if frame.SetMouseMotionEnabled then frame:SetMouseMotionEnabled(false) end
      frame:EnableMouseWheel(false)
      if source == "all" and frame.SetCasterName and C_AuraContainerUtil
        and C_AuraContainerUtil.ProcessCustomAuraButtonCasterNameOptions then
        row.casterFrame = CreateFrame("Frame", nil, row.overlay)
        row.casterFrame:SetAllPoints()
        row.casterFrame:EnableMouse(false)
        row.caster = label(row.casterFrame)
      end
      local skin = group.skin
      layoutRow(row, skin.settings, skin.width, skin.height, skin.color, skin.details, skin.settings.showIcon ~= false, Core:GetModule("Fonts"))
      -- Blizzard owns names, icons and actual durations, including protected values.
      frame:SetSpellName(row.name)
      frame:SetIcon(row.icon)
      frame:SetDurationBar(row.bar, {direction = Enum.StatusBarTimerDirection.RemainingTime})
      bindNativeClock(frame, row.clock)
      if row.caster then frame:SetCasterName(row.caster) end
      group.rows[#group.rows + 1] = row
    end
    group.skin = {settings = CopyTable(settings), width = width, height = height, color = color, details = details}
    container:AddAuraGroup(source, filter, {
      initializeFrame = initialize, sortMethod = method, sortDirection = direction,
      maxFrameCount = limit, layout = layout, candidateFilters = candidateFilters,
    })
    group.enabled, group.style, group.filter = true, style, filter
    group.width, group.height, group.spacing = width, height, spacing
    group.limit, group.method, group.direction = limit, method, direction
    group.include, group.reject = spec.include, spec.reject
    column.groups[source] = group
  else
    if group.filter ~= filter then container:SetAuraGroupFilterString(source, filter); group.filter = filter end
    if group.limit ~= limit then container:SetAuraGroupMaxFrameCount(source, limit); group.limit = limit end
    if group.method ~= method or group.direction ~= direction then
      container:SetAuraGroupSortMethod(source, method, direction)
      group.method, group.direction = method, direction
    end
    if group.include ~= spec.include or group.reject ~= spec.reject then
      container:SetAuraGroupCandidateFilters(source, candidateFilters)
      group.include, group.reject = spec.include, spec.reject
    end
    local restricted = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
    if group.style ~= style and not restricted then
      for _, row in ipairs(group.rows) do
        layoutRow(row, settings, width, height, color, details, settings.showIcon ~= false, Core:GetModule("Fonts"))
      end
      group.skin = {settings = CopyTable(settings), width = width, height = height, color = color, details = details}
      group.style = style
    end
    local layoutWidth, layoutHeight = group.skin.width, group.skin.height
    if group.width ~= layoutWidth or group.height ~= layoutHeight or group.spacing ~= spacing then
      layout.elementWidth, layout.elementHeight = layoutWidth, layoutHeight
      container:SetAuraGroupLayout(source, layout)
      group.width, group.height, group.spacing = layoutWidth, layoutHeight, spacing
    end
    if not group.enabled then container:SetAuraGroupEnabled(source, true); group.enabled = true end
  end
end

function View:LayoutNativeColumn(column, anchor, spec, settings, x, width, height, spacing, inset, limit)
  local container = column.container
  local up = settings.growDirection == "UP"
  local point = up and "BOTTOMLEFT" or "TOPLEFT"
  local direction = AnchorUtil.FlowDirection
  if column.anchor ~= anchor or column.point ~= point or column.x ~= x or column.inset ~= inset then
    container:ClearAllPoints()
    container:SetPoint(point, anchor, point, x, up and inset or -inset)
    container:SetFlowLayoutAnchorPoint(point)
    container:SetFlowLayoutGrowthDirection(direction.Right, up and direction.Up or direction.Down)
    column.anchor, column.point, column.x, column.inset = anchor, point, x, inset
  end
  local onlyMine = settings.onlyMine
  local split = not onlyMine and settings.colorMode ~= "accent"
  if onlyMine or split then
    configureGroup(column, spec, settings, "player", onlyMine and spec.filter or spec.filter .. "|PLAYER", width, height, spacing, limit)
  else
    configureGroup(column, spec, settings, "all", spec.filter, width, height, spacing, limit)
  end
  if split then
    configureGroup(column, spec, settings, "other", spec.filter .. "|!PLAYER", width, height, spacing, limit)
  end
  for key, group in pairs(column.groups) do
    local active = key == "player" and (onlyMine or split) or key == "other" and split or key == "all" and not (onlyMine or split)
    if group.enabled and not active then container:SetAuraGroupEnabled(key, false); group.enabled = false end
  end
  if column.unit ~= spec.unit then
    self:HideNativeColumn(column)
    container:SetUnit(spec.unit)
    column.unit = spec.unit
  end
  if not column.enabled then
    container:Show()
    container:SetEnabled(true)
    column.enabled = true
  elseif column.serial ~= spec.serial then
    container:UpdateAllAuras()
  end
  column.serial = spec.serial
end

function View:LayoutPlateColumn(column, anchor, spec, settings, width, height, spacing, limit)
  self:LayoutNativeColumn(column, anchor, spec, settings, 0, width, height, spacing, 0, limit)
end

function View:RenderNativeColumn(unit, spec, x, width, height, spacing, inset, limit)
  local column = self.native[unit]
  if not spec then return self:HideNativeColumn(column) end
  if not column then
    column = self:CreateNativeColumn(self.root)
    self.native[unit] = column
  end
  self:LayoutNativeColumn(column, self.root, spec, self.settings, x, width, height, spacing, inset, limit)
end

function View:RenderNative(specs, width, height, spacing, inset, limit)
  if self.NativeUnavailable then return false end
  for _, unit in ipairs(UNITS) do
    local x = self.settings.trackFocus and unit == "focus" and width + COLUMN_GAP or 0
    local ok, reason = pcall(self.RenderNativeColumn, self, unit, specs[unit], x, width, height, spacing, inset, limit)
    if not ok then
      self.NativeError = reason
      local restricted = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
      if not restricted and not (InCombatLockdown and InCombatLockdown()) then self.NativeUnavailable = true end
      return false
    end
  end
  self.NativeError = nil
  return true
end

local function groupRows(rows, split)
  local grouped = {target = {{}, {}}, focus = {{}, {}}, nameplate = {{}, {}}}
  for _, row in ipairs(rows) do
    local group = grouped[row.unit][split and row.source ~= "player" and 2 or 1]
    group[#group + 1] = row
  end
  return grouped
end

function View:LayoutPreviewPlate(x, inset, width)
  if not self.previewPlate then
    local plate = CreateFrame("Frame", nil, self.root)
    plate:EnableMouse(false)
    plate:SetHeight(PREVIEW_PLATE_HEIGHT)
    local health = plate:CreateTexture(nil, "BACKGROUND")
    health:SetPoint("BOTTOMLEFT", plate, "BOTTOMLEFT", 0, 1)
    health:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", 0, 1)
    health:SetHeight(5)
    health:SetColorTexture(.44, .15, .16, .95)
    local name = label(plate)
    name:SetPoint("TOPLEFT", plate, "TOPLEFT", 1, 0)
    name:SetPoint("TOPRIGHT", plate, "TOPRIGHT", -1, 0)
    name:SetHeight(16)
    name:SetJustifyH("CENTER")
    name:SetText("Training enemy")
    self.fonts:ApplyLabel(name, 11)
    self.previewPlate = plate
  end
  self.previewPlate:SetWidth(width)
  self.previewPlate:ClearAllPoints()
  self.previewPlate:SetPoint("TOPLEFT", self.root, "TOPLEFT", x, -inset)
  self.previewPlate:Show()
end

function View:Render(rows, settings, mode, nativeSpecs)
  local opaque = mode == "live" and nativeSpecs and next(nativeSpecs) ~= nil
  if mode == "live" and #rows == 0 and not opaque then return self:Hide() end
  if not self.root then self:Create() end
  if self.windowMoveTarget and (not canDrag(settings) or self.mode ~= mode or self.settings ~= settings) then self:StopMove() end
  self.settings = settings
  self.mode = mode
  self.up = settings.growDirection == "UP"
  local root = self.root
  root:SetFrameStrata(mode == "live" and "MEDIUM" or "DIALOG")
  local displayHeader = mode ~= "live" or settings.showHeader == true
  local headerHeight = displayHeader and WM:HeaderHeight() or 0
  local split = not settings.onlyMine and settings.colorMode ~= "accent"
  local groups = groupRows(rows, split)
  local columns = settings.trackFocus and 2 or 1
  local plateView = Core.StunMetersPlateView
  local platePreview = mode == "preview" and plateView and (settings.nameplateMode == "other" or settings.nameplateMode == "all")
  local plateStyle, plateWidth, plateBarHeight, plateGap, plateLimit
  if platePreview then
    plateStyle, plateWidth, plateBarHeight, plateGap, plateLimit = plateView:BuildStyle(settings)
  end
  local plateExtent = platePreview and plateWidth + COLUMN_GAP or 0
  local maximumWidth = math.min(520, (UIParent:GetWidth() - plateExtent - (columns - 1) * COLUMN_GAP) / columns)
  local width = number(settings.width, 270, math.min(MIN_STACK_WIDTH, maximumWidth), maximumWidth)
  local barHeight = number(settings.barHeight, 24, 18, 38)
  local spacing = number(settings.spacing, 3, 1, 8)
  local origin = self.up and "BOTTOMLEFT" or "TOPLEFT"
  local step = self.up and 1 or -1
  local anchorHeight = headerHeight + (displayHeader and spacing or 0)
  -- Keep a fixed growth edge as rows enter and leave. A minimum slot for each
  -- source leaves both colors visible when the chosen edge is near the screen.
  local sourceCount = split and 2 or 1
  local stride = barHeight + spacing
  local height = anchorHeight + sourceCount * stride - spacing
  if platePreview then
    local plateHeight = anchorHeight + PREVIEW_PLATE_HEIGHT + plateGap + sourceCount * plateLimit * (plateBarHeight + 2) - 2
    height = math.max(height, plateHeight)
  end
  self.message:SetShown(mode == "move" and #rows == 0)
  if self.message:IsShown() then
    height = headerHeight + 32
    self.message:ClearAllPoints()
    self.message:SetPoint("LEFT", root, "LEFT", 6, self.up and headerHeight / 2 or -headerHeight / 2)
    self.message:SetWidth(width - 12)
    self.message:SetHeight(20)
    self.message:SetText(canDrag(settings) and "Drag the title to position." or "Positioning unavailable.")
    self.fonts:ApplyLabel(self.message, 12)
  end

  local available = self:LayoutAnchor(width, math.max(1, height), (columns - 1) * (width + COLUMN_GAP) + plateExtent)
  self:LayoutHeader(displayHeader, width)
  if platePreview then
    self:LayoutPreviewPlate(columns * (width + COLUMN_GAP), anchorHeight, plateWidth)
  elseif self.previewPlate then
    self.previewPlate:Hide()
  end
  local limit = math.floor(number(settings.maxBars, 8, 1, 12))
  limit = math.max(1, math.min(limit, math.floor((available - anchorHeight + spacing) / (sourceCount * stride))))
  root:Show()
  local nativeOK = opaque and self:RenderNative(nativeSpecs, width, barHeight, spacing, anchorHeight, limit)
  if not nativeOK then self:HideNative() end
  if not nativeOK and #rows == 0 and mode == "live" then return self:Hide() end

  self.rowCount = 0
  if not nativeOK then
    for _, unit in ipairs(platePreview and PREVIEW_UNITS or UNITS) do
      local plate = unit == "nameplate"
      local rowWidth, rowHeight = plate and plateWidth or width, plate and plateBarHeight or barHeight
      local rowSettings = plate and plateStyle or settings
      local rowLimit, rowStride = plate and plateLimit or limit, plate and plateBarHeight + 2 or stride
      local rowAnchor = plate and self.previewPlate or root
      local rowPoint, rowRelative = plate and "TOPLEFT" or origin, plate and "BOTTOMLEFT" or origin
      local rowStep = plate and -1 or step
      local x = settings.trackFocus and unit == "focus" and width + COLUMN_GAP or 0
      local offset = plate and plateGap or anchorHeight
      for _, group in ipairs(groups[unit]) do
        for index = 1, math.min(rowLimit, #group) do
          self.rowCount = self.rowCount + 1
          local row = self.rows[self.rowCount]
          if not row then
            row = createRow(CreateFrame("Frame", nil, root))
            self.rows[self.rowCount] = row
          end
          local entry = group[index]
          row.frame:ClearAllPoints()
          row.frame:SetPoint(rowPoint, rowAnchor, rowRelative, x, rowStep * offset)
          offset = offset + rowStride
          local color = rowColor(rowSettings, entry.source)
          local detail = describe(entry.unit, entry.source, rowSettings)
          local hasIcon = rowSettings.showIcon ~= false and entry.icon ~= nil
          layoutRow(row, rowSettings, rowWidth, rowHeight, color, detail, hasIcon, self.fonts, entry.unitName)
          row.icon:SetTexture(entry.icon)
          row.name:SetText(clean(entry.name) or "Crowd control")
          row.duration, row.expires = entry.duration, entry.expirationTime
          row.displayTime = nil
          row.bar:SetMinMaxValues(0, row.duration)
          row.frame:Show()
        end
      end
    end
  end
  for index = self.rowCount + 1, #self.rows do self.rows[index].frame:Hide() end
  root:SetScript("OnUpdate", self.rowCount > 0 and self.tick or nil)
  if self.rowCount > 0 then self:Tick() end
end

View.tick = function() View:Tick() end
