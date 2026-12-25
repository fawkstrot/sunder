local Core, Constants, Utils = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local L = Core.Translate or string.format
local WM = Core.Components.WindowManager

Core.defaults.profile.whispers = {
  idleWhisperAction = "minimize",
  minimizedPreviewUntilRead = true, minimizedPreviews = true, minimizedPreviewRows = 5, minimizedPreviewTime = 20,
  conversationLayout = "list", singleRowHeader = false, hubMatchChat = true, hubUseChatFade = true,
  headerFont = "INHERIT", headerFontFlags = "", headerFontSize = 14, tabFontSize = 12,
  toolbarIconSize = WM.HEADER_ICON_SIZE, headerPadding = 7, toolbarSpacing = 3,
  conversationTabWidth = 170, conversationTabHeight = 28, tabPadding = 6,
  minimizeEdge = "TOP",
  hubBackgroundColor = {r = 0.035, g = 0.04, b = 0.05},
  hubBackgroundOpacity = 0.96, hubHeaderOpacity = 0.96, hubBorderOpacity = 0.35,
  enabled = true, mode = "hub", suppress = true, autoSelect = false,
  visibility = "timer", holdTime = 90, fadeTime = 0.6, keepUnread = true,
  keepMessagesOpen = true, previewSound = true, previewAutoNotify = false, previewInterval = 5,
  previewConversations = 10, previewLines = 40, previewBatchSize = 50,
  showOnIncoming = true, unreadBadges = true, timestamps = true,
  resetOnInteraction = true,
  timestampFormat = "[%H:%M]", soundEnabled = true, sound = "soft",
  customSound = "", soundChannel = "Master", soundCooldown = 2,
  replaceNativeSound = true,
  muteInCombat = false, muteDND = true, soundOnlyUnfocused = false,
  hubWidth = 540, hubHeight = 340, hubPoint = "CENTER", hubX = 0, hubY = 100,
}

local function accessible(value)
  return not _G.canaccessvalue or _G.canaccessvalue(value)
end

function W:Settings() return Core.db.profile.whispers end

function W:IsWhisper(frame)
  return frame and (frame.chatType == "WHISPER" or frame.chatType == "BN_WHISPER")
end

-- A disconnect removes presence, not evidence that an alias changed hands.
-- Only the original full tag can resolve a lookup mismatch. A contradictory
-- incoming event (accountConflict) remains fatal for this record.
local function observeAccount(record,id,info)
  if record and record.accountConflict then return end
  local reported=info and info.bnetAccountID
  local tag=info and info.battleTag
  if not accessible(tag) or type(tag)~="string" or not tag:match("^[^|#]+#%d+$") then tag=nil end
  local prior=record and (record.verifiedAccountID or record.paneAccountID)
  local bound=record and record.battleTag
  local matches=bound and tag and bound:lower()==tag:lower()
  if (accessible(reported) and reported and reported~=id)
    or (bound and tag and not matches) or (prior and id and prior~=id and not matches) then
    if record then record.accountMismatch=true;record.verifiedAccountID=nil end
    return
  end
  if record and record.accountMismatch then
    local target=record.frame.chatTarget
    if not matches or not accessible(reported) or reported~=id or not accessible(target) or target~=record.paneTarget then return end
    record.accountMismatch=nil
  end
  if not tag then return nil, id~=nil and record and record.verifiedAccountID==id, true end
  if record then
    record.battleTag=tag
    -- Keep the last known binding for comparison across disconnects. Only
    -- verifiedAccountID authorizes input when the full tag is unavailable.
    record.paneAccountID=id
    record.verifiedAccountID=id
  end
  return tag
end

function W:AccountTag(frame)
  local id=Utils.battleNetAccountID(frame.chatTarget)
  return observeAccount(self.records and self.records[frame],id,Utils.battleNetAccountInfo(id))
end

function W:ConversationLabel(frame)
  local name,character=self:ConversationName(frame)
  if frame.chatType=="BN_WHISPER" and not character then
    return "BN · "..(accessible(name) and type(name)=="string" and name or "Battle.net")
  end
  return name
end

function W:GetInputDestination(frame)
  if not frame or not frame.inUse then return end
  local kind, target = frame.chatType, frame.chatTarget
  if not accessible(kind) or not accessible(target) then return end
  if kind == "BN_WHISPER" then
    local record=self.records and self.records[frame]
    if record and record.accountConflict then return end
    if _G.BNet_GetBNetIDAccount or record and record.accountMismatch then
      local tag,verified=self:AccountTag(frame)
      if not tag and not verified then return end
    end
    target = Utils.battleNetInputTarget(target)
    if target then return kind, target end
  elseif kind == "WHISPER" and type(target) == "string" and target ~= "" and not target:find("|K", 1, true) then
    return kind, target
  end
end

function W:IsMessageInputAvailable(frame)
  if not self:GetInputDestination(frame) then return false end
  if self:Settings().enabled and self.records and self.records[frame] then
    return self:IsConversationDisplayed(frame,true)
  end
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  return window and window.slidingMessageFrame and window.slidingMessageFrame:IsVisible()
end

local function normalizedRealm(value)
  if accessible(value) and type(value)=="string" and value:find("%S") and not value:find("|",1,true) then
    return value:gsub("%s",""):lower()
  end
end
local function localRealm()
  return GetNormalizedRealmName and normalizedRealm(GetNormalizedRealmName()) or GetRealmName and normalizedRealm(GetRealmName())
end
function W:LocalNameAlias(key)
  local realm=localRealm()
  if not realm then return end
  local name,suffix=key:match("^(.+)%-(.+)$")
  if not suffix then return key.."-"..realm end
  if normalizedRealm(suffix)==realm then return name end
end
-- Notification decoration only. Never make the account a character contact.
function W:IsNotificationFavorite(frame,args)
  if W:IsFavorite(frame) then return true end
  local record=W.records and W.records[frame]
  local key=args and args.battleNetCharacterKey
  if not record or frame.chatType~="BN_WHISPER" or record.accountConflict or record.accountMismatch
    or not accessible(key) or type(key)~="string" or not accessible(args.battleNetAccountID)
    or not args.battleNetAccountID or args.battleNetAccountID~=record.verifiedAccountID then return false end
  return W:IsPersonFavorite(key) or W:IsPersonFavorite(W:LocalNameAlias(key))
end

function W:Key(frame)
  local target = frame and frame.chatTarget
  if frame and frame.chatType == "WHISPER" and accessible(target)
    and type(target) == "string" and target ~= "" and not target:find("|K", 1, true) then
    return target:lower()
  end
