local Core, Constants = unpack(select(2, ...))
local C = Core:GetModule("Config")

-- AceConsole uses the receiver's name as the player-visible prefix.
local consolePrint = C.Print
function C:Print(...)
  return consolePrint(Core, ...)
end

local AceConfig = Core.Libs.AceConfig
local AceConfigDialog = Core.Libs.AceConfigDialog
local AceGUI = Core.Libs.AceGUI
local L = function(text) return Core:Localize(text) end

local CURRENT_SETTINGS_VERSION = 9

local OpenNews = Constants.ACTIONS.OpenNews
local LockMover = Constants.ACTIONS.LockMover
local RefreshConfig = Constants.ACTIONS.RefreshConfig
local UnlockMover = Constants.ACTIONS.UnlockMover
local UpdateConfig = Constants.ACTIONS.UpdateConfig

local SAVE_FRAME_POSITION = Constants.EVENTS.SAVE_FRAME_POSITION

local SettingsValues = {
  maxCombatLogBarOffset = 500,
  maxTextLeftPadding = 100,
  maxEditBoxVerticalPadding = 2,
  anchors = {
    TOPLEFT = L("Top left"),
    TOPRIGHT = L("Top right"),
    BOTTOMLEFT = L("Bottom left"),
    BOTTOMRIGHT = L("Bottom right"),
  },
  fontFlags = {
    [""] = L("None"),
    OUTLINE = L("Outline"),
    ["OUTLINE, MONOCHROME"] = L("Outline Monochrome"),
    SHADOW = L("Shadow"),
    SHADOWOUTLINE = L("Shadow Outline"),
    SHADOWTHICKOUTLINE = L("Shadow Thick"),
  },
  combatLogBarPositions = {
    ABOVE = L("Above tabs"),
    BELOW = L("Below tabs"),
    HIDDEN = L("Hidden"),
  },
  timestampFormats = {
    ["[%H:%M]"] = "24-hour [23:59]",
    ["[%H:%M:%S]"] = "24-hour [23:59:59]",
    ["[%I:%M %p]"] = "12-hour [11:59 PM]",
    ["[%I:%M:%S %p]"] = "12-hour [11:59:59 PM]",
  },
  easingValues = {
    Linear = L("Linear"),
    InCubic = L("Ease in"),
    OutCubic = L("Ease out"),
    InOutCubic = L("Ease in/out"),
    OutBack = L("Overshoot"),
    OutBounce = L("Bounce"),
    OutElastic = L("Elastic"),
  },
  easingSorting = {
    "Linear",
    "InCubic",
    "OutCubic",
    "InOutCubic",
    "OutBack",
    "OutBounce",
    "OutElastic",
  },
}

C.SettingsValues = SettingsValues
C.Pages = {}

local MAX_COMBAT_LOG_BAR_OFFSET = SettingsValues.maxCombatLogBarOffset
local MAX_TEXT_LEFT_PADDING = SettingsValues.maxTextLeftPadding
local MAX_EDIT_BOX_VERTICAL_PADDING = SettingsValues.maxEditBoxVerticalPadding
local COMBAT_LOG_BAR_POSITIONS = SettingsValues.combatLogBarPositions
local TIMESTAMP_FORMATS = SettingsValues.timestampFormats
local EASING_VALUES = SettingsValues.easingValues

function C.IsEditingLayout()
  return not not (Core.sunderMoverUnlocked or Core.sunderEllesmereEditing)
end

local FINISH_IN_ELLESMERE = "Finish editing the layout in Ellesmere Edit UI."
local function layoutProblem()
  if Core.sunderEllesmereEditing and type(_G.EllesmereUI and _G.EllesmereUI.ToggleUnlockMode) ~= "function" then
    return FINISH_IN_ELLESMERE
  end
end

local function toggleMover()
  -- Never open a second editor over an active Ellesmere session.
  if Core.sunderEllesmereEditing then
    local api = _G.EllesmereUI
    if layoutProblem() or not pcall(api.ToggleUnlockMode, api) then C:Print(L(FINISH_IN_ELLESMERE)) end
    return
  end
  if Core.sunderMoverUnlocked then
    Core:Dispatch(LockMover())
  else
    Core:Dispatch(UnlockMover())
  end
end

local function getTimestampFrameOptions()
  local frames = {}
  for index = 1, (_G.NUM_CHAT_WINDOWS or 10) do
    local name, _, _, _, _, _, shown = _G.FCF_GetChatWindowInfo(index)
    local chatFrame = _G["ChatFrame"..index]
    if chatFrame and (shown or chatFrame.isDocked) and not chatFrame.isTemporary and name and name ~= "" then
      frames["ChatFrame"..index] = name
    end
  end
  return frames
end


C.GetTimestampFrameOptions = getTimestampFrameOptions

local function disableBuiltinTimestamps()
  local getCVar = _G.C_CVar and _G.C_CVar.GetCVar or _G.GetCVar
  local setCVar = _G.C_CVar and _G.C_CVar.SetCVar or _G.SetCVar
  if getCVar and setCVar and getCVar("showTimestamps") ~= "none" then
    setCVar("showTimestamps", "none")
  end
  _G.CHAT_TIMESTAMP_FORMAT = nil
end


C.DisableBuiltinTimestamps = disableBuiltinTimestamps

local function clampColorChannel(value, fallback)
  return math.max(0, math.min(1, tonumber(value) or fallback))
end

local function normalizeColor(color, defaults, legacyOpacity)
  color = type(color) == "table" and color or {}
  return {
    r = clampColorChannel(color.r, defaults.r),
    g = clampColorChannel(color.g, defaults.g),
    b = clampColorChannel(color.b, defaults.b),
    a = clampColorChannel(color.a, legacyOpacity or defaults.a),
  }
end

local function normalizeBackgroundColors()
  local profile = Core.db.profile
  local defaults = Core.defaults.profile
  local chatColor = rawget(profile, "chatBackgroundColor")
  local editBoxColor = rawget(profile, "editBoxBackgroundColor")
  local legacyTabSeparator = rawget(profile, "tabMessageSeparator")
  local legacyEditBoxSeparator = rawget(profile, "editBoxMessageSeparator")

  profile.headerBackgroundColor = normalizeColor(
    rawget(profile, "headerBackgroundColor"),
    defaults.headerBackgroundColor
  )
  profile.chatBackgroundColor = normalizeColor(
    chatColor,
    defaults.chatBackgroundColor,
    chatColor == nil and tonumber(rawget(profile, "chatBackgroundOpacity")) or nil
  )
  profile.editBoxBackgroundColor = normalizeColor(
    editBoxColor,
    defaults.editBoxBackgroundColor,
    editBoxColor == nil and tonumber(rawget(profile, "editBoxBackgroundOpacity")) or nil
  )
  profile.tabMessageSeparatorColor = normalizeColor(
    rawget(profile, "tabMessageSeparatorColor"),
    defaults.tabMessageSeparatorColor,
    type(legacyTabSeparator) == "boolean" and (legacyTabSeparator and 0.65 or 0) or nil
  )
  profile.editBoxMessageSeparatorColor = normalizeColor(
    rawget(profile, "editBoxMessageSeparatorColor"),
    defaults.editBoxMessageSeparatorColor,
    type(legacyEditBoxSeparator) == "boolean" and (legacyEditBoxSeparator and 0.65 or 0) or nil
  )
  profile.unreadMessageSeparatorColor = normalizeColor(
    rawget(profile, "unreadMessageSeparatorColor"),
    defaults.unreadMessageSeparatorColor
  )
  profile.unreadMessageBackgroundColor = normalizeColor(
    rawget(profile, "unreadMessageBackgroundColor"),
    defaults.unreadMessageBackgroundColor
  )
  profile.chatBackgroundOpacity = nil
  profile.messageTopShadowColor = nil
  profile.messageBottomShadowColor = nil
  profile.unreadMessageShadow = nil
  profile.editBoxBackgroundOpacity = nil
  profile.tabMessageSeparator = nil
  profile.editBoxMessageSeparator = nil
