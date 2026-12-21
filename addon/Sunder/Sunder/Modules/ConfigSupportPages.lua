local Core, Constants = unpack(select(2, ...))
local C = Core:GetModule("Config")

local L = Core.Translate or string.format
local OpenNews = Constants.ACTIONS.OpenNews

local PRAT_UI_MODULES = {
  "Buttons",
  "ChatTabs",
  "CopyChat",
  "Editbox",
  "Fading",
  "Font",
  "Frames",
  "HoverTips",
  "OriginalButtons",
  "Paragraph",
  "Scroll",
  "Search",
  "SideTabs",
}

local function formatList(items, moduleIDs)
  local lines = {}
  for index, item in ipairs(items) do lines[index] = moduleIDs and item or L(item) end
  return "• "..table.concat(lines, "\n• ")
end

local function getPratUiModuleGuidance()
  return L("Sunder replaces the native-frame behavior of these modules. Keep them disabled:").."\n"..
    formatList(PRAT_UI_MODULES, true)
end

local function getPratModule(moduleName)
  local pratAddon = _G.Prat and _G.Prat.Addon
  if pratAddon == nil or type(pratAddon.GetModule) ~= "function" then
    return nil
  end

  local ok, module = pcall(pratAddon.GetModule, pratAddon, moduleName, true)
  return ok and module or nil
end

local function isPratModuleEnabled(moduleName)
  local module = getPratModule(moduleName)
  return module and type(module.IsEnabled) == "function" and module:IsEnabled()
end

local function status(color, text)
  return "|cff"..color..L(text).."|r"
end

local function getPratStatus()
  if _G.Prat == nil then
    return status("808080", "Not detected. Sunder is fully functional without Prat.")
  end
  return status("80ff80", "Detected:").." "..tostring(_G.Prat.Version or "Prat")
end

local function getElvUIStatus()
  local elvui = _G.ElvUI
  local engine = type(elvui) == "table" and elvui[1]
  if not engine then
    return status("808080", "Not detected: ElvUI.")
  end
  local version = engine.versionString or engine.version
  return status("80ff80", "Detected:").." ElvUI"..(version and " |cff8080ff"..tostring(version).."|r" or "")
end

local function isAddOnLoaded(name)
  local loaded = _G.C_AddOns and _G.C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
  return loaded and loaded(name) or false
end

-- EllesmereUI Chat restyles the same chat frames Sunder owns, so both must not run together.
local function getEllesmereStatus()
  if not _G.EllesmereUI then
    return status("808080", "Not detected: EllesmereUI.")
  end
  if isAddOnLoaded("EllesmereUIChat") then
    return status("ff8080", "EllesmereUI Chat is enabled.").." "..
      L("It restyles the same chat frames as Sunder. Disable the EllesmereUI Chat addon, then reload.")
  end
  local details = Core:GetModule("Ellesmere"):IsActive()
    and "Sunder is using the Ellesmere skin."
    or "Sunder is using its own window style."
  return status("80ff80", "Detected:").." EllesmereUI. "..L(details).." "..
    L("Adjust font inheritance separately under Typography.")
end

local function getEnabledPratUiModules()
  if _G.Prat == nil then
    return L("No compatibility warnings.")
  end

  local enabled = {}
  for _, moduleName in ipairs(PRAT_UI_MODULES) do
    if isPratModuleEnabled(moduleName) then
      table.insert(enabled, moduleName)
    end
  end

  if #enabled == 0 then
    return L("|cff80ff80No conflicting Prat UI modules are enabled.|r")
  end
  return L("|cffff8080Enabled Prat UI modules that Sunder replaces:|r").."\n"..formatList(enabled, true)
end

local function getPratTimestampStatus()
  if not isPratModuleEnabled("Timestamps") then
    return status("80ff80", "Prat Timestamps is disabled. Sunder can add timestamps itself.")
  end
  return status("ffd100", "Prat Timestamps is enabled. Sunder does not use it for live rendering. "..
    "Disable it and use Sunder timestamps to prevent Prat from embedding timestamps in retained native history.")
end


local function shortcut(keys, description)
  return "|cffffd100"..keys.."|r  "..L(description)
end

local function getShortcutOptions()
  return {
    name = "Shortcuts",
    type = "group",
    order = 6.5,
    args = {
      editing = {
        name = "While typing",
        type = "group",
        inline = true,
        order = 1,
        args = {
          reference = {
            type = "description",
            fontSize = "medium",
            width = "full",
            order = 1,
            nameLocalized = true,
            name = table.concat({
              shortcut(L("Left / Right"), "Move the cursor."),
              shortcut(L("Home / End"), "Jump to the beginning / end."),
              shortcut(L("Ctrl+Left / Right"), "Move by word."),
              shortcut("Ctrl+E", "Jump to the end."),
              shortcut("Ctrl+W", "Delete the previous word."),
              shortcut("Ctrl+U", "Delete from the cursor to the beginning."),
              shortcut("Ctrl+K", "Delete from the cursor to the end."),
              shortcut("Ctrl+Y", "Insert the text last removed by Ctrl+U or Ctrl+K."),
              shortcut("Ctrl+A / C / X / V", "Select all / copy / cut / paste."),
              L("Ctrl+U, K and Y are unavailable during Blizzard's chat messaging lockdown."),
            }, "\n\n"),
          },
        },
      },
      history = {
        name = "Sent-message history",
        type = "group",
        inline = true,
        order = 2,
        args = {
          reference = {
            type = "description",
            fontSize = "medium",
            width = "full",
            order = 1,
            name = "|cffffd100Alt+Up / Down|r  Browse older / newer sent messages and commands.",
          },
        },
      },
      bindings = {
        name = "WoW keybindings while typing",
        type = "group",
        inline = true,
        order = 3,
        args = {
          reference = {
            type = "description",
            fontSize = "medium",
            width = "full",
            order = 1,
            nameLocalized = true,
            name = shortcut(L("Alt + key"), "Use your WoW keybinding. Release Alt to resume typing.").."\n\n"..
              L("|cffffd100Shift-click a quest or item|r  Insert its link while chat is active."),
          },
        },
      },
      copying = {
        name = "Copying chat",
        type = "group",
        inline = true,
        order = 4,
        args = {
          reference = {
            type = "description",
            fontSize = "medium",
            width = "full",
            order = 1,
            name = "|cffffd100Shift-click a chat tab|r  Open that tab's chat history for copying. Press Ctrl+C to copy it to the clipboard.",
          },
        },
      },
    },
  }
