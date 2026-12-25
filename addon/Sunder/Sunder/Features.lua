local Core = unpack(select(2, ...))
local L = Core.Translate or string.format
local CHAT_SECTIONS = {windows=true, appearance=true, messages=true, visibility=true, whispers=true, guild=true, party=true, trade=true}

-- A disclosure is local to its options table. Most track a toggle. A view
-- with its own mode can supply a predicate for the same chevron instead.
local expanded = setmetatable({},{__mode="k"})
Core.disclosureExpanded = expanded

function Core:AddDisclosure(args,key,order,showLabel,hideLabel,keys,initiallyOpen)
  assert(not args[key],"Duplicate disclosure "..key)
  local option={type="execute",order=order,width="full",arg="disclosure",dialogControl="SunderDisclosure"}
  local function reveal(value) expanded[option]=not not value end
  if type(initiallyOpen)=="function" then initiallyOpen=initiallyOpen() end
  reveal(initiallyOpen)
  option.name=function()return expanded[option] and hideLabel or showLabel end
  option.func=function(_,open)reveal(open==true or not expanded[option])end
  args[key]=option
  for _,name in ipairs(keys) do
    local item=assert(args[name],"Missing disclosure target "..name)
    local hidden=item.hidden
    item.hidden=function(info)
      if not expanded[option] then return true end
      if type(hidden)=="function" then return hidden(info) end
      if type(hidden)=="string" then return info.handler[hidden](info.handler,info) end
      return not not hidden
    end
  end
  return reveal
end

-- One config provider per feature. New features add a module and register here;
-- the Sunder dialog and Blizzard settings category share the resulting schema.
Core.features = {}

function Core:RegisterFeature(id, feature)
  assert(type(id) == "string" and id:match("^[a-z][a-zA-Z0-9_]*$"), "Invalid feature id")
  assert(not self.features[id], "Feature already registered: "..id)
  assert(type(feature.buildOptions) == "function", "Feature needs buildOptions")
  self.features[id] = feature
end

-- Keep reset and its profile-bound confirmation on the feature's own page.
local function addFeatureReset(group, feature)
  if not feature.resetPrompt then return end
  local page = group
  if feature.resetPage then page = assert(group.args[feature.resetPage], "Unknown reset page") end
  page.args.resetFeature = {
    type = "execute", name = L("Reset %s settings", Core:Localize(feature.name)),
    order = 1000, nameLocalized = true, arg = "destructive",
    desc = feature.resetPrompt, confirm = Core.ConfirmCurrentProfile, confirmText = feature.resetPrompt,
    disabled = function() return InCombatLockdown() end,
    func = function(info)
      if not Core.AcceptCurrentProfile(info) or InCombatLockdown() then return end
      feature.resetOptions()
    end,
  }
  Core:AddDisclosure(page.args, "manageSettings", 999, "Reset options…", "Hide reset options", {"resetFeature"})
end

