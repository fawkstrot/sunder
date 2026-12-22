local Core, Constants = unpack(select(2, ...))
Core.AppearanceWhisperKeys = {"headerFont", "headerFontFlags", "headerFontSize", "tabFontSize", "toolbarIconSize",
  "headerPadding", "toolbarSpacing", "conversationTabWidth", "conversationTabHeight", "tabPadding",
  "hubBackgroundColor", "hubBackgroundOpacity", "hubHeaderOpacity", "hubBorderOpacity", "hubUseChatFade", "hubMatchChat", "singleRowHeader", "conversationLayout", "conversationListRatio",
  "distinguishReplies", "replyColor", "replyMarker", "timestamps", "timestampFormat"}
local function group(name, order, args)
  return {type = "group", inline = true, name = name, order = order, args = args or {}}
end
local function take(source, keys)
  local result = {}
  for _, key in ipairs(keys) do result[key], source[key] = source[key], nil end
  return result
end
local function explain(text, order) return {type = "description", name = text, order = order or 0} end
local function refresh()
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("font"))
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("chatHeaderStyle"))
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("tabHighlightTextColor"))
  Core:GetModule("Whispers"):RefreshHubStyle()
end
local function field(key, kind, name, order, extra)
  local option = {type = kind, name = name, order = order,
    get = function () return Core.db.profile[key] end,
    set = function (_, value) Core.db.profile[key] = value; if key=="windowMinWidth" or key=="windowMinHeight" then Core.Components.WindowManager:RefreshWindowMinimums() else refresh() end end}
  for k, v in pairs(extra or {}) do option[k] = v end
  return option
end

