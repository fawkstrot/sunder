local Core, Constants = unpack(select(2, ...))
local C = Core:GetModule("Config")

local L = Core.Translate or string.format
local SettingsValues = C.SettingsValues
local MAX_COMBAT_LOG_BAR_OFFSET = SettingsValues.maxCombatLogBarOffset
local UpdateConfig = Constants.ACTIONS.UpdateConfig

local getTimestampFrameOptions = C.GetTimestampFrameOptions
local disableBuiltinTimestamps = C.DisableBuiltinTimestamps

local function previewAnimations()
  local uiManager = Core:GetModule("UIManager")
  local dock = _G.GENERAL_CHAT_DOCK
  local chatFrame = (dock and dock.selected) or _G.SELECTED_CHAT_FRAME or _G.ChatFrame1
  local slidingMessageFrame = uiManager:GetVisibleSlidingMessageFrame(chatFrame)
  if slidingMessageFrame then
    slidingMessageFrame:PreviewAnimations()
  end
end

local COMBAT_LOG_BAR_POSITIONS = SettingsValues.combatLogBarPositions
local TIMESTAMP_FORMATS = SettingsValues.timestampFormats
local EASING_VALUES = SettingsValues.easingValues
local EASING_SORTING = SettingsValues.easingSorting

local function getMessageOptions()
  return {
    name = "Messages",
    type = "group",
    order = 2,
    args = {
      section1 = {
        name = "Appearance",
        type = "group",
        inline = true,
        order = 1,
        args = {
          messageFont = C.CreateFontOption("messageFont", 1),
          messageFontFlags = C.CreateFontOutlineOption("messageFontFlags", 1.05),
          messageFontSize = {
            name = "Font size",
            desc = L("Size of text in chat messages.\nDefault %s · Range 1–100",
              Core.defaults.profile.messageFontSize),
            type = "range",
            min = 1,
            max = 100,
            softMin = 6,
            softMax = 24,
            step = 1,
            get = function ()
              return Core.db.profile.messageFontSize
            end,
            set = function (info, input)
              Core.db.profile.messageFontSize = input
              Core:Dispatch(UpdateConfig("messageFontSize"))
            end,
            order = 1.1,
          },
          chatBackgroundColor = {
            name = "Background",
            desc = "Choose the color and opacity behind chat messages and the scroll overlay.\nDefault: black at 50% opacity.",
            type = "color",
            hasAlpha = true,
            order = 1.2,
            get = function ()
              local color = Core.db.profile.chatBackgroundColor
              return color.r, color.g, color.b, color.a
            end,
            set = function (_, r, g, b, a)
              Core.db.profile.chatBackgroundColor = {r = r, g = g, b = b, a = a}
              Core:Dispatch(UpdateConfig("chatBackgroundColor"))
            end,
          },
          unreadMessageSeparatorColor = {
            name = "Unread-message separator",
            desc = "Choose the separator color and opacity below the unread-message control. Set opacity to 0 to hide it.\nDefault: gold at 0% opacity.",
            type = "color",
            hasAlpha = true,
            order = 1.26,
            get = function ()
              local color = Core:GetThemeColor("unreadMessageSeparatorColor")
              return color.r, color.g, color.b, color.a
            end,
            set = function (_, r, g, b, a)
              Core.db.profile.unreadMessageSeparatorColor = {r = r, g = g, b = b, a = a}
              Core:Dispatch(UpdateConfig("unreadMessageSeparatorColor"))
            end,
          },
          unreadMessageBackgroundColor = {
            name = "Unread-message background",
            desc = "Choose the background color and opacity behind the jump-to-latest row, with or without unread messages.\nDefault: black at 50% opacity.",
            type = "color",
            hasAlpha = true,
            order = 1.25,
            get = function ()
              local color = Core.db.profile.unreadMessageBackgroundColor
              return color.r, color.g, color.b, color.a
            end,
            set = function (_, r, g, b, a)
              Core.db.profile.unreadMessageBackgroundColor = {r = r, g = g, b = b, a = a}
              Core:Dispatch(UpdateConfig("unreadMessageBackgroundColor"))
            end,
          },
          messageLeading = {
            name = "Wrapped line spacing",
            desc = L("Vertical space between wrapped lines of one message.\nDefault %s px · Range 0–10",
              Core.defaults.profile.messageLeading),
            type = "range",
            min = 0,
            max = 10,
            softMin = 0,
            softMax = 5,
            step = 1,
            get = function ()
              return Core.db.profile.messageLeading
            end,
            set = function (info, input)
              Core.db.profile.messageLeading = input
              Core:Dispatch(UpdateConfig("messageLeading"))
            end,
            order = 1.3,
          },
          messageLinePadding = {
            name = "Message padding",
            desc = L("Space above and below each message, measured in lines.\nDefault %s · Range 0–5",
              Core.defaults.profile.messageLinePadding),
            type = "range",
            min = 0,
            max = 5,
            softMin = 0,
            softMax = 1,
            step = 0.05,
            get = function ()
              return Core.db.profile.messageLinePadding
            end,
            set = function (info, input)
              Core.db.profile.messageLinePadding = input
              Core:Dispatch(UpdateConfig("messageLinePadding"))
            end,
            order = 1.4,
          },
          emojisEnabled = {
            name = "Emotes",
            desc = "Show smileys such as :) and codes such as :smile: as small faces. Only Sunder users see them; chat still sends the original text.\nDefault: enabled",
            type = "toggle",
            order = 1.6,
            get = function ()
              return Core.db.profile.emojisEnabled
            end,
            set = function (_, input)
              Core.db.profile.emojisEnabled = input
              Core:Dispatch(UpdateConfig("emojiDisplay"))
            end,
          },
          emoteStyle = {
            name = "Emote style",
            desc = "Gold outlines that match Sunder, or classic yellow faces.\nDefault: Sunder",
            type = "select",
            order = 1.61,
            values = {glass = "Sunder", classic = "Classic"},
            sorting = {"glass", "classic"},
            disabled = function ()
              return not Core.db.profile.emojisEnabled
            end,
            get = function ()
              return Core.db.profile.emoteStyle
            end,
            set = function (_, input)
              Core.db.profile.emoteStyle = input
              Core:Dispatch(UpdateConfig("emojiDisplay"))
            end,
          },
          timestampsEnabled = {
            name = "Show timestamps",
            desc = "Adds Sunder-owned timestamps to new and retained chat messages. Enabling this turns off WoW's built-in timestamps to prevent duplicates.\nDefault: Enabled for all chat windows",
            type = "toggle",
            order = 1.7,
            get = function ()
              return Core.db.profile.timestampsEnabled
            end,
            set = function (_, input)
              Core.db.profile.timestampsEnabled = input
              if input then
                disableBuiltinTimestamps()
              end
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
          timestampAllWindows = {
            name = "All chat windows (including Whispers)",
            desc = "Use this timestamp format for every message window, including Guild, Party/Raid, Whispers and newly opened windows. Overrides Whispers' separate timestamp preference while enabled.",
            type = "toggle", order = 1.75,
            get = function () return Core.db.profile.timestampAllWindows end,
            set = function (_, value)
              Core.db.profile.timestampAllWindows=value
              if value then Core.db.profile.timestampsEnabled=true;disableBuiltinTimestamps()end
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
          timestampFormat = {
            name = "Format",
            desc = "Choose the time format used before each message.\nDefault: [23:59:59]",
            type = "select",
            order = 1.8,
            values = TIMESTAMP_FORMATS,
            disabled = function ()
              return not Core.db.profile.timestampsEnabled
            end,
            get = function ()
              return Core.db.profile.timestampFormat
            end,
            set = function (_, input)
              Core.db.profile.timestampFormat = input
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
          timestampColorEnabled = {
            name = "Override color",
            desc = "Apply the selected color to timestamps. Disable this to add no timestamp color code, allowing the chat line's existing color to apply.\nDefault: Enabled",
            type = "toggle",
            order = 1.9,
            disabled = function ()
              return not Core.db.profile.timestampsEnabled
            end,
            get = function ()
              return Core.db.profile.timestampColorEnabled
            end,
            set = function (_, input)
              Core.db.profile.timestampColorEnabled = input
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
          timestampColor = {
            name = "Color",
            desc = "Choose the timestamp text color used when Override color is enabled.\nDefault: gray",
            type = "color",
            order = 2,
            disabled = function ()
              return not Core.db.profile.timestampsEnabled or not Core.db.profile.timestampColorEnabled
            end,
            get = function ()
              local color = Core.db.profile.timestampColor
              return color.r, color.g, color.b
            end,
            set = function (_, r, g, b)
              Core.db.profile.timestampColor = {r = r, g = g, b = b, a = 1}
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
          timestampFrames = {
            name = "Chat windows",
            desc = "Choose which chat windows receive Sunder timestamps.",
            type = "multiselect",
            order = 2.1,
            values = getTimestampFrameOptions,
            disabled = function ()
              return not Core.db.profile.timestampsEnabled or Core.db.profile.timestampAllWindows
            end,
            get = function (_, frameName)
              return Core.db.profile.timestampFrames[frameName]
            end,
            set = function (_, frameName, enabled)
              Core.db.profile.timestampFrames[frameName] = enabled
              Core:Dispatch(UpdateConfig("timestampDisplay"))
            end,
          },
        },
      },
      section2 = {
        name = "Visibility",
        type = "group",
        inline = true,
        order = 2,
        args = {
          chatHoldTime = {
            name = "Fade out delay",
            desc = L("Time before a new message starts fading.\nDefault %s seconds · Range 1–60",
              Core.defaults.profile.chatHoldTime),
            type = "range",
            order = 2.2,
            disabled = function ()
              return Core.db.profile.chatAlwaysVisible
            end,
            min = 1,
            max = 60,
            softMin = 1,
            softMax = 20,
            step = 1,
            get = function ()
              return Core.db.profile.chatHoldTime
            end,
            set = function (info, input)
              Core.db.profile.chatHoldTime = input
            end,
          },
          chatShowWhileTyping = {
            name = "Show while typing",
            desc = "Reveal faded chat messages and tabs while the chat input is open.\nDefault: on",
            type = "toggle",
            order = 2.3,
            disabled = function ()
              return Core.db.profile.chatAlwaysVisible
            end,
            get = function ()
              return Core.db.profile.chatShowWhileTyping
            end,
            set = function (_, input)
              Core.db.profile.chatShowWhileTyping = input
              Core:Dispatch(UpdateConfig("chatShowWhileTyping"))
            end,
          },
        },
      },
      section3 = {
        name = "Fading",
        type = "group",
        inline = true,
        order = 3,
        args = {
          fadeInDuration = {
            name = "Fade in duration",
            desc = L("Time for new messages and the header to appear. Set to 0 for an instant change.\nDefault %s seconds · Range 0–5",
              Core.defaults.profile.chatFadeInDuration),
            type = "range",
            order = 3.1,
            min = 0,
            max = 5,
            softMin = 0,
            softMax = 3,
            step = 0.05,
            get = function ()
              return Core.db.profile.chatFadeInDuration
            end,
            set = function (_, input)
              Core.db.profile.chatFadeInDuration = input
              Core:Dispatch(UpdateConfig("chatFadeInDuration"))
            end
          },
          fadeOutDuration = {
            name = "Fade out duration",
            desc = L("Time for messages and the header to fade away. Set to 0 for an instant change.\nDefault %s seconds · Range 0–5",
              Core.defaults.profile.chatFadeOutDuration),
            type = "range",
            order = 3.2,
            disabled = function ()
              return Core.db.profile.chatAlwaysVisible
            end,
            min = 0,
            max = 5,
            softMin = 0,
            softMax = 3,
            step = 0.05,
            get = function ()
              return Core.db.profile.chatFadeOutDuration
            end,
            set = function (_, input)
              Core.db.profile.chatFadeOutDuration = input
              Core:Dispatch(UpdateConfig("chatFadeOutDuration"))
            end
          },
          fadeEasing = {
            name = "Fade easing",
            desc = L("How the opacity of messages and the header changes during a fade.\nDefault %s",
              EASING_VALUES[Core.defaults.profile.chatFadeEasing]),
            type = "select",
            order = 3.3,
            values = EASING_VALUES,
            sorting = EASING_SORTING,
            get = function ()
              return Core.db.profile.chatFadeEasing
            end,
            set = function (_, input)
              Core.db.profile.chatFadeEasing = input
              Core:Dispatch(UpdateConfig("chatFadeEasing"))
            end,
          },
        },
      },
      section4 = {
        name = "Movement",
        type = "group",
        inline = true,
        order = 4,
        args = {
          slideInDuration = {
            name = "Movement duration",
            desc = L("Time for earlier messages to move up. Set to 0 to stop movement.\nDefault %s seconds · Range 0–5",
              Core.defaults.profile.chatSlideInDuration),
            type = "range",
            order = 4.1,
            min = 0,
            max = 5,
            softMin = 0,
            softMax = 3,
            step = 0.05,
            get = function ()
              return Core.db.profile.chatSlideInDuration
            end,
            set = function (_, input)
              Core.db.profile.chatSlideInDuration = input
            end
          },
          slideInEasing = {
            name = "Movement easing",
            desc = L("How messages speed up or slow down as they move up.\nDefault %s",
              EASING_VALUES[Core.defaults.profile.chatSlideInEasing]),
            type = "select",
            order = 4.2,
            values = EASING_VALUES,
            sorting = EASING_SORTING,
            disabled = function ()
              return Core.db.profile.chatSlideInDuration <= 0
            end,
            get = function ()
              return Core.db.profile.chatSlideInEasing
            end,
            set = function (_, input)
              Core.db.profile.chatSlideInEasing = input
            end,
          },
          previewAnimations = {
            name = "Preview animations",
            desc = "Add a temporary preview message to the selected Sunder tab and play the current movement and fade settings. If necessary, the preview returns that tab to its newest messages.",
            type = "execute",
            order = 4.3,
            func = previewAnimations,
          },
          demoMode = {
            name = "Demo mode",
            desc = "Fill chat with sample messages to preview styles and animations. Real chat is still recorded and returns when demo mode ends or the UI reloads.",
            type = "toggle",
            order = 4.4,
            get = function () return Core:GetModule("Demo"):IsActive() end,
            set = function (_, value) Core:GetModule("Demo"):SetActive(value) end,
          }
        }
      },
      section5 = {
        name = "Behavior",
        type = "group",
        inline = true,
        order = 6,
        args = {
          indentWordWrap = {
            name = "Indent on line wrap",
            desc = "Indent continuation lines when a chat message wraps.\nDefault: on",
            type = "toggle",
            order = 5.1,
            get = function ()
              return Core.db.profile.indentWordWrap
            end,
            set = function (info, input)
              Core.db.profile.indentWordWrap = input
              Core:Dispatch(UpdateConfig("indentWordWrap"))
            end,
          },
          mouseOverTooltips = {
            name = "Mouse over tooltips",
            desc = "Show the standard game tooltip when hovering over supported links in chat.\nDefault: on",
            type = "toggle",
            order = 5.2,
            get = function ()
              return Core.db.profile.mouseOverTooltips
            end,
            set = function (info, input)
              Core.db.profile.mouseOverTooltips = input
            end,
          },
        }
      },
      filters = {
        name = "Message filters",
        type = "group",
        inline = true,
        order = 4.5,
        args = {
          messageBlacklistEnabled = {
            name = "Hide messages by phrase",
            desc = "Hide chat messages containing any blocked phrase.\nDefault: off",
            type = "toggle",
            order = 5.3,
            get = function ()
              return Core.db.profile.messageBlacklistEnabled
            end,
            set = function (_, input)
              Core.db.profile.messageBlacklistEnabled = input
              Core:Dispatch(UpdateConfig("messageBlacklist"))
            end,
          },
          messageBlacklist = {
            name = "Phrases to hide",
            desc = "Enter one plain-text phrase per line. Matching ignores letter case and repeated whitespace.",
            type = "input",
            multiline = 8,
            width = "full",
            order = 5.4,
            disabled = function ()
              return not Core.db.profile.messageBlacklistEnabled
            end,
            get = function ()
              return Core.db.profile.messageBlacklist
            end,
            set = function (_, input)
              Core.db.profile.messageBlacklist = input or ""
              Core:Dispatch(UpdateConfig("messageBlacklist"))
            end,
          },
        }
      },
      section6 = {
        name = "History",
        type = "group",
        inline = true,
        order = 5,
        args = {
          scrollbackLines = {
            type = "range",
            name = "Scrollback lines",
            desc = L("Recent lines available to copy per chat tab. On-screen scrolling keeps up to 128 rendered messages.\nDefault %s · Range 50–2000",
              Core.defaults.profile.scrollbackLines),
            order = 6.1,
            min = 50,
            max = 2000,
            softMin = 128,
            softMax = 1000,
            step = 50,
            get = function ()
              return Core.db.profile.scrollbackLines
            end,
            set = function (_, input)
              Core.db.profile.scrollbackLines = input
              Core:Dispatch(UpdateConfig("scrollbackLines"))
            end,
          },
        }
      },
    },
  }
end

local function getCombatLogOptions()
  return {
    name = "Combat Log",
    type = "group",
    order = 5,
    args = {
      visibility = {
        name = "Visibility",
        type = "group",
        inline = true,
        order = 1,
        args = {
          combatLogVisible = {
            name = "Show Combat Log",
            desc = "Show the Combat Log tab and its Sunder renderer. When hidden, combat events continue to be retained in the background so recent history returns when you show it again.\nDefault: Enabled",
            type = "toggle",
            order = 1,
            get = function ()
              return not Core.db.profile.combatLogHidden
            end,
            set = function (_, input)
              Core.db.profile.combatLogHidden = not input
              Core:Dispatch(UpdateConfig("combatLogVisibility"))
            end,
          },
        },
      },
      layout = {
        name = "Filter bar",
        type = "group",
        inline = true,
        order = 2,
        disabled = function ()
          return Core.db.profile.combatLogHidden
        end,
        args = {
          combatLogBarPosition = {
            name = "Position",
            desc = "Places the Combat Log filter bar above or below the main Sunder tabs, or hides it. The bar appears only while the Combat Log tab is selected.\nDefault: Below tabs",
            type = "select",
            order = 1.1,
            values = COMBAT_LOG_BAR_POSITIONS,
            get = function ()
              return Core.db.profile.combatLogBarPosition
            end,
            set = function (_, input)
              Core.db.profile.combatLogBarPosition = input
              Core:Dispatch(UpdateConfig("combatLogBarLayout"))
            end,
          },
          combatLogBarXOffset = {
            name = "Horizontal offset",
            desc = "Moves the Combat Log filter bar horizontally from its docked position. Positive values move it right; negative values move it left.\nDefault: 0 px\nMin: -500\nMax: 500",
            type = "range",
            order = 1.2,
            min = -MAX_COMBAT_LOG_BAR_OFFSET,
            max = MAX_COMBAT_LOG_BAR_OFFSET,
            softMin = -100,
            softMax = 100,
            step = 1,
            disabled = function ()
              return Core.db.profile.combatLogBarPosition == "HIDDEN"
            end,
            get = function ()
              return Core.db.profile.combatLogBarXOffset
            end,
            set = function (_, input)
              Core.db.profile.combatLogBarXOffset = input
              Core:Dispatch(UpdateConfig("combatLogBarLayout"))
            end,
          },
          combatLogBarYOffset = {
            name = "Vertical offset",
            desc = "Moves the Combat Log filter bar vertically from its docked position. Positive values move it up; negative values move it down.\nDefault: 0 px\nMin: -500\nMax: 500",
            type = "range",
            order = 1.3,
            min = -MAX_COMBAT_LOG_BAR_OFFSET,
            max = MAX_COMBAT_LOG_BAR_OFFSET,
            softMin = -100,
            softMax = 100,
            step = 1,
            disabled = function ()
              return Core.db.profile.combatLogBarPosition == "HIDDEN"
            end,
            get = function ()
              return Core.db.profile.combatLogBarYOffset
            end,
            set = function (_, input)
              Core.db.profile.combatLogBarYOffset = input
              Core:Dispatch(UpdateConfig("combatLogBarLayout"))
            end,
          },
        },
      },
    },
  }
end



-- The sample tools are a separate Help destination. Only the interactive
-- practice room dismisses settings, so samples can still be adjusted in place.
function C:PracticeOptions(chat,whispers)
  local preview=whispers.args.preview
  whispers.args.preview=nil
  preview.name,preview.inline,preview.order="Sample conversations",true,3
  local sample=preview.args
  sample.help.order=0
  sample.help.name="Samples stay on this character for this session. You can try pins, favorites and groups. Real whispers end the preview."
  sample.active.name="Show sample whispers"
  sample.simulation.name="Run five-minute message test"
  sample.simulation.order,sample.simulationStatus.order=2,2.1
  sample.seed.name="Rebuild sample conversations"
  sample.seed.order,sample.notify.order=6.3,6.5
  sample.previewConversations.order,sample.previewLines.order=3.1,3.2
  sample.previewBatchSize.order=3.3
  Core:AddDisclosure(sample,"customize",3,"Sample options…","Hide sample options",
    {"previewConversations","previewLines","previewBatchSize","previewSound","previewAutoNotify","previewInterval","seed","notify"})
  sample.stop.hidden=function()
    local w=Core:GetModule("Whispers")
    return not (w.previewActive or w.previewSimulation or w.previewConversations or w:Settings().previewAutoNotify)
  end
  local movement=chat.args.messages.args.section4.args
  local args={
    practice={type="execute",name="Open chat practice",order=1,arg="openWindow",
      desc="Try chat settings with sample conversations.",
      func=function()return Core.Components.ChatPractice:Open()end},
    preview=preview,
    instructions={type="description", order=.5, name="Practice with sample messages. Your replies stay local."},
    demoMode=movement.demoMode,previewAnimations=movement.previewAnimations,
  }
  Core:AddDisclosure(args,"more",4,"Animation tests…","Hide animation tests",{"demoMode","previewAnimations"})
  return {type="group",name="Practice",order=2.5,args=args}
end

function C:OrganizeMessages(chat,whispers)
  local page=chat.args.messages
  local args=page.args
  args.section4=nil
  local time=args.section1.args
  local behavior=args.section5.args
  local display=whispers.args.display.args
  local function off()return not Core.db.profile.timestampsEnabled end
  local function shared()return Core.db.profile.timestampAllWindows end
  local function filtered()return Core.db.profile.messageBlacklistEnabled end
  local function emotesOff()return not Core.db.profile.emojisEnabled end

  args.section1.name="Timestamps"
  args.section5.name="Reading and links"
  args.section5.order=2
  args.section6.name="Recent messages"
  time.timestampsEnabled.name=function()
    return shared() and "Show timestamps" or "Show timestamps outside Whispers"
  end
  time.timestampFormat.name="Time format"
  time.timestampAllWindows.name="Use the same timestamps in every window"
  time.timestampColorEnabled.name="Use a custom timestamp color"
  time.timestampColor.name="Timestamp color"
  for _,key in ipairs({"timestampAllWindows","timestampFormat","timestampColorEnabled"}) do
    time[key].hidden=off
  end
  time.timestampColor.hidden=time.timestampColor.disabled
  time.timestampFrames.hidden=time.timestampFrames.disabled
  time.timestampFrames.name="Show the time in these windows"
  time.timestamps,time.whisperFormat=display.timestamps,display.timestampFormat
  display.timestamps,display.timestampFormat=nil,nil
  time.timestamps.order,time.whisperFormat.order=3,4
  time.timestamps.name="Show timestamps in Whispers"
  time.whisperFormat.name="Whisper time format"
  time.timestamps.hidden=shared
  time.whisperFormat.hidden=function()return shared() or not time.timestamps.get()end

  behavior.replyMarker,display.replyMarker=display.replyMarker,nil
  behavior.replyMarker.name="Mark my replies in Whispers"
  behavior.emojisEnabled,behavior.emoteStyle=time.emojisEnabled,time.emoteStyle
  time.emojisEnabled,time.emoteStyle=nil,nil
  behavior.emojisEnabled.name="Show emotes in messages"
  behavior.emoteStyle.hidden=emotesOff
  behavior.indentWordWrap.name="Indent wrapped lines"
  behavior.mouseOverTooltips.name="Show tooltips for links"
  local filters=args.filters.args
  filters.messageBlacklist.hidden=function()return not filtered()end
  filters.filterStatus={type="description",order=5.32,name=function()
    if not (Core.db.profile.messageBlacklist or ""):find("%S") then return "Add a phrase to start filtering." end
    return "Phrase filtering is active. Enter one phrase per line."
  end,hidden=filters.messageBlacklist.hidden}
  args.section6.args.scrollbackLines.name="Lines available for copying"
  local extras=args.section6.args
  extras.resetIcons={type="execute",name="Restore default icon alignment",order=7,
    hidden=function()return Core.db.profile.iconTextureYOffset==Core.defaults.profile.iconTextureYOffset end,
    func=function()
      Core.db.profile.iconTextureYOffset=Core.defaults.profile.iconTextureYOffset
      Core:Dispatch(UpdateConfig("iconTextureYOffset"))
    end}
  local title="Phrase filters and recent messages"
  Core:AddDisclosure(args,"extra",4,title.."…",title,{"section6"})
  -- Show the original switch while exploring more options or when filtering
  -- is active. Expanding this section must never turn saved phrases back on.
  args.filters.hidden=function(info)
    return not filtered() and args.section6.hidden(info)
  end
  return page
end

C.Pages.messages = getMessageOptions
C.Pages.combatLog = getCombatLogOptions
