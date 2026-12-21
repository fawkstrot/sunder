local Core, Constants = unpack(select(2, ...))
Core.AppearanceWhisperKeys = {"headerFont", "headerFontFlags", "headerFontSize", "tabFontSize", "toolbarIconSize",
  "headerPadding", "toolbarSpacing", "conversationTabWidth", "conversationTabHeight", "tabPadding",
  "hubBackgroundColor", "hubBackgroundOpacity", "hubHeaderOpacity", "hubBorderOpacity", "hubUseChatFade", "hubMatchChat", "singleRowHeader", "conversationLayout", "conversationListRatio",
  "distinguishReplies", "replyColor", "replyMarker", "timestamps", "timestampFormat"}
local function group(name, order, args)
  return {type = "group", name = name, order = order, args = args or {}}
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
  windows.name, windows.order = "Whisper windows", 4
  windows.args.follow = {type = "toggle", name = "Match shared chat styling", order = 0.2, width = "full",
    desc = "Use the shared chat appearance for Whispers and custom groups.",
    get = function () return Core:GetModule("Whispers"):UsesChatAppearance() end,
    set = function (_, value) Core.db.profile.whispers.hubMatchChat = value; Core:GetModule("Whispers"):ApplySettings(false, "hubMatchChat") end}
  for key, option in pairs(windows.args) do
    if key ~= "follow" and option.type ~= "description" and option.type ~= "header" then
      option.disabled = function () return Core:GetModule("Whispers"):UsesChatAppearance() end
    end
  end
  windows.args.layout = {type = "select", name = "Conversation layout", order = 0.15, width = "full",
    values = {list = "People list and transcript", tabs = "Conversation tabs"},
    desc = "Choose how to select a conversation in Whispers and custom groups.",
    get = function () return Core.db.profile.whispers.conversationLayout or "list" end,
    set = function (_, value) Core.db.profile.whispers.conversationLayout = value; Core:GetModule("Whispers"):ApplySettings(false, "conversationLayout") end}
  local text = group("Chat & conversation text", 1, take(message,
    {"messageFont", "messageFontFlags", "messageFontSize", "messageLeading", "messageLinePadding"}))
  text.inline = true
  local input = group("Typing / editor", 3, take(editor, {"editBoxFont", "editBoxFontFlags", "editBoxFontSize", "editBoxVerticalPadding"})); input.inline = true
  local typography = group("Typography", 1, {
    text = text, editor = input,
  })
  local config = Core:GetModule("Config")
  typography.args.cascade = group("Font inheritance", 0.1, {
    follow = field("followEllesmereFont", "toggle", "Inherit Ellesmere font", 1, {width="full",
      desc="Use Ellesmere's global font even when its Sunder skin is off. Turn off to use Sunder's saved fonts. Sizes and outlines remain controlled here."}),
    fallback = config.CreateFontOption("font", 2),
    source = {type="description", order=3, name=function()
      local fonts=Core:GetModule("Fonts")
      local _, source=fonts:ResolvePath()
      local name=source=="Sunder" and Core.db.profile.font or "Global font"
      if source=="Ellesmere" and _G.EllesmereUI and _G.EllesmereUI.GetFontName then
        local ok,value=pcall(_G.EllesmereUI.GetFontName)
        if ok and type(value)=="string" then name=value end
      elseif source=="Game" then name="Native font" end
      return "Current shared font: "..source.." — "..name..". Role-specific fonts below are fallbacks while inheritance is active."
    end},
  })
  typography.args.cascade.args.fallback.name="Sunder fallback font"
  typography.args.interface = group("Menus & supporting text", 5, {
    interfaceFont=config.CreateFontOption("interfaceFont",1),
    interfaceFontFlags=config.CreateFontOutlineOption("interfaceFontFlags",2),
    menuFont=config.CreateFontOption("menuFont",3),
    menuFontFlags=config.CreateFontOutlineOption("menuFontFlags",4),
  })
  typography.args.interface.args.interfaceFont.name="Supporting text font"
  typography.args.interface.args.menuFont.name="Context menu font"
  typography.args.bubbles = group("Chat bubbles", 6, {
    enabled=field("styleBubbleFonts","toggle","Style native bubble text",1,{width="full"}),
    font=config.CreateFontOption("bubbleFont",2),
    outline=config.CreateFontOutlineOption("bubbleFontFlags",3),
    size=field("bubbleFontSize","range","Font size",4,{min=8,max=32,step=1}),
    scope=explain("Styles accessible native overhead bubbles without changing which channels show bubbles. Restricted instance bubbles remain native. When Ellesmere's custom bubbles are enabled, their own font, size and outline settings take priority.",0),
  })
  local function inheritButton(key, order)
    return {type="execute",name="Use Sunder fallback",order=order,
      desc="Clear this role's saved font choice. It will follow the shared fallback whenever Ellesmere inheritance is unavailable or off.",
      func=function()Core.db.profile[key]="";refresh()end}
  end
  text.args.inherit=inheritButton("messageFont",1.01)
  input.args.inherit=inheritButton("editBoxFont",1.01)
  typography.args.interface.args.interfaceInherit=inheritButton("interfaceFont",1.01)
  typography.args.interface.args.menuInherit=inheritButton("menuFont",3.01)
  typography.args.bubbles.args.inherit=inheritButton("bubbleFont",2.01)
  local fonts = Core:GetModule("Fonts")
  local function customBubbleOption(key,kind,name,order,extra)
    local option={type=kind,name=name,order=order,
      hidden=function()return not fonts:BubbleOwner()end,
      get=function()local owner,cfg=fonts:BubbleOwner();local defaults=owner and owner.Defaults and owner.Defaults();return cfg and (cfg[key] or defaults and defaults[key])end,
      set=function(_,value)fonts:SetExternalBubbleSetting(key,value)end}
    for k,v in pairs(extra or {})do option[k]=v end
    return option
  end
  local bubbleOptions=typography.args.bubbles.args
  bubbleOptions.external=explain("Ellesmere custom bubbles are active. The controls below edit that renderer's existing settings; Sunder's native-bubble preferences are retained for fallback.",5)
  bubbleOptions.external.hidden=function()return not fonts:BubbleOwner()end
  bubbleOptions.externalFont=customBubbleOption("font","select","Ellesmere bubble font",6,{values=function()return fonts:ExternalBubbleFonts()end})
  bubbleOptions.externalSize=customBubbleOption("fontSize","range","Ellesmere bubble size",7,{min=8,max=32,step=1})
  bubbleOptions.externalOutline=customBubbleOption("outline","select","Ellesmere bubble outline",8,
    {values={__global="Inherit Ellesmere outline",none="None",outline="Outline",thick="Thick outline"}})
  for _,key in ipairs({"enabled","font","outline","size","inherit"})do
    bubbleOptions[key].disabled=function()return fonts:BubbleOwner() and true or false end
  end
  local surfaces = group("Frames & colors", 3, {
    chat = group("Message colors and backgrounds", 2, take(message, {"chatBackgroundColor", "unreadMessageBackgroundColor", "unreadMessageSeparatorColor"})),
    editor = group("Editor surfaces", 4, take(editor, {"editBoxBackgroundColor", "editBoxMessageSeparatorColor"})),
  })
  local messageColors = take(whispers.args.display.args, {"distinguishReplies", "replyColor"})
  for key, option in pairs(messageColors) do surfaces.args.chat.args[key] = option end
  surfaces.args.chat.args.distinguishReplies.name = "Tint my messages"
  windows.args.text = group("Conversation text", 6, take(whispers.args.display.args,
    {"replyMarker", "timestamps", "timestampFormat"}))
  windows.args.text.inline = true
  surfaces.args.frame = group("Window frame", 0.5, {
    windowFrameStyle=field("windowFrameStyle","select","Frame style",1,{
      values={inherit="Follow Ellesmere",current="Sunder neutral",bronze="Aged bronze"},
      desc="Follow Ellesmere uses Aged bronze for the Forever look, including mixed setups where the damage meter or minimap uses Forever. Sunder neutral is the fallback.",
      set=function(_,value)
        Core.db.profile.windowFrameStyle=value
        Core:Dispatch(Constants.ACTIONS.UpdateConfig("windowFrameStyle"))
      end}),
    active={type="description",order=2,arg="liveDescription",name=function()
      local style=Core.Components.WindowManager:FrameStyle()
      if style~="bronze" then return "Active frame: Sunder neutral" end
      if Core.db.profile.windowFrameStyle=="bronze" then return "Active frame: Aged bronze" end
      return "Active frame: Aged bronze, following Ellesmere Forever"
    end},
  })
  surfaces.args.viewport=group("Shared content spacing",2.5,{
    intro=explain("One inset for message bodies, Whispers people lists, samples and notification text. Headers and small toolbar controls retain their compact spacing.",0),
    bodyPadding={type="range",name="Content padding",order=1,min=0,max=32,step=1,
      desc="Distance from content edges in pixels. Default: 8 px. Applies across every chat window.",
      get=function()return Core.db.profile.bodyPadding end,
      set=function(_,value)Core.db.profile.bodyPadding=value;Core:Dispatch(Constants.ACTIONS.UpdateConfig("bodyPadding"))end},
  })
  local whisperSurfaces = whispers.args.visibility.args.appearance
  for _, option in pairs(whisperSurfaces.args) do
    option.disabled = function () return Core:GetModule("Whispers"):UsesChatAppearance() end
  end
  whisperSurfaces.args.blend = {type = "toggle", name = "Use shared edge fades", order = 0,
    desc = "Apply the shared left/right fade distances to Whispers and custom-group message backgrounds. Text, icons and controls keep their opacity.",
    get = function () return Core:GetModule("Whispers"):UsesChatAppearance() or Core.db.profile.whispers.hubUseChatFade end,
    disabled = function () return Core:GetModule("Whispers"):UsesChatAppearance() end,
    set = function (_, value) Core.db.profile.whispers.hubUseChatFade = value; Core:GetModule("Whispers"):RefreshHubStyle() end}
  whisperSurfaces.name, whisperSurfaces.order = "Custom surfaces", 5
  windows.args.surfaces = whisperSurfaces
  local fading = take(general, {"backgroundFadeLeftPercent", "backgroundFadeRightPercent"})
  for key, option in pairs(fading) do surfaces.args.chat.args[key] = option end
  if not next(general) then chat.args.general.args.section2 = nil end
  for _, section in pairs(surfaces.args) do if section.type == "group" then section.inline = true end end
  local minimums = chat.args.general.args.section3.args
  minimums.minimumWidth = field("windowMinWidth","range","Minimum window width",4.6,{min=Core.Components.WindowManager.MINIMUM_WIDTH_FLOOR,max=1200,step=10,desc="Shared lower width limit for every chat window. Content may require more space."})
  minimums.minimumHeight = field("windowMinHeight","range","Minimum window height",4.7,{min=Core.Components.WindowManager.MINIMUM_HEIGHT_FLOOR,max=800,step=10,desc="Shared lower height limit for expanded chat windows."})
  chat.args.messages.args.section1.name = "Content & timestamps"
  chat.args.tabs.args.appearance.name = "Tab behavior"
  chat.args.editBox.args.section1.name = "Editor behavior"
  whispers.args.appearance = nil
  whispers.args.visibility.args.appearance = {type = "execute", name = "Whispers appearance settings", order = 0.1,
    func = function () Core:GetModule("Config"):OpenSettings("appearance", "windows") end}
  return {type = "group", name = "Appearance", order = 5, childGroups = "tab",
    args = {typography = typography, surfaces = surfaces, windows = windows}}
end
