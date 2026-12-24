local Core, Constants = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local L = Core.Translate or string.format
local Config = Core:GetModule("Config")

local function settings() return Core.db.profile.whispers end
local function field(key, kind, name, order, extra)
  local option = {type = kind, name = name, order = order,
    get = function () return settings()[key] end,
    set = function (_, value)
      settings()[key] = value
      W:ApplySettings(key == "mode", key)
    end}
  for k, value in pairs(extra or {}) do option[k] = value end
  return option
end

local function sounds()
  local values = {soft = L("Sunder — Soft chime"), bell = L("Sunder — Bell"), custom = L("Custom file path")}
  for name, path in pairs(Core.Libs.LSM:HashTable("sound")) do
    if path ~= 1 then values["lsm:"..name] = name end
  end
  return values
end

local function workspaceCollapse(id, order, currentSettings)
  return {type = "select", name = id=="messages" and "Collapse Whispers toward" or "Collapse group toward", order = order,
    values = Core.Components.WindowManager:CollapseEdgeValues(),
    get = function ()
      local cfg = currentSettings()
      return cfg and cfg.minimizeEdge or "TOP"
    end,
    set = function (_, value)
      local cfg = currentSettings()
      if not cfg then return end
      Core.Components.WindowManager:SetWindowCollapseEdge(id,value,cfg)
    end}
end

local function workspaceOptions()
  local args = {
    name = {type = "input", name = "New group name", order = 1,
      get = function () return W.newWorkspaceName or "" end,
      set = function (_, value) W.newWorkspaceName = value end},
    create = {type = "execute", name = "Create whisper group", order = 2, width = "full",
      func = function () if W:CreateWorkspace(W.newWorkspaceName) then W.newWorkspaceName = nil end end},
    help = {type = "description", order = 3,
      name = "To rename, sort or delete a group, open the menu in its title bar. To move a conversation, use its menu or drag it onto another group's title bar."},
  }
  for index, group in ipairs(W:WorkspaceChoices()) do
    local id, saved = group.id, group.saved
    -- Both hosts can retain controls after deletion. IDs and shells are reused.
    local function currentSettings()
      local groups = Core.db.char.messageWorkspaces
      if groups and groups[id] == saved then return saved end
    end
    local function openDisabled() return not settings().enabled or not currentSettings() end
    args["workspace_"..id] = {type = "group", name = group.label, nameLocalized = true, inline = true, order = 3 + index, args = {
      open = {type = "execute", name = "Open group", order = 1, width = "full", arg = "openWindow",
        disabled = openDisabled,
        func = function ()
          if openDisabled() then return end
          return W:GetWorkspace(id):OpenMessages()
        end},
      keep = {type = "toggle", name = "Keep group window open", order = 2,
        desc = "Prevents the group from hiding automatically when idle dimming is off.",
        get = function () return currentSettings() and saved.keepMessagesOpen or false end,
        set = function (_, value)
          if not currentSettings() then return end
          saved.keepMessagesOpen = value
          local host = W.workspaces and W.workspaces[id]
          if host then host.hubOpenedAt = GetTime() end
        end},
      collapse = workspaceCollapse(id, 3, currentSettings),
    }}
  end
  return args
end

function W:WorkspaceSettingsChanged()
  local config = Core:GetModule("Config")
  local chat = config.options and config.options.args.chat
  local whispers = chat and chat.args.whispers
  if not whispers then return end
  local groups = {args = workspaceOptions()}
  Core:PrepareOptions(groups)
  Core:LocalizeOptions(groups)
  whispers.args.workspaces.args = groups.args
  W:PreviewSettingsChanged()
end

local function disabled() return not settings().enabled end
local function unmanaged() return disabled() or settings().mode == "inline" end

-- Groups and detached conversations can use the timer independently of the main window.
local function timerStatus()
  if W.previewActive then return "Sample windows use their own visibility rules." end
  if Core.Components.WindowManager:GetChatIdleDim("messages") then
    return "Whispers uses idle dimming. The timer only affects windows with dimming off that aren't kept open."
  end
  if settings().keepMessagesOpen then
    return "Whispers is kept open. The timer can still apply to other windows with dimming off."
  end
  if settings().visibility == "always" then return "Whispers stays visible when idle." end
  return "Whispers uses this timer. Detached conversations fade away when their timer runs out."
end

local function disclose(args, key, order, show, hide, keys, hidden)
  for _, name in ipairs(keys) do
    if not args[name].hidden then args[name].hidden = hidden end
  end
  Core:AddDisclosure(args, key, order, show, hide, keys)
  args[key].hidden = hidden
end