function Core:BuildOptions()
  local config = self:GetModule("Config")
  local function shortcut(key, order, brief)
    local action = config:CommandAction(key)
    local description = brief and action.label
    local desc = description
    if action.unavailable then
      desc = function() return action.unavailable() or description end
    end
    return {type = "execute", name = brief or action.label, desc = desc,
      -- Preserve pairs as Ace Flow resizes. SunderAction wraps long labels.
      func = action.run, order = order, arg = "openWindow", width = "relative", relWidth = .49,
      disabled = action.unavailable and function () return action.unavailable() ~= nil end}
  end
  local function navigate(name, order, help, run)
    return {type="execute", name=name, desc=help, order=order, width="relative", relWidth=.49, arg="navigation", func=run}
  end
  local whisperHelp = config:CommandAction("favorites").unavailable
  local args = {
    home = {
      name = "Home", type = "group", order = 0,
      args = {
        emblem = {type="description", order=0, fontSize="medium", width="full",
          image="Interface\\AddOns\\Sunder\\Media\\Brand\\SunderSettings", imageWidth=42, imageHeight=42,
          nameLocalized=true, name=function()
            local profile=self.db:GetCurrentProfile():gsub("|","||")
            return L("Current profile: %s", profile)
          end},
        rooms = {type="header", dialogControl=Core.OptionHomeHeading, name="Chat rooms", order=1},
        whisperHelp = {type="description", order=1.5, name=function()return whisperHelp() or "" end,
          hidden=function()return not whisperHelp()end},
        whispers = shortcut("messages", 2),
        favorites = shortcut("favorites", 3, "Show favorites"),
        guild = shortcut("guild", 4),
        party = shortcut("party", 5),
        trade = shortcut("trade", 5.1),
        tradeSettings = navigate("Trade settings", 5.2, "Choose whether Trade posts also appear in General.",
          function() config:OpenSettings("trade") end),
        find = {type="header", dialogControl=Core.OptionHomeHeading, name="Find messages", order=6},
        search = shortcut("search", 7, "Search history"),
        history = shortcut("history", 8),
        customize = {type="header", dialogControl=Core.OptionHomeHeading, name="Set up chat", order=8.1},
        windows = navigate("Window settings", 8.2, "Adjust a window’s size or match it to another window.",
          function() config:InspectWindow("main") end),
        appearance = navigate("Chat appearance", 8.3, "Change fonts, colors and frames across chat windows.",
          function() config:OpenSettings("appearance") end),
        launcher = {type="header", dialogControl=Core.OptionHomeHeading, name="Minimap", order=9},
        minimap = {name = "Show minimap button", type = "toggle", order = 10,
          get = function () return not Core.db.global.minimap.hide end,
          set = function (_, value) Core:GetModule("Minimap"):SetHidden(not value) end},
        shortcuts = {type="description", order=11, fontSize="medium",
          name=function()
            if config:CommandAction("messages").unavailable() then
              return "Click for settings or right-click for quick actions. Ctrl-click opens Guild Chat."
            end
            return "Click for settings or right-click for quick actions. Shift-click opens Whispers and Ctrl-click opens Guild Chat."
          end},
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
  local function groupIcon()
    return Core.Components.WindowManager:RoomGlyph("party", Core:GetModule("PartyChat"))
  end
  args.home.args.party.nameLocalized = true
  args.home.args.party.name = function()
    return groupIcon()=="raid" and L("Open %s", L("Raid Chat")) or L("Open Party Chat")
  end
  self.optionActionIcons = self.optionActionIcons or setmetatable({}, {__mode="k"})
  for key, icon in pairs({whispers="whispers", favorites="favorite", guild="guild", party=groupIcon,
    trade="trade", tradeSettings="settings",
    search="search", history="archive", windows="windows", appearance="settings"}) do
    self.optionActionIcons[args.home.args[key]] = icon
  end
  local help = args.about.args
  if config.Pages.about then
    local about = config.Pages.about()
    about.args.credits = help.about.args.credits
    about.args.credits.order = 99
    help.about = about
    about.order = 1
  end
  for index, key in ipairs({"commands", "shortcuts", "compatibility"}) do
    if config.Pages[key] then
      help[key] = config.Pages[key]()
      help[key].order = index + 1
    end
  end
  args.profile.name, args.profile.order = "Profiles", 90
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
  if args.chat and args.whispers then
    local chat,whispers=args.chat,args.whispers
    local appearance=self:BuildAppearanceOptions(chat,whispers)
    local practice=config:PracticeOptions(chat,whispers)
    config:OrganizeWhispers(whispers)
    local visibility=config:OrganizeVisibility(chat)
    local messages=config:OrganizeMessages(chat,whispers)
    local windows=config:OrganizeWindows(chat)
    local pages={}
    local function page(key,name,order,group)
      if not group then return end
      group.name,group.order,group.childGroups=name,order,nil
      pages[key]=group
    end
    page("windows","Windows",1,windows)
    page("appearance","Appearance",2,appearance)
    page("messages","Messages",3,messages)
    page("visibility","Visibility",4,visibility)
    page("whispers","Whispers",5,whispers)
    page("guild","Guild",6,args.guildChat)
    page("party","Party & Raid",7,args.partyChat)
    page("trade","Trade",8,args.tradeChat)
    args.chat={type="group",name="Chat",order=10,childGroups="tree",args=pages}
    args.whispers,args.guildChat,args.partyChat,args.tradeChat=nil,nil,nil,nil
    help.practice=practice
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
      if not option.dialogControl and not option.control then
        if option.type == "execute" and not option.image then
          -- AceConfigDialog still runs confirm on the same OnClick path.
          option.dialogControl = "SunderAction"
        elseif option.type == "description" then
          option.fontSize = option.fontSize or "medium"
          option.dialogControl = self.OptionLabel
        elseif option.type == "select" and option.style ~= "radio" and not option.dropdownControl then
          option.dialogControl = self.OptionDropdown
          option.itemControl = option.itemControl or self.OptionChoice
        elseif option.type == "range" then
          option.dialogControl = self.OptionSlider
        elseif option.type == "input" and option.multiline then
          option.dialogControl = self.OptionMultiline
        elseif option.type == "input" then
          option.dialogControl = self.OptionInput
        end
      end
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
local aliases={overview="windows",opacity="visibility",guildChat="guild",partyChat="party",tradeChat="trade"}
local formerWindowPages={messages="messages",fading="visibility"}
function Core:GetSettingsPath(section, subsection)
  if section=="chat" then section,subsection=subsection or "windows",nil end
  if section=="nameplates" and (subsection=="distance" or subsection=="visibility" or subsection=="fade") then
    return {"nameplates","advanced"}
  end
  section=aliases[section] or section
  if section=="windows" then section=formerWindowPages[subsection] or section end
  if section=="whispers" and subsection=="preview" then return {"about","practice"} end
  if section=="about" and subsection=="diagnostics" then return {"about","compatibility"} end
  if CHAT_SECTIONS[section] then return {"chat",section} end
  local path={section or "home"}
  if subsection then path[2]=subsection end
  return path
end