-- Move the existing controls, preserving saved values and setter behavior.
-- Each setting has one owner, so a shared text change is never presented as whisper-only.
function Core:BuildAppearanceOptions(chat, whispers)
  local message = chat.args.messages.args.section1.args
  local general = chat.args.general.args.section2.args
  local editor = chat.args.editBox.args.section1.args
  local windows = whispers.args.appearance
  local function sharedWindows() return Core:GetModule("Whispers"):UsesChatAppearance() end
  local function hideTabSettings()
    return sharedWindows() or Core.db.profile.whispers.conversationLayout ~= "tabs"
  end
  windows.name, windows.order, windows.inline = "Whispers and custom groups", 4, true
  for _, option in pairs(windows.args) do option.hidden = hideTabSettings end
  windows.args.follow = {type = "toggle", name = "Match shared chat styling", order = 0.2, width = "full",
    desc = "Turn off to choose separate colors, opacity and conversation tab sizes.",
    get = sharedWindows,
    set = function (_, value) Core.db.profile.whispers.hubMatchChat = value; Core:GetModule("Whispers"):ApplySettings(false, "hubMatchChat") end}
  local fonts = Core:GetModule("Fonts")
  local function inherited()
    local _, source = fonts:ResolvePath()
    return source == "Ellesmere"
  end
  local function hasFace(key)
    local face = Core.db.profile[key]
    return face and face ~= "" and face ~= "INHERIT"
  end
  local function customFaces()
    return hasFace("messageFont") or hasFace("editBoxFont") or hasFace("interfaceFont")
      or hasFace("menuFont") or hasFace("bubbleFont")
  end
  local size = message.messageFontSize
  message.messageFontSize = nil
  size.name, size.order = "Message text size", 1.2
  local messageStyle = group("Message font and spacing", 3, take(message,
    {"messageFont", "messageFontFlags", "messageLeading", "messageLinePadding"}))
  local input = group("Typing", 4, take(editor, {"editBoxFont", "editBoxFontFlags", "editBoxFontSize", "editBoxVerticalPadding"}))
  input.args.editBoxFontSize.name = "Typing text size"
  local config = Core:GetModule("Config")
  local typography = group("Typography", 1, {
    messageFontSize = size, message = messageStyle, editor = input,
    follow = field("followEllesmereFont", "toggle", "Use the Ellesmere font", 1, {width="full",
      hidden=function() return not Core:GetModule("Ellesmere"):GetFontPath() end,
      desc="Keep your saved fonts for when Ellesmere is unavailable. Sizes and outlines stay the same."}),
    fallback = config.CreateFontOption("font", 1.1),
    source = {type="description", order=1.3, arg="liveDescription", name=function()
      local _, source = fonts:ResolvePath()
      if source == "Ellesmere" then
        if customFaces() then return "Ellesmere supplies the chat font. Your custom fonts are saved." end
        return "Ellesmere supplies the chat font."
      end
      if customFaces() then return "Review saved custom fonts in Text options." end
      if source == "Game" then return "The selected font is unavailable. Chat uses the game font." end
      return "Messages, typing and Sunder menus share this font."
    end},
  })
  typography.args.fallback.name = "Chat font"
  typography.args.fallback.hidden = inherited
  -- SharedMedia maps face names to paths. Keep its registry intact and present names in a regular select.
  local faces = typography.args.fallback.values
  local function faceChoices(key)
    local labels = {[""]="Match chat"}
    for name in pairs(faces) do labels[name] = name end
    -- Keep the saved selection visible while its media provider is absent.
    local saved = Core.db.profile[key]
    if saved and not labels[saved] then
      labels[saved] = saved:gsub("|","||").." (unavailable)"
    end
    return labels
  end
  local function faceOrder()
    local names = {""}
    for name in pairs(faces) do names[#names + 1] = name end
    table.sort(names)
    return names
  end
  local function choice(setting, label, position, default, values, sorting, hint)
    typography.args[setting] = {
      type="select", name=label, order=position, width="relative", relWidth=.49,
      values=values, sorting=sorting, desc=hint,
      get=function() return Core.db.profile[setting] or default end,
      set=function(_, value)
        Core.db.profile[setting] = value
        Core:Dispatch(Constants.ACTIONS.UpdateConfig("font"))
      end,
    }
  end
  local function addPair(key, faceLabel, sizeLabel, order, maximum, sizeHint)
    local sizes, sequence = {[0]="Match chat"}, {0}
    for n=8,maximum do sizes[n], sequence[#sequence + 1] = tostring(n), n end
    choice(key, faceLabel, order, "", function() return faceChoices(key) end, faceOrder,
      "Follow the message font or choose a font that stays active even with Ellesmere.")
    choice(key.."Size", sizeLabel, order+.1, 0, sizes, sequence, sizeHint)
  end
  addPair("windowTitleFont", "Title bar font", "Title size", 1.4, 18,
    "Match the message size within the title bar’s range of 8 to 18, or choose a fixed size.")
  addPair("memberListFont", "Member list font", "Member size", 1.6, 32,
    "Match the message size within the list’s range of 8 to 32, or choose a fixed size.")
  typography.args.interface = group("Menus and supporting text", 5, {
    interfaceFont=config.CreateFontOption("interfaceFont",1),
    interfaceFontFlags=config.CreateFontOutlineOption("interfaceFontFlags",2),
    menuFont=config.CreateFontOption("menuFont",3),
    menuFontFlags=config.CreateFontOutlineOption("menuFontFlags",4),
  })
  typography.args.interface.args.interfaceFont.name="Supporting text font"
  typography.args.interface.args.menuFont.name="Context menu font"
  typography.args.interface.args.interfaceFontFlags.name="Supporting text outline"
  typography.args.interface.args.menuFontFlags.name="Context menu outline"
  typography.args.bubbles = group("Chat bubbles", 6, {
    enabled=field("styleBubbleFonts","toggle","Style native bubble text",1,{width="full"}),
    font=config.CreateFontOption("bubbleFont",2),
    outline=config.CreateFontOutlineOption("bubbleFontFlags",3),
    size=field("bubbleFontSize","range","Font size",4,{min=8,max=32,step=1}),
    scope=explain("The game still controls where bubbles appear. Restricted bubbles keep their original text style.",0),
  })
  local function addFontReset(args, name, key, order, option)
    option = option or args[key]
    option.hidden = option.hidden or inherited
    args[name] = {type="execute", name="Use shared font", order=order,
      hidden=function() return option.hidden() or not hasFace(key) end,
      func=function() Core.db.profile[key]=""; refresh() end}
  end
  addFontReset(messageStyle.args,"inherit","messageFont",1.01)
  addFontReset(input.args,"inherit","editBoxFont",1.01)
  addFontReset(typography.args.interface.args,"interfaceInherit","interfaceFont",1.01)
  addFontReset(typography.args.interface.args,"menuInherit","menuFont",3.01)
  local function customBubbleOption(key,kind,name,order,extra)
    local option={type=kind,name=name,order=order,
      hidden=function()return not fonts:BubbleOwner()end,
      get=function()local owner,cfg=fonts:BubbleOwner();local defaults=owner and owner.Defaults and owner.Defaults();return cfg and (cfg[key] or defaults and defaults[key])end,
      set=function(_,value)fonts:SetExternalBubbleSetting(key,value)end}
    for k,v in pairs(extra or {})do option[k]=v end
    return option
  end
  local bubbleOptions=typography.args.bubbles.args
  bubbleOptions.external=explain("Changes here apply to Ellesmere bubbles. Your settings for game bubbles are saved.",5)
  bubbleOptions.external.hidden=function()return not fonts:BubbleOwner()end
  bubbleOptions.externalFont=customBubbleOption("font","select","Ellesmere bubble font",6,{values=function()return fonts:ExternalBubbleFonts()end})
  bubbleOptions.externalSize=customBubbleOption("fontSize","range","Ellesmere bubble size",7,{min=8,max=32,step=1})
  bubbleOptions.externalOutline=customBubbleOption("outline","select","Ellesmere bubble outline",8,
    {values={__global="Inherit Ellesmere outline",none="None",outline="Outline",thick="Thick outline"}})
  bubbleOptions.enabled.hidden = function() return not not fonts:BubbleOwner() end
  bubbleOptions.scope.hidden = bubbleOptions.enabled.hidden
  local function hideNativeBubbleStyle()
    return fonts:BubbleOwner() ~= nil or not Core.db.profile.styleBubbleFonts
  end
  bubbleOptions.outline.hidden, bubbleOptions.size.hidden = hideNativeBubbleStyle, hideNativeBubbleStyle
  bubbleOptions.font.hidden = function() return hideNativeBubbleStyle() or inherited() end
  addFontReset(bubbleOptions, "inherit", "bubbleFont", 2.01, bubbleOptions.font)
  self:AddDisclosure(typography.args, "details", 2, "Text options…", "Hide text options",
    {"message", "editor", "interface", "bubbles"}, customFaces)
  local surfaces = group("Frames and colors", 3, {
    chatBackgroundColor = message.chatBackgroundColor,
    accents = group("Unread messages and edge fades", 3.5, take(message, { "unreadMessageBackgroundColor", "unreadMessageSeparatorColor"})),
    editor = group("Typing area", 4, take(editor, {"editBoxBackgroundColor", "editBoxMessageSeparatorColor"})),

    windowFrameStyle=field("windowFrameStyle","select","Frame style",1,{
      values={inherit="Automatic",current="Sunder neutral",bronze="Aged bronze"},
      desc="Automatic uses Sunder neutral unless Ellesmere uses the Forever look on the UI, damage meter or minimap. Then it uses Aged bronze.",
      set=function(_,value)
        Core.db.profile.windowFrameStyle=value
        Core:Dispatch(Constants.ACTIONS.UpdateConfig("windowFrameStyle"))
      end}),
    active={type="description",order=1.2,arg="liveDescription",name=function()
      local style=Core.Components.WindowManager:FrameStyle()
      if style~="bronze" then return "Active frame: Sunder neutral" end
      if Core.db.profile.windowFrameStyle=="bronze" then return "Active frame: Aged bronze" end
      return "Active frame: Aged bronze, following Ellesmere Forever"
    end},
    bodyPadding={type="range",name="Content padding",order=1.1,min=0,max=32,step=1,
      desc="Space around messages, people lists and notifications. The default is 8 pixels.",
      get=function()return Core.db.profile.bodyPadding end,
      set=function(_,value)Core.db.profile.bodyPadding=value;Core:Dispatch(Constants.ACTIONS.UpdateConfig("bodyPadding"))end},
  })
  message.chatBackgroundColor = nil
  local surface = surfaces.args
  local colors = take(whispers.args.display.args, {"distinguishReplies", "replyColor"})
  surface.distinguishReplies, surface.replyColor = colors.distinguishReplies, colors.replyColor
  surface.chatBackgroundColor.name, surface.chatBackgroundColor.order = "Chat background", 2
  surface.distinguishReplies.name, surface.distinguishReplies.order = "Tint my messages", 2.1
  surface.replyColor.order = 2.2
  surface.replyColor.hidden = function() return not Core.db.profile.whispers.distinguishReplies end
  local whisperSurfaces = whispers.args.visibility.args.appearance
  whisperSurfaces.hidden = sharedWindows
  whisperSurfaces.args.blend = {type = "toggle", name = "Use shared edge fades", order = 0,
    desc = "Apply the shared left/right fade distances to Whispers and custom-group message backgrounds. Text, icons and controls keep their opacity.",
    get = function () return Core:GetModule("Whispers"):UsesChatAppearance() or Core.db.profile.whispers.hubUseChatFade end,
    set = function (_, value) Core.db.profile.whispers.hubUseChatFade = value; Core:GetModule("Whispers"):RefreshHubStyle() end}
  whisperSurfaces.name, whisperSurfaces.order = "Whisper background and border", 1
  windows.args.surfaces = whisperSurfaces
  local fading = take(general, {"backgroundFadeLeftPercent", "backgroundFadeRightPercent"})
  for key, option in pairs(fading) do surfaces.args.accents.args[key] = option end
  if not next(general) then chat.args.general.args.section2 = nil end
  self:AddDisclosure(surfaces.args, "details", 3, "More colors and fades…", "Hide colors and fades", {"accents", "editor"})
  local minimums = chat.args.general.args.section3.args
  minimums.minimumWidth = field("windowMinWidth","range","Minimum window width",4.6,{min=Core.Components.WindowManager.MINIMUM_WIDTH_FLOOR,max=1200,step=10,desc="Shared lower width limit for every chat window. Content may require more space."})
  minimums.minimumHeight = field("windowMinHeight","range","Minimum window height",4.7,{min=Core.Components.WindowManager.MINIMUM_HEIGHT_FLOOR,max=800,step=10,desc="Shared lower height limit for expanded chat windows."})
  chat.args.messages.args.section1.name = "Content & timestamps"
  chat.args.tabs.args.appearance.name = "Tab behavior"
  chat.args.editBox.args.section1.name = "Editor behavior"
  whispers.args.appearance = nil
  whispers.args.visibility.args.appearance = nil
  return {type = "group", name = "Appearance", order = 5, args = {
    preview = {type="description", name="Chat preview", order=0, arg="chatPreview", dialogControl="SunderChatPreview", width="full"},
    typography = typography, surfaces = surfaces, windows = windows,
  }}
end
