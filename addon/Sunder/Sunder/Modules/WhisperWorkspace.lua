local Core, Constants = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local L = Core.Translate or string.format
local ICONS = "Interface\\AddOns\\Sunder\\Media\\Icons\\"
local BUILTIN_WINDOWS = { main = true, general = true, messages = true, whispers = true, favorites = true, guild = true, party = true, trade = true }

local function nextGroup(groups)
  local index = 1
  while groups["group"..index] do index = index + 1 end
  return "group"..index, index
end

-- A legacy group could use the new built-in ID. Move its actual ownership
-- references before restoring tabs or enumerating window settings. Names,
-- conversation keys and transcript lines are independent of the window ID.
local function migrateTradeGroup()
  local char = Core.db.char
  local groups = char.messageWorkspaces
  if not groups or type(groups.trade) ~= "table" then return end
  local id = nextGroup(groups)
  local function move(map, prefix)
    prefix = prefix or ""
    if map and map[prefix.."trade"] ~= nil then
      map[prefix..id], map[prefix.."trade"] = map[prefix.."trade"], nil
    end
  end
  move(groups)
  move(char.messageTabOrders)
  move(char.messageWindowStates)
  move(W.pendingWindowStates)
  move(char.whisperOpacity, "workspace:")
  for _, links in pairs(char.windowSizeLinks or {}) do
    move(links)
    for _, row in pairs(links) do
      if row.width == "trade" then row.width = id end
      if row.height == "trade" then row.height = id end
    end
  end
  local function remap(layout)
    if type(layout) == "table" and layout.workspace == "trade" then layout.workspace = id end
  end
  local function checkpoints(entries)
    for _, entry in pairs(entries or {}) do
      if type(entry) == "table" then remap(entry.layout) end
    end
  end
  for _, layout in pairs(char.whisperLayouts or {}) do remap(layout) end
  checkpoints(char.whisperTabs)
  checkpoints(char.whisperArchive)
  local history = Core:GetModule("WhisperTabs", true)
  if history then
    checkpoints(history.pendingHistory)
    checkpoints(history.restoreArchive)
  end
  for _, record in pairs(W.records or {}) do remap(record); remap(record.saved) end
  for _, placement in pairs(W.deferredPlacements or {}) do remap(placement) end
end

function W:OnInitialize()
  migrateTradeGroup()
end

function W:EnsureWorkspaces()
  migrateTradeGroup()
  W:MigratePersonFavorites()
  if self.workspaces then return end
  self.hostId = "messages"
  self.workspaces = {messages = self}
  Core.db.char.messageWorkspaces = Core.db.char.messageWorkspaces or {}
  Core.db.char.whisperFavorites = Core.db.char.whisperFavorites or {}
  Core.db.char.messageWindowStates = Core.db.char.messageWindowStates or {}
end

function W:HubSettings()
  if self.previewGeometry then return self.previewGeometry.settings end
  if self.transientSettings then return self.transientSettings end
  if not self.hostId or self.hostId == "messages" then return W:Settings() end
  return Core.db.char.messageWorkspaces[self.hostId] or self.retiredWorkspaceSettings
end

function W:GetWorkspace(id)
  W:EnsureWorkspaces()
  id = id == "favorites" and "messages" or id or "messages"
  if W.workspaces[id] then return W.workspaces[id] end
  local saved = Core.db.char.messageWorkspaces[id]
  if not saved then return W end
  local host = W.retiredWorkspaces and W.retiredWorkspaces[id]
  if host then
    W.retiredWorkspaces[id] = nil
    host.retiredWorkspaceSettings = nil
    host.selected, host.lastTitle = nil, nil
    host.maximized = not not saved.maximized
    W.workspaces[id] = host
    -- An empty group opens without a selection or badge refresh.
    if host.hubTitle then Core.Components.WindowManager:UpdateRoomTitle(host) end
    if host.hub then
      host.hub:SetSize(Core.Components.WindowManager:ClampWindowSize(saved.hubWidth,saved.hubHeight,host))
      host.hub:ClearAllPoints(); host.hub:SetPoint(saved.hubPoint, UIParent, saved.hubPoint, saved.hubX, saved.hubY)
    end
    host:LayoutHub()
    if host.hubActionButtons then Core.Components.WindowManager:RefreshRoomActions(host) end
    return host
  end
  host = setmetatable({hostId = id, records = W.records}, {__index = function (_, key)
    -- Window state must never fall through to the default window's fields.
    if type(W[key]) == "function" then return W[key] end
  end})
  host.SelectConversation = function (_, ...) return W:SelectConversation(...) end
  host.Place = function (_, ...) return W:Place(...) end
  W.workspaces[id] = host
  return host
end

function W:HubFor(frame)
  local r = W.records and W.records[frame]
  return W:GetWorkspace(r and r.workspace or "messages")
end

local function workspaceLabel(id, settings)
  local name = settings and settings.name
  local number = id:match("^group(%d+)$")
  if type(name) == "string" and (not _G.canaccessvalue or _G.canaccessvalue(name)) and name:find("%S") then
    -- Only translate the old defaults. A group can itself be named "Messages".
    if id == "messages" and (name == "Messages" or name:match("^Messages %d+$")) then
      local index = name:match("^Messages (%d+)$")
      return index and L("Whispers %s", index) or L("Whispers")
    end
    if not number or name ~= "Messages "..number then return name end
  end
  if number then return L("Whispers %s", number) end
  return id == "messages" and L("Whispers") or L("Unnamed group")
end

function W:WorkspaceName()
  return workspaceLabel(self.hostId or "messages", self:HubSettings())
end

local function workspaceInput(value)
  if type(value) ~= "string" or _G.canaccessvalue and not _G.canaccessvalue(value) then return "" end
  value = value:match("^%s*(.-)%s*$")
  -- Match the popup's 32-letter limit by counting UTF-8 leading bytes.
  local count = 0
  for start in value:gmatch("()[^\128-\191]") do
    if count == 32 then return value:sub(1, start - 1) end
    count = count + 1
  end
  return value
end

function W:CreateWorkspace(name)
  W:EnsureWorkspaces()
  local count = 0
  for _ in pairs(Core.db.char.messageWorkspaces) do count = count + 1 end
  if count >= 8 then Core:GetModule("Config"):Print(L("You can have up to eight additional whisper groups.")); return end
  local id, index = nextGroup(Core.db.char.messageWorkspaces)
  name = workspaceInput(name)
  if name == "" then name = "Whispers "..index end
  Core.db.char.messageWorkspaces[id] = {name = name, hubWidth = 540, hubHeight = 340,
    hubPoint = "CENTER", hubX = 40 * index, hubY = 60 - 30 * index, keepMessagesOpen = true}
  local host = W:GetWorkspace(id)
  host:OpenMessages()
  if W.WorkspaceSettingsChanged then W:WorkspaceSettingsChanged() end
  return host
end

function W:IsCustomWorkspace(id)
  local groups = Core.db.char.messageWorkspaces
  return type(id) == "string" and not BUILTIN_WINDOWS[id] and groups and type(groups[id]) == "table"
end

