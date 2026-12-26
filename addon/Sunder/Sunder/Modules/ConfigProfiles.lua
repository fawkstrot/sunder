local Core = unpack(select(2, ...))
local C = Core:GetModule("Config")

local AceDBOptions = Core.Libs.AceDBOptions
local ProfileTransfer = Core:GetModule("ProfileTransfer")
local L = Core.Translate or string.format

local importedProfile
local importText = ""
local newProfileName = ""
local showImport, namePending = false, false

-- Update only the actions beside the active editor. Reopening the panel on
-- each keystroke would release the focused AceGUI widget and lose the cursor.
local function disableImportActions(widget, includeReplace)
  for _, child in ipairs(widget.parent.children) do
    local info = child:GetUserDataTable()
    if info[3] == "importNew" or (includeReplace and info[3] == "replaceProfile") then
      child:SetDisabled(true)
    end
  end
end

local importDraft
importDraft = {
  invalid = function () return L("Invalid Sunder profile string.") end,
  pending = function () return not importedProfile and importText ~= "" end,
  changed = function (widget, _, value)
    if value ~= importText then importDraft.rejected = nil end
    importText = value
    if not importedProfile then return end
    importedProfile = nil
    disableImportActions(widget, true)
  end,
}

local nameDraft = {
  pending = function () return namePending end,
  changed = function (widget, _, value)
    newProfileName, namePending = value, true
    disableImportActions(widget, false)
  end,
}

local function retireImport()
  importDraft.rejected = nil
  importedProfile = nil
  namePending = newProfileName ~= ""
end

local PROFILE_OPTION_KEYS = {
  "current",
  "choose",
  "new",
  "copyfrom",
  "delete",
  "reset",
}

local function copyTable(source)
  local copy = {}
  for key, value in pairs(source) do
    copy[key] = type(value) == "table" and copyTable(value) or value
  end
  return copy
end

local function mergeTable(target, source)
  for key, value in pairs(source) do
    if type(value) == "table" and type(target[key]) == "table" then
      mergeTable(target[key], value)
    else
      target[key] = type(value) == "table" and copyTable(value) or value
    end
  end
end

local function trim(text)
  return string.match(text or "", "^%s*(.-)%s*$")
end

local function profileExists(name)
  local profiles = Core.db:GetProfiles()
  for _, profileName in ipairs(profiles) do
    if profileName == name then
      return true
    end
  end
  return false
end

local function applyImportedProfile(profile)
  Core.db:ResetProfile(nil, true)
  mergeTable(Core.db.profile, profile)
  -- Delay AceDB's reset notification until all settings have been merged.
  -- Config and the independent features subscribe to the same notification.
  Core.db.callbacks:Fire("OnProfileReset", Core.db)
end

-- Empty names cannot identify an AceDB profile. Keep the closed caption out
-- of the menu, even when another profile happens to have the same display text.
local function profileChoices(info)
  local choices = info.handler:ListProfiles(info)
  -- AceDB aliases common keys such as MAGE to class names. Both MAGE
  -- and Mage can be distinct profiles, so display the actual target.
  for name in pairs(choices) do choices[name] = name end
  if info.arg == "nocurrent" then
    choices[""] = next(choices) and L("Select a profile") or L("No other profiles")
  end
  return choices
end

