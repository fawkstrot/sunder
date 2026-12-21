local Core, Constants, Utils = unpack(select(2, ...))
local C = Core:GetModule("Config")
local L = function(text) return Core:Localize(text) end

local LSM = Core.Libs.LSM
local SettingsValues = C.SettingsValues

local MAX_EDIT_BOX_VERTICAL_PADDING = SettingsValues.maxEditBoxVerticalPadding

local UpdateConfig = Constants.ACTIONS.UpdateConfig


local ANCHORS = SettingsValues.anchors
local FLAGS = SettingsValues.fontFlags
local EASING_VALUES = SettingsValues.easingValues
local EASING_SORTING = SettingsValues.easingSorting

function C.CreateFontOption(setting, order)
  return {
    name = "Font",
    type = "select",
    order = order,
    dialogControl = "LSM30_Font",
    values = LSM:HashTable("font"),
    get = function ()
      local selected = Core.db.profile[setting]
      return selected and selected ~= "" and selected or Core.db.profile.font
    end,
    set = function (_, input)
      Core.db.profile[setting] = input
      Core:Dispatch(UpdateConfig("font"))
    end,
  }
end

function C.CreateFontOutlineOption(setting, order)
  return {
    name = "Font outline",
    type = "select",
    order = order,
    values = FLAGS,
    get = function ()
      local flags = Core.db.profile[setting]
      return flags and flags ~= "INHERIT" and flags or ""
    end,
    set = function (_, input)
      Core.db.profile[setting] = input
      Core:Dispatch(UpdateConfig("font"))
    end,
  }
end