function Config:OrganizeWhispers(whispers)
  local page = whispers.args
  for _, group in pairs(page) do
    if group.type == "group" and group ~= page.preview then group.inline = true end
  end
  local route = page.routing.args
  route.mode.hidden = disabled
  route.layout = field("conversationLayout", "select", "Conversation layout", 2.1, {
    values = {list = "People list", tabs = "Conversation tabs"}, hidden = unmanaged,
    desc = "Choose how to switch conversations in Whispers and custom groups."})
  route.open.order = 2.2
  route.inlineHint = {type = "description", order = 2.3,
    hidden = function () return disabled() or settings().mode ~= "inline" end,
    name = "WoW handles new whispers here. Choose tabs or the Whispers window for Sunder notifications and automatic reopening."}
  disclose(route, "more", 2.4, "Conversation options…", "Hide conversation options",
    {"suppress", "autoSelect", "showOnIncoming", "unreadBadges", "read", "closeRead", "tips"}, unmanaged)
  disclose(page, "groupsButton", 1.4, "Whisper groups…", "Hide whisper groups", {"workspaces"}, unmanaged)

  local window = page.visibility.args
  window.keepMessagesOpen.hidden = unmanaged
  window.minimizedPreviews.hidden = unmanaged
  local function noAlerts() return unmanaged() or not settings().minimizedPreviews end
  window.minimizedPreviewTime.hidden = function () return noAlerts() or settings().minimizedPreviewUntilRead end
  disclose(window, "alerts", 0.12, "Notification options…", "Hide notification options",
    {"minimizedPreviewUntilRead", "minimizedPreviewRows", "minimizedPreviewTime"}, noAlerts)
  local timer = window.fallback.args
  timer.status = {type = "description", order = 0, name = timerStatus}
  for _, key in ipairs({"idleWhisperAction", "holdTime", "fadeTime", "resetOnInteraction", "keepUnread"}) do
    timer[key].hidden = function () return settings().visibility == "always" end
  end
  timer.fadeTime.hidden = function ()
    return settings().visibility == "always" or Core:GetChatMotion() ~= "normal"
  end
  disclose(window, "timers", 8, "Idle timer…", "Hide idle timer", {"fallback"}, unmanaged)

  local audio = page.notifications.args
  page.notifications.hidden = unmanaged
  local function muted() return not settings().soundEnabled end
  audio.sound.hidden, audio.preview.hidden = muted, muted
  audio.customSound.hidden = function () return muted() or settings().sound ~= "custom" end
  audio.silent = {type = "description", order = 1.6,
    hidden = function () return not muted() or not settings().replaceNativeSound end,
    name = "Both whisper sounds are off. To hear WoW's ping, stop replacing it."}
  disclose(audio, "more", 4.5, "Sound options…", "Hide sound options",
    {"soundChannel", "soundCooldown", "soundOnlyUnfocused", "muteDND", "muteInCombat", "help"}, muted)

  local history = page.display.args
  history.historyLines.hidden = function () return unmanaged() or not history.keepHistory.get() end
  history.historyConversations.hidden = history.historyLines.hidden
  history.keepHistory.hidden = unmanaged
  Core:AddDisclosure(history, "more", 4.5, "Manage history…", "Hide history options",
    {"historyLines", "historyConversations", "clear", "help"})
end