local function profileOrder(info)
  local names = {}
  for name in pairs(info.handler:ListProfiles(info)) do names[#names + 1] = name end
  table.sort(names)
  return names
end

-- Both hosts pass the same info table to confirm and to the accepted
-- callback. Capture the actual profiles, since names can be deleted/reused.
function Core.ConfirmCurrentProfile(info)
  info.targetProfile = Core.db.profile
  return true
end

function Core.AcceptCurrentProfile(info)
  if not info then return false end
  local target = info.targetProfile
  info.targetProfile = nil
  return target == Core.db.profile
end

local function confirmProfileChange(option, prompt, perform)
  local picker = option.type == "select"
  if not picker then option.arg = "destructive" end
  option.confirm = function (info, source)
    Core.ConfirmCurrentProfile(info)
    if picker then info.sourceProfile = Core.db.profiles[source] end
    return prompt(info, Core.db:GetCurrentProfile(), source)
  end
  option[picker and "set" or "func"] = function (info, source)
    if not Core.AcceptCurrentProfile(info) then return end
    if option.hidden and option.hidden(info) then return end
    if picker and (not info.sourceProfile or source == Core.db:GetCurrentProfile()
      or info.sourceProfile ~= Core.db.profiles[source]) then return end
    perform(info, source)
  end
end

-- Preserve AceDB's translated prompts and leave player-entered names alone.
local profileLabels = {
  ["Existing Profiles"] = "Switch profile",
  ["New"] = "Create profile",
  ["Copy From"] = "Copy from",
  ["Delete a Profile"] = "Delete profile",
  ["Reset Profile"] = "Reset profile",
}

local function getProfileOptions()
  Core.db.RegisterCallback(importDraft, "OnProfileShutdown", retireImport)
  local shared = AceDBOptions:GetOptionsTable(Core.db)
  local args = {}
  for index, key in ipairs(PROFILE_OPTION_KEYS) do
    local option = copyTable(shared.args[key])
    option.order = index * 10
    option.name = profileLabels[option.name] or option.name
    if option.type == "select" or option.type == "input" then
      option.width, option.relWidth = "relative", .49
    else
      option.width = "full"
    end
    args[key] = option
  end
  local current = args.current.name
  args.current.arg = "liveDescription"
  args.current.nameLocalized = true
  args.current.name = function (info)
    local caption = current(info)
    local name = caption:match("^Current Profile: (.*)$")
    if name then return L("Current profile: %s", name) end
    return caption
  end
  local function validateName(info, name)
    if trim(name) == "" then return L("Enter a profile name.") end
    if not shared.args.new.validate(info, name) then return shared.args.new.usage end
    if profileExists(name) then return L("A profile with that name already exists.") end
    return true
  end
  args.new.validate = validateName
  for _, picker in ipairs({args.choose, args.copyfrom, args.delete}) do
    picker.values = profileChoices
    picker.sorting = profileOrder
    if picker.arg == "nocurrent" then picker.get = function () return "" end end
  end
  confirmProfileChange(args.reset, function (_, current)
    return L("Reset profile '%s' to its defaults?", current)
  end, function () Core.db:ResetProfile() end)
  confirmProfileChange(args.copyfrom, function (_, current, source)
    return L("Copy settings from '%s' into '%s'? Its current settings will be lost.", source, current)
  end, function (_, source) Core.db:CopyProfile(source) end)
  confirmProfileChange(args.delete, function (_, _, source)
    return args.delete.confirmText.."\n\n"..source
  end, function (_, source) Core.db:DeleteProfile(source) end)
  local function hideImport() return not showImport end
  args.transfer = {
    name = "Import and export",
    type = "group",
    inline = true,
    order = 45,
    args = {
      exportProfile = {
        name = "Export current profile",
        arg = "navigation",
        desc = "Create a copyable string containing only the current profile's settings.",
        type = "execute",
        order = 1,
        width = 1.4,
        func = function ()
          local encoded = ProfileTransfer:Export(Core.db.profile)
          if encoded == nil then
            C:Print(L("Could not export the current profile."))
            return
          end
          C:ShowCopyableText(L("Sunder: Export profile"), encoded)
        end,
      },
      importText = {
        arg = importDraft,
        name = "Paste a profile string",
        desc = "Paste a Sunder profile export. The data is validated before it can be imported.",
        type = "input",
        order = 10,
        multiline = 6,
        width = "full",
        get = function () return importText end,
        validate = function (_, value)
          importDraft.rejected = nil
          if trim(value) == "" then
            return true
          end
          if ProfileTransfer:Import(value, Core.defaults.profile) then return true end
          -- Validation failure skips the setter in both hosts. Retire the
          -- previous payload so Replace cannot still apply it.
          importedProfile, importText, showImport = nil, value, false
          return importDraft.invalid()
        end,
        set = function (_, value)
          importText = value
          importedProfile = trim(value) ~= "" and ProfileTransfer:Import(value, Core.defaults.profile) or nil
          showImport = importedProfile ~= nil
        end,
      },
      newProfileName = {
        hidden = hideImport,
        dialogControl = Core.OptionProfileName,
        arg = nameDraft,
        name = "Name for imported profile",
        desc = "Enter a unique name for the imported profile.",
        type = "input",
        order = 20,
        width = 1.4,
        get = function () return newProfileName end,
        validate = function (info, value)
          if trim(value) == "" then return true end
          local valid = validateName(info, value)
          if valid ~= true then newProfileName, namePending = value, true end
          return valid
        end,
        set = function (_, value) newProfileName, namePending = value, false end,
      },
      importNew = {
        hidden = hideImport,
        name = "Import as new",
        desc = "Create and select a new profile using the imported settings.",
        type = "execute",
        order = 21,
        width = 1.1,
        disabled = function (info)
          return not importedProfile or namePending or validateName(info, newProfileName) ~= true
        end,
        func = function (info)
          if not importedProfile or namePending then return end
          local name = newProfileName
          local valid = validateName(info, name)
          if valid ~= true then C:Print(valid); return end
          -- AceDB fills in missing defaults on first access. Let subscribers
          -- see the imported choices on their first OnProfileChanged call.
          Core.db.profiles[name] = copyTable(importedProfile)
          Core.db:SetProfile(name)
          newProfileName, namePending = "", false
          C:Print(L("Imported profile: %s", name))
        end,
      },
      replaceProfile = {
        hidden = hideImport,
        name = "Replace current",
        desc = "Replace the current profile with the imported settings.",
        type = "execute",
        order = 22,
        width = 1.2,
        disabled = function () return not importedProfile end,
      },
    },
  }
  confirmProfileChange(args.transfer.args.replaceProfile, function (info, current)
    info.replacement = importedProfile
    return L("Replace profile '%s'? Its current settings will be lost.", current)
  end, function (info)
    if not importedProfile or importedProfile ~= info.replacement then return end
    applyImportedProfile(importedProfile)
    C:Print(L("Imported profile: %s", Core.db:GetCurrentProfile()))
  end)

  Core:AddDisclosure(args, "manage", 48, "Manage profiles", "Hide profile management", {"delete", "reset"})
  return {
    type = shared.type,
    name = shared.name,
    desc = shared.desc,
    handler = shared.handler,
    args = args,
  }
end


C.Pages.profile = getProfileOptions
