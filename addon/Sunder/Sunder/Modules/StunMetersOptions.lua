local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local Meters = Core:GetModule("StunMeters")

local function inCombat()
  return InCombatLockdown and InCombatLockdown()
end

local function positionDisabled()
  return not Meters:CanPosition()
end

function Meters:RunLayoutCommand(mode)
  local active = mode == "preview" and self:IsPreviewing() or mode == "move" and self:IsPositioning()
  if not active and inCombat() then
    Core:GetModule("Config"):Print("Stun Meters layout tools are available outside combat.")
    return
  end
  if mode == "move" and not active and positionDisabled() then
    Core:GetModule("Config"):Print("Unlock the position in Stun Meters settings to move the stack.")
    return
  end
  if mode == "preview" then
    self:SetPreview(not active)
  else
    self:SetPositioning(not active)
  end
  Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
end

local function get(info)
  return Meters:GetSettings()[info[#info]]
end

local function set(info, value)
  Meters:GetSettings()[info[#info]] = value
  Meters:RefreshSettings()
end

local function toggle(name, order, desc)
  return {type = "toggle", name = name, order = order, desc = desc, get = get, set = set}
end

local function selectOption(name, order, values, sorting, desc)
  return {
    type = "select", name = name, order = order, values = values, sorting = sorting,
    desc = desc, get = get, set = set,
  }
end

local function range(name, order, min, max, step, desc, relWidth)
  return {
    type = "range", name = name, order = order, min = min, max = max, step = step,
    width = relWidth and "relative" or "full", relWidth = relWidth,
    desc = desc, get = get, set = set,
  }
end

local function sourceColor(name, order)
  return {
    type = "color", name = name, order = order,
    disabled = function() return Meters:GetSettings().colorMode ~= "source" end,
    get = function(info)
      local color = get(info)
      return color.r, color.g, color.b
    end,
    set = function(info, r, g, b) set(info, {r = r, g = g, b = b}) end,
  }
end

local function copyDefaults(values)
  local copy = {}
  for key, value in pairs(values) do
    if key ~= "*" then copy[key] = type(value) == "table" and copyDefaults(value) or value end
  end
  return copy
end

local function resetFilters(info)
  if not Core.AcceptCurrentProfile(info) then return end
  local settings = Meters:GetSettings()
  settings.categories, settings.spells = copyDefaults(Core.defaults.profile.stunMeters.categories), {}
  Meters:RefreshSettings()
end

local function buildTrackingOptions()
  return {
    type = "group", name = "Tracking", order = 1,
    args = {
      enabled = toggle("Enable Stun Meters", 1, "Show active crowd control on your current target."),
      status = {type = "description", order = 2, arg = "liveDescription", name = function() return Meters:GetStatus() end},
      units = {type = "header", name = "Current target and optional focus", order = 2.5},
      trackFocus = toggle("Also track focus", 3, "Give your focus its own stack when it is different from your target."),
      enemiesOnly = toggle("Enemies only", 4, "Limit the target and focus stacks to units you can attack."),
      onlyMine = toggle("Only show my effects", 5, "Limit the display to your own crowd control, including effects the client attributes to your pets."),
      bars = {type = "header", name = "Bar order and limits", order = 5.5},
      sort = selectOption("Bar order", 6, {
        expiration = "Next to expire", newest = "Newest first", ability = "Ability name",
      }, {"expiration", "newest", "ability"}, "With source colors, order applies within each source group."),
      maxBars = range("Bars per group", 7, 1, 12, 1, "Each target or focus has its own stack. Source colors allow one group for your effects and one for other sources.", .49),
      preview = {
        type = "execute", order = 2.1, disabled = inCombat,
        name = function() return Meters:IsPreviewing() and "Stop preview" or "Preview abilities" end,
        desc = "Try sample bars even when live tracking is off.",
        func = function() Meters:RunLayoutCommand("preview") end,
      },
      timing = {
        type = "description", order = 9,
        name = "Bars show remaining time after diminishing returns. They don’t predict immunity or future durations.",
      },
    },
  }
end

local function buildDisplayOptions()
  local opacity = range("Opacity", 9, 0.35, 1, 0.01)
  opacity.isPercent = true
  local palette = selectOption("Bar colors", 10, {source = "By source", accent = "Sunder accent"}, {"source", "accent"},
    "Source colors group your effects separately. The shared accent shows one sorted stack per unit.")
  palette.width = "full"
  return {
    type = "group", name = "Display", order = 2,
    args = {
      positionHeader = {type = "header", name = "Position", order = 0},
      move = {
        type = "execute", order = 1,
        name = function() return Meters:IsPositioning() and "Finish positioning" or "Move the stack" end,
        disabled = positionDisabled,
        desc = "Show a draggable title so you can place the stack without a target.",
        func = function() Meters:RunLayoutCommand("move") end,
      },
      movementLocked = toggle("Lock position", 2, "Stop positioning and prevent dragging or resetting the stack."),
      resetPosition = {
        type = "execute", name = "Reset position", order = 3, disabled = positionDisabled,
        func = function()
          if positionDisabled() then return end
          Meters:GetSettings().position = copyDefaults(Core.defaults.profile.stunMeters.position)
          Meters:RefreshSettings()
        end,
      },
      barsHeader = {type = "header", name = "Bars", order = 3.5},
      growDirection = selectOption("Growth direction", 4, {DOWN = "Down", UP = "Up"}, {"DOWN", "UP"}, "Choose which way bars grow from the saved anchor."),
      width = range("Bar width", 5, 160, 520, 1),
      barHeight = range("Bar height", 6, 18, 38, 1),
      spacing = range("Bar spacing", 7, 1, 8, 1),
      fontSize = range("Text size", 8, 10, 20, 1, "Uses the shared Sunder interface font."),
      opacity = opacity,
      colorsHeader = {type = "header", name = "Colors", order = 9.5},
      colorMode = palette,
      mineColor = sourceColor("My effects", 11),
      otherColor = sourceColor("Other sources", 12),
      labelsHeader = {type = "header", name = "Icons and labels", order = 12.5},
      showIcon = toggle("Ability icons", 13),
      showTimer = toggle("Numeric countdowns", 14),
      showUnit = toggle("Target and focus labels", 15),
      showSource = toggle("Source labels", 16),
      showHeader = toggle("Show title in play", 17, "Show the title and settings shortcut with the live display."),
      barStyle = selectOption("Bar style", 4.1, {framed = "Framed cast bar", compact = "Compact"}, {"framed", "compact"},
        "Choose a beveled cast-bar frame or the original flat bars."),
      showSpark = {
        type = "toggle", name = "Highlight the draining edge", order = 9.2,
        desc = "Show a small moving spark on framed bars.",
        get = get, set = set, disabled = function() return Meters:GetSettings().barStyle == "compact" end,
      },
    },
  }
end

local function filterOption(name, order, setting, id, disabled)
  return {
    type = "toggle", name = name, order = order,
    disabled = disabled,
    get = function() return Meters:GetSettings()[setting][id] ~= false end,
    set = function(_, value)
      if disabled and disabled() then return end
      Meters:GetSettings()[setting][id] = value
      Meters:RefreshSettings()
    end,
  }
end

local function buildFilterOptions()
  -- Search is scoped to the options tree. Only a committed query scans the catalog.
  local query, matches = "", {}
  local names = {}
  local lower = _G.strlower or string.lower
  local function search(_, text)
    query = text:match("^%s*(.-)%s*$")
    matches = {}
    if query == "" then return end
    local term = lower(query)
    local rank = term:match("^%d+$") and Core.StunMetersSpells[tonumber(term)]
    for spell, name in pairs(names) do
      if spell == rank or name:find(term, 1, true) then
        matches[spell], matches[spell.class] = true, true
      end
    end
  end

  local categories = {
    reset = {type = "execute", order = 20, name = "Reset filters", func = resetFilters, arg = "destructive",
      confirm = Core.ConfirmCurrentProfile, confirmText = "Reset all effect types and spell choices?"},
  }
  for order, group in ipairs(Core.StunMetersSpellGroups) do
    categories[group.key] = filterOption(group.name, order, "categories", group.key)
  end
  local args = {
    search = {type = "input", order = 1, name = "Spell name or ID", get = function() return query end, set = search},
    clearSearch = {type = "execute", order = 2, name = "Clear search",
      hidden = function() return query == "" end, func = function() search(nil, "") end},
    noResults = {type = "description", order = 3, name = "No spells found. Try part of a name or a spell ID.",
      hidden = function() return query == "" or next(matches) ~= nil end},
    overview = {type = "description", order = 4,
      name = "Each spell includes all known ranks. Turn on its effect type to edit it. The game limits spell filtering on friendly units."},
    categories = {type = "group", inline = true, order = 6, name = "", args = categories},
    classes = {type = "header", order = 7, name = "Spells by class",
      hidden = function() return query ~= "" and not next(matches) end},
  }
  Core:AddDisclosure(args, "showCategories", 5, "Effect types", "Effect types", {"categories"})

  local classNames = _G.LOCALIZED_CLASS_NAMES_MALE or {}
  local order = 8
  for index, spell in ipairs(Core.StunMetersSpellFamilies) do
    local class, spellID = spell.class, spell.id
    local section = args[class]
    if not section then
      local label = classNames[class] or L(class:sub(1, 1)..class:sub(2):lower())
      section = {type = "group", inline = true, order = order + 1, args = {},
        nameLocalized = true, name = function() return query ~= "" and label or "" end}
      args[class] = section
      local key = "show"..class
      Core:AddDisclosure(args, key, order, label, label, {class})
      -- Reveal search hits without changing which classes the player expanded.
      local collapsed = section.hidden
      args[key].nameLocalized = true
      args[key].hidden = function() return query ~= "" end
      section.hidden = function(info)
        if query ~= "" then return not matches[class] end
        return collapsed(info)
      end
      order = order + 2
    end
    local name = _G.C_Spell and _G.C_Spell.GetSpellName and _G.C_Spell.GetSpellName(spellID)
    name = name or L(spell.name)
    names[spell] = lower(name)
    local function disabled() return Meters:GetSettings().categories[spell.category] == false end
    local option = filterOption(name, index, "spells", tostring(spellID), disabled)
    option.nameLocalized = true
    option.hidden = function() return query ~= "" and not matches[spell] end
    section.args["spell"..spellID] = option
  end
  return {type = "group", name = "Filters", order = 3, args = args}
end

local function buildNameplateOptions()
  local function previewDisabled()
    return not Meters:IsPreviewing() and (inCombat() or Meters:GetSettings().nameplateMode == "off")
  end
  return {
    type = "group", name = "Enemy nameplates", order = 4,
    args = {
      nameplateMode = selectOption("Show bars for", 1, {
        off = "Off", other = "Other enemies", all = "All visible enemies",
      }, {"off", "other", "all"}, "Requires live Stun Meters and visible enemy nameplates. Other enemies leaves the target and tracked focus in the main stacks."),
      nameplateStatus = {
        type = "description", order = 2, arg = "liveDescription",
        name = function()
          local settings = Meters:GetSettings()
          if settings.nameplateMode == "off" then return "Nameplate bars are off." end
          if not settings.enabled then return "Enable Stun Meters on the Tracking page to see live nameplate bars." end
          local plates = Core.StunMetersPlateView
          if not (plates and plates:IsSupported() and Meters:HasNativeAPI()) then
            return "Live nameplate bars require access to the client’s native aura and nameplate display."
          end
          return "Shows crowd control under visible enemy nameplates. Shares the source colors and spell filters from your main stacks."
        end,
      },
      nameplateWidth = range("Bar width", 3, 100, 210, 1),
      nameplateBarHeight = range("Bar height", 4, 16, 26, 1),
      nameplateGap = range("Gap below plate", 5, 0, 24, 1),
      nameplateMaxBars = range("Bars per group", 6, 1, 3, 1, "The source palette can display one group for your effects and one for others."),
      preview = {
        type = "execute", order = 2.5,
        disabled = previewDisabled,
        name = function() return Meters:IsPreviewing() and "Stop preview" or "Preview nameplate bars" end,
        func = function() if not previewDisabled() then Meters:RunLayoutCommand("preview") end end,
      },
    },
  }
end

Core:RegisterFeature("stunMeters", {
  name = "Stun Meters", order = 56,
  resetPage = "tracking",
  resetPrompt = "Reset Stun Meters settings, including tracking, position, filters and enemy nameplates?",
  resetOptions = function()
    Core.db.profile.stunMeters = copyDefaults(Core.defaults.profile.stunMeters)
    Meters:SetPreview(false)
    Meters:SetPositioning(false)
    Meters:RefreshSettings()
  end,
  buildOptions = function()
    return {type = "group", args = {
      tracking = buildTrackingOptions(),
      display = buildDisplayOptions(),
      filters = buildFilterOptions(),
      nameplates = buildNameplateOptions(),
    }}
  end,
})