local function getGeneralOptions()
  return {
    name = "General",
    type = "group",
    order = 1,
    args = {
      section2 = {
        name = "Appearance",
        type = "group",
        inline = true,
        order = 3,
        args = {
          chatAlwaysVisible = {
            name = "Keep native chat visible",
            desc = "Keep chat messages, tabs, and headers visible instead of fading them out.\nDefault: off",
            type = "toggle",
            order = 4.1,
            get = function ()
              return Core.db.profile.chatAlwaysVisible
            end,
            set = function (_, input)
              Core.db.profile.chatAlwaysVisible = input
              Core:Dispatch(UpdateConfig("chatAlwaysVisible"))
            end,
          },
          backgroundFadeLeftPercent = {
            name = "Left fade percent",
            desc = "Controls how gradually Sunder backgrounds fade at the left edge. Shorter distances create a sharper fade; 0 disables it.\nDefault: "..
              string.format("%.2f", Core.defaults.profile.backgroundFadeLeftPercent).."%\nMin: 0%\nMax: 100%",
            type = "range",
            order = 3.9,
            min = 0,
            max = 100,
            softMin = 0,
            softMax = 100,
            step = 1,
            get = function ()
              return Core.db.profile.backgroundFadeLeftPercent
            end,
            set = function (_, input)
              Core.db.profile.backgroundFadeLeftPercent = input
              Core:Dispatch(UpdateConfig("backgroundFade"))
            end,
          },
          backgroundFadeRightPercent = {
            name = "Right fade percent",
            desc = "Controls how gradually Sunder backgrounds fade at the right edge. Shorter distances create a sharper fade; 0 disables it.\nDefault: "..
              string.format("%.2f", Core.defaults.profile.backgroundFadeRightPercent).."%\nMin: 0%\nMax: 100%",
            type = "range",
            order = 4,
            min = 0,
            max = 100,
            softMin = 0,
            softMax = 100,
            step = 1,
            get = function ()
              return Core.db.profile.backgroundFadeRightPercent
            end,
            set = function (_, input)
              Core.db.profile.backgroundFadeRightPercent = input
              Core:Dispatch(UpdateConfig("backgroundFade"))
            end,
          },
        },
      },
      section3 = {
        name = "Frame",
        type = "group",
        inline = true,
        order = 4,
        args = {
          showAllWindows = {
            name = "Show all windows", type = "execute", order = 4.2,
            func = function () Core.Components.WindowManager:RunChatWindowCommand("ShowAllChatWindows") end,
          },
          applySizeToAll = {
            name = "Apply General's size to all windows", type = "execute", order = 4.3,
            desc = "Copy General's width and height to unlocked chat windows. To use another window as the source, open its window menu.",
            func = function () Core.Components.WindowManager:RunChatWindowCommand("ApplyChatSizeToAll") end,
          },
          frameWidth = {
            name = "Width",
            desc = "Sets the width of the chat frame in pixels.\nDefault: "..Core.defaults.profile.frameWidth..
              "\nUses the shared minimum window width.",
            type = "range",
            order = 4.4,
            min = (Core.Components.WindowManager:MinimumWindowSize()),
            max = 9999,
            softMin = (Core.Components.WindowManager:MinimumWindowSize()),
            softMax = 800,
            step = 1,
            get = function ()
              return Core.db.profile.frameWidth
            end,
            set = function (info, input)
              Core.db.profile.frameWidth = (Core.Components.WindowManager:ClampWindowSize(input,Core.db.profile.frameHeight))
              Core:Dispatch(UpdateConfig("frameWidth"))
            end
          },
          frameHeight = {
            name = "Height",
            desc = "Sets the height of the chat frame in pixels.\nDefault: "..Core.defaults.profile.frameHeight..
              "\nUses the shared minimum window height.",
            type = "range",
            order = 4.5,
            min = select(2,Core.Components.WindowManager:MinimumWindowSize()),
            max = 9999,
            softMin = select(2,Core.Components.WindowManager:MinimumWindowSize()),
            softMax = 800,
            step = 1,
            get = function ()
              return Core.db.profile.frameHeight
            end,
            set = function (info, input)
              local _,height=Core.Components.WindowManager:ClampWindowSize(Core.db.profile.frameWidth,input)
              Core.db.profile.frameHeight = height
              Core:Dispatch(UpdateConfig("frameHeight"))
            end
          },
          frameXOfs = {
            name = "Horizontal offset",
            desc = "Moves the chat frame horizontally from its selected screen anchor. Positive values move it right; negative values move it left.\nDefault: "..
              Core.defaults.profile.positionAnchor.xOfs.."\nMin: -9999\nMax: 9999",
            type = "range",
            order = 4.2,
            min = -9999,
            max = 9999,
            softMin = -2000,
            softMax = 2000,
            step = 1,
            get = function ()
              return Core.db.profile.positionAnchor.xOfs
            end,
            set = function (_, input)
              Core.db.profile.positionAnchor.xOfs = input
              Core:Dispatch(UpdateConfig("framePosition"))
            end
          },
          frameYOfs = {
            name = "Vertical offset",
            desc = "Moves the chat frame vertically from its selected screen anchor. Positive values move it up; negative values move it down.\nDefault: "..
              Core.defaults.profile.positionAnchor.yOfs.."\nMin: -9999\nMax: 9999",
            type = "range",
            order = 4.3,
            min = -9999,
            max = 9999,
            softMin = -2000,
            softMax = 2000,
            step = 1,
            get = function ()
              return Core.db.profile.positionAnchor.yOfs
            end,
            set = function (_, input)
              Core.db.profile.positionAnchor.yOfs = input
              Core:Dispatch(UpdateConfig("framePosition"))
            end
          },
          frameAnchor = {
            name = "Anchor",
            desc = "Choose the screen corner used as the reference point for the horizontal and vertical offsets.\nDefault: "..
              ANCHORS[Core.defaults.profile.positionAnchor.point],
            type = "select",
            order = 4.1,
            values = ANCHORS,
            get = function ()
              return Core.db.profile.positionAnchor.point
            end,
            set = function (_, input)
              Core.db.profile.positionAnchor.point = input
              Core:Dispatch(UpdateConfig("framePosition"))
            end
          },
        }
      },
    }
  }
end

local function getTabOptions()
  return {
    name = "Tabs",
    type = "group",
    order = 1.5,
    args = {
      appearance = {
        name = "Appearance",
        type = "group",
        inline = true,
        order = 1,
        args = {
          chatTabTooltips = {
            name = "Tooltips",
            desc = "Show interaction hints when hovering over chat tabs.\nDefault: off",
            type = "toggle",
            order = 1.7,
            get = function ()
              return Core.db.profile.chatTabTooltips
            end,
            set = function (_, input)
              Core.db.profile.chatTabTooltips = input
              Core:Dispatch(UpdateConfig("chatTabTooltips"))
            end,
          },
          tabUnreadCount = {
            name = "Unread count",
            desc = "Show how many messages arrived in a docked tab since you last viewed it.\nDefault: off",
            type = "toggle",
            order = 1.71,
            get = function ()
              return Core.db.profile.tabUnreadCount
            end,
            set = function (_, input)
              Core.db.profile.tabUnreadCount = input
              Core:Dispatch(UpdateConfig("tabUnreadCount"))
            end,
          },
        },
      },
    },
  }
