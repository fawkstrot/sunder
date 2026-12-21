local Core, Constants = unpack(select(2, ...))
local CHAT_SECTIONS = {windows = true, opacity = true, whispers = true, appearance = true, guild = true, party = true}

-- One config provider per feature. New features add a module and register here;
-- the standalone tree and optional Ellesmere pages share the resulting schema.
Core.features = {}

function Core:RegisterFeature(id, feature)
  assert(type(id) == "string" and id:match("^[a-z][a-zA-Z0-9_]*$"), "Invalid feature id")
  assert(not self.features[id], "Feature already registered: "..id)
  assert(type(feature.buildOptions) == "function", "Feature needs buildOptions")
  self.features[id] = feature
end

-- A reset to the current value still invalidates any unsubmitted edits.
-- This token is session-only and also tells cached input pages to rebuild.
function Core:DiscardPendingOptionEdits()
  self.optionEditRevision = (self.optionEditRevision or 0) + 1
end

-- Use the same explicit confirmation in each host. A host-wide Reset &
-- Reload cannot describe preserved data or bind the prompt to this profile.
local function addFeatureReset(group, feature)
  if not feature.resetPrompt then return end
  local page = group
  if feature.resetPage then page = assert(group.args[feature.resetPage], "Unknown reset page") end
  page.args.resetFeature = {
    type = "execute", name = "Reset "..feature.name.." settings", order = 1000,
    desc = feature.resetPrompt, confirm = Core.ConfirmCurrentProfile, confirmText = feature.resetPrompt,
    disabled = function() return InCombatLockdown() end,
    func = function(info)
      if not Core.AcceptCurrentProfile(info) or InCombatLockdown() then return end
      Core:DiscardPendingOptionEdits()
      feature.resetOptions()
    end,
  }
end