end

local function migrateSettings()
  local profile = Core.db.profile
  local version = tonumber(rawget(profile, "settingsVersion")) or 0
  if version < 1 and rawget(profile, "tabHoverHighlightStrength") == 0.15 then
    profile.tabHoverHighlightStrength = nil
  end
  if version < 3 and rawget(profile, "editBoxVerticalPadding") == 0.35 then
    profile.editBoxVerticalPadding = nil
  end
  if version < 4 then
    profile.dynamicEditBox = nil
  end
  if version < 5 then
    profile.tabHoverHighlightStrength = nil
    profile.combatLogHoverHighlightStrength = nil
  end
  if version < 6 then
    local color = rawget(profile, "unreadMessageSeparatorColor")
    if type(color) == "table" and color.r == 0.8745 and color.g == 0.7294 and color.b == 0.4118 and color.a == 0.65 then
      color.a = 0
    end
  end
  if version < 7 then
    local editBoxAnchor = rawget(profile, "editBoxAnchor")
    if type(editBoxAnchor) == "table" and rawget(editBoxAnchor, "yOfs") == 0 then
      editBoxAnchor.yOfs = nil
    end
  end
  profile.settingsVersion = CURRENT_SETTINGS_VERSION
  if version < 8 then
    profile.bodyPadding = tonumber(rawget(profile,"bodyPadding")) or 8
  end
  -- Adopt the tighter default once; later explicit choices of 12 remain valid.
  if version < 9 and tonumber(rawget(profile, "bodyPadding")) == 12 then
    profile.bodyPadding = 8
  end
  -- Retired per-chat insets and top shade have no active rendering path.
  profile.messagePaddingLeft,profile.messagePaddingRight,profile.messagePaddingBottom=nil,nil,nil
  profile.chatTopShadeHeight,profile.chatTopShadeOpacity=nil,nil
  profile.tabMessageSpacing=nil

end

local function normalizeFrameHeight()
  local height = tonumber(Core.db.profile.frameHeight) or Core.defaults.profile.frameHeight
  Core.db.profile.frameWidth,Core.db.profile.frameHeight=Core.Components.WindowManager:ClampWindowSize(Core.db.profile.frameWidth,math.floor(height))
end

local function normalizeTextLeftPadding()
  local padding = tonumber(Core.db.profile.textLeftPadding) or Core.defaults.profile.textLeftPadding
  Core.db.profile.textLeftPadding = math.max(0, math.min(MAX_TEXT_LEFT_PADDING, math.floor(padding)))
end

local function normalizeEditBox()
  local padding = tonumber(Core.db.profile.editBoxVerticalPadding) or
    Core.defaults.profile.editBoxVerticalPadding
  Core.db.profile.editBoxVerticalPadding = math.max(
    0,
    math.min(MAX_EDIT_BOX_VERTICAL_PADDING, padding)
  )
end

local function normalizeCombatLogBar()
  local profile = Core.db.profile
  local defaults = Core.defaults.profile
  profile.combatLogHidden = not not profile.combatLogHidden
  if COMBAT_LOG_BAR_POSITIONS[profile.combatLogBarPosition] == nil then
    profile.combatLogBarPosition = defaults.combatLogBarPosition
  end

  local xOffset = tonumber(profile.combatLogBarXOffset) or defaults.combatLogBarXOffset
  local yOffset = tonumber(profile.combatLogBarYOffset) or defaults.combatLogBarYOffset
  profile.combatLogBarXOffset = math.max(
    -MAX_COMBAT_LOG_BAR_OFFSET,
    math.min(MAX_COMBAT_LOG_BAR_OFFSET, math.floor(xOffset))
  )
  profile.combatLogBarYOffset = math.max(
    -MAX_COMBAT_LOG_BAR_OFFSET,
    math.min(MAX_COMBAT_LOG_BAR_OFFSET, math.floor(yOffset))
  )
end

local function normalizeTimestamps()
  local profile = Core.db.profile
  local defaults = Core.defaults.profile
  -- One-time application of the requested all-chat default. Subsequent off
  -- choices survive normalization, reload and profile changes.
  if not profile.timestampAllWindowsPolicyVersion then
    profile.timestampsEnabled=true
    profile.timestampAllWindows=true
    profile.timestampAllWindowsPolicyVersion=1
  end
  profile.timestampsEnabled = not not profile.timestampsEnabled
  profile.timestampColorEnabled = not not profile.timestampColorEnabled
  if TIMESTAMP_FORMATS[profile.timestampFormat] == nil then
    profile.timestampFormat = defaults.timestampFormat
  end
  profile.timestampColor = normalizeColor(profile.timestampColor, defaults.timestampColor)
  if type(profile.timestampFrames) ~= "table" then
    profile.timestampFrames = {}
    for frameName in pairs(getTimestampFrameOptions()) do
      profile.timestampFrames[frameName] = true
    end
  end
end

local function normalizeBackgroundFades()
  Core:GetModule("ProfileTransfer"):NormalizeBackgroundFades(Core.db.profile, Core.defaults.profile)
end

local function normalizeAnimationEasings()
  local profile = Core.db.profile
  local defaults = Core.defaults.profile
  local function normalize(easing, defaultEasing)
    if easing == "InSine" then
      return "InCubic"
    end
    return EASING_VALUES[easing] and easing or defaultEasing
  end

  profile.chatFadeEasing = normalize(profile.chatFadeEasing, defaults.chatFadeEasing)
  profile.chatSlideInEasing = normalize(profile.chatSlideInEasing, defaults.chatSlideInEasing)
  profile.editBoxEasing = normalize(profile.editBoxEasing, defaults.editBoxEasing)
  local backgroundEasing = rawget(profile, "editBoxBackgroundEasing") or profile.editBoxEasing
  profile.editBoxBackgroundEasing = normalize(backgroundEasing, defaults.editBoxBackgroundEasing)
end

local function normalizeSettings()
  migrateSettings()
  normalizeBackgroundColors()
  normalizeBackgroundFades()
  normalizeFrameHeight()
  normalizeTextLeftPadding()
  normalizeEditBox()
  normalizeCombatLogBar()
  normalizeTimestamps()
  normalizeAnimationEasings()
  if Core.db.profile.timestampsEnabled then
    disableBuiltinTimestamps()
  end
end


