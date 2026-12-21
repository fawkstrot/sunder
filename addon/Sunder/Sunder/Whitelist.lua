local Core = unpack(select(2, ...))
local Access = {}
Core.Whitelist = Access
local permissions, order, selected = {}, {}, nil

-- Forever has regional character names. Its chat, roster and saved contacts
-- can present the same name bare, with a trailing dash, or with "-Forever".
function Access:IsRegional()
  return (WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT)
    or (RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled()) or false
end

local lower = strlower or string.lower
function Access:Identity(value)
  if canaccessvalue and not canaccessvalue(value) then return end
  if type(value) ~= "string" or #value > 128 or value:find("[%c|]") then return end
  value = value:match("^%s*(.-)%s*$"):gsub(" +", " ")
  local name, realm = value:match("^([^%-]+)%-(.*)$")
  name = name or value
  if not name:match("^[%a\128-\255][%a\128-\255 ']*$") or name:match(" $") then return end
  local regional = self:IsRegional()
  if not realm and not regional then
    realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if not realm or realm == "" then realm = GetRealmName and GetRealmName() end
  end
  realm = (realm or ""):gsub("%s", "")
  if regional and (realm == "" or lower(realm) == "forever") then return lower(name), name end
  if not realm:match("^[%a%d\128-\255][%a%d\128-\255'%-]*$") then return end
  local label = name.."-"..realm
  return lower(label), label
end

-- The same full unit identity drives suggestions and party verification.
-- A shortened display name must never substitute for a verified surname.
function Access:UnitIdentity(unit)
  if self:IsRegional() and NameUtil and NameUtil.GetUnmodifiedUnitFullName then
    local ok, full = pcall(NameUtil.GetUnmodifiedUnitFullName, unit)
    if ok then return self:Identity(full) end
  end
  return self:Identity(GetUnitName(unit, true))
end

-- Repair previously saved aliases before the first permission check, even
-- when the player never opens settings. Never infer identity from a prefix.
local normalized
local function entries()
  local char = Core.db.char
  char.whitelist = char.whitelist or {}
  local list = char.whitelist
  if normalized ~= list and Access:IsRegional() then
    local aliases = {}
    for key, entry in pairs(list) do
      local canonical, name = Access:Identity(entry.name)
      if canonical and key ~= canonical and (key == canonical.."-forever" or key == canonical.."-") then
        aliases[#aliases + 1] = {key = key, canonical = canonical, name = name}
      end
    end
    for _, alias in ipairs(aliases) do
      local entry = list[alias.canonical] or {name = alias.name, grants = {}}
      for id, allowed in pairs(list[alias.key].grants) do
        if allowed == true then entry.grants[id] = true end
      end
      list[alias.canonical], list[alias.key] = entry, nil
    end
    normalized = list
  end
  return list
end

function Access:RegisterPermission(id, label, changed, description)
  assert(type(id) == "string" and not permissions[id], "Invalid or duplicate whitelist permission")
  order[#order + 1] = id
  permissions[id] = {label = label, changed = changed, order = #order, description = description}
end

function Access:Allows(name, id)
  local key = self:Identity(name)
  local entry = key and entries()[key]
  return permissions[id] ~= nil and entry ~= nil and entry.grants[id] == true
end

local function change(id, enabled)
  local entry = entries()[selected]
  if not entry then return end
  entry.grants[id] = enabled or nil
  local callback = permissions[id].changed
  if callback then callback(selected, enabled) end
end

local function add(value)
  local key, label = Access:Identity(value)
  if not key then return end
  local list = entries()
  local existing = list[key]
  list[key] = existing or {name = label, grants = {}}
  selected = key
  Core:GetModule("Config"):Print((existing and "Selected " or "Added ")..list[key].name.." in Whitelist.")
end

local function remove()
  if not entries()[selected] then return end
  for _, id in ipairs(order) do change(id, false) end
  entries()[selected] = nil
  selected = nil
end

-- Both hosts resolve the closed label from values and build the menu from sorting.
-- The placeholder is display-only and cannot be a Name-Realm key.
local NO_SELECTION = ":none"
local function empty() return next(entries()) == nil end
local function noSelection() return not entries()[selected] end

local function choices()
  local values = {[NO_SELECTION] = empty() and "No characters yet" or "Select a character"}
  for key, entry in pairs(entries()) do values[key] = entry.name end
  return values
end

local function characterOrder()
  local keys = {}
  for key in pairs(entries()) do keys[#keys + 1] = key end
  table.sort(keys)
  return keys
end

local function toggle(id)
  return {type = "toggle", name = permissions[id].label, width = "full",
    order = 10 + permissions[id].order, disabled = noSelection,
    get = function() return not noSelection() and entries()[selected].grants[id] == true end,
    set = function(_, enabled) change(id, enabled) end}
end

Core:RegisterFeature("whitelist", {
  name = "Whitelist", order = 65,
  buildOptions = function()
    local args = {
      intro = {type = "description", order = 1, name = "Type a name and press Tab to complete it. On Forever, use the full name including the surname. No realm suffix is needed. Confirm the name, then grant permissions for this character."},
      add = {type = "input", name = "Add or select a character", order = 2, width = "full", dialogControl = Core.CharacterInput,
        get = function() return "" end, set = function(_, value) add(value) end,
        validate = function(_, value) return Access:Identity(value) and true or "Enter a character name or Name-Realm." end},
      person = {type = "select", name = "Character", order = 3, width = "full",
        values = choices, sorting = characterOrder, disabled = empty,
        get = function() return noSelection() and NO_SELECTION or selected end,
        set = function(_, key) selected = entries()[key] and key or nil end},
      remove = {type = "execute", name = "Remove character and revoke access", order = 4,
        disabled = noSelection, func = remove},
      grants = {type = "header", name = "Permissions", order = 5},
    }
    for _, id in ipairs(order) do
      args[id] = toggle(id)
      if permissions[id].description then
        args[id.."Help"] = {type = "description", order = args[id].order + 0.5, name = permissions[id].description}
      end
    end
    return {type = "group", args = args}
  end,
})