end

local function getEditBoxOptions()
  return {
    name = "Chat input",
    type = "group",
    order = 3,
    args = {
      section1 = {
        name = "Appearance",
        type = "group",
        inline = true,
        order = 1,
        args = {
          editBoxFont = C.CreateFontOption("editBoxFont", 1),
          editBoxFontFlags = C.CreateFontOutlineOption("editBoxFontFlags", 1.05),
          editBoxFontSize = {
            name = "Font size",
            desc = "Sets the size of typed chat text and the chat-type label.\nDefault: "..
              Core.defaults.profile.editBoxFontSize.."\nMin: 1\nMax: 100",
            type = "range",
            min = 1,
            max = 100,
            softMin = 6,
            softMax = 24,
            step = 1,
            get = function ()
              return Core.db.profile.editBoxFontSize
            end,
            set = function (info, input)
              Core.db.profile.editBoxFontSize = input
              Core:Dispatch(UpdateConfig("editBoxFontSize"))
            end,
            order = 1.1,
          },
          editBoxVerticalPadding = {
            name = "Vertical padding",
            desc = "Adds space above and below typed text as a fraction of the line height.\nDefault: "..
              Core.defaults.profile.editBoxVerticalPadding.."\nMin: 0\nMax: "..MAX_EDIT_BOX_VERTICAL_PADDING,
            type = "range",
            min = 0,
            max = MAX_EDIT_BOX_VERTICAL_PADDING,
            softMax = 1,
            step = 0.05,
            get = function ()
              return Core.db.profile.editBoxVerticalPadding
            end,
            set = function (_, input)
              Core.db.profile.editBoxVerticalPadding = input
              Core:Dispatch(UpdateConfig("editBoxVerticalPadding"))
            end,
            order = 1.2,
          },
          editBoxBackgroundColor = {
            name = "Background",
            desc = "Choose the color and opacity behind the chat entry field.\nDefault: black at 50% opacity.",
            type = "color",
            hasAlpha = true,
            order = 1.3,
            get = function ()
              local color = Core.db.profile.editBoxBackgroundColor
              return color.r, color.g, color.b, color.a
            end,
            set = function (_, r, g, b, a)
              Core.db.profile.editBoxBackgroundColor = {r = r, g = g, b = b, a = a}
              Core:Dispatch(UpdateConfig("editBoxBackgroundColor"))
            end,
          },
          editBoxMessageSeparatorColor = {
            name = "Separator",
            desc = "Choose the separator color and opacity between the chat entry field and messages. Set opacity to 0 to hide it.\nDefault: gold at 0% opacity.",
            type = "color",
            hasAlpha = true,
            order = 1.35,
            get = function ()
              local color = Core:GetThemeColor("editBoxMessageSeparatorColor")
              return color.r, color.g, color.b, color.a
            end,
            set = function (_, r, g, b, a)
              Core.db.profile.editBoxMessageSeparatorColor = {r = r, g = g, b = b, a = a}
              Core:Dispatch(UpdateConfig("editBoxMessageSeparatorColor"))
            end,
          },
          editBoxFadeInDuration = {
            name = "Fade in duration",
            desc = "Controls how the edit-box background fades when chat opens or closes.\nDefault: "..
              Core.defaults.profile.editBoxFadeInDuration.." seconds\nMin: 0\nMax: 5",
            type = "range",
            order = 1.26,
            min = 0,
            max = 5,
            softMax = 3,
            step = 0.05,
            get = function ()
              return Core.db.profile.editBoxFadeInDuration
            end,
            set = function (_, input)
              Core.db.profile.editBoxFadeInDuration = input
              Core:Dispatch(UpdateConfig("editBoxFadeInDuration"))
            end,
          },
          editBoxFadeOutDuration = {
            name = "Fade out duration",
            desc = "Controls how the edit-box background fades when chat opens or closes.\nDefault: "..
              Core.defaults.profile.editBoxFadeOutDuration.." seconds\nMin: 0\nMax: 5",
            type = "range",
            order = 1.27,
            min = 0,
            max = 5,
            softMax = 3,
            step = 0.05,
            get = function ()
              return Core.db.profile.editBoxFadeOutDuration
            end,
            set = function (_, input)
              Core.db.profile.editBoxFadeOutDuration = input
              Core:Dispatch(UpdateConfig("editBoxFadeOutDuration"))
            end,
          },
          editBoxBackgroundEasing = {
            name = "Background easing",
            desc = "Controls how the edit-box background fades when chat opens or closes.\nDefault: "..
              EASING_VALUES[Core.defaults.profile.editBoxBackgroundEasing],
            type = "select",
            order = 1.25,
            values = EASING_VALUES,
            sorting = EASING_SORTING,
            get = function ()
              return Core.db.profile.editBoxBackgroundEasing
            end,
            set = function (_, input)
              Core.db.profile.editBoxBackgroundEasing = input
              Core:Dispatch(UpdateConfig("editBoxBackgroundEasing"))
            end,
          },
        }
      },
      section2 = {
        name = "Placement",
        type = "group",
        inline = true,
        order = 2,
        args = {
          editBoxAnchorPosition = {
            name = "Attach",
            desc = "Place the chat entry field above or below the main chat frame.\nDefault: Below",
            type = "select",
            order = 2.1,
            values = {
              ABOVE = L("Above chat"),
              BELOW = L("Below chat"),
            },
            get = function ()
              return Core.db.profile.editBoxAnchor.position
            end,
            set = function (_, input)
              Core.db.profile.editBoxAnchor.position = input
              Core.db.profile.editBoxAnchor.yOfs = Core.defaults.profile.editBoxAnchor.yOfs
              Core:Dispatch(UpdateConfig("editBoxAnchor"))
            end
          },
          editBoxAnchorYOfs = {
            name = "Vertical offset",
            desc = "Moves the chat entry field vertically. Positive values move it up; negative values move it down.\nDefault: -2\nMin: -9999\nMax: 9999",
            type = "range",
            order = 2.2,
            min = -9999,
            max = 9999,
            softMin = -10,
            softMax = 10,
            step = 1,
            get = function ()
              return Core.db.profile.editBoxAnchor.yOfs
            end,
            set = function (info, input)
              Core.db.profile.editBoxAnchor.yOfs = input
              Core:Dispatch(UpdateConfig("editBoxAnchor"))
            end
          },
          editBoxEasing = {
            name = "Movement easing",
            desc = "Controls how messages move when the chat entry field opens or closes.\nDefault: "..
              EASING_VALUES[Core.defaults.profile.editBoxEasing],
            type = "select",
            order = 2.3,
            width = 1,
            values = EASING_VALUES,
            sorting = EASING_SORTING,
            get = function ()
              return Core.db.profile.editBoxEasing
            end,
            set = function (_, input)
              Core.db.profile.editBoxEasing = input
              Core:Dispatch(UpdateConfig("editBoxEasing"))
            end,
          }
        },
      }
    },
  }