end

-- A native frame can be closed and reused while a menu or picker is open.
-- Check both that instance of the conversation and its original recipient.
local function paneTarget(frame)
  local target=frame.chatTarget
  if accessible(target) and (type(target)=="number" and target>0 or type(target)=="string" and target~="") then
    return target
  end
end

local function paneIdentity(frame,record)
  if not record or record.accountConflict or frame.chatType~="BN_WHISPER" then return end
  local target=paneTarget(frame)
  if not target or target~=record.paneTarget then return end
  local id=Utils.battleNetAccountID(target)
  local tag,verified,unavailable=observeAccount(record,id,Utils.battleNetAccountInfo(id))
  if not tag and not unavailable then return end
  return target,id,tag,verified
end

function W:ConversationGuard(frame)
  local record=W.records and W.records[frame]
  local kind=frame.chatType
  local key=W:Key(frame)
  local target,account,tag=paneIdentity(frame,record)
  return function(allowLocal)
    if not record or not frame.inUse or W.records[frame]~=record or frame.chatType~=kind then return false end
    if kind=="WHISPER" then return key and key==record.key and W:Key(frame)==key end
    if not target then return false end
    local name,id,current,verified=paneIdentity(frame,record)
    if name~=target or id and account and id~=account then return false end
    if account and account==id and (tag and current==tag or not tag and (current or verified)) then return true end
    -- A visible pane can still be read or closed offline. Never use this
    -- weaker match to select an editor or perform a recipient action.
    if allowLocal then
      local window=Core:GetModule("UIManager"):GetChatWindow(frame)
      return window and window.chatFrame==frame, true
    end
    return false
  end
end

function W:ConversationMenuButton(menu,frame)
  local current=frame and W:ConversationGuard(frame)
  return function(label,action)
    menu:CreateButton(L(label),function()
      if not current or current() then action() end
    end)
  end
end

-- Build a contact key from the session itself, before display-only name expansion.
local function sessionKey(game,name,realm)
  if not accessible(game.realmName) or not accessible(realm) or not accessible(game.wowProjectID)
    or game.wowProjectID and _G.WOW_PROJECT_ID and game.wowProjectID~=_G.WOW_PROJECT_ID then return end
  -- GetPlayerInfoByGUID uses "" for a same-realm character. Missing presence
  -- realm data alone carries no such guarantee.
  local session=normalizedRealm(game.realmName)
  local player=realm=="" and localRealm() or normalizedRealm(realm)
  -- Without a local GUID lookup, a name and realm can belong to another
  -- WoW edition. Require the presence record to confirm this client.
  if not player and (not game.wowProjectID or game.wowProjectID~=_G.WOW_PROJECT_ID) then return end
  if session and player and session~=player then return end
  if (session or player) and not name:find("-",1,true) then return name:lower().."-"..(session or player) end
end