local function getChatOptions()
  local tabs = C.Pages.tabs()
  local general = C.Pages.general()
  local messages = C.Pages.messages()
  local combatLog = C.Pages.combatLog()
  local visibility, fades = messages.args.section2, messages.args.section3
  local alwaysVisible = general.args.section2.args.chatAlwaysVisible
  general.args.section2.args.chatAlwaysVisible = nil
  messages.args.section2, messages.args.section3 = nil, nil
  alwaysVisible.name = "Keep native chat visible"
  alwaysVisible.desc = "Keep chat tabs and messages visible, including Combat Log messages."
  alwaysVisible.order = 1
  visibility.args.chatAlwaysVisible = alwaysVisible
  combatLog.order = 6
  return {
    name = "Sunder",
    handler = C,
    type = "group",
    args = {
      general = general,
      tabs = tabs,
      editBox = C.Pages.editBox(),
      messages = messages,
      fading = {type = "group", name = "Message fading", order = 5, args = {
        intro = {type = "description", order = 0, name = "Turn off idle dimming for a native chat window to let individual messages fade. Combat Log also uses the visibility switch and fade timer."},
        visibility = visibility,
        animation = fades,
      }},
      combatLog = combatLog,
    },
  }
end

-- Highlight changes reapply the Button's font, including its alignment.
-- Share two private copies so a pointer move never shifts the caption.
local navigationHeading, navigationText
local function navigationFont(name, source)
  local font = CreateFont(name)
  font:CopyFontObject(source)
  font:SetJustifyH("LEFT")
  return font
end

-- A complete label needs no duplicate floating over nearby choices. Keep
-- descriptions, disabled reasons and clipped labels on actions, disclosures and the tree.
function Core:HideRepeatedOptionTitle(button, label)
  local tip = AceConfigDialog.tooltip
  if tip and tip.GetOwner and tip.NumLines and tip:GetOwner() == button
      and tip:NumLines() == 1 and label.IsTruncated and label:IsTruncated() == false then
    tip:Hide()
  end
end

-- AceConfig supplies the same tooltip callback on both kinds of navigation.
local function quietNavigation(widget, event)
  local enter = widget.events[event]
  if not enter then return end
  widget:SetCallback(event, function(self, key, value, button)
    enter(self, key, value, button)
    Core:HideRepeatedOptionTitle(button, button.Text or button.text)
  end)
end

-- Ace disables the selected tab and reapplies a small font on both
-- selection and resize. Keep its native layout and disabled colors.
local function styleTabs(group)
  if group.type ~= "TabGroup" then return end
  local saved, release = {}, group.OnRelease
  local function update(tab)
    tab:SetDisabledFontObject(tab.disabled and _G.GameFontDisable or _G.GameFontHighlight)
  end
  for _, tab in ipairs(group.tabs) do
    local state = {normal=tab:GetNormalFontObject(), hover=tab:GetHighlightFontObject(),
      off=tab:GetDisabledFontObject(), select=tab.SetSelected, disable=tab.SetDisabled}
    saved[tab] = state
    tab:SetNormalFontObject(_G.GameFontNormal)
    tab:SetHighlightFontObject(_G.GameFontHighlight)
    function tab:SetSelected(value)
      state.select(self, value)
      update(self)
    end
    function tab:SetDisabled(value)
      state.disable(self, value)
      update(self)
    end
    update(tab)
  end
  quietNavigation(group, "OnTabEnter")
  function group:OnRelease()
    self.OnRelease = release
    for tab, state in pairs(saved) do
      tab.SetSelected, tab.SetDisabled = state.select, state.disable
      tab:SetNormalFontObject(state.normal)
      tab:SetHighlightFontObject(state.hover)
      tab:SetDisabledFontObject(state.off)
    end
    release(self)
  end
  -- SetTabs ran before Ace added the group. Remeasure and wrap at this width.
  group:BuildTabs()
end

-- AceConfig constructs TreeGroup directly, without a dialogControl option.
-- Only adapt instances in this host. Ace fires OnRelease before pooling.
local function styleNavigation(tree)
  if tree.type ~= "TreeGroup" or not tree.RefreshTree or not tree.buttons or not tree.OnRelease then return end
  navigationHeading = navigationHeading or navigationFont("SunderNavigationHeading", _G.GameFontNormal)
  navigationText = navigationText or navigationFont("SunderNavigationText", _G.GameFontHighlight)
  local refresh, release, original = tree.RefreshTree, tree.OnRelease, {}
  local function styleRows()
    for _, button in ipairs(tree.buttons) do
      if button.level and button.GetNormalFontObject and button.GetHighlightFontObject then
        local saved = original[button]
        if not saved or saved.level ~= button.level then
          original[button] = {level=button.level, align=button.text:GetJustifyH(),
            height=saved and saved.height or button.text:GetHeight(),
            normal=button:GetNormalFontObject(), hover=button:GetHighlightFontObject()}
        end
        button:SetNormalFontObject(button.level == 1 and navigationHeading or navigationText)
        button:SetHighlightFontObject(navigationText)
        button.text:SetJustifyH("LEFT")
        -- Ace assigned text at the small size and caps its label at 14.
        -- Remeasure after applying the font, inside the same 18-unit row.
        button.text:SetHeight(16)
        button.text:SetText(button.text:GetText())
      end
    end
  end
  function tree:RefreshTree(...)
    refresh(self, ...)
    styleRows()
  end
  -- AceConfig adds a separate tooltip even when TreeGroup disables its own.
  -- Keep help and clipped names. AceGUI clears this callback on release.
  quietNavigation(tree, "OnButtonEnter")
  -- The initial page already exists. Later selections replace it under this tree.
  local add, prior = tree.AddChild, rawget(tree, "AddChild")
  function tree:AddChild(page, ...)
    add(self, page, ...)
    styleTabs(page)
  end
  for _, page in ipairs(tree.children or {}) do styleTabs(page) end
  -- AceConfigDialog owns the OnRelease event for option cleanup. AceGUI
  -- then calls this instance's release method before returning it to the pool.
  function tree:OnRelease()
    self.RefreshTree, self.OnRelease, self.AddChild = refresh, release, prior
    for button, saved in pairs(original) do
      if saved.normal then button:SetNormalFontObject(saved.normal) end
      if saved.hover then button:SetHighlightFontObject(saved.hover) end
      button.text:SetJustifyH(saved.align)
      button.text:SetHeight(saved.height)
    end
    release(self)
  end
  styleRows()
end

local function bindNavigation(host)
  if not host.AddChild or not host.events or host.events.OnRelease then return end
  -- NotifyChange can replace the entire tree while keeping the host open.
  local add, prior = host.AddChild, rawget(host, "AddChild")
  function host:AddChild(child, ...)
    add(self, child, ...)
    styleNavigation(child)
  end
  host:SetCallback("OnRelease", function(self) self.AddChild = prior end)
  for _, child in ipairs(host.children) do styleNavigation(child) end
end

function C:RegisterBlizzardOptions()
  if self.blizzardOptions then return end

  if Settings and Settings.RegisterCanvasLayoutCategory then
    local panel = AceGUI:Create("BlizOptionsGroup")
    bindNavigation(panel)
    panel:SetName("Sunder")
    panel:SetTitle("Sunder")
    panel:SetUserData("appName", "Sunder")
    panel:SetCallback("OnShow", function () AceConfigDialog:Open("Sunder", panel) end)
    panel:SetCallback("OnHide", function () panel:ReleaseChildren() end)
    -- AceConfig uses this registry to refresh embedded settings after profile changes.
    AceConfigDialog.BlizOptions.Sunder = AceConfigDialog.BlizOptions.Sunder or {}
    AceConfigDialog.BlizOptions.Sunder.Sunder = panel
    local category = Settings.RegisterCanvasLayoutCategory(panel.frame, "Sunder")
    Settings.RegisterAddOnCategory(category)
    self.blizzardOptions = panel.frame
  else
    self.blizzardOptions = AceConfigDialog:AddToBlizOptions("Sunder", "Sunder")
  end