end

local function chatOpacitySettings()
  return Core.Components.WindowManager:GetChatOpacitySettings()
end

local function chatOpacityValue(key)
  local value = chatOpacitySettings()[key]
  if value == nil then return Core.defaults.profile.chatOpacity[key] end
  return value
end

local function opacityOption(key, name, order, desc, minimum)
  local option = {type = "toggle", name = name, order = order, desc = desc, width = "full",
    get = function () return chatOpacityValue(key) end,
    set = function (_, value)
      chatOpacitySettings()[key] = minimum and value / 100 or value
      Core.Components.WindowManager:RefreshChatOpacity()
    end}
  if minimum then
    option.type, option.min, option.max, option.step = "range", minimum, 100, 1
    option.get = function () return math.floor(chatOpacityValue(key) * 100 + 0.5) end
  end
  return option
end

local function getOpacityWindows()
  local windows = {}
  local whispers = Core:GetModule("Whispers", true)
  for _, group in ipairs(whispers and whispers:WorkspaceGroups() or {}) do
    windows["workspace:"..group.id] = "Whisper group: "..group.name
  end
  local manager = Core.Components.WindowManager
  local ui = Core:GetModule("UIManager", true)
  for _, window in pairs(ui and ui.state and ui.state.windows or {}) do
    if manager:IsOpenDetachedWindow(window) then
      local frame = window.chatFrame
      local id = manager:NativeChatOpacityID(frame)
      if id and id ~= "detached-whispers" then
        local nativeId = tonumber(id:match("^native:ChatFrame(%d+)$"))
        local name
        if nativeId then
          if FCF_GetChatWindowInfo then name = FCF_GetChatWindowInfo(nativeId) end
        else
          if whispers then name = whispers:ConversationName(frame) end
        end
        windows[id] = "Detached: "..Utils.chatWindowLabel(frame, name)
      end
    end
  end
  return windows
