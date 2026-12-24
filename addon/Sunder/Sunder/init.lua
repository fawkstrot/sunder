local _G = _G

local AceAddon = _G.LibStub("AceAddon-3.0")
local GetAddOnMetadata = (_G.C_AddOns and _G.C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata

local AddonName, AddonVars = ...
local Core = AceAddon:NewAddon(AddonName)
local Constants = {}
local Utils = {}
AddonVars[1] = Core
AddonVars[2] = Constants
AddonVars[3] = Utils
_G[AddonName] = Core

-- Core
Core.Libs = {
  AceConfig = _G.LibStub("AceConfig-3.0"),
  AceConfigDialog = _G.LibStub("AceConfigDialog-3.0"),
  AceConfigRegistry = _G.LibStub("AceConfigRegistry-3.0"),
  AceDB = _G.LibStub("AceDB-3.0"),
  AceDBOptions = _G.LibStub("AceDBOptions-3.0"),
  AceGUI = _G.LibStub("AceGUI-3.0"),
  AceHook = _G.LibStub("AceHook-3.0"),
  LSM = _G.LibStub("LibSharedMedia-3.0"),
  LibEasing = _G.LibStub("LibEasing-1.0"),
  lodash = _G.LibStub("lodash.wow")
}
Core.Components = {}
Core.DisplayName = "Sunder"
Core.Icon = "Interface\\AddOns\\Sunder\\Media\\Brand\\SunderIcon"
Core:NewModule("Minimap")
Core.Version = GetAddOnMetadata and GetAddOnMetadata(AddonName, "Version") or "0.0.0"

-- Modules
Core:NewModule("Config", "AceConsole-3.0")
Core:NewModule("ChatCopy", "AceConsole-3.0")
Core:NewModule("Demo")
Core:NewModule("Ellesmere")
Core:NewModule("Fonts")
Core:NewModule("Hyperlinks")
Core:NewModule("News")
Core:NewModule("ProfileTransfer")
Core:NewModule("TextProcessing")
Core:NewModule("UIManager", "AceHook-3.0")
Core:NewModule("WhisperTabs")
Core:NewModule("Whispers", "AceHook-3.0")
Core:NewModule("ItemProtection")
Core:NewModule("Fishing")
Core:NewModule("Nameplates")
Core:NewModule("Auctions")
Core:NewModule("StunMeters")
Core:NewModule("GuildChat")
Core:NewModule("PartyChat")
Core:NewModule("TradeChat")
Core:NewModule("GroupAccess")

-- Default settings
Core.defaults = {
  profile = {
    fishing = {key = "SPACE", autoPole = false, autoLoot = true,
      autoLure = false, lureChoice = "best", lureDisplay = true, lureAlerts = true},
    nameplates = {enabled=true, mode="group", barWidth=110, barHeight=8, instanceMode="inherit", nameColor="class", barColor="class", size=0, advancedEnabled=false, overrides={}},
    auctions = {enabled=true, watchlist="", maxTradePercent=5, maxExposurePercent=15, maxSessionPercent=10,
      maxUnits=20, duration=8, minimumProfit=100},
    stunMeters = {
      enabled = false, trackFocus = false, enemiesOnly = false, onlyMine = false, sort = "expiration",
      categories = {
        stun = true, incapacitate = true, disorient = true, fear = true,
        silence = true, disarm = true, root = true, slow = false,
      },
      spells = {["*"] = true},
      width = 270, barHeight = 24, spacing = 3, fontSize = 13, maxBars = 8,
      growDirection = "DOWN", movementLocked = false, opacity = 0.96, colorMode = "source",
      barStyle = "framed", showSpark = true,
      nameplateMode = "off", nameplateWidth = 188, nameplateBarHeight = 19,
      nameplateGap = 4, nameplateMaxBars = 1,
      showIcon = true, showTimer = true, showUnit = true, showSource = true, showHeader = false,
      mineColor = {r = 0.90, g = 0.61, b = 0.23}, otherColor = {r = 0.39, g = 0.68, b = 0.95},
      position = {x = 260, y = 130},
    },
    -- General
    font = "Friz Quadrata TT",
    followEllesmereFont = true,
    interfaceFont = "",
    interfaceFontFlags = "",
    menuFont = "",
    menuFontFlags = "",
    bubbleFont = "",
    bubbleFontFlags = "",
    bubbleFontSize = 13,
    styleBubbleFonts = true,
    tabFont = "",
    messageFont = "",
    -- Empty face and zero size follow messages independently.
    windowTitleFont = "",
    windowTitleFontSize = 0,
    memberListFont = "",
    memberListFontSize = 0,
    editBoxFont = "",
    tabFontFlags = "",
    messageFontFlags = "",
    editBoxFontFlags = "",
    windowMinWidth = 360,
    windowMinHeight = 220,
    frameWidth = 600,
    frameHeight = 250,
    textLeftPadding = 4,
    bodyPadding = 8,
    windowFrameStyle = "inherit",
    chatOpacity = {
      combatEnabled = true, combatOpacity = .05, activeOpacity = 1, idleOpacity = .35,
      wakeOnMessage = true, wakeOnHover = true, windows = {["*"] = true},
    },
    tabFontSize = 13,
    tabTextColor = {r = 1, g = 209 / 255, b = 0, a = 0.7},
    tabHighlightTextColor = {r = 1, g = 209 / 255, b = 0, a = 1},
    chatTitleIcons = true,
    chatTitleIconSize = 12,
    chatTitleIconOpacity = 0.5,
    chatTitleIconGap = 6,
    chatSelectionIndicator = true,
    chatHoverWash = false,
    chatTabIconOverrides = {},
    chatTabTooltips = false,
    tabUnreadCount = false,
    keepWhisperTabs = true,
    tabMessageSeparatorColor = {
      r = 1,
      g = 209 / 255,
      b = 0,
      a = 0,
    },
    backgroundFadeLeftPercent = 0,
    backgroundFadeRightPercent = 60,
    headerBackgroundColor = {
      r = 0,
      g = 0,
      b = 0,
      a = 0.5,
    },
    positionAnchor = {
      point = "BOTTOMLEFT",
      xOfs = 0,
      yOfs = 0
    },

    -- Combat log
    combatLogHidden = false,
    combatLogBarPosition = "BELOW",
    combatLogBarXOffset = 0,
    combatLogBarYOffset = 0,
    selectedTab = "",
    tabOrder = {},

    -- Edit box
    editBoxEasing = "OutCubic",
    editBoxBackgroundEasing = "OutCubic",
    editBoxFadeInDuration = 0.2,
    editBoxFadeOutDuration = 0.2,
    editBoxFontSize = 13,
    editBoxVerticalPadding = 0.45,
    editBoxMessageSeparatorColor = {
      r = 1,
      g = 209 / 255,
      b = 0,
      a = 0,
    },
    editBoxBackgroundColor = {
      r = 0,
      g = 0,
      b = 0,
      a = 0.5,
    },
    editBoxAnchor = {
      position = "BELOW",
      yOfs = -2
    },

    -- Messages
    messageFontSize = 13,
    chatBackgroundColor = {
      r = 0,
      g = 0,
      b = 0,
      a = 0.5,
    },
    unreadMessageSeparatorColor = {
      r = 1,
      g = 209 / 255,
      b = 0,
      a = 0,
    },
    unreadMessageBackgroundColor = {
      r = 0,
      g = 0,
      b = 0,
      a = 0.5,
    },
    messageLeading = 3,
    messageLinePadding = 0.25,
    emojisEnabled = true,
    emoteStyle = "glass",
    messageBlacklistEnabled = false,
    messageBlacklist = "",
    scrollbackLines = 500,
    timestampsEnabled = true,
    timestampAllWindows = true,
    timestampFormat = "[%H:%M:%S]",
    timestampColorEnabled = true,
    timestampColor = {
      r = 0.6,
      g = 0.6,
      b = 0.6,
      a = 1,
    },
    timestampFrames = {
      ["*"] = true,
    },

    chatMotion = "normal",
    chatHoldTime = 10,
    chatAlwaysVisible = false,
    chatShowWhileTyping = true,
    chatFadeInDuration = 0.4,
    chatFadeOutDuration = 0.6,
    chatFadeEasing = "OutCubic",
    chatSlideInDuration = 0.3,
    chatSlideInEasing = "OutCubic",

    indentWordWrap = true,
    mouseOverTooltips = true,
    iconTextureYOffset = 4,
  }
}

-- Chat motion changes presentation only. Keep saved timings intact for Normal.
function Core:GetChatMotion()
  local value = self.db.profile.chatMotion
  return (value == "reduced" or value == "off") and value or "normal"
end

function Core:ChatDuration(seconds, fade)
  local mode = self:GetChatMotion()
  if mode == "off" then return 0 end
  if mode == "reduced" then return fade and math.min(seconds, .1) or 0 end
  return seconds
end

-- Only live animations need settling on a profile or mode change.
local active = {}
local easing = Core.Libs.LibEasing
Core.ChatEasing = setmetatable({}, {__index = easing})
function Core.ChatEasing:StopEasing(handle)
  active[handle] = nil
  easing:StopEasing(handle)
end

function Core.ChatEasing:Ease(update, start, target, duration, curve, finish, fade)
  duration = Core:ChatDuration(duration, fade)
  if duration <= 0 then
    update(target)
    finish()
    return
  end
  local handle
  handle = easing:Ease(update, start, target, duration, curve, function()
    active[handle] = nil
    finish()
  end)
  active[handle] = function()
    self:StopEasing(handle)
    update(target)
    finish()
  end
  return handle
end

Core.chatTransitions = setmetatable({}, {__mode = "k"})
local lastMotion = "normal"
function Core:RefreshChatMotion(profileEvent)
  local mode = self:GetChatMotion()
  if not profileEvent and lastMotion == mode then return end
  lastMotion = mode
  local pending = {}
  for key, finish in pairs(active) do pending[key] = finish end
  for key, finish in pairs(pending) do
    if active[key] == finish then finish() end
  end
  for frame, finish in pairs(self.chatTransitions) do
    self.chatTransitions[frame] = nil
    finish(frame)
  end
  self:Dispatch(Constants.ACTIONS.UpdateConfig("chatMotion"))
end

function Core:SetChatMotion(value)
  if value ~= "normal" and value ~= "reduced" and value ~= "off" then return end
  self.db.profile.chatMotion = value
  self:RefreshChatMotion()
end

function Core:OnInitialize()
  self.listeners = {}

  self.defaults.profile.font = self.Libs.LSM:GetDefault("font")
  local hadDatabase=type(_G.SunderDB)=="table"
  self:MigrateSavedVariables()
  -- AceDB strips old defaults on logout. Preserve opt-outs before applying new defaults.
  local saved = _G.SunderDB
  if saved and not (saved.global and saved.global.groupBarsDefaults) then
    for _,profile in pairs(saved.profiles or {}) do
      profile.nameplates = profile.nameplates or {}
      if profile.nameplates.enabled == nil then profile.nameplates.enabled = false end
    end
  end
  self.db = self.Libs.AceDB:New("SunderDB", self.defaults, true)
  lastMotion = self:GetChatMotion()
  self.db.global.groupBarsDefaults = true
  self.db.global.minimap = self.db.global.minimap or {hide = false, angle = 225}
  self.printBuffer = {}
  if not self:CheckLegacyImplementation() and not hadDatabase then self.db.global.sunderMigrationPending=true end
end

function Core:OnEnable()
  -- Other addons replace Blizzard fonts during login; resolve their final path next frame.
  _G.C_Timer.After(0, function() self:SelectDefaultFont() end)
  -- Buffer print messages until ViragDevTool loads
  for _, item in ipairs(self.printBuffer) do
    Utils.print(unpack(item))
  end
  self.printBuffer = {}
end

-- Refresh the effective cascade without rewriting the user's fallback preferences.
function Core:SelectDefaultFont()
  if self.db.profile.font == "Sunder: Game default" then self.db.profile.font = nil end
  self:Dispatch(Constants.ACTIONS.UpdateConfig("font"))
end

function Core:Subscribe(messageType, listener)
  if self.listeners[messageType] == nil then
    self.listeners[messageType] = {}
  end

  local listeners = self.listeners[messageType]
  local index = #listeners + 1
  listeners[index] = listener

  return function ()
    self.Libs.lodash.remove(listeners, function (val) return val == listener end)
  end
end

function Core:Dispatch(messageType, ...)
  --[===[@debug@--
  Utils.print('E: '..messageType, ...)
  --@end-debug@]==]]===]--

  local listeners = self.listeners[messageType] or {}
  for _, listener in ipairs(listeners) do
    listener(...)
  end
end