end

-- AceConfig range bounds must be numbers, not callbacks. Refresh the registered
-- table when shared geometry preferences or typography change.
function C:RefreshWindowSizeOptions()
  if self.options then self:WindowGeometryChanged() end
end

-- AceGUI clears the userdata table when a pooled widget is released. Keep
-- the pending work there and recheck ownership after any Enter/OK handling.
local refreshStandalone
local refreshOnBlur = {}
local function preserveEdit(widget, info, state)
  local box = widget.editbox
  if widget.button and widget.button:IsShown() then return true end
  if not box or not box:HasFocus() then return false end
  if state.valuesOnly or not box.HookScript then return true end

  local pending = info[refreshOnBlur] or {}
  pending.section = state.section
  pending.rebuild = pending.rebuild or state.rebuild
  info[refreshOnBlur] = pending
  if not box.sunderRefreshHook then
    box.sunderRefreshHook = true
    box:HookScript("OnEditFocusLost", function()
      local request = widget:GetUserDataTable()[refreshOnBlur]
      if not request then return end
      C_Timer.After(0, function()
        local current = widget:GetUserDataTable()
        if current[refreshOnBlur] ~= request then return end
        current[refreshOnBlur] = nil
        refreshStandalone(request)
        if request.visible and request.rebuild and not request.editing then
          Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
        end
      end)
    end)
  end
  return true
end

-- AceConfigDialog injects option metadata into pooled widgets. Walk the
-- current children at delivery time so no recycled controls are retained.
local function refreshPanel(widget, state)
  if not widget or (widget.frame and widget.frame.IsVisible and not widget.frame:IsVisible()) then return end
  local info = widget.GetUserDataTable and widget:GetUserDataTable()
  local option = info and info.option
  if state.section and option and info[1] == state.section then
    state.visible = true
    if option.arg == "liveDescription" and type(option.name) == "function" then
      widget:SetText(option.name(info))
    elseif option.arg == "openWindow" and type(option.name) == "function" and widget.SetCustomData then
      widget:SetText(option.name(info))
      widget:SetCustomData(option.arg)
    elseif option.type == "input" then
      if preserveEdit(widget, info, state) then state.editing = true end
    elseif option.type == "toggle" and widget.SetValue and type(option.get) == "function" then
      widget:SetValue(option.get(info))
    end
  elseif not state.section and option and option.arg == "windowDimension" then
    state.visible = true
    if option.type == "description" then
      widget:SetText(option.name(info))
    elseif option.type == "input" then
      -- AceGUI leaves its Accept button up for unsubmitted edits after blur.
      if preserveEdit(widget, info, state) then
        state.editing = true
      else
        widget:SetText(option.get(info))
      end
    end
  end
  if widget.children then
    for _, child in ipairs(widget.children) do refreshPanel(child, state) end
  end
end

function refreshStandalone(state)
  refreshPanel(AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames.Sunder, state)
  local panels = AceConfigDialog.BlizOptions and AceConfigDialog.BlizOptions.Sunder
  if panels then
    for _, panel in pairs(panels) do refreshPanel(panel, state) end
  end
end

-- Events can change a feature while its page is open. Update live captions
-- in place. Only refresh choices on that page and preserve outstanding edits.
function Core:RefreshFeatureOptions(section, valuesOnly)
  local state = {section=section, valuesOnly=valuesOnly, rebuild=not valuesOnly}
  refreshStandalone(state)
  if state.visible and not state.editing and state.rebuild then
    self.Libs.AceConfigRegistry:NotifyChange("Sunder")
  end
end

-- A grip or Edit UI update can affect several matched windows in one pass.
-- NotifyChange would rebuild the entire panel, dropping drafts.
function C:WindowGeometryChanged(structural)
  self.windowControlsChanged = self.windowControlsChanged or structural
  if self.geometryRefreshPending then return end
  self.geometryRefreshPending = true
  C_Timer.After(0, function ()
    self.geometryRefreshPending = nil
    local state, controlsChanged = {}, self.windowControlsChanged
    local mode = self.inspector and self.inspector.mode
    local rebuild = controlsChanged or mode=="match" or mode=="position"
    self.windowControlsChanged = nil
    state.rebuild = rebuild
    refreshStandalone(state)
    if rebuild and state.visible and (controlsChanged or not state.editing) then
      Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
    end
  end)
end