local function onlineBattleNetCharacter(game)
  if accessible(game) and type(game)=="table" and accessible(game.isOnline)
    and game.isOnline and accessible(game.clientProgram) and game.clientProgram==(_G.BNET_CLIENT_WOW or "WoW")
    and accessible(game.characterName) and type(game.characterName)=="string"
    and game.characterName~="" and not game.characterName:find("|",1,true) then
    -- Forever's player-name API may include the surname omitted by presence.
    local guid=game.playerGuid
    if accessible(guid) and type(guid)=="string" and guid:match("^Player%-") and _G.GetPlayerInfoByGUID then
      local ok,_,_,_,_,_,full,realm=pcall(_G.GetPlayerInfoByGUID,guid)
      if ok and accessible(full) and type(full)=="string" and not full:find("|",1,true)
        and (full==game.characterName or full:sub(1,#game.characterName+1)==game.characterName.." ") then
        return full,sessionKey(game,full,realm)
      end
      if not ok or not accessible(full) or full~=nil then return game.characterName end
    end
    return game.characterName,accessible(guid) and sessionKey(game,game.characterName)
  end
end

-- With no receipt GUID the account's active game and the enumerated WoW
-- session must agree. The desktop app supplies no competing character.
local function agreesWithPrimary(game,primaryKey,session,key)
  if not accessible(game) then return false end
  if game==nil then return true end
  if type(game)~="table" or not accessible(game.isOnline) or not accessible(game.clientProgram) then return false end
  if game.isOnline==false or game.clientProgram and game.clientProgram~=(_G.BNET_CLIENT_WOW or "WoW") then return true end
  if not key or primaryKey~=key then return false end
  local a,b=game.playerGuid,session.playerGuid
  return accessible(a) and accessible(b) and (not a or not b or a==b)
end

function W:BattleNetCharacterName(accountID,guid,record)
  if not accessible(accountID) or type(accountID)~="number" or accountID<=0 then return end
  local api=_G.C_BattleNet
  if accessible(guid) and guid=="" then guid=nil end
  local trusted=accessible(guid) and (guid==nil or type(guid)=="string" and guid:match("^Player%-"))
  if not trusted then guid=nil end
  local info=Utils.battleNetAccountInfo(accountID)
  if record then
    observeAccount(record,accountID,info)
    if record.accountConflict or record.accountMismatch then return end
  end
  if not info then return end
  if not accessible(info.bnetAccountID) or info.bnetAccountID and info.bnetAccountID~=accountID then return end
  local game=info.gameAccountInfo
  local function result(character,key)
    local label=character and self:ConversationName({chatType="WHISPER",chatTarget=character})
    return label,info,trusted and label==character and key or nil
  end
  local matchedAccount
  if guid and api.GetAccountInfoByGUID then
    local matched,account=pcall(api.GetAccountInfoByGUID,guid)
    if not matched or not accessible(account) or account and (type(account)~="table"
      or not accessible(account.bnetAccountID) or account.bnetAccountID~=accountID) then trusted=false
    else matchedAccount=account end
  end
  local name,key=onlineBattleNetCharacter(game)
  if guid and name and accessible(game.playerGuid) and game.playerGuid==guid then
    return result(name,key)
  end
  if matchedAccount and api.GetGameAccountInfoByGUID then
    local resolved,session=pcall(api.GetGameAccountInfoByGUID,guid)
    if resolved then
      local character,identity=onlineBattleNetCharacter(session)
      if character then return result(character,accessible(session.playerGuid) and session.playerGuid==guid and identity) end
    end
  end
  -- Account-level presence can select the desktop app or another active game.
  -- Inspect only this friend's sessions, and never guess between WoW alts.
  if _G.BNGetFriendIndex and api.GetFriendNumGameAccounts and api.GetFriendGameAccountInfo then
    local primaryKey=key
    key=nil
    local found,index=pcall(_G.BNGetFriendIndex,accountID)
    if found and accessible(index) and type(index)=="number" and index>0 then
      local counted,count=pcall(api.GetFriendNumGameAccounts,index)
      if counted and accessible(count) and type(count)=="number" and count>32 then return nil,info end
      if counted and accessible(count) and type(count)=="number" and count>0 and count<=32 then
        local candidate,characters=nil,0
        for i=1,count do
          local success,session=pcall(api.GetFriendGameAccountInfo,index,i)
          if not success or not accessible(session) or type(session)~="table" then return nil,info end
          local character,identity=onlineBattleNetCharacter(session)
          if character then
            if guid and accessible(session.playerGuid) and session.playerGuid==guid then
              return result(character,identity)
            end
            if not guid then
              candidate=character
              if agreesWithPrimary(game,primaryKey,session,identity) then key=identity end
              characters=characters+1
            end
          elseif not accessible(session.isOnline) or session.isOnline and
            (not accessible(session.clientProgram) or session.clientProgram==(_G.BNET_CLIENT_WOW or "WoW")) then
            trusted=false
          end
        end
        name=characters==1 and candidate or nil
      end
    end
  elseif guid then
    name=nil
  end
  if guid then return nil,info end
  return result(name,key)
end

function W:ConversationName(frame)
  if not frame then return "Whisper" end
  local target=frame.chatTarget
  local record=self.records and self.records[frame]
  if frame.chatType=="WHISPER" and accessible(target) and type(target)=="string" and not target:find("|K",1,true) then
    if target:find(" ",1,true) then return target end
    local cached=self.whisperNames and self.whisperNames[target:lower()]
    if cached then return cached end
    local sep=_G.Constants and _G.Constants.CharacterNameSeparatorConsts
    local unitName=_G.UnitNameUnmodified or _G.UnitName
    if sep and unitName then
      local ok,first,last=pcall(unitName,target)
      if ok and accessible(first) and accessible(last) and type(first)=="string" and type(last)=="string" and last~="" then
        local tail=(sep.CHARACTERNAME_SURNAME_SEPARATOR or " ")..last
        local full=first:sub(-#tail)==tail and first or first..tail
        self.whisperNames=self.whisperNames or {};self.whisperNames[target:lower()]=full
        return full
      end
    end
    if record and record.displayName then return record.displayName end
    return target
  end
  if frame.chatType=="BN_WHISPER" then
    local id=Utils.battleNetAccountID(target)
    local name,info=self:BattleNetCharacterName(id,nil,record)
    if record and (record.accountConflict or record.accountMismatch) then return record.battleTag or "Battle.net" end
    if record and record.battleTag and (not info or not accessible(info.battleTag)
      or type(info.battleTag)~="string" or record.battleTag:lower()~=info.battleTag:lower()) then
      return record.battleTag
    end
    if not name and id and record and record.receiptAccountID==id then name=record.receiptCharacter end
    if name then return name,true end
    if info then
      if accessible(info.battleTag) and type(info.battleTag)=="string" and info.battleTag~="" then
        return info.battleTag:match("^[^#]+") or info.battleTag
      end
    end
  end
  local native=frame.GetName and _G[frame:GetName().."Tab"]
  local label=native and native.Text and native.Text:GetText()
  if accessible(label) and type(label)=="string" and label:find("%S") then return label end
  return "Whisper"
end

-- Return presence, unread total and the next unread conversation together.
-- A draft is a live conversation even before the first message.
function W:RoomTabState(host,selecting)
  if not host or host.previewActive or host.transientSettings then return false,0 end
  local live,passed=false,false
  local total,first,afterSelected=0
  for _,frame in ipairs(host.hubOrder or {}) do
    local record=self.records and self.records[frame]
    if frame.inUse and record and record.placement=="hub" then
      if not selecting and not host.tabMinimized and not host.tabGroup then return true,0 end
      live=true
      if (record.unread or 0)>0
        and (not selecting or host:ConversationGuard(frame)() and host:HubFor(frame)==host) then
        total=total+record.unread
        first=first or frame
        if passed then afterSelected=afterSelected or frame end
      end
    end
    if frame==host.selected then passed=true end
  end
  if live or selecting or host~=self or not self:IsConversationList() then
    return live,total,afterSelected or first
  end
  local history=Core:GetModule("WhisperTabs",true)
  return history and history:HasSavedConversations(self.records) or false,0
end

function W:HasConversationHistory(frame)
  local record=self.records and self.records[frame]
  if record and record.hasMessages then return true end
  local count=frame.GetNumMessages and frame:GetNumMessages()
  if count==nil then return true end -- Unknown native capability: do not hide real data.
  if count>0 then return true end
  local history=Core:GetModule("WhisperTabs",true)
  local key=history and history.ArchiveKey and history:ArchiveKey(frame)
  local entry=key and history:ImportArchive()[key]
  return entry and #(entry.lines or {})>0 or false
end
function W:Record(frame)
  if not self:IsWhisper(frame) then return nil end
  self.records = self.records or {}
  local r = self.records[frame]
  if not r then
    local key = self:Key(frame)
    local saved = key and Core.db.char.whisperLayouts and Core.db.char.whisperLayouts[key]
    r = {frame = frame, key = key, unread = 0, lastActivity = GetTime(),
      pinned = saved and saved.pinned or key and Core.db.char.whisperPeoplePins and Core.db.char.whisperPeoplePins[key] or false, saved = saved}
    self.records[frame] = r
    if frame.chatType=="BN_WHISPER" then
      r.paneTarget=paneTarget(frame)
      r.paneAccountID=Utils.battleNetAccountID(r.paneTarget)
      observeAccount(r,r.paneAccountID,Utils.battleNetAccountInfo(r.paneAccountID))
    end
  end
  return r
end

function W:IsGrouped(frame)
  local r = self.records and self.records[frame]
  return r and r.placement == "hub"
end

-- The first line can arrive while Blizzard's temporary frame is still visible.
-- Resolve its pending owner without opening a workspace or changing placement.
local function pendingParkedHost(whispers,frame)
  local record=whispers.records and whispers.records[frame]
  if not record or record.placement then return end
  local saved=record.saved
  local mode=whispers:Settings().mode
  if mode=="inline" or (saved and saved.placement or mode)~="hub" then return end
  local host=whispers.workspaces and whispers.workspaces[saved and saved.workspace or "messages"]
  if WM:IsParked(host) then return host end
end

local function dockVisible(host)
  if WM.changingGroups or WM:IsParked(host) then return false end
  if not host.tabMinimized then return true end
  local ui=Core:GetModule("UIManager")
  return host.inMain and host.hub:IsVisible() and not ui.container.mainBodyHidden
    and not (ui.mainControls and ui.mainControls.minimized)
end

-- Visibility is distinct from read state: scrolling back should not spawn toasts.
function W:IsConversationDisplayed(frame,forInput)
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  if not window or pendingParkedHost(self,frame) then return false end
  if self:IsGrouped(frame) then
    local host=self:HubFor(frame)
    return dockVisible(host) and not host.previewActive and not host.minimized and host.selected==frame and
      host.hub and host.hub:IsShown() and (forInput or WM:GetChatWindowBaseAlpha(host.hub)>0.1)
  end
  local smf=window.slidingMessageFrame
  return smf and smf:IsVisible() and (forInput or not smf.GetAlpha or smf:GetAlpha()>0.1) and
    (not frame.isDocked or GENERAL_CHAT_DOCK.selected==frame)
end

function W:IsReading(frame)
  local ui = Core:GetModule("UIManager")
  local window = ui:GetChatWindow(frame)
  if not window or pendingParkedHost(self,frame) then return false end
  if self:IsGrouped(frame) and (self.previewActive or not dockVisible(self:HubFor(frame))) then return false end
  if window.slidingMessageFrame.state and window.slidingMessageFrame.state.scrollAtBottom == false then return false end
  local input=ui:GetLayoutEditBox(window)
  if input and input:HasFocus() then return true end
  if self:IsGrouped(frame) then
    local host = self:HubFor(frame)
    return not host.minimized and host.selected == frame and host.hub and host.hub:IsShown() and WM:GetChatWindowBaseAlpha(host.hub) > 0.9
  end
  return window.slidingMessageFrame:IsVisible()
    and (not frame.isDocked or GENERAL_CHAT_DOCK.selected == frame)
end

function W:MarkRead(frame)
  local r = self.records and self.records[frame]
  if not r then return end
  r.unread = 0
  local tab = _G[frame:GetName().."Tab"]
  if tab and tab.SetUnreadCount then tab:SetUnreadCount(0) end
end

function W:KeepMessagesVisible(frame)
  local cfg = self:Settings()
  if not cfg.enabled or not self:IsWhisper(frame) then return false end
  local r = self.records and self.records[frame]
  return not frame.isDocked or cfg.visibility == "always"
    or r and (r.pinned or cfg.keepUnread and r.unread > 0)
end

function W:MessageHoldTime(frame)
  return self:Settings().enabled and self:IsWhisper(frame) and self:Settings().holdTime or nil
end

function W:PlayNotification(preview, quiet)
  local cfg = self:Settings()
  local now = GetTime()
  if not preview then
    if not cfg.soundEnabled or self.lastSound and now - self.lastSound < cfg.soundCooldown then return end
    if cfg.muteInCombat and InCombatLockdown() then return end
    if cfg.muteDND and UnitIsDND and UnitIsDND("player") then return end
  end
  local path
  if cfg.sound == "soft" then path = "Interface\\AddOns\\Sunder\\Media\\Sounds\\WhisperSoft.ogg"
  elseif cfg.sound == "bell" then path = "Interface\\AddOns\\Sunder\\Media\\Sounds\\WhisperBell.ogg"
  elseif cfg.sound == "custom" then path = cfg.customSound
  elseif cfg.sound:sub(1, 4) == "lsm:" then path = Core.Libs.LSM:Fetch("sound", cfg.sound:sub(5), true) end
  if path and path ~= "" and path ~= 1 then
    local ok, played = pcall(PlaySoundFile, path, cfg.soundChannel)
    if ok and played and not preview then self.lastSound = now end
    self.lastSoundTest = ok and played and L("Sound playback started.") or L("Unable to play sound. Restart WoW after adding audio files; check audio settings and the selected path.")
    if preview and not quiet then Core:GetModule("Config"):Print(self.lastSoundTest) end
  elseif preview and not quiet then
    Core:GetModule("Config"):Print(L("Choose a sound or enter an installed custom sound file first."))
  end
end

function W:SelectSentConversation()
  local record = self.pendingSentConversation
  if not record then return end
  local frame = record.frame
  if not self:Settings().enabled or self:Settings().mode == "inline"
    or not frame.inUse or self.records[frame] ~= record then
    self.pendingSentConversation = nil
    return
  end
  if record.openScheduled or not record.placement or (InCombatLockdown() and frame:IsProtected()) then return end
  self.pendingSentConversation = nil
  if record.placement == "hub" then
    local host = self:HubFor(frame)
    host.windowManuallyClosed = false
  end
  self:SelectConversation(frame, false)
end

local function PulseWhisperUnread(self,record)
  if record.placement=="hub" then
    self:HubFor(record.frame):PulseHeaderUnread(record)
  else
    local window=Core:GetModule("UIManager"):GetChatWindow(record.frame)
    if window and window.tab then Core.Components.WindowManager:PulseUnreadText(window.tab.unreadText)end
  end
end

function W:OnNativeMessage(frame, typeID, messageArgs)
  if not self.ready or not self:Settings().enabled or not self:IsWhisper(frame) then return end
  local r = self:Record(frame)
  local displayed=self:IsConversationDisplayed(frame)
  local history=Core:GetModule("WhisperTabs",true)
  if history and history.ScheduleSave then history:ScheduleSave(frame) end
  r.lastActivity = GetTime();r.hasMessages=true
  if self.previewActive then self:StopPreview() end
  local incoming = accessible(typeID) and typeID ~= nil and ChatTypeInfo
    and (typeID == ChatTypeInfo.WHISPER.id or typeID == ChatTypeInfo.BN_WHISPER.id)
  local gainedUnread
  if incoming then
    if not self:IsReading(frame) then
      r.unread = r.unread + 1
      gainedUnread = true
    end
    if not self:Settings().soundOnlyUnfocused or not self:IsReading(frame) then self:PlayNotification(false) end
    if self:Settings().showOnIncoming then self:Reveal(frame, true) end
    local host=self:IsGrouped(frame) and self:HubFor(frame) or pendingParkedHost(self,frame)
    if not displayed and self.QueueMinimizedWhisper then
      local owner=host or self:HubFor(frame)
      owner:QueueMinimizedWhisper(frame,false,messageArgs and messageArgs[2],nil,messageArgs)
    end
    if self:Settings().autoSelect and not (host and (host.tabMinimized or WM:IsParked(host)))
      and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then
      self:SelectConversation(frame, false, true)
    end
  else
    local info = accessible(typeID) and typeID ~= nil and ChatTypeInfo
    local outgoing = info and ((info.WHISPER_INFORM and typeID == info.WHISPER_INFORM.id)
      or (info.BN_WHISPER_INFORM and typeID == info.BN_WHISPER_INFORM.id))
    if outgoing and self:Settings().mode ~= "inline" then
      -- The first sent line can arrive before the native conversation has been placed.
      if not self.pendingSentConversation then C_Timer.After(0, function () self:SelectSentConversation() end) end
      self.pendingSentConversation = r
    end
    if self:IsReading(frame) then self:MarkRead(frame) end
  end
  self:UpdateBadges()
  if gainedUnread and r.unread>0 then
    if r.placement then
      PulseWhisperUnread(self,r)
    else
      -- A new conversation receives its native placement on the next tick.
      r.pendingUnreadPulse=true
    end
  end
end

function W:OnWindowOpened(frame)
  if not self.ready or not self:Settings().enabled or not self:IsWhisper(frame) then return end
  local r = self:Record(frame)
  if r.openScheduled then return end
  r.openScheduled = true
  local kind=frame.chatType
  C_Timer.After(0, function ()
    r.openScheduled = nil
    if not frame.inUse or self.records[frame] ~= r or not self:Settings().enabled then return end
    -- Native slots can be reassigned before the first layout. Do not
    -- select or replay the previous character into the replacement.
    if frame.chatType~=kind or kind=="WHISPER" and self:Key(frame)~=r.key then return end
    local destination = r.saved and r.saved.placement or (self:Settings().mode == "hub" and "hub" or "main")
    if self:Settings().mode == "inline" then destination = "main" end
    r.workspace = r.saved and r.saved.workspace or "messages"
    self:Place(frame, destination, false)
    local history=Core:GetModule("WhisperTabs",true)
    if history and history.OnConversationOpened then
      local key=history:ArchiveKey(frame)
      if key and history.deletedHistory and not history.restoreInProgress then history.deletedHistory[key]=nil end
      history:OnConversationOpened(frame)
    end
    local window = Core:GetModule("UIManager"):GetChatWindow(frame)
    local editBox = window and window.editBox
    if editBox and not editBox.sunderWhisperFocusHook then
      editBox.sunderWhisperFocusHook = true
      editBox:HookScript("OnEditFocusGained", function ()
        self:Reveal(frame)
        if self:IsGrouped(frame) then self:SelectConversation(frame, false, true) end
        if self:IsReading(frame) then self:MarkRead(frame) end
      end)
    end
    if self.pendingSentConversation == r then self:SelectSentConversation() end
  end)
end

function W:Place(frame, destination, selectIt)
  if not self:IsWhisper(frame) then return end
  local r = self:Record(frame)
  local ui = Core:GetModule("UIManager")
  local window = ui:GetChatWindow(frame)
  if not window then return end
  if InCombatLockdown() and frame:IsProtected() then
    self.deferredPlacements = self.deferredPlacements or {}
    self.deferredPlacements[frame] = {destination = destination, selectIt = selectIt, record = r}
    return
  end
  local scrollIndex = window.slidingMessageFrame.state.scrollIndex or 1
  local messageOffset = window.slidingMessageFrame.state.messageOffset or 0
  if r.placement == "hub" and destination ~= "hub" then self:RemoveHubTab(frame) end
  if r.placement == "detached" and destination ~= "detached" then
    -- The native shell may stay allocated when the conversation rejoins a
    -- group. Retire its ownership before the same frame can be detached again.
    if not frame.isDocked then
      local width, height = frame:GetWidth(), frame:GetHeight()
      if (not canaccessvalue or canaccessvalue(width) and canaccessvalue(height))
        and type(width)=="number" and type(height)=="number" and width>0 and height>0 then
        r.saved = r.saved or {}
        r.saved.width, r.saved.height = width, height
      end
    end
    WM:ForgetWindowSize(frame:GetName())
    WM:WindowControlsChanged()
  end
  r.placement = destination
  window.slidingMessageFrame.whisperDock = nil
  window.slidingMessageFrame.whisperFullSurface = nil
  if destination == "hub" then
    local host = self:HubFor(frame)
    host:EnsureHub()
    if frame.isDocked then FCF_UnDockFrame(frame) end
    host:AddHubTab(frame)
    if not host.selected then host.selected = frame end
    ui:RefreshChatFrameLayout(frame)
    host:RefreshHubSelection()
    if not host.tabMinimized and not WM:IsParked(host) and (selectIt or not host.windowManuallyClosed and (self:Settings().visibility == "always" or r.unread > 0 and self:Settings().showOnIncoming)) then
      WM:SetChatWindowBaseAlpha(host.hub, 1); host.hub:Show()
    end
  else
    if window.detachedLayout then WM:SetChatWindowBaseAlpha(window.detachedLayout.container, 1) end
    if destination == "main" then
      if not frame.isDocked then FCF_DockFrame(frame, #GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES + 1, false) end
    else
      if frame.isDocked then FCF_UnDockFrame(frame) end
      frame:ClearAllPoints()
      local saved = r.saved
      frame:SetPoint(saved and saved.point or "CENTER", UIParent, saved and saved.point or "CENTER",
        saved and saved.x or 120, saved and saved.y or 100)
      frame:SetSize(saved and saved.width or 480, saved and saved.height or 260)
      frame:Show()
    end
    ui:RefreshChatFrameLayout(frame)
    -- Removing a hub tab hides its renderer. An already shown native frame
    -- will not fire OnShow again, so restore visibility after reparenting.
    if destination == "detached" then window.slidingMessageFrame:SetSunderShown(frame:IsShown()) end
    if destination == "main" then ui.dock:UpdateTabOrder() end
    if destination == "detached" and not selectIt and not self:Settings().showOnIncoming and window.detachedLayout then
      window.detachedLayout.container:Hide()
    end
  end
  if scrollIndex > 1 or messageOffset ~= 0 then
    window.slidingMessageFrame:SetScrollPosition(scrollIndex, messageOffset)
  end
  if selectIt then self:SelectConversation(frame, false) end
  self:UpdateBadges()
  if r.pendingUnreadPulse then
    r.pendingUnreadPulse=nil
    if r.unread>0 then PulseWhisperUnread(self,r)end
  end
  if r.opacityAttention then
    r.opacityAttention = nil
    WM:WakeChatOpacity(WM:GetChatOpacityRoot(frame))
  end
end

function W:OnWindowClosed(frame)
  local trade=Core:GetModule("TradeChat",true)
  if trade and trade.ForgetTradeOffer then trade:ForgetTradeOffer(frame) end
  local history=Core:GetModule("WhisperTabs",true)
  if history and history.ScheduleSave then history:ScheduleSave() end
  if not self.records or not self.records[frame] then return end
  Core:GetModule("UIManager"):ReleaseMessageInput(frame)
  self:RemoveHubTab(frame)
  self.records[frame] = nil
  self:UpdateBadges()
end

-- A switch can synchronously refresh read state. Present only the requested person.
function W:SelectWorkspaceRecipient(frame)
  if WM:IsParked(self) then
    if InCombatLockdown() then return false end
    local prior=self.selected
    self.selected=frame
    if not WM:SelectGroupTab(self,true) then self.selected=prior;return false end
  else
    self.selected=frame
  end
  return true
end

function W:SelectConversation(frame, reply, skipInput)
  local r = self.records and self.records[frame]
  if not r then return end
  if InCombatLockdown() and frame:IsProtected() then return end
  local ui = Core:GetModule("UIManager")
  local window = ui:GetChatWindow(frame)
  if not window then return end
  if r.placement == "hub" then
    local host = self:HubFor(frame)
    if not host:SelectWorkspaceRecipient(frame) then return end
    if host.UsesUnifiedPeople and host:UsesUnifiedPeople() and self:IsFavorite(frame) and not self:HasConversationHistory(frame)then host:SetPeopleFilter("favorites")end
    if host.tabMinimized then
      if not dockVisible(host) then WM:SelectRoomTab(host,true) end
      if not dockVisible(host) then return end
    elseif host.minimized then host:SetMinimized(false) end
    host:RefreshHubSelection()
  elseif frame.isDocked and GENERAL_CHAT_DOCK.selected~=frame then FCF_SelectDockFrame(frame) end
  self:Reveal(frame)
  if self:IsReading(frame) then self:MarkRead(frame) end
  local inputSelected
  if not skipInput then
    inputSelected = ui:ClaimMessageInput(frame)
    if inputSelected and reply then inputSelected = ui:OpenMessageInput(frame) end
  end
  -- Selection acknowledges queued previews immediately, not only toaster clicks.
  if self.UpdateMinimizedWhispers then self:UpdateMinimizedWhispers() end
  self:UpdateBadges()
  return inputSelected
end

function W:Reveal(frame, incoming)
  local r = self.records and self.records[frame]
  if not r then return end
  if self:Settings().resetOnInteraction then r.lastActivity = GetTime() end
  if r.placement == "hub" then
    local host = self:HubFor(frame)
    if host.hub and not host.tabMinimized and not (incoming and (host.windowManuallyClosed or WM:IsParked(host))) then WM:SetChatWindowBaseAlpha(host.hub, 1); host.hub:Show() end
  elseif r.placement == "detached" then
    local window = Core:GetModule("UIManager"):GetChatWindow(frame)
    if window and window.detachedLayout then
      WM:SetChatWindowBaseAlpha(window.detachedLayout.container, 1)
      window.detachedLayout.container:Show()
    end
  end
end

function W:TimedAlpha(elapsed, seconds)
  local duration = math.max(.05, seconds)
  if Core.ChatDuration then duration = Core:ChatDuration(duration, true) end
  if duration == 0 then return elapsed < 0 and 1 or 0 end
  return math.max(0, math.min(1, 1 - elapsed / duration))
end

function W:AlphaFor(records, hovered, typing)
  local cfg = self:Settings()
  if Core.sunderMoverUnlocked or hovered or typing or cfg.visibility == "always" then return 1 end
  local latest = 0
  for _, r in ipairs(records) do
    if r.pinned or cfg.keepUnread and r.unread > 0 then return 1 end
    latest = math.max(latest, r.lastActivity)
  end
  return W:TimedAlpha(GetTime() - latest - cfg.holdTime, cfg.fadeTime)
end

function W:Tick()
  self:SelectSentConversation()
  if not self:Settings().enabled then return end
  if self.TickMessageSimulation then self:TickMessageSimulation() end
  if not self.previewSimulation and self.previewActive and self:Settings().previewAutoNotify
    and GetTime() - (self.lastPreviewNotification or 0) >= self:Settings().previewInterval then
    self:GeneratePreviewNotification()
  end
  if self.deferredPlacements and not InCombatLockdown() then
    local pending = self.deferredPlacements
    self.deferredPlacements = nil
    for frame, placement in pairs(pending) do
      if frame.inUse and self.records[frame] == placement.record then
        if placement.workspace then self:MoveToWorkspace(frame, placement.workspace)
        else self:Place(frame, placement.destination, placement.selectIt) end
      end
    end
  end
  local grouped, ui = {}, Core:GetModule("UIManager")
  for frame, r in pairs(self.records or {}) do
    local window = ui:GetChatWindow(frame)
    if window and frame.inUse then
      if frame.isDocked and r.placement == "detached" then r.placement = "main" end
      if not frame.isDocked and r.placement == "main" then r.placement = "detached" end
      if r.placement == "hub" then
        local host = self:HubFor(frame)
        grouped[host] = grouped[host] or {}
        grouped[host][#grouped[host] + 1] = r
      elseif r.placement == "detached" and window.detachedLayout then
        local container = window.detachedLayout.container
        local input=ui:GetLayoutEditBox(window)
        local alpha = WM:IsChatIdleDimEnabled(container) and 1 or self:AlphaFor({r}, container:IsMouseOver(), input and input:HasFocus())
        WM:SetChatWindowBaseAlpha(container, alpha)
        if alpha == 0 then container:Hide() end
      end
      if r.unread > 0 and self:IsReading(frame) then self:MarkRead(frame) end
    end
  end
  for _, host in pairs(self.workspaces or {}) do
    -- A workspace's idle policy must never hide the entire shared window.
    if not host.tabMinimized and not host.tabGroup and host.hub and host.hub:IsShown() then
      local selected = host.selected and ui:GetChatWindow(host.selected)
      local input=selected and ui:GetLayoutEditBox(selected)
      local records = grouped[host] or {}
      records[#records + 1] = {lastActivity = host.hubOpenedAt or 0, unread = 0}
      local heldOpen = WM:IsChatIdleDimEnabled(host.hub) or host.hubMoving or host.minimized or host:HubSettings().keepMessagesOpen or host.previewActive
      local alpha = heldOpen and 1 or self:AlphaFor(records, host.hub:IsMouseOver(),
        input and input:HasFocus())
      if W.previewSimulation and host.previewActive and not host.hubMoving then alpha = host:SimulationWindowAlpha() end
      WM:SetChatWindowBaseAlpha(host.hub, alpha)
      if alpha < 1 and self:Settings().idleWhisperAction ~= "hide" and not Core.sunderMoverUnlocked then
        if not host.minimized then host:SetMinimized(true) end
        WM:SetChatWindowBaseAlpha(host.hub, 1)
      elseif alpha == 0 and not Core.sunderMoverUnlocked then host.hub:Hide() end
    end
  end
  self:UpdateBadges()
end

function W:Save()
  local layouts = {}
  for frame, r in pairs(self.records or {}) do
    if r.key and frame.inUse then
      local placement = frame.isDocked and "main" or r.placement == "hub" and "hub" or "detached"
      local point, _, _, x, y = frame:GetPoint(1)
      layouts[r.key] = {placement = placement, workspace = r.workspace, pinned = r.pinned,
        point = point, x = x, y = y, width = frame:GetWidth(), height = frame:GetHeight()}
    end
  end
  Core.db.char.whisperLayouts = layouts
end

function W:ApplySettings(relocate, changedKey)
  local cfg = self:Settings()
  if not cfg.enabled then
    local trade=Core:GetModule("TradeChat",true)
    if trade and trade.RecheckTradeOffers then trade:RecheckTradeOffers() end
  end
  if not cfg.enabled or cfg.mode=="inline" then
    for _,host in pairs(self.workspaces or {}) do
      if host.tabGroup then WM:RemoveGroupMember(host) end
    end
  end
  if changedKey == "keepMessagesOpen" then
    self.hubOpenedAt = GetTime()
    if cfg.enabled and cfg.keepMessagesOpen and not self.tabGroup then self:OpenMessages() end
  end
  if not cfg.enabled then
    self.deferredPlacements = nil
    for _, host in pairs(self.workspaces or {}) do Core.Components.WindowManager:RemoveMinimizedTab(host);if host.hub then host.hub:Hide() end end
  end
  if not cfg.enabled and self.previewActive then self:StopPreview() end
  if not cfg.enabled or not cfg.replaceNativeSound or cfg.mode == "inline" then
    for frame, old in pairs(self.nativeSoundTimers or {}) do frame.tellTimer = old.value end
    self.nativeSoundTimers = nil
  end
  local mode = cfg.enabled and cfg.mode ~= "inline" and "popout_and_inline" or "inline"
  local set = C_CVar and C_CVar.SetCVar or SetCVar
  set("whisperMode", cfg.enabled and mode or self.originalMode or "inline")
  for frame, r in pairs(self.records or {}) do
    if not cfg.enabled then
      if r.placement == "hub" then self:Place(frame, "main", false) end
    elseif relocate and r.placement ~= "detached" then
      if cfg.mode == "inline" then self:Place(frame, "main", false)
      elseif r.placement == "hub" and r.workspace and r.workspace ~= "messages" then
        self:HubFor(frame):LayoutHub()
      else self:Place(frame, cfg.mode == "hub" and "hub" or "main", false) end
    end
    local window = Core:GetModule("UIManager"):GetChatWindow(frame)
    if window then
      if not changedKey or changedKey == "timestamps" or changedKey == "timestampFormat" or changedKey == "distinguishReplies" or changedKey == "replyColor" or changedKey == "replyMarker" then
        window.slidingMessageFrame:RefreshLayout(true)

      end
      window.slidingMessageFrame:UpdateAlwaysVisible()
    end
  end
  if changedKey == "mode" then
    -- Keep restored/reopened conversations in the destination just chosen.
    Core.db.char.whisperLayouts = Core.db.char.whisperLayouts or {}
    for frame,r in pairs(self.records or {}) do
      if r.key and frame.inUse and not (self.deferredPlacements and self.deferredPlacements[frame]) then
        local saved=r.saved or Core.db.char.whisperLayouts[r.key] or {}
        saved.placement,saved.workspace,saved.pinned=r.placement,r.workspace,r.pinned
        r.saved=saved;Core.db.char.whisperLayouts[r.key]=saved
      end
    end
    if cfg.enabled and cfg.mode == "hub" and cfg.keepMessagesOpen and not self.tabGroup then self:OpenMessages() end
  end
  if self.hub then
    if not cfg.enabled then self.hub:Hide() end
    if cfg.enabled and not self.tabMinimized and not self.windowManuallyClosed and cfg.visibility == "always" and #self.hubOrder > 0 then self.hub:Show(); WM:SetChatWindowBaseAlpha(self.hub, 1) end
    if relocate and not self.tabGroup and not self.tabMinimized and not WM:UsesMainGeometry(self) then
      self.maximized = not not cfg.maximized
      self.hub:SetSize(Core.Components.WindowManager:ClampWindowSize(cfg.hubWidth,cfg.hubHeight,self))
      self.hub:ClearAllPoints(); self.hub:SetPoint(cfg.hubPoint, UIParent, cfg.hubPoint, cfg.hubX, cfg.hubY)
      self:LayoutHub()
      WM:RefreshRoomActions(self)
    end
  end
  self:RefreshHubStyle()
  Core:Dispatch(Constants.ACTIONS.UpdateConfig("whispers"))
  if relocate or changedKey == "enabled" then
    WM:WindowAvailabilityChanged()
  end
  if self.previewActive and (not changedKey or changedKey == "timestamps" or changedKey == "timestampFormat" or changedKey == "distinguishReplies" or changedKey == "replyColor" or changedKey == "replyMarker") then
    self:RenderPreview()
  end
end

function W:TraceReplyInput(box)
  local frame=Core:GetModule("UIManager").inputFrame
  local kind=box and box.GetChatType and box:GetChatType()
  if not accessible(kind) then return end
  if kind~="WHISPER" and kind~="BN_WHISPER" and not self:IsWhisper(frame) then return end
  self.lastReplyInput=(kind=="WHISPER" and "Character" or kind=="BN_WHISPER" and "Battle.net" or "Other channel").." at "..date("%H:%M:%S")
end

function W:OnEnable()
  if not self.deliveryEvents then
    local events=CreateFrame("Frame")
    self.deliveryEvents=events
    if pcall(events.RegisterEvent,events,"BN_CHAT_WHISPER_UNDELIVERABLE") then
      events:SetScript("OnEvent",function()
        if not W:Settings().enabled then return end
        W.lastUndeliverableTime=GetTime()
        local warning=L("Battle.net reported an undeliverable whisper. Check the recipient in Friends before retrying.")
        if _G.UIErrorsFrame then UIErrorsFrame:AddMessage(warning,1,.45,.2) end
        Core:GetModule("Config"):Print(warning)
      end)
    end
  end
  if not self.replyTraceRegistered and _G.EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText",self.TraceReplyInput,self)
    self.replyTraceRegistered=true
  end
  self:BeginMessageWindowRestore()
  self.records, self.ready = {}, true
  if self.EnablePersonMetadata then self:EnablePersonMetadata()end
  local get = C_CVar and C_CVar.GetCVar or GetCVar
  Core.db.global.whisperModeBeforeSunder = Core.db.global.whisperModeBeforeSunder or get("whisperMode")
  self.originalMode = Core.db.global.whisperModeBeforeSunder
  local util = _G.ChatFrameUtil
  local addFilter = util and util.AddMessageEventFilter or _G.ChatFrame_AddMessageEventFilter
  if addFilter then
    self.messageFilter = function (frame, event, ...)
      if event=="CHAT_MSG_WHISPER_INFORM" or event=="CHAT_MSG_BN_WHISPER_INFORM" then
        if self.lastReplyEventTime~=GetTime() or self.lastReplyEvent~=event then
          self.lastReplyEventTime=GetTime()
          self.lastReplyEvent=event
        end
      end
      local sender, flags, guid = select(2,...), select(6,...), select(12,...)
      if frame.chatType=="BN_WHISPER" and (event=="CHAT_MSG_BN_WHISPER" or event=="CHAT_MSG_BN_WHISPER_INFORM")
        and accessible(sender) and accessible(frame.chatTarget) and frame.chatTarget==sender then
        local eventID=select(13,...)
        local resolved=Utils.battleNetAccountID(sender)
        if resolved and accessible(eventID) and type(eventID)=="number" and eventID>0 then
          local record=self:Record(frame)
          local prior=record.verifiedAccountID or record.paneAccountID
          if eventID~=resolved or prior and prior~=eventID then
            record.accountConflict=true
          elseif not record.accountConflict and not record.accountMismatch and (not record.battleTag or record.verifiedAccountID==eventID) then
            record.verifiedAccountID=eventID
            record.paneAccountID=eventID
          end
          if event=="CHAT_MSG_BN_WHISPER" and not record.accountConflict and record.verifiedAccountID==eventID then
            record.receiptCharacter=self:BattleNetCharacterName(eventID,select(12,...),record)
            record.receiptAccountID=eventID
          end
        end
      end
      if self.RememberWhisperClass and (event=="CHAT_MSG_WHISPER" or event=="CHAT_MSG_WHISPER_INFORM") then self:RememberWhisperClass(sender,guid) end
      if accessible(flags) and flags == "GM" then return false end
      local cfg = self:Settings()
      if not cfg.enabled or cfg.mode == "inline" then return false end
      if cfg.suppress and not self:IsWhisper(frame) then
        if not _G.FCFManager_GetNumDedicatedFrames then return true end
        if not accessible(sender) or type(sender)~="string" or sender=="" then return false end
        local kind=event:find("BN_",1,true) and "BN_WHISPER" or "WHISPER"
        local ok,count=pcall(_G.FCFManager_GetNumDedicatedFrames,kind,sender)
        return ok and accessible(count) and type(count)=="number" and count>0
      end
      if cfg.replaceNativeSound and (event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER") then
        -- Native chat tests this per-frame deadline after formatting the message.
        -- Suppress only its whisper ping; never replace global sound functions.
        self.nativeSoundTimers = self.nativeSoundTimers or {}
        if not self.nativeSoundTimers[frame] then self.nativeSoundTimers[frame] = {value = frame.tellTimer} end
        frame.tellTimer = GetTime() + 60
      end
      return false
    end
    for _, event in ipairs({"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM"}) do
      addFilter(event, self.messageFilter)
    end
  end
  self:ApplySettings(false)
  local ui = Core:GetModule("UIManager")
  for _, window in pairs(ui.state.windows) do
    if window.active then self:OnWindowOpened(window.chatFrame) end
  end
  C_Timer.After(0, function () self:RestoreMessageWindows() end)
  self:SecureHook("FCF_Close", function (frame) self:OnWindowClosed(frame) end)
  self:SecureHook("FCF_SelectDockFrame", function (frame)
    if self.records[frame] then
      if self:IsReading(frame) then self:MarkRead(frame) end
      self:UpdateBadges()
    end
  end)
  Core:Subscribe(Constants.EVENTS.UNLOCK_MOVER, function () self:SetHubEditMode(true) end)
  Core:Subscribe(Constants.EVENTS.LOCK_MOVER, function () self:SetHubEditMode(false) end)
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG, function (key)
    if key=="windowFrameStyle" then self:RefreshHubStyle();return end
    if key=="timestampDisplay"then
      for _,host in pairs(self.workspaces or {})do if host.previewActive then host:RenderPreview()end end
    end
    if key == "font" or key == "editBoxAnchor" or key == "editBoxVerticalPadding" or key == "editBoxFontSize" then
      for _, host in pairs(self.workspaces or {}) do if host.hub then host:LayoutHub() end end
    end
  end)
  for _, event in ipairs({"OnProfileChanged", "OnProfileCopied", "OnProfileReset"}) do
    Core.db.RegisterCallback(self, event, function () self:ApplySettings(true) end)
  end
  Core.db.RegisterCallback(self, "OnDatabaseShutdown", function () self:Save(); self.windowStateShutdown = true end)
  self.ticker = C_Timer.NewTicker(0.2, function () self:Tick() end)
  if _G.Menu and Menu.ModifyMenu then
    Menu.ModifyMenu("MENU_FCF_TAB", function (owner, root)
      local frame = owner and owner.chatFrame
      if not self:IsWhisper(frame) or not self:Settings().enabled then return end
      root:CreateDivider()
      local add=self:ConversationMenuButton(root,frame)
      add(self:IsFavorite(frame) and "Remove from Favorites" or "Add to Favorites", function () self:ToggleFavorite(frame) end)
      add("Move to whisper group", function () self:WorkspaceMenu(owner, frame) end)
      add("Move to Whispers window", function () self:Place(frame, "hub", true) end)
      add("Move to main chat tabs", function () self:Place(frame, "main", true) end)
      add("Detach conversation", function () self:Place(frame, "detached", true) end)
      add("Pin / unpin conversation", function () self:ToggleConversationPin(frame) end)
    end)
  end
end