-- Reading menu and settings labels must not create or reopen a window.
function W:WorkspaceGroups()
  migrateTradeGroup()
  local groups = {}
  for id, saved in pairs(Core.db.char.messageWorkspaces or {}) do
    if W:IsCustomWorkspace(id) then
      groups[#groups + 1] = {id = id, saved = saved, name = workspaceLabel(id, saved)}
    end
  end
  table.sort(groups, function (a, b)
    local first, second = a.name:lower(), b.name:lower()
    if first == second then return a.id < b.id end
    return first < second
  end)
  return groups
end

-- Allocate before excluding the source so duplicates keep the same labels
-- wherever the menu opens. WorkspaceGroups still returns unmodified names.
function W:WorkspaceChoices(samples)
  local choices = Core.Components.WindowManager:WindowChoices({samples=samples,groupsOnly=true})
  return choices
end

function W:PromptRemoveWorkspace(id)
  if not W:IsCustomWorkspace(id) then return end
  StaticPopupDialogs.SUNDER_DELETE_WHISPER_GROUP = StaticPopupDialogs.SUNDER_DELETE_WHISPER_GROUP or {
    text = L("Delete this whisper group? Its conversations and history will stay in Whispers."),
    button1 = DELETE or ACCEPT, button2 = CANCEL, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function (_, data)
      if Core.db.char.messageWorkspaces[data.id] == data.settings then W:RemoveWorkspace(data.id) end
    end,
  }
  StaticPopup_Show("SUNDER_DELETE_WHISPER_GROUP", nil, nil, {id = id, settings = Core.db.char.messageWorkspaces[id]})
end

function W:RemoveWorkspace(id)
  if not W:IsCustomWorkspace(id) then return end
  -- Keep membership intact during protected operations and the Edit Mode snapshot.
  if InCombatLockdown() or Core.sunderEllesmereEditing then
    Core:GetModule("Config"):Print(L("Leave combat and Edit Mode before deleting a whisper group."))
    return
  end
  local char = Core.db.char
  local host = W.workspaces and W.workspaces[id]
  Core.Components.WindowManager:ForgetGroupID(host or id)
  local history = Core:GetModule("WhisperTabs", true)
  local function rehome(layout)
    if type(layout) == "table" and layout.workspace == id then layout.workspace = "messages" end
  end
  local function rehomeCheckpoints(entries)
    for _, entry in pairs(entries or {}) do
      if type(entry) == "table" then rehome(entry.layout) end
    end
  end

  for frame, record in pairs(W.records or {}) do
    if record.workspace == id then
      if host and record.placement == "hub" then host:RemoveHubTab(frame) end
      rehome(record)
      if record.placement == "hub" then W:Place(frame, "hub", false) end
    end
    rehome(record.saved)
  end
  for _, layout in pairs(char.whisperLayouts or {}) do rehome(layout) end
  for _, placement in pairs(W.deferredPlacements or {}) do rehome(placement) end
  rehomeCheckpoints(char.whisperTabs)
  rehomeCheckpoints(char.whisperArchive)
  if history then
    rehomeCheckpoints(history.pendingHistory)
    rehomeCheckpoints(history.restoreArchive)
  end

  if host then
    if host.finishCollapse then host.finishCollapse() end
    if host.minimized and host.hub then
      Core.Components.WindowManager:RemoveMinimizedTab(host)
      host:SetMinimized(false, true)
    end
    host.selected = nil
    host:CloseMessages()
    if host.previewActive then host:StopPreview() end
    if host.minimizedWhispers then
      for _, entry in ipairs(host.minimizedWhispers) do
        if not entry.sample and W.records and W.records[entry.person] then
          W.minimizedWhispers = W.minimizedWhispers or {}
          W.minimizedWhispers[#W.minimizedWhispers + 1] = entry
        end
      end
      if W.minimizedWhispers then
        table.sort(W.minimizedWhispers, function(a, b) return a.received > b.received end)
        while #W.minimizedWhispers > 50 do table.remove(W.minimizedWhispers) end
      end
    end
    if host.minimizedWhisperTray then host.minimizedWhisperTray:Hide() end
    host.minimizedWhispers, host.pendingWhisperToast, host.whisperToastOffset = nil, nil, nil
    -- Existing frame callbacks can finish against the old options. Reuse the shell for
    -- the next group with this ID, using that group's new settings.
    host.retiredWorkspaceSettings = char.messageWorkspaces[id]
    W.retiredWorkspaces = W.retiredWorkspaces or {}
    W.retiredWorkspaces[id], W.workspaces[id] = host, nil
  end
  Core.Components.WindowManager:ForgetWindowSize(id)
  char.messageWorkspaces[id] = nil
  if char.messageWindowStates then char.messageWindowStates[id] = nil end
  local manager = Core.Components.WindowManager
  manager:RefreshMinimizedTabs()
  if manager.SetChatIdleDim then manager:SetChatIdleDim("workspace:"..id, true) end
  if W.WorkspaceSettingsChanged then W:WorkspaceSettingsChanged() end
  if char.messageTabOrders then char.messageTabOrders[id] = nil end
  if W.pendingWindowStates then W.pendingWindowStates[id] = nil end
  if history and history.ScheduleSave then history:ScheduleSave() end
  local ellesmere = Core:GetModule("Ellesmere", true)
  if ellesmere and ellesmere.RefreshEditElements then ellesmere:RefreshEditElements() end
  W:PreviewSettingsChanged()
  return true
end

function W:MoveToWorkspace(frame, id)
  if not frame or not W:Record(frame) then return end
  id = W:IsCustomWorkspace(id) and id or "messages"
  if InCombatLockdown() and frame:IsProtected() then
    W.deferredPlacements = W.deferredPlacements or {}
    W.deferredPlacements[frame] = {destination = "hub", selectIt = true, workspace = id, record = W.records[frame]}
    return
  end
  local r = W.records[frame]
  local old = W:HubFor(frame)
  if r.placement == "hub" and (r.workspace or "messages") ~= id then old:RemoveHubTab(frame) end
  r.workspace = id
  W:Place(frame, "hub", true)
end

function W:IsFavorite(frame)
  local r = W.records and W.records[frame]
  return r and (r.favorite or r.key and Core.db.char.whisperFavorites and Core.db.char.whisperFavorites[r.key]) or false
end

function W:MigratePersonFavorites()
  local char=Core.db.char;local saved=char.guildChat
  char.whisperFavorites=char.whisperFavorites or {}
  if not char.sharedPersonFavoritesMigrated then
    for _,entries in ipairs({char.whisperArchive or {},char.whisperTabs or {}})do
      for _,entry in pairs(entries)do
        if entry.favorite and entry.kind~="BN_WHISPER" and type(entry.target)=="string" then
          char.whisperFavorites[entry.target:lower()]=char.whisperFavorites[entry.target:lower()] or entry.target
        end
      end
    end
    char.sharedPersonFavoritesMigrated=true
  end
  if not saved or not saved.memberFavorites then return end
  local guild=Core:GetModule("GuildChat",true)
  for key,value in pairs(saved.memberFavorites)do
    if value and type(key)=="string" and (not _G.canaccessvalue or _G.canaccessvalue(key))then
      local member=guild and guild.memberByName and guild.memberByName[key]
      char.whisperFavorites[key:lower()]=char.whisperFavorites[key:lower()] or member and member.name or key
    end
  end
  saved.memberFavorites=nil
end
function W:IsPersonFavorite(key)
  return type(key)=="string" and not not (Core.db.char.whisperFavorites or {})[key:lower()]
end
function W:RefreshPersonFavorites()
  for _,host in pairs(W.workspaces or {})do
    if host.hub and host.LayoutPeopleRows and not host.previewActive then host:LayoutPeopleRows(false);host:RefreshConversationNavigation(false)end
    if host.minimizedWhisperTray then host:UpdateMinimizedWhispers() end
  end
  for _,room in pairs(Core.Components.WindowManager.chatRooms or {})do
    if room.panel and room.FilterRoster then room:FilterRoster(false)end
  end
  W:UpdateBadges()
end
function W:SetPersonFavorite(key,target,value)
  if _G.canaccessvalue and (not _G.canaccessvalue(key) or not _G.canaccessvalue(target))then return end
  if type(key)~="string" or key=="" or key:find("|",1,true)then return end
  W:MigratePersonFavorites()
  key=key:lower();value=not not value
  local char=Core.db.char;char.whisperFavorites=char.whisperFavorites or {}
  char.whisperFavorites[key]=value and (target or key) or nil
  for _,record in pairs(W.records or {})do if record.key==key then record.favorite=value end end
  -- Update closed and startup snapshots too, so reopening/reload cannot resurrect
  -- an old favorite after the shared contact has been unfavorited elsewhere.
  local history=Core:GetModule("WhisperTabs",true)
  local archive=history and history.ImportArchive and history:ImportArchive() or {}
  for _,entries in ipairs({archive,char.whisperTabs or {}})do
    for _,entry in pairs(entries)do
      if entry.kind~="BN_WHISPER" and type(entry.target)=="string" and entry.target:lower()==key then entry.favorite=value end
    end
  end
  if history and history.ScheduleSave then history:ScheduleSave()end
  W:RefreshPersonFavorites()
end
function W:ToggleFavorite(frame)
  W:EnsureWorkspaces()
  local r = W.records and W.records[frame]
  if not r then return end
  local favorite = not W:IsFavorite(frame)
  if r.key then return W:SetPersonFavorite(r.key,frame.chatTarget,favorite)end
  -- Battle.net records retain their stable archive identity; do not alias them
  -- to a character contact with a similar display name.
  r.favorite=favorite
  local history=Core:GetModule("WhisperTabs",true)
  local key=history and history.ArchiveKey and history:ArchiveKey(frame)
  local entry=key and history:ImportArchive()[key]
  if entry then entry.favorite=favorite end
  W:RefreshPersonFavorites()
end

function W:StyleWindowIcon(button)
  if not button then return end
  button.iconOpacity = self:UsesChatAppearance() and (Core.db.profile.chatTitleIconOpacity or 0.5) or 1
  if button.sunderHeaderAction then
    Core.Components.WindowManager:StyleHeaderAction(button)
    return
  end
  local disabled = button.IsEnabled and not button:IsEnabled() or button.disabled
  if button.icon then button.icon:SetAlpha(disabled and 0.25 or button.iconOpacity) end
  if button.plate then button.plate:SetColorTexture(1, 1, 1, self:UsesChatAppearance() and 0 or 0.035) end
  local r, g, b = self:InterfaceAccent()
  local highlight = button:GetHighlightTexture()
  if highlight then highlight:SetVertexColor(r, g, b, self:UsesChatAppearance() and 0.06 or 0.12) end
  if button.actionSelected~=nil then Core.Components.WindowManager:RefreshAction(button)end
end

function W:IconButton(parent, key, tooltip, action)
  return Core.Components.WindowManager:CreateAction(parent,key,tooltip,action,function(button)self:StyleWindowIcon(button)end)
end

function W:InterfaceAccent()
  local color = Core.GetThemeColor and Core:GetThemeColor("tabHighlightTextColor")
  if color then return color.r, color.g, color.b end
  local r, g, b = Core:GetModule("Ellesmere"):GetAccentColor()
  return r or 0.84, g or 0.66, b or 0.38
end

function W:RememberWhisperClass(sender,guid)
  if not GetPlayerInfoByGUID or type(sender)~="string" or type(guid)~="string" then return end
  if _G.canaccessvalue and (not _G.canaccessvalue(sender) or not _G.canaccessvalue(guid)) then return end
  local ok,_,class=pcall(GetPlayerInfoByGUID,guid)
  if not ok or type(class)~="string" or _G.canaccessvalue and not _G.canaccessvalue(class) then return end
  W.whisperClasses=W.whisperClasses or {};local key=string.lower(sender)
  local changed=W.whisperClasses[key]~=class;W.whisperClasses[key]=class
  if W.RememberPersonDetails then W:RememberPersonDetails(sender,{classFile=class})end
  if changed and W.QueuePersonRefresh then W:QueuePersonRefresh()end
end
function W:ConversationLabelColor(selected,person)
  local record=person and W.records[person]
  local token=type(person)=="table" and person.classToken
  if record then
    token=W.whisperClasses and W.whisperClasses[record.key]
    if not token and W.PersonDetails then local known=W:PersonDetails(record.target or record.key);token=known and known.classFile end
  end
  local name=record and W:ConversationName(person) or type(person)=="table" and person.name
  local classColor=Core.Components.WindowManager:PersonColor(name,{classFile=token})
  if classColor then return classColor.r,classColor.g,classColor.b,1 end
  local color = self:UsesChatAppearance() and Core.GetThemeColor and Core:GetThemeColor(selected and "tabHighlightTextColor" or "tabTextColor")
  if color then return color.r, color.g, color.b, color.a or 1 end
  local r, g, b = self:InterfaceAccent()
  return selected and r or 0.72, selected and g or 0.74, selected and b or 0.78, 1
end

function W:SetTabAppearance(tab, selected, unread)
  local r, g, b = self:InterfaceAccent()
  local stamp = tostring(selected)..tostring(unread)..r..g..b..tostring(self:UsesChatAppearance())..tostring(Core.db.profile.chatSelectionIndicator)..tostring(Core.db.profile.chatHoverWash)
  if tab.appearanceStamp == stamp then return end
  tab.appearanceStamp = stamp
  local highlight = tab:GetHighlightTexture()
  if highlight then highlight:SetVertexColor(r, g, b, self:UsesChatAppearance() and (Core.db.profile.chatHoverWash and 0.045 or 0) or 0.12) end
  if not tab.selection then
    tab.selection = tab:CreateTexture(nil, "BACKGROUND")
    tab.selection:SetAllPoints()
    tab.underline = tab:CreateTexture(nil, "OVERLAY")
    tab.underline:SetPoint("BOTTOMLEFT", 4, 0); tab.underline:SetPoint("BOTTOMRIGHT", -4, 0)
    tab.underline:SetHeight(2)
  end
  tab.selection:SetColorTexture(r, g, b, not self:UsesChatAppearance() and (selected and 0.12 or unread and 0.035 or 0) or 0)
  tab.underline:SetHeight(self:UsesChatAppearance() and 1 or 2)
  tab.underline:SetColorTexture(r, g, b, selected and (not self:UsesChatAppearance() or Core.db.profile.chatSelectionIndicator ~= false) and 0.65 or 0)
  -- Own this lightweight tab chrome; optional skins supply fonts and accent only.
end

-- A removed group's shell and ID are reusable. Its settings table is unique.
local function currentWorkspace(host, settings)
  return settings and (host == W or W.workspaces[host.hostId] == host) and host:HubSettings() == settings
end

function W:CreateWorkspaceMenu(owner, build)
  local settings = self:HubSettings()
  local function guarded(menu)
    return {
      CreateTitle = function (_, name) if menu.CreateTitle then return menu:CreateTitle(name) end end,
      CreateDivider = function () return menu:CreateDivider() end,
      CreateButton = function (_, label, action)
        if not action then return guarded(menu:CreateButton(label)) end
        return menu:CreateButton(label, function (...)
          if currentWorkspace(self, settings) and not self.previewActive then return action(...) end
        end)
      end,
    }
  end
  Core:GetModule("Fonts"):CreateContextMenu(owner, function (_, menu)
    if currentWorkspace(self, settings) and not self.previewActive then build(guarded(menu)) end
  end)
end

function W:WorkspaceMenu(owner, frame)
  if self.previewActive then return self:PreviewConversationMenu(owner, self.previewConversations[self.previewSelected or 1], true) end
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  W:EnsureWorkspaces()
  self:CreateWorkspaceMenu(owner, function (menu)
    local wm=Core.Components.WindowManager
    menu:CreateTitle(self:WorkspaceName())
    wm:AddRoomMenuActions(menu,self)
    -- Native tabs and unselected rows also open this menu for group moves.
    local record=frame and W.records[frame]
    local placement,workspace=record and record.placement,record and record.workspace
    local selected=placement=="hub" and frame==self.selected and W:HubFor(frame)==self
    local current=frame and W:ConversationGuard(frame)
    local function guarded(action)
      return function()
        if current and (not current() or record.placement~=placement or record.workspace~=workspace) then return end
        if selected and self.selected~=frame then return end
        action()
      end
    end
    if selected then
      menu:CreateButton(L("Reply to this person"),guarded(function() W:SelectConversation(frame,true) end))
      menu:CreateButton(L("Detach selected conversation"),guarded(function() W:Place(frame,"detached",true) end))
    end
    menu:CreateButton(L("Rename this window"), function () self:PromptWorkspaceName() end)
    -- A conversation menu can originate from a native tab, independently
    -- of this window. Exclude only its actual destination.
    local here
    if not frame then here=self.hostId or "messages"
    elseif placement=="hub" then here=workspace or "messages" end
    local choices=W:WorkspaceChoices()
    local groups=here=="messages" and #choices==0 and menu or menu:CreateButton(L("Whisper groups"))
    local function add(label,action) groups:CreateButton(label,guarded(action)) end
    if here~="messages" then
      groups:CreateButton(L("Open Whispers"), function () W:OpenMessages() end)
    end
    add(L("New whisper group"), function ()
      local host = W:CreateWorkspace()
      if host and frame then W:MoveToWorkspace(frame, host.hostId) end
    end)
    if frame and here~="messages" then
      add(L("Move to Whispers"), function () W:MoveToWorkspace(frame, "messages") end)
    end
    for _, group in ipairs(choices) do
      local destination,settings = group.id,group.saved
      if destination~=here then
        add(L(frame and "Move to %s" or "Open %s", group.label), function ()
          if Core.db.char.messageWorkspaces[destination]~=settings then return end
          if frame then W:MoveToWorkspace(frame, destination) else W:GetWorkspace(destination):OpenMessages() end
        end)
      end
    end
    self:AddConversationSortMenu(menu)
    menu:CreateDivider()
    if W:IsCustomWorkspace(self.hostId) then
      menu:CreateButton(L("Delete this group"), function () W:PromptRemoveWorkspace(self.hostId) end)
    end
    menu:CreateButton(L("Whispers settings"), function () Core:GetModule("Config"):OpenSettings("whispers") end)
    if wm:CanCloseWindow(self) then
      menu:CreateButton(L("Close window"), function () if wm:CanCloseWindow(self) then self:CloseMessages() end end)
    end
  end)
end


function W:CreateWindowControls(chrome)
  self.movementLockButton=Core.Components.WindowManager:CreateLock(chrome,function()return self:HubSettings()end,function()
    self:StopHubMove()
    if self.roomResize then self.roomResize:FinishResize() end
    if self.hubResize then self.hubResize:FinishResize() end
    self:LayoutHeaderStrip()
    self:PresentCollapsedHeader()
  end,function(button)self:StyleWindowIcon(button)end)
  self.hubTitle:ClearAllPoints()
  self.hubTitle:SetPoint("LEFT", chrome, "LEFT", self:HeaderPadding(), 0)
  self.hubTitle:SetPoint("RIGHT", chrome, "RIGHT", -272, 0)
  local rename = CreateFrame("Button", nil, chrome)
  self.hubTitleButton = rename
  rename:SetPoint("TOPLEFT", self.hubTitle); rename:SetPoint("BOTTOMRIGHT", self.hubTitle)
  rename:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  rename:SetScript("OnClick", function (_, mouse)
    self.hubOpenedAt=GetTime();self.lastUserInteraction=GetTime()
    if mouse == "LeftButton" and self.minimized then self:SetMinimized(false)
    elseif mouse == "RightButton" then self:WorkspaceMenu(rename)
    elseif self.roomController then self.roomController:SelectInput()
    else
      -- Profiles without title icons still need a way to open the picker.
      local nav=self.headerConversationNavigation
      if nav and not nav.all:IsShown() and (nav.total or 0)>0 then
        self:ShowConversationPicker(nav.preview,rename)
      end
    end
  end)
  rename:SetScript("OnDoubleClick", function (_, mouse) if not mouse or mouse == "LeftButton" then if self.roomController then self.roomController:ToggleMaximized()else Core.Components.WindowManager:ToggleMaximized(self)end end end)
  local manager=Core.Components.WindowManager
  manager:BindHeaderTooltip(rename, self, function ()
    manager:WatchCombatTooltip(rename,rename.showHeaderTooltip)
    GameTooltip:SetOwner(rename, "ANCHOR_TOP"); GameTooltip:AddLine(self:WorkspaceName(), 1, 1, 1)
    if self.previewActive then GameTooltip:AddLine(L("Local sample conversations. No whispers are sent."), 0.7, 0.75, 0.8) end
    local nav=self.headerConversationNavigation
    if self.minimized then
      GameTooltip:AddLine(L("Click to expand this window"), 0.7, 0.75, 0.8)
    elseif nav and not nav.all:IsShown() and (nav.total or 0)>0 then
      GameTooltip:AddLine(L("Click to find a conversation"), 0.7, 0.75, 0.8)
    end
    if manager:CanMove(self:HubSettings()) then
      local hint=self.maximized and L("Drag to move • Double-click to restore size • Right-click for window actions")
        or L("Drag to move • Double-click to maximize • Right-click for window actions")
      GameTooltip:AddLine(hint, 0.7, 0.75, 0.8)
    else
      GameTooltip:AddLine(L("Position and size locked • Right-click for window actions"), 0.7, 0.75, 0.8)
    end
    if manager:CanDropRoom(self) then
      GameTooltip:AddLine(L("Drag this title onto General to minimize."), 0.7, 0.75, 0.8)
    end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  manager:BindDrag(rename,function()self:BeginHubMove(true)end,function()self:StopHubMove(true)end)
end

function W:RenameWorkspace(value)
  value = workspaceInput(value)
  if value == "" then return end
  self:HubSettings().name = value
  self.lastTitle = nil
  W:UpdateBadges()
  if not self.transientSettings and W.WorkspaceSettingsChanged then W:WorkspaceSettingsChanged() end
end

function W:PromptWorkspaceName()
  if not StaticPopupDialogs.SUNDER_GROUP_NAME then
    local function accept(dialog, data)
      if not currentWorkspace(data.host, data.settings) then return end
      local edit = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
      data.host:RenameWorkspace(edit:GetText())
    end
    StaticPopupDialogs.SUNDER_GROUP_NAME = {
      text = L("Name this message window"), button1 = ACCEPT, button2 = CANCEL,
      hasEditBox = true, maxLetters = 32, timeout = 0, whileDead = true, hideOnEscape = true,
      OnShow = function (dialog, data)
        if not currentWorkspace(data.host, data.settings) then dialog:Hide(); return end
        local edit = dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
        edit:SetText(data.host:WorkspaceName()); edit:HighlightText(); edit:SetFocus()
      end,
      OnAccept = accept,
      EditBoxOnEnterPressed = function (edit) local dialog = edit:GetParent(); accept(dialog, dialog.data); dialog:Hide() end,
    }
  end
  StaticPopup_Show("SUNDER_GROUP_NAME", nil, nil, {host = self, settings = self:HubSettings()})
end

-- The compact header remains interactive while its body is collapsed.
function W:PresentWindowBody(shown,alpha)
  Core.Components.WindowManager:PresentRoomBody(self,shown,alpha)
end

function W:PresentCollapsedHeader()
  local inline = self:SingleRowHeader()
  if self.minimized and self.conversationPicker then self.conversationPicker:Hide() end
  self.tabScroll:SetShown(not self.previewActive and (not self.minimized or inline))
  if self.previewFrame then self.previewFrame:SetShown(not not self.previewActive) end
  if self.previewTabScroll then self.previewTabScroll:SetShown(not self.minimized or inline) end
  self:LayoutConversationStrip(not not self.previewActive)
  self:RefreshConversationNavigation(not not self.previewActive)
end

function W:UpdateTransitionBounds()
  if self.collapseAnimation and self.UpdateMovingPeopleList and self:IsConversationList() then
    self:UpdateMovingPeopleList()
  else
    self:LayoutConversationStrip(false)
    self:LayoutConversationStrip(true)
  end
  if self.PositionConversationBody then self:PositionConversationBody() end
  if self.RefreshWorkspaceClipRects then self:RefreshWorkspaceClipRects() end
end

function W:SetMinimized(minimized, instant)
  return Core.Components.WindowManager:SetRoomMinimized(self,minimized,instant)
end
Core.Components.SetRoomMinimized=W.SetMinimized

function W:TabDropTarget(x, y)
  local best, level
  for _, host in pairs(W.workspaces or {}) do
    if not host.transientSettings and host.hub and host.hub:IsVisible() then
      local scale = host.hub:GetEffectiveScale()
      local left, top = host.hub:GetLeft() * scale, host.hub:GetTop() * scale
      local bottom = host.minimized and top - host:HeaderHeight() * scale or top - (host:HeaderHeight() + host:ConversationTabHeight() + 8) * scale
      local z = host.hub:GetFrameLevel()
      if x >= left and x <= left + host.hub:GetWidth() * scale and y <= top and y >= bottom and (not level or z >= level) then best, level = host, z end
    end
  end
  return best
end

-- Native order is saved by stable character identity; samples keep session-only order.
function W:SaveConversationOrder()
  if self.transientSettings then return end
  Core.db.char.messageTabOrders = Core.db.char.messageTabOrders or {}
  local out, seen, known = {}, {}, {}
  for _, r in pairs(W.records or {}) do if r.key then known[r.key] = r.workspace or "messages" end end
  for _, frame in ipairs(self.hubOrder or {}) do
    local r = W.records[frame]
    if r and r.key then out[#out + 1] = r.key; seen[r.key] = true end
  end
  for _, key in ipairs(Core.db.char.messageTabOrders[self.hostId] or {}) do
    if #out < 100 and not seen[key] and (not known[key] or known[key] == self.hostId) then out[#out + 1] = key; seen[key] = true end
  end
  Core.db.char.messageTabOrders[self.hostId] = out
end

function W:RestoreConversationOrder()
  local saved = Core.db.char.messageTabOrders and Core.db.char.messageTabOrders[self.hostId]
  if not saved then return end
  local rank, before = {}, {}
  for i, key in ipairs(saved) do rank[key] = i end
  for i, frame in ipairs(self.hubOrder) do before[frame] = i end
  table.sort(self.hubOrder, function (a, b)
    local ar, br = W.records[a], W.records[b]
    local x, y = ar and rank[ar.key] or 10000, br and rank[br.key] or 10000
    return x == y and before[a] < before[b] or x < y
  end)
end

local function conversationPriority(item, preview)
  local record = preview and item or W.records[item] or {}
  local favorite = preview and item.favorite or not preview and W:IsFavorite(item)
  return Core.Components.WindowManager:PersonPriority(favorite, record.pinned), record
end

function W:KeepPinnedFirst(preview)
  local list = preview and self.previewConversations or self.hubOrder
  if not list or #list<2 then return end
  local selected = preview and list[self.previewSelected or 1]
  -- Preserve the player's order within the four shared priority groups.
  local groups={}
  for _,item in ipairs(list) do
    local priority=conversationPriority(item,preview)
    local group=groups[priority] or {}
    groups[priority]=group
    group[#group+1]=item
  end
  local index=0
  for priority=0,3 do
    for _,item in ipairs(groups[priority] or {}) do
      index=index+1
      list[index]=item
      if preview and item==selected then self.previewSelected=index end
    end
  end
end

function W:ReorderConversation(value, gap, preview)
  local list = preview and self.previewConversations or self.hubOrder
  if not list then return end
  local selected = preview and list[self.previewSelected or 1] or self.selected
  local old
  for i, item in ipairs(list) do if item == value then old = i; break end end
  if not old then return end
  gap = math.max(1, math.min(#list + 1, gap or #list + 1))
  table.remove(list, old)
  if gap > old then gap = gap - 1 end
  local pinnedCount = 0
  for _, item in ipairs(list) do local r = preview and item or W.records[item]; if r and r.pinned then pinnedCount = pinnedCount + 1 end end
  local record = preview and value or W.records[value]
  gap = record and record.pinned and math.min(gap, pinnedCount + 1) or math.max(gap, pinnedCount + 1)
  table.insert(list, math.max(1, math.min(#list + 1, gap)), value)
  self:KeepPinnedFirst(preview)
  if preview then
    for i, item in ipairs(list) do if item == selected then self.previewSelected = i end end
    self:RenderPreview()
  else self:SaveConversationOrder(); self:LayoutHubTabs(); self:EnsureHubTabVisible(value) end
end

-- The unified list supplies an offset for each open row in its current filter.
-- Saved contacts have their own order, and hidden conversations keep their slots.
local function sortFilter(host)
  if host.UsesUnifiedPeople and host:UsesUnifiedPeople() then return host.peopleFilter or "all" end
end

local function sortableRows(host)
  local preview = host.previewActive
  local list = host.hubOrder
  if preview then list = host.previewConversations end
  local offsets = sortFilter(host) and host.peopleOffsets
  local rows, seen, sortable = {}, {}
  for index, item in ipairs(list or {}) do
    if not offsets or offsets[index] then
      local priority, record = conversationPriority(item, preview)
      if seen[priority] then sortable = true end
      seen[priority] = true
      rows[#rows + 1] = {index = index, item = item, priority = priority, record = record}
    end
  end
  if sortable then return rows, list end
end

function W:SortConversationTabs(mode)
  local rows, list = sortableRows(self)
  if not rows then return end
  local preview = self.previewActive
  local selected = preview and list[self.previewSelected or 1] or self.selected
  local slots = {}
  for i, row in ipairs(rows) do
    slots[i] = row.index
    local record = row.record
    local name = preview and record.name or W:ConversationName(row.item)
    if (_G.canaccessvalue and not _G.canaccessvalue(name)) or type(name) ~= "string" then
      name = record.key or ""
    end
    row.name = name:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    local last = preview and record.lines[#record.lines]
    row.activity = last and last.time or record.lastActivity or 0
    row.unread = record.unread or 0
  end
  table.sort(rows, function (a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    if mode == "unread" and a.unread ~= b.unread then return a.unread > b.unread end
    if mode == "recent" and a.activity ~= b.activity then return a.activity > b.activity end
    if a.name ~= b.name then return a.name < b.name end
    return a.index < b.index
  end)
  for i, row in ipairs(rows) do list[slots[i]] = row.item end
  if preview then
    for i, item in ipairs(list) do if item == selected then self.previewSelected = i end end
    self:RenderPreview(); self:EnsurePreviewTabVisible(self.previewSelected)
  else self:SaveConversationOrder(); self:LayoutHubTabs(); self:EnsureHubTabVisible(self.selected) end
end

function W:AddConversationSortMenu(menu)
  local samples=self.previewActive and self.previewConversations or nil
  local filter = sortFilter(self)
  menu:CreateDivider()
  local label = L("Sort open conversations")
  if not sortableRows(self) then
    local button = menu:CreateButton(label, function () end)
    if button and button.SetEnabled then button:SetEnabled(false) end
    if button and button.SetTooltip then button:SetTooltip(function (tooltip)
      tooltip:SetText(L("Show two open conversations with the same favorite and pin status to sort them."))
    end) end
    return
  end
  local submenu = menu:CreateButton(label)
  for _, info in ipairs({{"name", L("Sort by name")}, {"unread", L("Most unread first")}, {"recent", L("Recent activity first")}}) do
    local mode = info[1]
    submenu:CreateButton(info[2], function ()
      if samples == self.previewConversations and filter == sortFilter(self) then self:SortConversationTabs(mode) end
    end)
  end
end

function W:TabInsertionIndex(preview, x)
  local scroll = preview and (self.previewTabScroll or self.tabScroll) or self.tabScroll
  local list = preview and self.previewConversations or self.hubOrder
  if not scroll then return 1 end
  local localX = x / scroll:GetEffectiveScale() - scroll:GetLeft() + scroll:GetHorizontalScroll()
  return math.max(1, math.min(#(list or {}) + 1, math.floor(localX / self:TabStep() + 0.5) + 1))
end

function W:ShowTabInsertion(preview, index)
  local scroll = preview and (self.previewTabScroll or self.tabScroll) or self.tabScroll
  if not scroll or self.minimized then return end
  if not self.tabInsertion then self.tabInsertion = self.hub:CreateTexture(nil, "OVERLAY"); self.tabInsertion:SetWidth(2) end
  local x = math.max(0, math.min(scroll:GetWidth() - 2, (index - 1) * self:TabStep() - scroll:GetHorizontalScroll()))
  self.tabInsertion:ClearAllPoints(); self.tabInsertion:SetPoint("TOPLEFT", scroll, "TOPLEFT", x, 0)
  self.tabInsertion:SetHeight(self:ConversationTabHeight())
  local r, g, b = self:InterfaceAccent(); self.tabInsertion:SetColorTexture(r, g, b, 1); self.tabInsertion:Show()
end

function W:EnableTabTransfer(tab, frame, preview)
  tab:RegisterForDrag("LeftButton")
  tab:SetScript("OnHide", function ()
    if tab.personHovered then self:SetConversationHover(tab,false) end
    if tab.transferCleanup then tab.transferCleanup(); tab.transferCleanup = nil end
  end)
  local function targetAt(x, y)
    local scale = self.hub:GetEffectiveScale()
    local top, left = self.hub:GetTop() * scale, self.hub:GetLeft() * scale
    local inside = x >= left and x <= left + self.hub:GetWidth() * scale and y <= top and y >= top - (self:HeaderHeight() + self:ConversationTabHeight() + 8) * scale
    if self.IsConversationList and self:IsConversationList() then inside = self:IsConversationDropArea(x, y) end
    local target = W:TabDropTarget(x, y)
    if inside and (not target or target == self) then target = self end
    return target
  end
  tab:SetScript("OnDragStart", function ()
    local current = not preview and (tab.pressedConversationGuard or W:ConversationGuard(frame))
    if current and (self.previewActive or not current()) then return end
    GameTooltip:Hide(); tab.suppressClick = true; tab:SetAlpha(0.45)
    local prior
    tab.transferCleanup = function ()
      tab:SetScript("OnUpdate", nil); tab:SetAlpha(1)
      if prior and prior.tabInsertion then prior.tabInsertion:Hide() end
      self.tabDragging = nil
    end
    self.tabDragging = tab
    tab:SetScript("OnUpdate", function (_, elapsed)
      local x, y = GetCursorPosition()
      local target = targetAt(x, y)
      if target ~= prior and prior and prior.tabInsertion then prior.tabInsertion:Hide() end
      if target then
        local scroll = preview and (target.previewTabScroll or target.tabScroll) or target.tabScroll
        if scroll and not target.minimized then
          if target.IsConversationList and target:IsConversationList() then target:ScrollListEdge(preview ~= nil, x, y, elapsed) else
          local localX = x / scroll:GetEffectiveScale() - scroll:GetLeft()
          local delta = localX < 22 and -1 or localX > scroll:GetWidth() - 22 and 1 or 0
          if delta ~= 0 and (not preview or target.previewTabScroll) then
            local child = preview and target.previewTabChild or target.tabChild
            scroll:SetHorizontalScroll(math.max(0, math.min(math.max(0, child:GetWidth() - scroll:GetWidth()), scroll:GetHorizontalScroll() + delta * 260 * math.min(0.05, elapsed or 0.016))))
          end
          end
          target:ShowTabInsertion(preview ~= nil, target:TabInsertionIndex(preview ~= nil, x, y))
        end
      end
      prior = target
    end)
    tab:SetScript("OnDragStop", function ()
      if not tab.transferCleanup then return end
      local x, y = GetCursorPosition(); local target = targetAt(x, y)
      local index = target and target:TabInsertionIndex(preview ~= nil, x, y)
      tab.transferCleanup(); tab.transferCleanup = nil
      if target and (not current or current()) then
        if not target.inMain and (not preview or target==self) then target:SetMinimized(false, true) end
        if target ~= self then
          if preview then W:MovePreviewConversation(preview, target) else W:MoveToWorkspace(frame, target.hostId); self:SaveConversationOrder() end
        end
        target:ReorderConversation(preview or frame, index, preview ~= nil)
      end
      C_Timer.After(0, function () tab.suppressClick = nil end)
    end)
  end)
end


function W:ApplyHubAppearance()
  if not self.hub then return end
  local profile=Core.db.profile
  local unified=self:UsesChatAppearance()
  local r,g,b=self:InterfaceAccent()
  local wm=Core.Components.WindowManager
  for _,region in pairs({self.hubBackground,self.hubHeaderFill,self.tabStripBackground,self.hubRule})do wm:RetirePaint(region)end
  if not self.tabStripBackground then self.tabStripBackground=self.hub:CreateTexture(nil,"BACKGROUND");wm:RetirePaint(self.tabStripBackground)end
  for _,line in ipairs(self.hubBorders or {})do line:SetColorTexture(0,0,0,0)end
  if self.hubMark then wm:StyleTitleIcon(self.hubMark,self.markHoverOwner)end
  if self.hubTitle then wm:StyleUnreadTitle(self) end
  if self.hubEmptyIcon then self.hubEmptyIcon:SetVertexColor(r,g,b)end
  if self.previewBackground then self.previewBackground:SetColorTexture(0,0,0,0)end
  local sidebar,toolbar
  if self.RoomSurfaceLayout then sidebar,toolbar=self:RoomSurfaceLayout()
  else sidebar=self.RoomSidebarWidth and self:RoomSidebarWidth() or self.IsConversationList and self:IsConversationList() and self:ConversationListWidth() or 0 end
  self:ApplyRoomStructure(sidebar,toolbar)
end


function W:ConversationNavigation(preview)
  if preview then return self.previewNavigation end
  return self.conversationNavigation
end

-- Each view has its own counter state, but both use the same header position.
function W:CreateConversationNavigation(scroll, child, preview)
  local chrome = self.hubChrome
  local nav = CreateFrame("Frame", nil, chrome)
  nav:SetFrameLevel(chrome:GetFrameLevel() + 5)
  nav.scroll, nav.child, nav.preview = scroll, child, not not preview
  if preview then self.previewNavigation = nav else self.conversationNavigation = nav end
  local manager = Core.Components.WindowManager
  local all = manager:CreateUnreadIndicator(nav)
  nav.all = all
  all:RegisterForClicks("LeftButtonUp")
  if all.SetMotionScriptsWhileDisabled then all:SetMotionScriptsWhileDisabled(true) end
  all:SetScript("OnClick", function ()
    self.hubOpenedAt=GetTime(); self.lastUserInteraction=GetTime()
    manager:HideOwnedTooltip(all)
    if self.minimized then self:SetMinimized(false) else self:ShowConversationPicker(preview, all) end
  end)
  manager:BindHeaderTooltip(all, self, function ()
    GameTooltip:SetOwner(all, "ANCHOR_TOP")
    GameTooltip:AddLine(manager:UnreadMessageText(nav.unreadTotal), 1, 1, 1)
    GameTooltip:AddLine(L("All conversations (%d)", nav.total or 0), 0.7, 0.75, 0.8)
    if self.minimized then GameTooltip:AddLine(L("Click to expand this window"), 0.7, 0.75, 0.8)
    elseif (nav.total or 0) > 0 then GameTooltip:AddLine(L("Click to find a conversation"), 0.7, 0.75, 0.8) end
    if not self.minimized and (nav.hiddenUnread or 0) > 0 then
      local hint=nav.hiddenUnread==1 and L("%d unread conversation outside this view",1)
        or L("%d unread conversations outside this view",nav.hiddenUnread)
      GameTooltip:AddLine(hint, 1, 0.75, 0.25)
    end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  all:HookScript("OnHide", function ()
    local picker = self.conversationPicker
    if picker and not not picker.preview == nav.preview then picker:Hide() end
  end)
  nav:SetShown(nav.preview == not not self.previewActive)
  scroll:HookScript("OnSizeChanged", function () self:RefreshConversationNavigation(preview) end)
  self:LayoutConversationStrip(preview)
end

function W:ConversationEntries(preview)
  local out = {}
  if preview then
    for index, c in ipairs(self.previewConversations or {}) do
      out[#out + 1] = {name = c.name, unread = c.unread or 0, favorite = c.favorite, pinned = c.pinned, index = index, value = c}
    end
  else
    for index, frame in ipairs(self.hubOrder or {}) do
      local native = _G[frame:GetName().."Tab"]
      local record = W.records[frame]
      if native and record then out[#out + 1] = {name = W:ConversationLabel(frame)..(record.battleTag and " · "..record.battleTag or ""), unread = record.unread or 0,
        favorite = W:IsFavorite(frame), pinned = record.pinned, index = index, value = frame, current = W:ConversationGuard(frame)} end
    end
  end
  return out
end

function W:RefreshConversationNavigation(preview)
  local nav = self:ConversationNavigation(preview)
  if not nav then return end
  local scroll, child = nav.scroll, nav.child
  local width = scroll:GetWidth()
  local maximum = math.max(0, child:GetWidth() - width)
  local position = math.max(0, math.min(maximum, scroll:GetHorizontalScroll()))
  if position ~= scroll:GetHorizontalScroll() then scroll:SetHorizontalScroll(position) end
  local hidden, count, unreadTotal = 0, 0, 0
  local entries = preview and self.previewConversations or self.hubOrder
  local step = self:TabStep()
  for index, entry in ipairs(entries or {}) do
    count = count + 1
    local record = preview and entry or W.records[entry]
    local unread = record and record.unread or 0
    unreadTotal = unreadTotal + unread
    local left = (index - 1) * step
    if unread > 0 and (left < position or left + step > position + width + 1) then hidden = hidden + 1 end
  end
  self:UpdateConversationCounter(nav,count,unreadTotal,hidden)
end

function W:UpdateConversationCounter(nav,count,unread,hidden)
  local manager=Core.Components.WindowManager
  local changed=nav.total~=count or nav.hiddenUnread~=hidden or nav.minimized~=self.minimized
  nav.total, nav.unreadTotal, nav.hiddenUnread, nav.minimized = count,unread,hidden,self.minimized
  local widthChanged=manager:StyleUnreadIndicator(nav.all,unread,changed)
  nav.all:SetEnabled(self.minimized or count > 0)
  local active=not self.tabGroup and self:ConversationNavigation(self.previewActive) or nil
  if self.headerConversationNavigation~=active or (widthChanged and nav==active) then
    self:LayoutHeaderStrip()
    if self:SingleRowHeader() then self:LayoutConversationStrip(self.previewActive) end
  elseif changed and nav==active and not nav.all:IsShown() and self.hubTitleButton then
    manager:RefreshOwnedTooltip(self.hubTitleButton,self.hubTitleButton.showHeaderTooltip)
  end
end

function W:PulseHeaderUnread(record)
  if self.previewActive then return end
  local nav=self.conversationNavigation
  local manager=Core.Components.WindowManager
  manager:PulseRoomUnread(self,nav and nav.all)
  if not record or self.minimized or (self.tabMinimized and not self.inMain) or not self.hub or not self.hub:IsVisible() then return end
  if Core.GetChatMotion and Core:GetChatMotion()~="normal" then return end
  if self.unifiedPeopleRefreshPending then
    -- A person can enter the Unread filter for the first time on this tick.
    self.unifiedPeopleRefreshPending[record]=self.peopleFilter or "all"
  elseif self:PulseConversationRow(record) and self.peopleFilters then
    manager:PulseUnreadText(self.peopleFilters.unread)
  end
end

function W:PulseConversationRow(record)
  local frame=record.frame
  local tab=self.hubTabs and self.hubTabs[frame]
  if self.minimized or (self.tabMinimized and not self.inMain) or self.previewActive or not tab or tab.pinRecord~=record
    or W.records[frame]~=record or record.placement~="hub" or record.unread<=0 then return end
  local manager=Core.Components.WindowManager
  if self:Settings().unreadBadges then manager:PulseUnreadText(tab.unread) end
  local picker=self.conversationPicker
  if picker and picker:IsVisible() and not picker.preview then
    for _,row in ipairs(picker.rows) do
      if row.entry and row.entry.value==frame then manager:PulseUnreadText(row.badge);break end
    end
  end
  return true
end

local pickerTextInset = 6
function W:ShowConversationPicker(preview, owner)
  if not self.conversationPicker then
    local picker = CreateFrame("Frame", nil, self.hub)
    self.conversationPicker = picker
    local inset, rowWidth = 12, 276
    picker:SetSize(rowWidth + 2 * inset, 350); picker:SetFrameStrata("DIALOG"); picker:SetClampedToScreen(true); picker:EnableMouse(true)
    -- This popup sits directly over other text, independent of chat opacity.
    local bg = picker:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.025, 0.03, 0.045, 1)
    local title = picker:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
    title:SetPoint("TOPLEFT", inset, -10); title:SetText(L("Find a conversation"))
    title:SetWidth(rowWidth - 24); title:SetJustifyH("LEFT"); title:SetWordWrap(false)
    picker.title=title
    local close = self:IconButton(picker, "close", "Close conversation picker", function () picker:Hide() end)
    close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -4)
    local search = CreateFrame("EditBox", nil, picker, "InputBoxTemplate")
    picker.search = search
    search:SetSize(rowWidth - 2 * pickerTextInset, 24)
    search:SetPoint("TOPLEFT", inset + pickerTextInset, -34); search:SetAutoFocus(false)
    search:SetMaxLetters(64)
    search:SetScript("OnEscapePressed", function () picker:Hide() end)
    search:SetScript("OnTextChanged", function () picker.offset = 0; self:RefreshConversationPicker() end)
    search:SetScript("OnEnterPressed", function ()
      local first=picker.rows[1]
      if first.entry and first:IsShown() then self:ChoosePickerConversation(first.entry) end
    end)
    picker.rows = {}
    for i = 1, 9 do
      local row = CreateFrame("Button", nil, picker)
      row:SetSize(rowWidth, 27); row:SetPoint("TOPLEFT", inset, -66 - (i - 1) * 28)
      row:SetNormalFontObject("SunderChatDockFont"); row:SetText(" ")
      local name=row:GetFontString()
      name:ClearAllPoints();name:SetPoint("LEFT",pickerTextInset,0)
      row.badge=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      row.badge:SetPoint("RIGHT",-pickerTextInset,0)
      if i==1 then
        picker.selection=row:CreateTexture(nil,"BACKGROUND")
        picker.selection:SetAllPoints()
      end
      row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8"); row:GetHighlightTexture():SetVertexColor(0.5, 0.7, 1, 0.12)
      row:SetScript("OnMouseDown",function() row.pressed=row.entry end)
      row:SetScript("OnClick", function ()
        local entry=row.pressed or row.entry
        row.pressed=nil
        if row.entry and entry.value==row.entry.value then self:ChoosePickerConversation(entry) end
      end)
      picker.rows[i] = row
    end
    picker.status = picker:CreateFontString(nil, "OVERLAY", "SunderChatDockFont")
    picker.status:SetPoint("BOTTOMLEFT", inset, 10); picker.status:SetTextColor(0.65, 0.7, 0.8)
    picker.status:SetWidth(rowWidth); picker.status:SetWordWrap(false); picker.status:SetJustifyH("LEFT")
    picker.setRailOffset=function(_,offset)
      picker.offset=math.floor(offset+.5)
      self:RenderConversationPicker()
    end
    picker:EnableMouseWheel(true)
    picker:SetScript("OnMouseWheel", function (_, delta)
      picker.offset = (picker.offset or 0) - delta * 3
      self:RenderConversationPicker()
    end)
    picker:SetScript("OnHide", function () search:ClearFocus() end)
    local skin = Core:GetModule("Ellesmere").skin
    if skin and skin.EditBox then skin.EditBox(search) end
  end
  local picker = self.conversationPicker
  picker.preview, picker.offset = preview, 0
  picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -4)
  picker.search:SetText(""); picker:Show(); picker.search:SetFocus()
  self:RefreshConversationPicker()
end

function W:RefreshConversationPicker()
  local picker = self.conversationPicker
  if not picker or not picker.status then return end
  local query = (picker.search:GetText() or ""):lower()
  local matches = {}
  for _, entry in ipairs(self:ConversationEntries(picker.preview)) do
    if query == "" or entry.name:lower():find(query, 1, true) then matches[#matches + 1] = entry end
  end
  table.sort(matches, function (a, b)
    if (a.unread > 0) ~= (b.unread > 0) then return a.unread > 0 end
    if not not a.pinned ~= not not b.pinned then return not not a.pinned end
    if not not a.favorite ~= not not b.favorite then return not not a.favorite end
    return a.name < b.name
  end)
  picker.matches = matches
  self:RenderConversationPicker()
end

function W:RenderConversationPicker()
  local picker=self.conversationPicker
  local matches,page=picker.matches,#picker.rows
  local r,g,b=self:InterfaceAccent()
  picker.selection:SetColorTexture(r,g,b,.12)
  local manager=Core.Components.WindowManager
  manager:ApplyWindowTitle(picker.title)
  self:ApplyConversationFont(picker.status)
  Core:GetModule("Fonts"):ApplyLabel(picker.search,self:ConversationFontSize(),self:UsesChatAppearance() and "windowTitleFont" or "headerFont")
  picker.search:SetJustifyH("LEFT")
  local nameSize=math.min(manager:MemberListSize(),22) -- 27-unit picker rows
  picker.offset = math.max(0, math.min(picker.offset or 0, math.max(0, #matches - page)))
  for i, row in ipairs(picker.rows) do
    local entry = matches[picker.offset + i]
    row.entry = entry; row:SetShown(entry ~= nil)
    if entry then
      local label=row:GetFontString()
      manager:ApplyMemberFont(label,nameSize,row)
      local size=math.min(nameSize,16)
      manager:ApplyMemberFont(row.badge,size)
      local width=manager:UpdateUnreadBadge(row.badge,entry.unread,size,true,entry.value)
      label:SetWidth(row:GetWidth()-2*pickerTextInset-(entry.unread>0 and width+8 or 0))
      local flags = (entry.favorite and "|TInterface\\AddOns\\Sunder\\Media\\Icons\\favorite.tga:12|t " or "")
        ..(entry.pinned and "|TInterface\\AddOns\\Sunder\\Media\\Icons\\pin.tga:12|t " or "")
      row:SetText(flags..manager:FormatPersonName(entry.name))
      label:SetJustifyH("LEFT");label:SetWordWrap(false)
    end
  end
  Core.Components.WindowManager:UpdateScrollRail(picker,#matches>page,page*28,#matches,page,picker.offset,picker.setRailOffset,62)
  local status=#matches==0 and L("No matching conversations.") or #matches==1 and L("1 conversation") or L("%d conversations", #matches)
  if #matches>page then status=L("%d–%d of %d", picker.offset+1,picker.offset+page,#matches) end
  picker.status:SetText(status)
end

function W:ChoosePickerConversation(entry)
  local picker = self.conversationPicker
  if not picker:IsShown() then return end
  picker:Hide()
  if not not picker.preview~=not not self.previewActive then return end
  if picker.preview then
    for index, c in ipairs(self.previewConversations or {}) do if c == entry.value then self:SelectPreviewConversation(index); break end end
  elseif entry.current and self.hubTabs[entry.value] then
    local accepted,skipInput=entry.current(true)
    if accepted then self:SelectConversation(entry.value, false, skipInput) end
  end
end


function W:SaveMessageWindowState(explicitOpen)
  -- Open, tab selection and minimize can beat deferred restore. Discard just that
  -- room's snapshot, even if it is popped out again before restore runs.
  if W.pendingWindowStates and (self.inMain or self.tabMinimized or self.tabGroup or (explicitOpen and W.restoringWindowState)) then
    W.pendingWindowStates[self.hostId or "messages"] = {superseded = true}
  end
  if self.dockTransition or not self.hubReady or self.transientSettings or W.restoringWindowState or W.windowStateShutdown
    or W.startingSimulation or W.previewSimulation or self.previewActive or self.previewWindowState
    or not W:Settings().enabled or not UIParent:IsShown() then return end
  Core.db.char.messageWindowStates = Core.db.char.messageWindowStates or {}
  Core.db.char.messageWindowStates[self.hostId or "messages"] = {
    open = self.hub:IsShown() or self.tabMinimized or self.windowManuallyClosed == false, minimized = not not self.minimized, tabMinimized=not not self.tabMinimized,
  }
end

function W:CloseMessages()
  if self.tabGroup then Core.Components.WindowManager:RemoveGroupMember(self) end
  Core.Components.WindowManager:RemoveMinimizedTab(self)
  self.windowManuallyClosed = true
  if self.selected then Core:GetModule("UIManager"):ReleaseMessageInput(self.selected) end
  if self.hub then self.hub:Hide() end
  self:SaveMessageWindowState()
end

function W:BeginMessageWindowRestore()
  W:EnsureWorkspaces()
  W.restoringWindowState = true
  W.pendingWindowStates = {}
  for id, state in pairs(Core.db.char.messageWindowStates) do
    W.pendingWindowStates[id] = {open = state.open, minimized = state.minimized, tabMinimized=state.tabMinimized}
  end
end

-- Present the shell without invoking the user's Open/Select command.
function W:ShowRememberedWindow(minimized)
  self:EnsureHub()
  self.hubOpenedAt = GetTime()
  self.hub:Show()
  Core.Components.WindowManager:SetChatWindowBaseAlpha(self.hub, 1)
  self:SetMinimized(not not minimized, true)
  self:LayoutHub()
end

function W:RestoreMessageWindows()
  local states = W.pendingWindowStates or Core.db.char.messageWindowStates or {}
  local settings = W:Settings()
  -- Inline routing leaves a saved main tab dormant until managed routing returns.
  local dormantTab = settings.mode == "inline" and states.messages and states.messages.tabMinimized
  if settings.enabled then
    local closedMain = states.messages and states.messages.open == false and settings.mode ~= "inline"
    -- Older versions had no visibility record. Keep-open gives Messages a
    -- sensible first-upgrade state, while untouched extra groups stay closed.
    if states.messages == nil then states.messages = {open = not not settings.keepMessagesOpen} end
    for id, state in pairs(states) do
      if not state.superseded and (id == "messages" or Core.db.char.messageWorkspaces[id]) then
        local host = W:GetWorkspace(id)
        if not (host == W and dormantTab) and not host.previewActive and not host.transientSettings then
          -- Restore directly into General without showing or selecting the float.
          if (host == W and closedMain) or (state.open and state.tabMinimized) then
            host:EnsureHub()
            Core.Components.WindowManager:SetTabMinimized(host, true)
          else
            host.windowManuallyClosed = not state.open
            if state.open then host:ShowRememberedWindow(state.minimized)
            elseif host.hub then host.hub:Hide() end
          end
        end
      end
    end
  end
  W.restoringWindowState, W.pendingWindowStates = nil, nil
  for _, host in pairs(W.workspaces or {}) do
    if host ~= W or not dormantTab then host:SaveMessageWindowState() end
  end
  local manager=Core.Components.WindowManager
  if settings.enabled and settings.mode~="inline" and manager.ScheduleGroupRestore then manager:ScheduleGroupRestore() end
end

-- One metric source for real chats, previews, minimized shells and drop targets.
local function metric(key, default, low, high)
  return math.max(low, math.min(high, tonumber(W:Settings()[key]) or default))
end
function W:BodyPadding()
  return Core.Components.WindowManager:BodyPadding()
end
function W:UsesChatAppearance() return self:Settings().hubMatchChat ~= false end
function W:InterfaceTextSize()
  return self:UsesChatAppearance() and math.max(8, math.min(32, tonumber(Core.db.profile.tabFontSize) or 13)) or metric("tabFontSize", 12, 10, 18)
end
function W:ToolbarIconSize()
  local wm=Core.Components.WindowManager
  return self:UsesChatAppearance() and wm:TitleIconSize() or metric("toolbarIconSize", wm.HEADER_ICON_SIZE, 12, 22)
end
function W:HeaderPadding()
  return self:UsesChatAppearance() and math.max(4, math.min(12, tonumber(Core.db.profile.textLeftPadding) or 4)) or metric("headerPadding", 7, 4, 16)
end
function W:SingleRowHeader() return not self.inMain and not self.tabGroup and self:UsesChatAppearance() and self:Settings().singleRowHeader ~= false end
function W:ContentTop() return self:SingleRowHeader() and 0 or self:HeaderHeight() end
function W:PreviewTop() return self:SingleRowHeader() and 0 or self:HeaderHeight() end
function W:PreviewBodyTop() return self:SingleRowHeader() and self:HeaderHeight() or self:ConversationTabHeight() end
function W:LayoutConversationStrip(preview)
  local scroll = preview and self.previewTabScroll or self.tabScroll
  if not scroll then return end
  local manager=Core.Components.WindowManager
  scroll:ClearAllPoints()
  if self:SingleRowHeader() or self.minimized then
    local y = -(manager:HeaderHeight() - self:ConversationTabHeight()) / 2
    scroll:SetPoint("TOPLEFT", self.hub, "TOPLEFT", self.headerTitleEnd or 118, y)
    scroll:SetPoint("TOPRIGHT", self.hub, "TOPRIGHT", -(self.headerActionWidth or 92), y)
  elseif preview then
    scroll:SetPoint("TOPLEFT", self.previewFrame, "TOPLEFT")
    scroll:SetPoint("TOPRIGHT", self.previewFrame, "TOPRIGHT")
  else
    -- An editor above the transcript must leave this row beside its
    -- owning header, including when a reply temporarily borrows a box.
    scroll:SetPoint("TOPLEFT", self.hub, "TOPLEFT", 0, -self:ContentTop())
    scroll:SetPoint("TOPRIGHT", self.hub, "TOPRIGHT", 0, -self:ContentTop())
  end
end

function W:HeaderHeight()
  return Core.Components.WindowManager:HeaderHeight()
end
function W:ConversationTabHeight()
  if self:SingleRowHeader() then return Core.Components.WindowManager:HeaderRowHeight() end
  if self:UsesChatAppearance() then return math.max(Constants.DOCK_HEIGHT, self:ConversationFontSize() + 8) end
  return math.max(Constants and Constants.DOCK_HEIGHT or 28, metric("conversationTabHeight", 28, 28, 44))
end
function W:TabWidth() if self:UsesChatAppearance() then return math.max(110, math.min(240, self:ConversationFontSize() * 10 + 40)) end; return metric("conversationTabWidth", 170, 130, 260) end
function W:TabStep() return self:TabWidth() + 1 end

function W:WorkspaceFont(label, size, button)
  if not label then return end
  -- Supporting text keeps its own metrics, independent of the title and people list.
  local font=Core:GetModule("Fonts"):ApplyLabel(label,size,self:UsesChatAppearance() and "tabFont" or "headerFont")
  if font and button then Core.Components.WindowManager:BindButtonFont(button,font) end
end

function W:ConversationFontSize()
  return self:UsesChatAppearance() and Core.Components.WindowManager:WindowTitleSize() or self:InterfaceTextSize()
end

-- A pooled conversation can move between a member list and a tab strip.
-- Rebind the button as well as its label when its role changes.
function W:ApplyConversationFont(label,button)
  if self:UsesChatAppearance() then
    local manager=Core.Components.WindowManager
    if button then manager:BindTitleButtonFont(button) end
    manager:ApplyWindowTitle(label)
  else
    self:WorkspaceFont(label,self:ConversationFontSize(),button)
  end
end

function W:ConfigureTabPin(tab, record, action)
  if not tab.pinControl then tab.pinControl = self:IconButton(tab, "pin", "Pin / unpin this conversation", function () end) end
  tab.pinRecord = record
  tab.pinControl:SetScript("OnClick", action)
end

function W:ToggleConversationPin(frame)
  local r = W.records and W.records[frame]
  if not r then return end
  r.pinned = not r.pinned
  if r.key and Core.db.char.whisperPeoplePins then Core.db.char.whisperPeoplePins[r.key]=r.pinned or nil end
  local host = W:HubFor(frame)
  if r.placement == "hub" then
    if r.pinned then host:ReorderConversation(frame, 1, false) else host:KeepPinnedFirst(false); host:SaveConversationOrder(); host:LayoutHubTabs() end
  end
  W:UpdateBadges(); W:Save()
end

-- Badge updates visit every open tab. Measure only when its label or available
-- space changes, including after a list layout or a native slot rebind.
local function fitTabName(tab,label,width)
  local name=tab.lastPreviewLabel or tab.lastLabel
  if not name then return end
  local face,size,flags=label:GetFont()
  local scale=tab:GetEffectiveScale()
  local fit=tab.stripNameFit
  local measure=label.GetUnboundedStringWidth or label.GetStringWidth
  if fit and fit.name==name and fit.width==width and fit.face==face and fit.size==size
    and fit.flags==flags and fit.scale==scale and fit.measure==measure then return end
  Core.Components.WindowManager:FitPersonName(label,name,width)
  tab.stripNameFit={name=name,width=width,face=face,size=size,flags=flags,scale=scale,measure=measure}
end

function W:PaintConversationLabel(tab)
  local record=tab.pinRecord
  if not record or tab.unread and (tab.unread.headerUnreadCount or 0)>0 then return end
  local label=tab:GetFontString()
  if tab.personHovered then label:SetTextColor(1,.93,.76);return end
  local selected=tab.previewBound and tab.previewIndex==self.previewSelected or record.frame and self.selected==record.frame
  label:SetTextColor(self:ConversationLabelColor(selected,tab.previewBound or record.frame))
end

function W:SetConversationHover(tab,active)
  if self:IsConversationList() then
    Core.Components.WindowManager:SetPersonHover(tab,active)
  else
    tab.personHovered=active
    self:PaintConversationLabel(tab)
  end
end

function W:StyleConversationTab(tab)
  local pad = self:UsesChatAppearance() and self:HeaderPadding() or metric("tabPadding", 6, 4, 12)
  local manager=Core.Components.WindowManager
  local inline=self:SingleRowHeader()
  local fontSize = self:ConversationFontSize()
  local icon = self:UsesChatAppearance() and math.max(10, math.min(16, fontSize + 1)) or math.max(15, fontSize)
  tab:SetSize(self:TabWidth(), self:ConversationTabHeight())
  local left,right=pad+(icon+4)*2+4,pad
  if tab.unread then
    self:ApplyConversationFont(tab.unread)
    local count=self:Settings().unreadBadges and tab.pinRecord and tab.pinRecord.unread or 0
    local width=manager:UpdateUnreadBadge(tab.unread,count,fontSize,true,tab.pinRecord)
    if count>0 then right=width+10 end -- 5 on the right and 5 before the count
  end
  local label = tab:GetFontString()
  if label then
    self:ApplyConversationFont(label,tab)
    if tab.unread and tab.pinRecord and not manager:StyleUnreadTab(tab.unread,label) then
      self:PaintConversationLabel(tab)
    end
    label:ClearAllPoints(); label:SetPoint("LEFT", left, 0)
    label:SetWordWrap(false);label:SetJustifyH("LEFT")
    local width=math.max(1,tab:GetWidth()-left-right)
    label:SetWidth(width)
    fitTabName(tab,label,width)
    if inline then
      manager:CenterHeaderLabel(label)
    else
      label:SetHeight(self:ConversationTabHeight())
      label:SetJustifyV("MIDDLE")
    end
  end
  if tab.pinControl then
    local pin = tab.pinControl
    pin.tooltipBeside=nil
    pin:ClearAllPoints(); pin:SetPoint("LEFT", pad + icon + 4, 0)
    pin:SetSize(icon + 4, self:ConversationTabHeight() - 4); pin.icon:SetSize(icon, icon)
    self:StyleWindowIcon(pin)
    Core.Components.WindowManager:SetActionSelected(pin,tab.pinRecord and tab.pinRecord.pinned,"pin")
  end
  if tab.favoriteButton then
    local star = tab.favoriteButton
    star.tooltipBeside=nil
    star:ClearAllPoints(); star:SetPoint("LEFT", pad, 0)
    star:SetSize(icon + 4, self:ConversationTabHeight() - 4); star.icon:SetSize(icon, icon)
    self:StyleWindowIcon(star)
  end
end

function W:LayoutHeaderStrip()
  if self.inMain then self.hubChrome:Hide();return end
  local manager=Core.Components.WindowManager
  local pad,icon=self:HeaderPadding(),self:ToolbarIconSize()
  local nav=not self.tabGroup and self:ConversationNavigation(self.previewActive) or nil
  self.headerConversationNavigation=nav
  if self.conversationNavigation then self.conversationNavigation:SetShown(nav==self.conversationNavigation) end
  if self.previewNavigation then self.previewNavigation:SetShown(nav==self.previewNavigation) end
  if nav then
    manager:ApplyWindowTitle(nav.all:GetFontString())
  end
  self.hubMark:SetSize(icon, icon)
  self.hubMark:SetShown(not self:UsesChatAppearance() or Core.db.profile.chatTitleIcons ~= false)
  local titleInset,actionInset=manager:LayoutTitleLead(self.hubChrome,nav and nav.all,self.hubMark)
  if nav then
    nav:ClearAllPoints(); nav:SetPoint("LEFT",self.hubChrome,"LEFT",actionInset,0)
    nav:SetSize(nav.all:GetWidth(),manager:HeaderRowHeight())
  end
  self.hubActionButtons.Favorite:Hide(); self.hubActionButtons.Pin:Hide()
  self.hubActionButtons.Detach:Hide(); self.hubActionButtons.Reply:Hide()
  local reserved,titleWidth=manager:RoomHeaderMinimumWidth(self,titleInset)
  if self:SingleRowHeader() then
    titleWidth=math.max(52,math.min(100,manager:WindowTitleSize()*7))
    self.headerTitleEnd=titleInset+titleWidth+pad
    reserved=self.headerTitleEnd+48+pad
  end
  local actionWidth,minimumActionWidth=manager:LayoutHeaderActions(self,self.hubChrome,pad,reserved)
  self.headerActionWidth=actionWidth+pad
  self.minimumWorkspaceWidth=minimumActionWidth+reserved
  manager:LayoutRoomTitle(self,titleInset,self.headerActionWidth,titleWidth)
  manager:UpdateRoomTitle(self)
end
function W:ApplyWorkspaceMetrics()
  if not self.hubChrome then return end
  local height = self:HeaderHeight()
  local manager=Core.Components.WindowManager
  self.hubChrome:SetHeight(height)
  self:LayoutHeaderStrip()
  if self.conversationPicker and self.conversationPicker:IsShown() and self.conversationPicker.matches then
    self:RenderConversationPicker()
  end
  if not manager:UsesMainGeometry(self) and not self.minimized and not self.collapseAnimation then
    local w,h=manager:ClampWindowSize(self.hub:GetWidth(),self.hub:GetHeight(),self)
    if w~=self.hub:GetWidth() or h~=self.hub:GetHeight() then self.hub:SetSize(w,h)end
  end
  self.hubRule:ClearAllPoints(); self.hubRule:SetPoint("BOTTOMLEFT", self.hubChrome, "BOTTOMLEFT")
  self.hubRule:SetPoint("BOTTOMRIGHT", self.hubChrome, "BOTTOMRIGHT")
  local list = self.IsConversationList and self:IsConversationList()
  if not list then self.tabScroll:SetHeight(self:ConversationTabHeight()); self.tabChild:SetHeight(self:ConversationTabHeight()) end
  if self.previewFrame and self.previewTabScroll and self.previewBody then
    self.previewFrame:ClearAllPoints(); self.previewFrame:SetPoint("TOPLEFT", self.hub, "TOPLEFT", 0, -self:PreviewTop()); self.previewFrame:SetPoint("BOTTOMRIGHT")
    if not list then self.previewTabScroll:SetHeight(self:ConversationTabHeight()); self.previewTabChild:SetHeight(self:ConversationTabHeight()) end
    self.previewBody:ClearAllPoints(); self.previewBody:SetPoint("TOPLEFT", self.previewFrame, "TOPLEFT", self:BodyPadding(), -self:PreviewBodyTop()-self:BodyPadding())
    self.previewBody:SetPoint("BOTTOMRIGHT", self.previewFrame, "BOTTOMRIGHT", -Core.Components.WindowManager:ScrollRightInset(self:BodyPadding()), self:BodyPadding())
    if self.previewActive then self:UpdatePreviewBadges() end
  end
  if self.collapseAnimation and self.finishCollapse then self.finishCollapse() end
  if self.minimized then
    if not manager:UsesMainGeometry(self) then self.hub:SetHeight(height) end
  else self:LayoutHub() end
  self:LayoutConversationStrip(false); self:LayoutConversationStrip(true)
  self:LayoutHubTabs()
  self:ApplyHubAppearance()
  if self.minimized then self:PresentWindowBody(false, 1); self:PresentCollapsedHeader() end
  if self.appliedTabHeight ~= self:ConversationTabHeight() or self.appliedContentTop ~= self:ContentTop() then
    self.appliedContentTop = self:ContentTop()
    self.appliedTabHeight = self:ConversationTabHeight()
    for _, frame in ipairs(self.hubOrder or {}) do
      local window = Core:GetModule("UIManager"):GetChatWindow(frame)
      if window then
        local smf = window.slidingMessageFrame
        smf:RefreshLayout(true)

      end
    end
  end
end