-- The help page, launcher and slash dispatcher use the same ordered commands.
local commands = {}
C.CommandGroups = {}
local function section(name)
  local group = {name = name}
  C.CommandGroups[#C.CommandGroups + 1] = group
  return function(key, label, run, unavailable)
    local action = {key = key, label = label, run = run, unavailable = unavailable}
    if unavailable then
      action.run = function()
        local problem = unavailable()
        if problem then C:Print(L(problem)); return false end
        return run()
      end
    end
    commands[key] = action
    group[#group + 1] = action
  end
end
local function settings(key)
  return function() C:OpenSettings(key) end
end
local function openParty() return Core:GetModule("PartyChat"):Open() end
local function whisperProblem()
  if not Core.db.profile.whispers.enabled then
    return "Open /sunder whispers and select “Enable whisper manager” under Conversations."
  end
end
local function favoritesProblem()
  local problem = whisperProblem()
  if problem then return problem end
  if not Core:GetModule("Whispers"):IsConversationList() then
    return "Open /sunder whispers and choose People list under Conversation layout to see favorites."
  end
end

local chat = section("Chat and conversations")
chat("messages", "Open Whispers", function() return Core:GetModule("Whispers"):OpenMessages() end, whisperProblem)
chat("favorites", "Show favorite contacts", function() return Core:GetModule("Whispers"):OpenFavoritesView() end, favoritesProblem)
chat("guild", "Open Guild Chat", function() return Core:GetModule("GuildChat"):Open() end)
chat("party", "Open Party Chat", openParty)
chat("raid", "Open Party Chat for your raid", openParty)
chat("trade", "Open Trade", function() return Core:GetModule("TradeChat"):Open() end, function()
  local trade = Core:GetModule("TradeChat", true)
  if not (trade and trade.Open and trade.IsRoomEnabled) then return "Unavailable" end
  if not trade:IsRoomEnabled() then return "Enable Trade under Chat > Trade." end
end)
chat("search", "Search all history", function() return Core:GetModule("ChatCopy"):ShowAllSearch() end)
chat("history", "Browse chat log", function() return Core.Components.ConversationLog:Open() end)
chat("practice", "Toggle chat practice", function() Core.Components.ChatPractice:Toggle() end)
chat("preview", "Preview sample whispers", function() Core:GetModule("Whispers"):StartPreview() end)
chat("demo", "Toggle sample messages in chat", function()
  local demo = Core:GetModule("Demo")
  demo:SetActive(not demo:IsActive())
end)

local tools = section("Items and activities")
tools("items", "Open Item Protection settings", settings("itemProtection"))
tools("protect", "Toggle protection for the item under the cursor", function() Core:GetModule("ItemProtection"):ToggleHovered() end)
tools("auctions", "Open Auctions", function() Core:GetModule("Auctions"):Open() end)
tools("auctions options", "Open auction settings", settings("auctions"))
tools("nameplates", "Open nameplate settings", settings("nameplates"))
tools("stuns", "Open Stun Meters settings", settings("stunMeters"))
commands["stuns options"] = commands.stuns
tools("stuns preview", "Preview abilities", function() Core:GetModule("StunMeters"):RunLayoutCommand("preview") end)
tools("stuns move", "Move the stack", function() Core:GetModule("StunMeters"):RunLayoutCommand("move") end)

local fishing = section("Fishing")
local function fish(key, label)
  local suffix = key == "" and "" or " "..key
  fishing("fish"..suffix, label, function() Core:GetModule("Fishing"):Command(key) end)
end
fish("", "Toggle Fishing Mode")
fish("on", "Enable Fishing Mode")
fish("off", "Disable Fishing Mode")
fish("status", "Check Fishing Mode")
fish("options", "Open fishing settings")
fish("key", "Set the fishing key, for example /sunder fish key SPACE")
fish("lure on", "Apply lures automatically")
fish("lure off", "Stop using lures")
fish("auto on", "Follow the equipped fishing pole")
fish("auto off", "Stop following the equipped pole")
fish("equipment", "Open the equipment manager")
fish("macro", "Create or update the Sunder Fish macro")

local setup = section("Settings and support")
setup("", "Open settings", settings())
setup("chat", "Open chat settings", settings("chat"))
setup("whispers", "Open Whispers settings", settings("whispers"))
setup("opacity", "Adjust chat window opacity", settings("visibility"))
setup("appearance", "Change fonts, frames and colors", settings("appearance"))
setup("lock", "Start or finish editing the chat layout", toggleMover, layoutProblem)
setup("minimap", "Show or hide the minimap button", function()
  Core:GetModule("Minimap"):SetHidden(not Core.db.global.minimap.hide)
end)
setup("news", "Open version history", function() Core:Dispatch(OpenNews()) end)
setup("debug", "Open a copyable layout report", function() C:OnDebugCommand() end)
setup("debug 3", "Capture the layout after three seconds", function() C_Timer.After(3, commands.debug.run) end)

function C:CommandAction(key)
  return commands[key]
end

-- Layout tools may be disabled even when the feature has stopped listening
-- for gameplay events. Check the open page after combat handlers run.
function C:CombatAvailabilityChanged()
  C_Timer.After(0, function()
    Core:RefreshFeatureOptions("stunMeters")
    Core:RefreshFeatureOptions("itemProtection")
  end)
end

-- Keep one session-only observation for the four reported Guild restrictions.
-- Never call the restricted APIs, hook Blizzard frames or retain a raw stack.
local guildRestrictions={"IsUserOAuthed","GetGuildLinkStatus","UpdateGuildLobby","UpdateDiscordServers"}
local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end
local function observeGuildRestriction(self,source,call)
  if not readable(source) or source~="Sunder" or not readable(call) then return end
  for _,name in ipairs(guildRestrictions)do
    if call==name.."()" or call==name then
      local seen=self.guildRestrictions
      if not seen then
        seen={path="unknown",fields={}}
        self.guildRestrictions=seen
        if debugstack then
          local ok,stack=pcall(debugstack,2,20,0)
          if ok and readable(stack) and type(stack)=="string" then
            if stack:find("Blizzard_GuildControlUI",1,true) then seen.path="Guild Control"
            elseif stack:find("Blizzard_Settings",1,true) then seen.path="Settings" end
          end
        end
        local panel=_G.GuildControlUI
        if issecurevariable and readable(panel) and type(panel)=="table" then
          for _,field in ipairs({"selectedTab","currFrame","rankUpdate"})do
            local ok,secure,owner=pcall(issecurevariable,panel,field)
            if ok and readable(secure) and readable(owner) then
              local state=secure and "secure" or owner=="Sunder" and "Sunder" or "other"
              seen.fields[#seen.fields+1]=field.."="..state
            end
          end
        end
      end
      seen[name]=(seen[name] or 0)+1
      return
    end
  end
end

function C:AppendGuildDiagnostics(report)
  local guild=Core:GetModule("GuildChat",true)
  local saved=Core.db and Core.db.char and Core.db.char.guildRoomHistory
  if guild and guild.currentGuild then
    local retained=saved and saved.key==guild.currentGuild and saved.lines
    local count=guild.frame and guild.frame:GetNumMessages() or 0
    report[#report+1]=string.format("Guild recall: saved=%d native=%d replay=%s",retained and #retained or 0,count,tostring(guild.restoringHistory~=nil))
  end
  local seen=self.guildRestrictions
  if not seen then return end
  report[#report+1]="Guild forbidden actions, first stack: "..seen.path.."  "..table.concat(seen.fields," ")
  local counts={}
  for _,name in ipairs(guildRestrictions)do counts[#counts+1]=name.."="..(seen[name] or 0) end
  report[#report+1]=table.concat(counts," ")
end

function C:OnEnable()
  if not self.availabilityEvents then
    self.availabilityEvents = CreateFrame("Frame")
    self.availabilityEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
    self.availabilityEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    self.availabilityEvents:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    self.availabilityEvents:SetScript("OnEvent", function(_,event,...)
      if event=="ADDON_ACTION_FORBIDDEN" then observeGuildRestriction(self,...);return end
      self:CombatAvailabilityChanged()
    end)
  end
  normalizeSettings()
  Core:RegisterFeature("chat", {name = "Chat", order = 10, buildOptions = getChatOptions})
  local options = Core:BuildOptions()
  Core:LocalizeOptions(options)
  self.options=options;self:RefreshWindowSizeOptions()
  -- Resolve size links and inspector limits once after the new content fits.
  local limits={
    font=true, bodyPadding=true, whispers=true, tabFontSize=true,
    windowTitleFontSize=true, memberListFontSize=true, messageFontSize=true,
    messageLeading=true, messageLinePadding=true, editBoxFontSize=true,
    editBoxVerticalPadding=true, editBoxAnchor=true,
  }
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if not limits[key] then return end
    if self.windowLimitsPending then return end
    -- Let room and renderer subscribers finish their new measurements first.
    self.windowLimitsPending=true
    C_Timer.After(0,function()
      self.windowLimitsPending=nil
      Core.Components.WindowManager:WindowGeometryChanged()
    end)
  end)

  AceConfig:RegisterOptionsTable("Sunder", options)
  AceConfigDialog:SetDefaultSize("Sunder", 900, 650)
  self:RegisterBlizzardOptions()

  for _, command in ipairs({"sunder", "rotbot", "rb", "rotbotforever", "gl"}) do
    self:RegisterChatCommand(command, "OnSlashCommand")
  end
  -- Never take a short command already registered by another addon.
  local occupied=false
  for key,value in pairs(_G)do
    if type(key)=="string" and key:match("^SLASH_") and type(value)=="string" and value:lower()=="/sun"then occupied=true;break end
  end
  if not occupied then self:RegisterChatCommand("sun","OnSlashCommand")end

  Core.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
  Core.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
  Core.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")
  Core.db.RegisterCallback(self, "OnProfileDeleted", function(event, _, name)
    Core.Components.WindowManager:ChangeSizeProfile(event, name)
    Core.Components.WindowManager:ChangeGroupProfile(event,name)
  end)

  Core:Subscribe(SAVE_FRAME_POSITION, function (position)
    Core.db.profile.positionAnchor = position
    Core.Components.WindowManager:WindowPositionChanged()
  end)
end

function C:OnSlashCommand(input)
  input = (input or ""):match("^%s*(.-)%s*$")
  local action = commands[input]
  if action then return action.run() end
  local argument = input:match("^fish%s+(.+)$")
  if argument then return Core:GetModule("Fishing"):Command(argument) end
  self:OpenSettings()
end

local settingsWindow

-- Ace refreshes the originating container after running an execute callback.
-- Close() already waits for the next frame. Kept containers must wait too.
local function dismissAceSettings()
  local dialog = AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames.Sunder
  if dialog and dialog.frame:IsShown() then
    AceConfigDialog:Close("Sunder")
  elseif settingsWindow and settingsWindow.frame:IsShown() then
    C_Timer.After(0, function () settingsWindow:Hide() end)
  elseif C.blizzardOptions and C.blizzardOptions:IsVisible() and _G.SettingsPanel and _G.HideUIPanel then
    C_Timer.After(0, function ()
      if C.blizzardOptions:IsVisible() then _G.HideUIPanel(_G.SettingsPanel) end
    end)
  end
end

-- Only explicit window links dismiss their settings host. Raw launcher and
-- slash commands keep their normal behavior. Deferred opens report no success.
function C:WindowAction(open)
  return function (info)
    if not open() then return end
    if not info or info.appName ~= "Sunder" then return end
    if info.uiName == "AceConfigDialog-3.0" then dismissAceSettings() end
  end
end

-- Ace's outer frame allows 400 px, leaving under 150 px inside a scrolling
-- options group. Reserve room for the navigation tree and the paired fields.
-- The pooled frame must give back its exact previous limits on release.
local function fitSettingsDialog(widget)
  local frame = widget.frame
  if not (frame.GetResizeBounds and frame.SetResizeBounds) then return end
  local minWidth, minHeight, maxWidth, maxHeight = frame:GetResizeBounds()
  if not minWidth or not minHeight then return end
  local available = math.min(UIParent:GetWidth(), maxWidth and maxWidth > 0 and maxWidth or math.huge)
  local minimum = math.max(minWidth, math.min(680, available))
  if not frame.sunderRestoreBounds then
    frame.sunderRestoreBounds = true
    frame:HookScript("OnHide", function (f)
      if not f.sunderPriorBounds then return end
      local bounds = f.sunderPriorBounds
      f.sunderPriorBounds = nil
      f:SetResizeBounds(unpack(bounds))
    end)
  end
  if minWidth < minimum then
    frame.sunderPriorBounds = frame.sunderPriorBounds or {minWidth, minHeight, maxWidth, maxHeight}
    frame:SetResizeBounds(minimum, minHeight, maxWidth, maxHeight)
  end
  if frame:GetWidth() < minimum then
    if widget.status then widget.status.width = minimum end
    widget:SetWidth(minimum)
  end
end

-- AceConfigDialog's own window returns to AceGUI's shared pool when closed, so EllesmereUI's permanent skin would
-- reach other addons' windows. While EllesmereUI skins Sunder, settings open in a window Sunder keeps instead.
-- A link to a former subpage may now land behind a disclosure. Open
-- that section only on navigation, never when registering an Edit UI link.
function C:OpenSettings(section, subsection)
  local path = Core:GetSettingsPath(section, subsection)
  if section=="nameplates" and subsection and path[2]=="advanced" and self.options then
    local keys={distance="showDistance", visibility="showVisibility", fade="showFade"}
    local action=self.options.args.nameplates.args.advanced.args[keys[subsection]]
    if action then
      action.func(nil,true)
      Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
    end
  end
  if subsection and path[1]=="chat" and self.options then
    local page=self.options.args.chat.args[path[2]].args
    local action
    if section=="windows" and (subsection=="editBox" or subsection=="tabs" or subsection=="combatLog") then
      self:CancelWindowMatch()
      action=page.native
    elseif section=="whispers" then
      if subsection=="workspaces" then action=page.groupsButton
      elseif subsection=="display" then action=page.display.args.more
      elseif subsection=="notifications" then action=page.notifications.args.more end
    end
    if action then
      action.func(nil,true)
      Core.Libs.AceConfigRegistry:NotifyChange("Sunder")
    end
  end
  local integration = Core:GetModule("Ellesmere")
  if integration.DismissShortcut then integration:DismissShortcut() end
  -- SelectGroup updates Ace's saved path and schedules a redraw. Set it
  -- before Open so the very first controls belong to this destination.
  AceConfigDialog:SelectGroup("Sunder", unpack(path))
  if not integration:IsActive() then
    if settingsWindow and settingsWindow.frame:IsShown() then settingsWindow.frame:Hide() end
    AceConfigDialog:Open("Sunder")
    local dialog=AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames.Sunder
    if dialog then
      bindNavigation(dialog)
      fitSettingsDialog(dialog)
      Core.Components.WindowManager:PresentDialogBacking(dialog.frame,true)
    end
    return
  end
  local pooled = AceConfigDialog.OpenFrames and AceConfigDialog.OpenFrames.Sunder
  if pooled and pooled.frame:IsShown() then pooled:Hide() end
  if settingsWindow == nil then
    settingsWindow = AceGUI:Create("Frame")
    bindNavigation(settingsWindow)
    -- The pooled controls inside go back to AceGUI; only the kept window carries the skin.
    settingsWindow:SetCallback("OnClose", function (widget) widget:ReleaseChildren() end)
    _G.SunderSettingsFrame = settingsWindow.frame
    table.insert(_G.UISpecialFrames, "SunderSettingsFrame")
    -- AceConfigDialog refreshes registered containers while they are visible.
    AceConfigDialog.BlizOptions.Sunder = AceConfigDialog.BlizOptions.Sunder or {}
    AceConfigDialog.BlizOptions.Sunder.SunderSettingsWindow = settingsWindow
    integration:SkinWindow(settingsWindow)
  end
  AceConfigDialog:Open("Sunder", settingsWindow)
  fitSettingsDialog(settingsWindow)
  settingsWindow:Show()
  Core:GetModule("Fonts"):StyleTree(settingsWindow.frame)
end

local function debugName(region)
  if region == nil then
    return "nil"
  end

  if type(region) == "string" then
    return region
  end

  return region.GetName and (region:GetName() or tostring(region)) or tostring(region)
end

local function debugNumber(value)
  if canaccessvalue and not canaccessvalue(value) then return "restricted" end
  return value and string.format("%.1f", value) or "nil"
end

local function debugPoint(region, index)
  local point, relativeTo, relativePoint, xOffset, yOffset = region:GetPoint(index or 1)
  return string.format(
    "%s > %s:%s (%s, %s)",
    point or "nil",
    debugName(relativeTo),
    relativePoint or "nil",
    debugNumber(xOffset),
    debugNumber(yOffset)
  )
end

local function debugGeometry(region)
  local _, centerY = region:GetCenter()
  return string.format(
    "h=%s centerY=%s bottom=%s top=%s",
    debugNumber(region:GetHeight()),
    debugNumber(centerY),
    debugNumber(region:GetBottom()),
    debugNumber(region:GetTop())
  )
end

local function appendDebugRegion(report, label, region)
  if not region then
    report[#report + 1] = label..": nil"
    return
  end
  local scale = region:GetEffectiveScale()
  -- Classic textures expose their own alpha but not a frame's effective-alpha method.
  local effectiveAlpha = region.GetEffectiveAlpha and string.format("%.4f", region:GetEffectiveAlpha()) or "unavailable"
  report[#report + 1] = string.format(
    "%s: %s shown=%s visible=%s alpha=%.4f effectiveAlpha=%s scale=%.6f top=%.6f bottom=%.6f parent=%s",
    label, debugName(region), tostring(region:IsShown()), tostring(region:IsVisible()),
    region:GetAlpha(), effectiveAlpha, scale,
    region:GetTop() or 0, region:GetBottom() or 0, debugName(region:GetParent())
  )
  for index = 1, region:GetNumPoints() do
    report[#report + 1] = "  anchor "..index..": "..debugPoint(region, index)
  end
  if region.GetDrawLayer then
    local layer, sublevel = region:GetDrawLayer()
    report[#report + 1] = "  layer="..tostring(layer).." sublevel="..tostring(sublevel)
  elseif region.GetFrameLevel then
    report[#report + 1] = "  strata="..region:GetFrameStrata().." level="..region:GetFrameLevel()
  end
end

local function appendDebugBackground(report, label, frame)
  appendDebugRegion(report, label, frame)
  if frame then
    for _, key in ipairs({"leftBg", "centerBg", "rightBg", "mask"}) do
      if frame[key] then
        appendDebugRegion(report, "  "..key, frame[key])
      end
    end
  end
end

local copyableFrame
local copyableTextBox

function C:ShowCopyableText(title, text)
  if copyableFrame == nil then
    copyableFrame = AceGUI:Create("Frame")
    copyableFrame:SetWidth(760)
    copyableFrame:SetHeight(420)
    copyableFrame:SetStatusText(L("Press Ctrl+C to copy, then close this window."))
    copyableFrame:SetCallback("OnClose", function(widget)
      widget:Hide()
    end)
    copyableFrame:SetLayout("Fill")

    copyableTextBox = AceGUI:Create(Core.OptionMultiline or "MultiLineEditBox")
    copyableTextBox:SetLabel(L("All text is selected"))
    copyableTextBox:DisableButton(true)
    copyableFrame:AddChild(copyableTextBox)
    Core:GetModule("Ellesmere"):SkinWindow(copyableFrame, {copyableTextBox})
  end

  copyableFrame:SetTitle(title)
  copyableTextBox:SetText(text)
  copyableFrame:Show()
  copyableTextBox:SetFocus()
  copyableTextBox:HighlightText()
end

local function showDebugReport(report)
  C:ShowCopyableText(L("Sunder: Debug report"), report)
end

local function appendDebugTranscript(report, messageFrame)
  if not messageFrame or not messageFrame.slider then return end
  local state = messageFrame.state
  local pool = messageFrame.messageFramePool
  local active = pool and pool.GetNumActive and pool:GetNumActive()
  report[#report + 1] = "Transcript: "..debugName(messageFrame.chatFrame)
  report[#report + 1] = string.format(
    "  atBottom=%s index=%d readback=%s slide=%s animating=%s rows=%d active=%s liveQueue=%d historyQueue=%d",
    tostring(state.scrollAtBottom), state.scrollIndex, debugNumber(state.messageOffset), debugNumber(state.slideOffset),
    tostring(state.prevEasingHandle ~= nil), #state.messages, tostring(active), #state.incomingMessages, #state.incomingScrollbackMessages
  )
  report[#report + 1] = "  Viewport: "..debugGeometry(messageFrame.viewport)
  report[#report + 1] = "  Slider: "..debugGeometry(messageFrame.slider)
  for index = math.max(1, #state.messages - 5), #state.messages do
    local row = state.messages[index]
    local ok, geometry = pcall(debugGeometry, row)
    report[#report + 1] = string.format("  Row %d shown=%s linked=%s measured=%s %s", index,
      tostring(row:IsShown()), tostring(row.sunderChained == true), debugNumber(row.sunderHeight),
      ok and geometry or "geometry unavailable")
  end
end

function C:OnDebugCommand()
  local dock = _G.GeneralDockManager
  local scrollFrame = dock.scrollFrame
  local scrollChild = scrollFrame.child
  local combatLogBar = _G.CombatLogQuickButtonFrame_Custom
  local uiManager = Core:GetModule("UIManager")
  local report = {}

  report[#report + 1] = "Sunder "..Core.Version.." debug report"
  self:AppendGuildDiagnostics(report)
  local trade=Core:GetModule("TradeChat",true)
  if trade and trade.TradeChannelDebug then report[#report+1]=trade:TradeChannelDebug() end
  local whispers=Core:GetModule("Whispers",true)
  if whispers then
    report[#report+1]="Last reply input: "..(whispers.lastReplyInput or "none this session")
    local echo=whispers.lastReplyEvent
    local failure=whispers.lastUndeliverableTime
    report[#report+1]="Last Battle.net undeliverable report: "..(failure and string.format("%ds ago",GetTime()-failure) or "none this session")
    report[#report+1]="Last outgoing whisper event: "..(echo and string.format("%s (%ds ago)",echo,GetTime()-whispers.lastReplyEventTime) or "none this session")
    local tp=Core:GetModule("TextProcessing",true)
    local observed,identified=0,0
    for _,receipt in pairs(tp and tp.battleNetSenders or {}) do
      observed=observed+1
      if receipt.name then identified=identified+1 end
    end
    report[#report+1]=string.format("Recent Battle.net sender observations: %d/%d identified as WoW characters",identified,observed)
  end
  report[#report + 1] = string.format(
    "Selected: chat=%s dock=%s selectedDock=%s",
    debugName(_G.SELECTED_CHAT_FRAME),
    debugName(dock.selected),
    debugName(_G.SELECTED_DOCK_FRAME)
  )
  report[#report + 1] = "Combat Log hidden="..tostring(Core.db.profile.combatLogHidden)
  report[#report + 1] = "Dock: "..debugGeometry(dock).." point="..debugPoint(dock)
  report[#report + 1] = "Scroll: "..debugGeometry(scrollFrame).." point="..debugPoint(scrollFrame)
  report[#report + 1] = "Child: "..debugGeometry(scrollChild).." point="..debugPoint(scrollChild)
  if combatLogBar then
    report[#report + 1] = "Combat Log bar: "..debugGeometry(combatLogBar).." point="..debugPoint(combatLogBar)..
      " setting="..Core.db.profile.combatLogBarPosition.." shown="..tostring(combatLogBar:IsShown())
  end

  for order, chatFrame in ipairs(dock.DOCKED_CHAT_FRAMES) do
    local tab = _G[chatFrame:GetName().."Tab"]
    local text = tab.Text
    local _, fontSize, fontFlags = text:GetFont()
    local slidingMessageFrame = uiManager:GetSlidingMessageFrame(chatFrame)

    report[#report + 1] = string.format(
      "#%d %s static=%s parent=%s tabShown=%s nativeShown=%s nativeVisible=%s sunderShown=%s sunderVisible=%s",
      order,
      chatFrame:GetName(),
      tostring(not not chatFrame.isStaticDocked),
      debugName(tab:GetParent()),
      tostring(tab:IsShown()),
      tostring(chatFrame:IsShown()),
      tostring(chatFrame:IsVisible()),
      tostring(slidingMessageFrame and slidingMessageFrame:IsShown()),
      tostring(slidingMessageFrame and slidingMessageFrame:IsVisible())
    )
    report[#report + 1] = "  Tab: "..debugGeometry(tab).." point="..debugPoint(tab)
    report[#report + 1] = string.format(
      "  Text: %s stringH=%s font=%s flags=%s point=%s",
      debugGeometry(text),
      debugNumber(text:GetStringHeight()),
      debugNumber(fontSize),
      fontFlags or "",
      debugPoint(text)
    )
  end

  local messageFrame = uiManager:GetVisibleSlidingMessageFrame(_G.SELECTED_CHAT_FRAME)
  local general = uiManager:GetSlidingMessageFrame(_G.DEFAULT_CHAT_FRAME or _G.ChatFrame1)
  appendDebugTranscript(report, general)
  if messageFrame ~= general then appendDebugTranscript(report, messageFrame) end
  if messageFrame then
    local overlay = messageFrame.overlay
    local editBox = messageFrame.layoutEditBox
    local alert = overlay and overlay.newMessageAlertFrame
    report[#report + 1] = "Background diagnostic: "..debugName(messageFrame.chatFrame)
    report[#report + 1] = "typing="..tostring(messageFrame.state.typing)..
      " editBoxVisible="..tostring(messageFrame.state.editBoxVisible)..
      " entryVisible="..tostring(editBox and editBox.sunderEntryVisible)..
      " scrollAtBottom="..tostring(messageFrame.state.scrollAtBottom)
    local profile = Core.db.profile
    report[#report + 1] = "editBoxAnchor="..tostring(profile.editBoxAnchor.position)..
      " y="..tostring(profile.editBoxAnchor.yOfs)..
      " fadeLeft="..tostring(profile.backgroundFadeLeftPercent)..
      " fadeRight="..tostring(profile.backgroundFadeRightPercent)
    for _, key in ipairs({"chatBackgroundColor", "unreadMessageBackgroundColor", "editBoxBackgroundColor", "unreadMessageSeparatorColor", "editBoxMessageSeparatorColor"}) do
      local color = profile[key] or {}
      report[#report + 1] = string.format("%s rgba=%s,%s,%s,%s", key, tostring(color.r), tostring(color.g), tostring(color.b), tostring(color.a))
    end
    appendDebugBackground(report, "Overlay", overlay)
    appendDebugBackground(report, "Unread background", overlay and overlay.snapToBottomFrame)
    appendDebugBackground(report, "Unread separator", alert and alert.bottomLine)
    appendDebugBackground(report, "Edit box", editBox)
    appendDebugBackground(report, "Edit box separator", editBox and editBox.messageSeparator)
    if editBox then
      appendDebugRegion(report, "Prat backdrop", editBox.pratFrame)
    end
  end

  showDebugReport(table.concat(report, "\n"))
end

function C:RefreshConfig(event)
  if event then
    Core.Components.WindowManager:ChangeSizeProfile(event)
    Core.Components.WindowManager:ChangeGroupProfile(event)
  end
  Core:RefreshChatMotion(event)
  migrateSettings()
  normalizeBackgroundColors()
  normalizeBackgroundFades()
  normalizeFrameHeight()
  normalizeTextLeftPadding()
  normalizeEditBox()
  normalizeCombatLogBar()
  normalizeTimestamps()
  normalizeAnimationEasings()
  if Core.db.profile.timestampsEnabled then
    disableBuiltinTimestamps()
  end

  -- General
  Core:Dispatch(UpdateConfig("font"))
  Core:Dispatch(UpdateConfig("tabFontSize"))
  Core:Dispatch(UpdateConfig("frameHeight"))
  Core:Dispatch(UpdateConfig("frameWidth"))
  Core:Dispatch(UpdateConfig("framePosition"))
  Core:Dispatch(UpdateConfig("textLeftPadding"))
  for _,key in ipairs({"bodyPadding"}) do Core:Dispatch(UpdateConfig(key)) end
  Core:Dispatch(UpdateConfig("tabTextColor"))
  Core:Dispatch(UpdateConfig("tabHighlightTextColor"))
  Core:Dispatch(UpdateConfig("chatTabTooltips"))
  Core:Dispatch(UpdateConfig("tabUnreadCount"))
  Core:Dispatch(UpdateConfig("tabMessageSeparatorColor"))
  Core:Dispatch(UpdateConfig("headerBackgroundColor"))
  Core:Dispatch(UpdateConfig("windowFrameStyle"))
  Core:Dispatch(UpdateConfig("backgroundFade"))
  Core:Dispatch(UpdateConfig("combatLogVisibility"))
  Core:Dispatch(UpdateConfig("combatLogBarLayout"))

  -- Edit box
  Core:Dispatch(UpdateConfig("editBoxFontSize"))
  Core:Dispatch(UpdateConfig("editBoxVerticalPadding"))
  Core:Dispatch(UpdateConfig("editBoxBackgroundColor"))
  Core:Dispatch(UpdateConfig("editBoxMessageSeparatorColor"))
  Core:Dispatch(UpdateConfig("editBoxBackgroundEasing"))
  Core:Dispatch(UpdateConfig("editBoxEasing"))
  Core:Dispatch(UpdateConfig("editBoxAnchor"))

  -- Messages
  Core:Dispatch(UpdateConfig("messageFontSize"))
  Core:Dispatch(UpdateConfig("messageLeading"))
  Core:Dispatch(UpdateConfig("messageLinePadding"))
  Core:Dispatch(UpdateConfig("indentWordWrap"))
  Core:Dispatch(UpdateConfig("iconTextureYOffset"))
  Core:Dispatch(UpdateConfig("emojiDisplay"))
  Core:Dispatch(UpdateConfig("chatBackgroundColor"))
  Core:Dispatch(UpdateConfig("unreadMessageSeparatorColor"))
  Core:Dispatch(UpdateConfig("unreadMessageBackgroundColor"))
  Core:Dispatch(UpdateConfig("timestampDisplay"))
  Core:Dispatch(UpdateConfig("chatAlwaysVisible"))
  Core:Dispatch(UpdateConfig("chatFadeInDuration"))
  Core:Dispatch(UpdateConfig("chatFadeOutDuration"))
  Core:Dispatch(UpdateConfig("scrollbackLines"))

  -- For things that don't update using the config frame e.g. frame position
  Core:Dispatch(RefreshConfig())
  Core.Components.WindowManager:RefreshChatOpacity()
  self.inspector = nil
  -- Let all feature callbacks restore their own visible frames first.
  C_Timer.After(0, function() Core.Components.WindowManager:WindowGeometryChanged() end)
end