function Core:BuildOptions()
  local config = self:GetModule("Config")
  local function shortcut(key, order, brief)
    local action = config:CommandAction(key)
    return {type = "execute", name = brief or action.label, desc = brief and action.label,
      -- Native Ace Flow pairs two 320 px actions or wraps one onto each line.
      func = action.run, order = order, arg = "openWindow", width = 320 / 170,
      disabled = action.unavailable and function () return action.unavailable() ~= nil end}
  end
  local whisperHelp = config:CommandAction("favorites").unavailable
  local args = {
    home = {
      name = "Home", type = "group", order = 0,
      args = {
        emblem = {type="description", name="", order=0, image="Interface\\AddOns\\Sunder\\Media\\Brand\\SunderSettings", imageWidth=64, imageHeight=64},
        rooms = {type="header", name="Chat rooms", order=1},
        whisperHelp = {type="description", order=1.5, name=function()return whisperHelp() or "" end,
          hidden=function()return not whisperHelp()end},
        whispers = shortcut("messages", 2),
        favorites = shortcut("favorites", 3, "Show favorites"),
        guild = shortcut("guild", 4),
        party = shortcut("party", 5),
        find = {type="header", name="Find messages", order=6},
        search = shortcut("search", 7, "Search history"),
        history = shortcut("history", 8),
        launcher = {type="header", name="Minimap", order=9},
        minimap = {name = "Show minimap button", type = "toggle", order = 10,
          get = function () return not Core.db.global.minimap.hide end,
          set = function (_, value) Core:GetModule("Minimap"):SetHidden(not value) end},
        shortcuts = {type="description", order=11, fontSize="medium",
          name="Click for settings or right-click for quick actions. Shift-click opens Whispers and Ctrl-click opens Guild Chat."},
      },
    },
    profile = config.Pages.profile(),
    about = {
      name = "Help & about", type = "group", order = 100, childGroups = "tab",
      args = {about = {type = "group", name = "About", order = 1, args = {
        credits = {type = "description", order = 2,
          name = "Sunder's chat foundation is Glassy 1.9.7 by Solessfir, based on Glass by Mitchel Cabuloy (mixxorz). Emote art and adapted features are by Nelson Abrantes. The addon includes original license and bundled-library notices. EllesmereUI integration is optional."},
      }}},
    },
  }
  local help = args.about.args
  if config.Pages.about then help.about.args.details = config.Pages.about().args.details end
  for index, key in ipairs({"commands", "shortcuts", "compatibility"}) do
    if config.Pages[key] then
      help[key] = config.Pages[key]()
      help[key].order = index + 1
    end
  end
  args.profile.name, args.profile.order = "Sunder profiles", 90
  for id, feature in pairs(self.features) do
    assert(not args[id], "Reserved feature id: "..id)
    local group = feature.buildOptions()
    group.name, group.order = feature.name, feature.order or 50
    group.childGroups = "tab"
    -- Profiles and addon credits belong to the platform, not the Chat feature.
    group.args.profile, group.args.about = nil, nil
    addFeatureReset(group, feature)
    args[id] = group
  end
  if self.BuildAppearanceOptions and args.chat and args.whispers then
    args.appearance = self:BuildAppearanceOptions(args.chat, args.whispers)
  end
  self.globalLayoutOptions = {type = "group", name = "Window layout", inline = true, order = 0,
    args = {unlock = {type = "toggle", name = "Unlock windows to move / resize", width = "full", order = 1,
      disabled = function()return not not Core.sunderEllesmereEditing end,
      desc = "Move and resize Main chat, detached chat, Whispers, Guild Chat and Party Chat.",
      get = function () return not not Core.sunderMoverUnlocked end,
      set = function (_, value)
        Core:Dispatch(value and Constants.ACTIONS.UnlockMover() or Constants.ACTIONS.LockMover())
        Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
      end}}}
  if args.chat and args.whispers then
    local windows, whispers, appearance = args.chat, args.whispers, args.appearance
    windows.name, windows.order = "Chat windows", 2
    whispers.name, whispers.order = "Whispers", 3
    if appearance then appearance.name, appearance.order = "Appearance", 6 end
    local overview = {type = "group", name = "Overview", order = 1, args = {
      globalLayout = self.globalLayoutOptions,
      practice = {type = "execute", name = "Open chat practice", order = 3, arg = "openWindow",
        desc = "Try chat settings with sample conversations.",
        func = function () return Core.Components.ChatPractice:Open() end},
      ellesmereEdit = {type="execute",name="Open Ellesmere Edit UI",order=2,arg="navigation",
        hidden=function()return not (_G.EllesmereUI and _G.EllesmereUI.OpenUnlockMode and _G.EllesmereUI.RegisterUnlockElements and _G.EllesmereUI.RegisterUnlockModeListener)end,
        func=function()local api=_G.EllesmereUI;if api and api.OpenUnlockMode then api:OpenUnlockMode()end end},
    }}
    args.chat = {type = "group", name = "Sunder Chat", order = 10, childGroups = "tree",
      args = {overview = overview, windows = windows, whispers = whispers, appearance = appearance,
        opacity = config.Pages.opacity and config.Pages.opacity()}}
    args.whispers, args.appearance = nil, nil
  end
  if args.guildChat and args.chat then
    args.guildChat.name="Guild Chat";args.guildChat.order=3.5
    args.chat.args.guild=args.guildChat;args.guildChat=nil
  end
  if args.partyChat and args.chat then
    args.partyChat.name="Party Chat";args.partyChat.order=3.6
    args.chat.args.party=args.partyChat;args.partyChat=nil
  end
  local options = {name = self.DisplayName, handler = config, type = "group", childGroups = "tree", args = args}
  self:PrepareOptions(options)
  return options
end

-- Only prepare newly built options. Window actions must be wrapped once.
function Core:PrepareOptions(options)
  local config = self:GetModule("Config")
  local function prepareOptions(group)
    for _, option in pairs(group.args or {}) do
      if option.type == "execute" and option.arg == "openWindow" then
        option.func = config:WindowAction(option.func)
      end
      if option.type == "group" then
        prepareOptions(option)
      elseif not option.width then
        -- Ace's default 170 px clips long labels even in a wide settings window.
        local kind = option.type
        if kind == "execute" or kind == "toggle" or kind == "input" or kind == "multiselect" then
          option.width = "full"
        elseif kind == "range" or kind == "select" or kind == "color" then
          option.width, option.relWidth = "relative", .49
        end
      end
    end
  end
  prepareOptions(options)
end

-- Stable entry points for slash commands, launcher buttons and older integrations.
function Core:GetSettingsPath(section, subsection)
  local path = CHAT_SECTIONS[section] and {"chat", section} or {section or "home"}
  if subsection then path[#path + 1] = subsection end
  return path
end