Core:RegisterFeature("whispers", {name = "Whispers", order = 20,
  resetOptions = function ()
    local function copy(value)
      if type(value) ~= "table" then return value end
      local out = {}; for key, item in pairs(value) do out[key] = copy(item) end; return out
    end
    local appearance = {}
    for _, key in ipairs(Core.AppearanceWhisperKeys or {}) do appearance[key] = copy(settings()[key]) end
    Core.db.profile.whispers = copy(Core.defaults.profile.whispers)
    for key, value in pairs(appearance) do Core.db.profile.whispers[key] = value end
    W:ApplySettings(true)
  end,
  buildOptions = function ()
  return {type = "group", args = {
    appearance = {name = "Appearance", type = "group", order = 2.5, args = {
      tabFontSize = field("tabFontSize", "range", "Conversation tab font size", 4, {min = 10, max = 18, step = 1}),
      tabs = {type = "header", name = "Conversation strip", order = 3},
      conversationTabWidth = field("conversationTabWidth", "range", "Tab width", 9, {min = 130, max = 260, step = 5}),
      conversationTabHeight = field("conversationTabHeight", "range", "Tab height", 10, {min = 28, max = 44, step = 1}),
      tabPadding = field("tabPadding", "range", "Tab content padding", 11, {min = 4, max = 12, step = 1}),
      reset = {type = "execute", name = "Reset conversation strip", order = 12, func = function ()
        for _, key in ipairs({"tabFontSize", "conversationTabWidth", "conversationTabHeight", "tabPadding"}) do
          settings()[key] = Core.defaults.profile.whispers[key]
        end
        W:ApplySettings(false, "appearance")
      end},
    }},
    routing = {name = "Conversations", type = "group", order = 1, args = {
      enabled = field("enabled", "toggle", "Enable whisper manager", 1),
      mode = field("mode", "select", "Read new whispers in", 2, {values = {
        tabs = "Tabs in main chat", hub = "Whispers window", inline = "Regular WoW chat"},
        desc = "Changing where you read whispers also moves existing conversations. Detached windows stay in place."}),
      suppress = field("suppress", "toggle", "Hide duplicate whispers in other windows", 3,
        {desc = "Display incoming and outgoing whispers only in their dedicated conversation. Does not suppress GM messages. Inline mode always leaves normal chat delivery unchanged."}),
      autoSelect = field("autoSelect", "toggle", "Switch to incoming conversations", 4,
        {desc = "Off by default. Turn this on to switch conversations when whispers arrive. Automatic selection leaves active text fields alone."}),
      showOnIncoming = field("showOnIncoming", "toggle", "Show the window when a whisper arrives", 5),
      unreadBadges = field("unreadBadges", "toggle", "Show unread count badges", 5.5),
      open = {type = "execute", name = "Open Whispers window", order = 6, arg = "openWindow",
        disabled = function () return not settings().enabled end,
        func = function () return W:OpenMessages() end},
      read = {type = "execute", name = "Mark all conversations read", order = 7, func = function ()
        for frame in pairs(W.records or {}) do W:MarkRead(frame) end; W:UpdateBadges()
      end},
      closeRead = {type = "execute", name = "Close read, unpinned conversations", order = 8, confirm = true,
        func = function ()
          local close = {}
          for frame, r in pairs(W.records or {}) do if r.unread == 0 and not r.pinned then close[#close + 1] = frame end end
          for _, frame in ipairs(close) do FCF_Close(frame) end
        end},
      tips = {type = "description", order = 9,
        name = "Right-click a whisper tab to move it. In Whispers, right-click a person for conversation actions, Shift-click to pin or middle-click to close. Click the unread count to find an open conversation. Enter opens the highlighted result."},
    }},
    workspaces = {name = "Groups", type = "group", order = 1.5, args = workspaceOptions()},
    visibility = {name = "Window behavior", type = "group", order = 2, args = {
      minimizedPreviews = field("minimizedPreviews", "toggle", "Show recent whisper notifications", 0.1,
        {desc = "Show waiting whispers above the window. Click to jump to a message or scroll through up to 50 recent messages."}),
      minimizedPreviewUntilRead = field("minimizedPreviewUntilRead", "toggle", "Keep recent whispers until dismissed", 0.15,
        {desc = "Keep notifications until you open the conversation or dismiss them. Turn this off to let notifications expire after the chosen duration."}),
      minimizedPreviewRows = field("minimizedPreviewRows", "range", "Visible notifications", 0.2, {min=1,max=10,step=1}),
      minimizedPreviewTime = field("minimizedPreviewTime", "range", "Seconds before dismissal", 0.3, {min=5,max=60,step=1,
        disabled = function () return not settings().minimizedPreviews or settings().minimizedPreviewUntilRead end}),
      keepMessagesOpen = field("keepMessagesOpen", "toggle", "Keep Whispers window open", 0.5,
        {desc = "Open Whispers at startup in separate-window mode and prevent automatic hiding when idle dimming is off."}),
      collapse = workspaceCollapse("messages", 0.6, settings),
      windowSettings = {type="execute", name="Window settings", order=6, arg="navigation",
        disabled=function() return not Core.Components.WindowManager:SizeWindow("messages") end,
        func=function() Core:GetModule("Config"):InspectWindow("messages") end},
      appearance = {type = "group", name = "Message window appearance", inline = true, order = 8.5, args = {
        color = {type = "color", name = "Background color", order = 1,
          get = function () local c = settings().hubBackgroundColor; return c.r, c.g, c.b end,
          set = function (_, r, g, b) settings().hubBackgroundColor = {r = r, g = g, b = b}; W:RefreshHubStyle() end},
        opacity = field("hubBackgroundOpacity", "range", "Background opacity", 2,
          {min = 0, max = 1, step = 0.01, isPercent = true}),
        borderOpacity = field("hubBorderOpacity", "range", "Border opacity", 4,
          {min = 0, max = 1, step = 0.01, isPercent = true}),
        help = {type = "description", order = 5,
          name = "These colors and surface opacities apply to Whispers and custom groups when shared styling is off."},
      }},
      fallback = {type = "group", name = "When idle dimming is off", inline = true, order = 9, args = {
        visibility = field("visibility", "select", "Idle behavior", 1,
          {values = {always = "Stay visible", timer = "Use inactivity timer"}}),
        idleWhisperAction = field("idleWhisperAction", "select", "When idle", 2,
          {values = {minimize = "Collapse to header", hide = "Fade away"}}),
        holdTime = field("holdTime", "range", "Idle delay (seconds)", 3, {min = 5, max = 1800, step = 5}),
        fadeTime = field("fadeTime", "range", "Fade duration (seconds)", 4, {min = 0.1, max = 3, step = 0.1}),
        resetOnInteraction = field("resetOnInteraction", "toggle", "Restart timer when selecting a conversation", 5),
        keepUnread = field("keepUnread", "toggle", "Keep unread conversations visible", 6),
      }},
    }},
    notifications = {name = "Sounds", type = "group", order = 3, args = {
      soundEnabled = field("soundEnabled", "toggle", "Play a Sunder sound for new whispers", 1),
      replaceNativeSound = field("replaceNativeSound", "toggle", "Replace WoW's default whisper ping", 1.5,
        {desc = "Prevents double sounds and lets Sunder's mute/cooldown settings control whisper notifications. Off leaves WoW's native ping active alongside any custom sound. Native inline mode is unchanged."}),
      sound = field("sound", "select", "Notification sound", 2, {values = sounds}),
      preview = {type = "execute", name = "Preview sound", order = 3, func = function () W:PlayNotification(true) end},
      customSound = field("customSound", "input", "Custom sound file", 4, {
        width = "full", disabled = function () return settings().sound ~= "custom" end,
        desc = "Example: Interface\\AddOns\\SharedMedia\\sound\\my-whisper.ogg. Choose an installed SharedMedia sound above, or enter an .ogg/.mp3/.wav path inside Interface. Restart WoW after adding a new file.",
        validate = function (_, value)
          if value == "" then return true end
          local ext = value:lower():match("%.([a-z0-9]+)$")
          return value:match("^Interface[\\/]") and (ext == "ogg" or ext == "mp3" or ext == "wav")
            and true or "Enter an Interface\\... path ending in .ogg, .mp3 or .wav."
        end}),
      soundChannel = field("soundChannel", "select", "Sound channel", 5,
        {values = {Master = "Master", SFX = "Sound effects", Dialog = "Dialogue"}}),
      soundCooldown = field("soundCooldown", "range", "Minimum seconds between sounds", 6, {min = 0, max = 30, step = 0.5}),
      soundOnlyUnfocused = field("soundOnlyUnfocused", "toggle", "Mute the conversation I am reading", 7),
      muteDND = field("muteDND", "toggle", "Mute while Do Not Disturb is active", 8),
      muteInCombat = field("muteInCombat", "toggle", "Mute in combat", 9),
      help = {type = "description", order = 10,
        name = "Sounds play for new incoming messages, once per event, with throttling. Outgoing replies and restored history stay silent. Preview bypasses notification suppression so you can test your selection. Normal WoW audio settings still apply."},
    }},
    display = {name = "History", type = "group", order = 4, args = {
      distinguishReplies = field("distinguishReplies", "toggle", "Different color for my messages (all chat)", 0.1),
      replyColor = {type="color",name="My message color",order=0.2,hasAlpha=false,
        get=function() return unpack(settings().replyColor or {0.70,0.73,0.78}) end,
        set=function(_,r,g,b) settings().replyColor={r,g,b};W:ApplySettings(false,"replyColor") end},
      replyMarker = field("replyMarker", "toggle", "Show reply chevron", 0.3),
      timestamps = field("timestamps", "toggle", "Conversation timestamps", 2,
        {disabled=function()return Core.db.profile.timestampAllWindows end,desc="Uses the shared timestamp settings while All chat windows is enabled."}),
      timestampFormat = field("timestampFormat", "select", "Timestamp format", 3,
        {disabled=function()return Core.db.profile.timestampAllWindows end, values = {["[%H:%M]"] = "24-hour", ["[%H:%M:%S]"] = "24-hour with seconds", ["[%I:%M %p]"] = "12-hour"}}),
      keepHistory = {type = "toggle", name = "Save and reopen conversations", order = 4,
        get = function () return Core.db.profile.keepWhisperTabs end,
        set = function (_, value) Core.db.profile.keepWhisperTabs = value end},
      historyLines = field("historyLines", "range", "Lines per conversation", 5,
        {min = 20, max = 200, step = 10}),
      historyConversations = field("historyConversations", "range", "Conversations to reopen", 5.5,
        {min = 5, max = 50, step = 1}),
      archiveStatus = {type="description",order=5.8,name="Saved messages stay on this character until you clear them. Reopening limits only change how much loads. Use /sunder history to browse recorded chat by date."},
      clear = {type = "execute", name = "Forget saved conversation history", order = 6, arg = "destructive",
        confirm = Core.ConfirmCurrentProfile,
        confirmText = "Delete all saved whispers for this character, clear conversation layouts and tab order, and turn off saving? Open messages remain visible until you close them. This cannot be undone.",
        func = function (info)
          if not Core.AcceptCurrentProfile(info) then return end
          Core.db.char.whisperTabs, Core.db.char.whisperLayouts, Core.db.char.messageTabOrders = nil, nil, nil
          Core.db.char.whisperArchive=nil;Core.db.char.whisperArchiveTrimmed=nil
          local history=Core:GetModule("WhisperTabs",true)
          if history then history.liveSnapshot=nil;history.awaitingRestore=nil;history.archiveCaptured={};history.loadingArchive={};history.archiveGeneration=(history.archiveGeneration or 0)+1;history.pendingHistory=nil;history.restoreArchive=nil;history.restoreGeneration=(history.restoreGeneration or 0)+1 end
          if Core.Components.ConversationLog then Core.Components.ConversationLog:ForgetPeer() end
          Core.db.profile.keepWhisperTabs = false
          if history then history.countedArchive,history.transcriptCount=nil,nil end
          Core.Components.WindowManager:RefreshMinimizedTabs()
        end},
      help = {type = "description", order = 7,
        name = "All includes closed conversations with saved messages. Favorites also includes starred contacts you haven’t messaged. Right-click a person to search older messages or delete that conversation’s history. Battle.net conversations reopen when the matching BattleTag is available. Forget saved conversation history turns off saving and leaves current messages visible until you close them."},
    }},
    preview = {name = "Samples", type = "group", order = 5, args = {
      simulation = {type = "execute", name = "Run five-minute message test", order = 0.1,
        func = function () W:StartMessageSimulation() end},
      simulationStatus = {type = "description", order = 0.2,
        name = function () return W.previewSimulation and "The five-minute test is running. Watch the countdown above Whispers for arrivals, quiet periods and final replies. The samples clear automatically." or "The test pauses between conversations. Sample windows fade after 12 idle seconds. Hover, pin or minimize to keep one visible." end},
      active = {type = "toggle", name = "Show sample conversations", order = 1,
        get = function () return not not W.previewActive end,
        set = function (_, value) if value then W:StartPreview() else W:StopPreview() end end},
      seed = {type = "execute", name = "Generate / reset sample conversations", order = 2,
        func = function () W:StartPreview() end},
      notify = {type = "execute", name = "Generate incoming message batch", order = 3,
        func = function () W:GeneratePreviewBatch() end},
      previewSound = field("previewSound", "toggle", "Play sound for preview notifications", 4),
      previewAutoNotify = field("previewAutoNotify", "toggle", "Generate notifications automatically during preview", 5),
      previewInterval = field("previewInterval", "range", "Seconds between preview notifications", 6,
        {min = 2, max = 30, step = 1, hidden = function () return not settings().previewAutoNotify end}),
      previewConversations = field("previewConversations", "range", "Sample conversations", 1.1, {min = 3, max = 30, step = 1}),
      previewLines = field("previewLines", "range", "Whispers per sample conversation", 1.2, {min = 5, max = 200, step = 5}),
      previewBatchSize = field("previewBatchSize", "range", "Incoming messages per batch", 2.5, {min = 5, max = 200, step = 5}),
      stop = {type = "execute", name = "Clear all sample data", order = 7, func = function () W:ClearPreviewData() end},
      help = {type = "description", order = 8,
        name = "Adjust the counts, then generate samples. Right-click a person to try favorites, pins, temporary groups or detached windows. Sample messages stay local and never reach a real recipient. Reply and search are disabled. Real whispers end the preview. Each batch plays one sound if enabled, even while normal notifications are muted. Clear all sample data also turns off automatic sample notifications."},
    }},
  }}
end})

Core.defaults.profile.whispers.historyLines = 100
Core.defaults.profile.whispers.historyConversations = 20

Core.defaults.profile.whispers.distinguishReplies = true
Core.defaults.profile.whispers.replyColor = {0.70,0.73,0.78}
Core.defaults.profile.whispers.replyMarker = false
