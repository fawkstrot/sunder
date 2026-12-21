local Core, Constants = unpack(select(2, ...))
local C = Core:GetModule("Config")

local L = function(text) return Core:Localize(text) end
local OpenNews = Constants.ACTIONS.OpenNews

-- An unnamed inline group creates a borderless, full-width AceGUI row.
local function infoRow(order, args)
  return {name = "", type = "group", inline = true, order = order, args = args}
end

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

local function formatList(items)
  local lines = {}
  for index, item in ipairs(items) do lines[index] = L(item) end
  return "• "..table.concat(lines, "\n• ")
end

local function getPratUiModuleGuidance()
  return L("Sunder replaces the native-frame behavior of these modules. Keep them disabled:").."\n"..
    formatList(PRAT_UI_MODULES)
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
  return L("|cffff8080Enabled Prat UI modules that Sunder replaces:|r").."\n"..formatList(enabled)
end

local function getPratTimestampStatus()
  if not isPratModuleEnabled("Timestamps") then
    return status("80ff80", "Prat Timestamps is disabled. Sunder can add timestamps itself.")
  end
  return status("ffd100", "Prat Timestamps is enabled. Sunder does not use it for live rendering. "..
    "Disable it and use Sunder timestamps to prevent Prat from embedding timestamps in retained native history.")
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
            name = "|cffffd100Left / Right|r  Move the cursor.\n\n"..
              "|cffffd100Home / End|r  Jump to the beginning / end.\n\n"..
              "|cffffd100Ctrl+Left / Right|r  Move by word.\n\n"..
              "|cffffd100Ctrl+E|r  Jump to the end.\n\n"..
              "|cffffd100Ctrl+W|r  Delete the previous word.\n\n"..
              "|cffffd100Ctrl+U|r  Delete from the cursor to the beginning.\n\n"..
              "|cffffd100Ctrl+K|r  Delete from the cursor to the end.\n\n"..
              "|cffffd100Ctrl+Y|r  Insert the text last removed by Ctrl+U or Ctrl+K.\n\n"..
              "|cffffd100Ctrl+A / C / X / V|r  Select all / copy / cut / paste.\n\n"..
              "Ctrl+U, K and Y are unavailable during Blizzard's chat messaging lockdown.",
          },
        },
      },
      history = {
        name = "Sent-message history",
        type = "group",
        inline = true,
        order = 1,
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
            name = "|cffffd100Alt + key|r  Use your WoW keybinding. Release Alt to resume typing.\n\n"..
              "|cffffd100Shift-click a quest or item|r  Insert its link while chat is active.",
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
    args["heading"..index] = {type = "header", name = group.name, order = index * 2}
    args["commands"..index] = {type = "description", width = "full", fontSize = "medium",
      name = table.concat(lines, "\n\n"), nameLocalized = true, order = index * 2 + 1}
  end
  return {name = "Commands", type = "group", args = args}
end

local function getCompatibilityOptions()
  return {
    name = "Compatibility",
    type = "group",
    order = 6,
    args = {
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
              "Sunder's Scrollback lines setting controls the retained line limit.",
              "Prat's Set Chat Lines value is intentionally not used.",
            }),
            type = "description",
            order = 1,
          },
        },
      },
    },
  }
end

local function getAboutOptions()
  return {
    name = "About",
    type = "group",
    order = 8,
    args = {
      details = {
        name = "",
        type = "group",
        inline = true,
        order = 2,
        args = {
          version = {
            name = status("ffd100", "Version:").."  "..Core.Version,
            type = "description",
            width = "full",
            fontSize = "medium",
            order = 1,
          },
          whatsNew = infoRow(2, {button = {
            name = "What’s new",
            desc = "Open a summary of new features, improvements, and important fixes.",
            type = "execute",
            width = 1,
            func = function() Core:Dispatch(OpenNews()) end,
            order = 1,
          }}),
          reportIssue = infoRow(3, {button = {
            name = "Report an issue",
            type = "execute",
            width = 1,
            func = function() Core:GetModule("News"):ShowIssueLink() end,
            order = 1,
          }}),
        },
      },
    },
  }
end


C.Pages.shortcuts = getShortcutOptions
C.Pages.commands = getCommandOptions
C.Pages.compatibility = getCompatibilityOptions
C.Pages.about = getAboutOptions