end

local function getCommandOptions()
  local args = {}
  for index, group in ipairs(C.CommandGroups) do
    local lines = {}
    for _, action in ipairs(group) do
      local suffix = action.key ~= "" and " "..action.key or ""
      lines[#lines + 1] = "|cffffd100/sunder"..suffix.."|r  —  "..L(action.label)
    end
    local key = "commands"..index
    args[key] = {type = "description", width = "full", fontSize = "medium",
      name = table.concat(lines, "\n\n"), nameLocalized = true, order = index * 2 + 1}
    Core:AddDisclosure(args, "heading"..index, index * 2, group.name, group.name, {key})
  end
  return {name = "Commands", type = "group", args = args}
end

local function getCompatibilityOptions()
  local page = {
    name = "Diagnostics",
    type = "group",
    order = 6,
    args = {
      heading = {type="header", name="Chat integrations", order=0},
      reports = {type="header", name="Troubleshooting", order=1.5},
      report = {type="execute", name="Open layout report", order=1.6, arg="navigation",
        func=function() C:CommandAction("debug").run() end},
      review = {type="description", order=1.7,
        name="Review the report before sharing. It opens locally and may include character names."},
      pratStatus = {
        name = getPratStatus,
        type = "description",
        fontSize = "medium",
        order = 1,
      },
      elvuiStatus = {
        name = getElvUIStatus,
        type = "description",
        fontSize = "medium",
        order = 1.1,
      },
      ellesmereStatus = {
        name = getEllesmereStatus,
        type = "description",
        fontSize = "medium",
        order = 1.2,
      },
      pratBoundary = {
        name = "Sunder owns its renderer, tabs, edit box, scrolling, history, timestamps, copying, and tooltips. Prat remains optional and may format message content before Sunder receives it.",
        type = "description",
        order = 2,
      },
      pratSupported = {
        name = "Supported Prat features",
        type = "group",
        inline = true,
        order = 3,
        args = {
          details = {
            name = formatList({
              "Player and channel name formatting",
              "Text substitutions, filters, and highlights",
              "URL and invite links",
              "Link icons, sounds, and popups",
              "Channel color memory",
            }),
            type = "description",
            order = 1,
          },
        },
      },
      pratUiModules = {
        name = "Prat UI modules",
        type = "group",
        inline = true,
        order = 4,
        args = {
          current = {
            name = getEnabledPratUiModules,
            nameLocalized = true,
            type = "description",
            order = 1,
          },
          details = {
            name = getPratUiModuleGuidance,
            nameLocalized = true,
            type = "description",
            order = 2,
          },
        },
      },
      pratTimestamps = {
        name = "Prat Timestamps",
        type = "group",
        inline = true,
        order = 5,
        args = {
          current = {
            name = getPratTimestampStatus,
            type = "description",
            order = 1,
          },
        },
      },
      pratHistory = {
        name = "Prat History",
        type = "group",
        inline = true,
        order = 6,
        args = {
          details = {
            name = formatList({
              "Restored Prat history is displayed by Sunder.",
              "In Messages, choose how many lines are available for copying.",
              "Prat's Set Chat Lines value is intentionally not used.",
            }),
            type = "description",
            order = 1,
          },
        },
      },
    },
  }
  Core:AddDisclosure(page.args, "more", 1.9, "Prat compatibility", "Hide Prat compatibility",
    {"pratBoundary", "pratSupported", "pratUiModules", "pratTimestamps", "pratHistory"}, _G.Prat ~= nil)
  return page
end

local function getAboutOptions()
  local function link(name, page, order)
    return {type="execute", name=name, order=order, width="relative", relWidth=.49,
      arg="navigation", func=function() C:OpenSettings("about", page) end}
  end
  return {name="Start here", type="group", args={
    gettingStarted={type="header", name="Chat windows", order=1},
    layout={type="description", fontSize="medium", order=2,
      name="Drag a title bar to move a window. Drag the lower-right corner to resize it. If the window is locked, unlock it from the window menu."},
    matching={type="description", fontSize="medium", order=3,
      name="To match another window, open Window settings on the window you want to change. Choose Match size, then select the source. Keep matched follows later changes."},
    practice=link("Try sample chat", "practice", 4),
    troubleshoot=link("Check chat integrations", "compatibility", 5),
    release={type="header", name="About Sunder", order=6},
    version={type="description", width="full", fontSize="medium", order=7, nameLocalized=true,
      name=L("Sunder version %s", Core.Version)},
    whatsNew={type="execute", name="What’s new", width="relative", relWidth=.49, order=8,
      arg="navigation",func=function() Core:Dispatch(OpenNews()) end},
    reportIssue={type="execute", name="Report an issue", width="relative", relWidth=.49, order=9,
      arg="navigation",func=function() Core:GetModule("News"):ShowIssueLink() end},
  }}
end

C.Pages.shortcuts = getShortcutOptions
C.Pages.commands = getCommandOptions
C.Pages.compatibility = getCompatibilityOptions
C.Pages.about = getAboutOptions