end

local function idleWindowOption(id, name, order, desc)
  return {type = "toggle", name = name, order = order, desc = desc, width = "full",
    get = function () return Core.Components.WindowManager:GetChatIdleDim(id) end,
    set = function (_, enabled) Core.Components.WindowManager:SetChatIdleDim(id, enabled) end}
end

local function getOpacityOptions()
  local combatOpacity = opacityOption("combatOpacity", "Combat opacity (%)", 2,
    "Whole-window opacity from entering combat until leaving it. Hover and typing can reveal the window. Default: 5%.", 0)
  combatOpacity.disabled = function () return not chatOpacityValue("combatEnabled") end
  return {type = "group", name = "Window opacity", order = 2.1, args = {
    combat = {type = "group", name = "Combat", order = 1, inline = true, args = {
      combatEnabled = opacityOption("combatEnabled", "Dim chat in combat", 1,
        "Dim eligible chat windows on entering combat. Combat Log keeps its own display."),
      combatOpacity = combatOpacity,
    }},
    idle = {type = "group", name = "Idle and active windows", order = 2, inline = true, args = {
      activeOpacity = opacityOption("activeOpacity", "Normal opacity (%)", 1,
        "Whole-window opacity while reading or typing. Default: 100%.", 1),
      idleOpacity = opacityOption("idleOpacity", "Idle opacity (%)", 2,
        "Whole-window opacity after the pointer leaves. Default: 35%. A dimmed window never exceeds normal opacity.", 0),
      wakeOnHover = opacityOption("wakeOnHover", "Restore normal opacity on hover", 3,
        "Reveal the window while the pointer is over it, including in combat. Its active text editor also restores normal opacity."),
      wakeOnMessage = opacityOption("wakeOnMessage", "Restore normal opacity on new messages", 4,
        "Outside combat, a new incoming message restores the window until you click, scroll or type in it."),
    }},
    standardWindows = {type = "group", name = "Dim when idle", order = 3, inline = true, args = {
      main = idleWindowOption("main", "Main chat", 1, "Applies to General and docked tabs."),
      messages = idleWindowOption("messages", "Whispers", 2),
      guild = idleWindowOption("guild", "Guild Chat", 3),
      party = idleWindowOption("party", "Party Chat", 4),
      other = idleWindowOption("detached-whispers", "Detached whispers (default)", 5,
        "Applies to detached whisper windows without an individual idle dimming preference."),
    }},
    windows = {type = "multiselect", name = "Whisper groups and detached windows", order = 4, width = "full",
      desc = "Individual detached windows appear here while open.",
      hidden = function () return next(getOpacityWindows()) == nil end,
      values = getOpacityWindows,
      get = function (_, id) return Core.Components.WindowManager:GetChatIdleDim(id) end,
      set = function (_, id, enabled)
        Core.Components.WindowManager:SetChatIdleDim(id, enabled)
      end},
    fallback = {type = "description", order = 5,
      name = "Turning off idle dimming for a window restores its original message fading or automatic hiding settings."},
    reset = {type = "execute", name = "Reset window opacity settings", order = 6,
      confirm = Core.ConfirmCurrentProfile, confirmText = "Reset the shared opacity controls and every window's idle dimming preference?",
      func = function (info)
        if not Core.AcceptCurrentProfile(info) then return end
        local restored = {windows = {}}
        for key, value in pairs(Core.defaults.profile.chatOpacity) do
          if key ~= "windows" then restored[key] = value end
        end
        Core.db.profile.chatOpacity = restored
        Core.db.char.whisperOpacity = nil
        Core.Components.WindowManager:RefreshChatOpacity()
      end},
  }}
end


C.Pages.general = getGeneralOptions
C.Pages.tabs = getTabOptions
C.Pages.editBox = getEditBoxOptions
C.Pages.opacity = getOpacityOptions
