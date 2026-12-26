local Core,Constants=unpack(select(2,...))
local L=Core.Translate or string.format
local P=Core:GetModule("PartyChat")
local function safe(v)return not _G.canaccessvalue or _G.canaccessvalue(v)end
local function text(v)return safe(v) and type(v)=="string" and not v:find("|K",1,true) and v or ""end
local function cfg()return Core.db.profile.partyChat end
local function state()Core.db.char.partyChat=Core.db.char.partyChat or {};return Core.db.char.partyChat end
local function theme()return Core:GetModule("Whispers")end
local GROUP_TYPES={"PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}
-- Allow a late first roster after the normal one-second startup restore.
-- Once a partial roster arrives, wait for its identities without a deadline.
local SOLO_RESTORE_GRACE=3
local readyLabels={ready="Ready",notready="Not ready",waiting="Waiting"}
local function title()return P.raid and L("Raid Chat") or L("Party Chat")end
local function grouped()
  return IsInGroup and IsInGroup() and (cfg().followRaid or not (IsInRaid and IsInRaid())) or false
end
local function channel()
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)then return "INSTANCE_CHAT"end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end
local function subtitle()
  if not P.grouped then return L("Join a party or raid to chat.")end
  local parts={}
  if P.leader then parts[#parts+1]=L("Leader: %s",P.leader) end
  if P.roles then for _,entry in ipairs({{"TANK","%d tank"},{"HEALER","%d healer"},{"DAMAGER","%d damage"}})do local n=P.roles[entry[1]]or 0;if n>0 then parts[#parts+1]=L(entry[2],n)end end end
  if P.readyCheck then parts[#parts+1]=L("%d/%d ready",P.readyCount or 0,P.totalCount or 0)end
  return table.concat(parts," · ")
end
local function caption()
  if not P.grouped then return P.hasRecentHistory and L("Previous group") or L("Not in a party.")end
  local name,kind,difficulty
  if GetInstanceInfo then local ignored;name,kind,ignored,difficulty=GetInstanceInfo()end
  if text(name)~="" and kind~="none"then return text(name)..(text(difficulty)~="" and " · "..difficulty or "")end
  return L("%s · %d members",P.raid and L("Raid") or L("Party"),P.totalCount or 0)
end
Core.defaults.profile.partyChat={enabled=true,autoOpen=true,followRaid=true,rosterShown=true,remember=true}
Core.Components.InstallRosterRoom(P,{id="party",frameName="SunderPartyRoom",editKey="Sunder_PartyChat",settings="party",showSearch=function(p)return p.raid end,nativeTitle="Party Chat",info=true,infoActionID="Archive",infoTooltip=L("Previous groups"),infoAction=function(p)p:ToggleHistory()end,infoSelected=function(p)return p.historyMode end,nativeGroups={PARTY=true,PARTY_LEADER=true,RAID=true,RAID_LEADER=true,RAID_WARNING=true,INSTANCE_CHAT=true,INSTANCE_CHAT_LEADER=true},title=title,caption=caption,subtitle=subtitle,
  state=state,profile=cfg,scope=function()return P.sessionKey end,historyKey="partyRoomHistory",inputChannel=function(p)return p.channel end,
  memberHint=function(person,canWhisper)
    return canWhisper and L("Right-click for actions. Double-click to whisper.") or L("Right-click to copy the name.")
  end,
  historyTypes={"PARTY","PARTY_LEADER","RAID","RAID_LEADER","RAID_WARNING","INSTANCE_CHAT","INSTANCE_CHAT_LEADER"}})
function P:IsRoom(frame)return cfg().enabled and frame~=nil and frame==self.frame end
function P:CanSend()return self.grouped and not self.historyMode and not self.pendingConfigure and self.configuredType==self.channel end
function P:Report(message)Core:GetModule("Config"):Print(message)end
function P:CollapseToward(edge)Core.Components.WindowManager:CollapseToward(self:EnsureRoom(),edge)end
function P:UpdateUnread(skipTitleLayout)
  if not skipTitleLayout then Core.Components.WindowManager:RefreshMinimizedTabs() end
  local h=self.room;if not h or not h.unreadBadge then return end
  local widthChanged=Core.Components.WindowManager:StyleUnreadIndicator(h.unreadBadge,self.unread or 0)
  if widthChanged and not skipTitleLayout then self:LayoutRoomChrome() end
end
function P:AcknowledgeMessages()self.unread=0;self:UpdateUnread()end
function P:IsMemberFavorite(member)return member and theme():IsPersonFavorite(member.key)end
function P:ToggleMemberFavorite(member)
  if not member or member.guildKey~=self.sessionKey then return end
  theme():RememberPersonDetails(member.name,member)
  theme():SetPersonFavorite(member.key,member.name,not self:IsMemberFavorite(member))
end
function P:IsMemberPinned(member)return member and (state().pins or {})[member.key]end
function P:ToggleMemberPin(member)
  if not member or member.guildKey~=self.sessionKey then return end
  local pins=state().pins or {};state().pins=pins
  if not pins[member.key]then local count=0;for _ in pairs(pins)do count=count+1 end;if count>=200 then return self:Report(L("You can pin up to 200 group members."))end end
  pins[member.key]=not pins[member.key] or nil;self:FilterRoster(false)
end
local function unitName(unit)
  return text(GetUnitName and GetUnitName(unit,true) or UnitName and UnitName(unit))
end
local function unitOnline(unit)
  local connected=not UnitIsConnected or UnitIsConnected(unit)
  return safe(connected) and connected==true
end
function P:OpenWhisper(member)
  if not member or not member.online or member.guildKey~=self.sessionKey or InCombatLockdown() then return end
  if self.leftSinceRefresh or not grouped() then return end
  -- Menus outlive roster snapshots, and a unit token can change before the next refresh.
  for _,current in ipairs(self.members or {}) do
    if current.key==member.key and current.guid==member.guid and current.guildKey==self.sessionKey then
      local unit=current.unit
      if not current.online or not unitOnline(unit) or unitName(unit)~=current.name then return end
      if UnitGUID and (current.guid=="" or text(UnitGUID(unit))~=current.guid) then return end
      theme():OpenSavedFavorite({key=current.key,target=current.name})
      return
    end
  end
end
function P:ShowMemberCard(member)
  -- Selection stays in this room. Hover/context menu expose member details;
  -- only explicit double-click/Whisper opens another conversation.
  self.selectedMember=member.key;self.selectedGuild=member.guildKey
end
function P:FilterRoster(reset)
  local list={};local query=(self.query or ""):lower()
  for _,member in ipairs(self.members or {})do
    if query=="" or (member.name.." "..member.rank..(member.online and "" or " · "..L("Offline")).." "..member.class):lower():find(query,1,true)then list[#list+1]=member end
  end
  table.sort(list,function(a,b)
    local wm=Core.Components.WindowManager
    local x,y=wm:PersonPriority(self:IsMemberFavorite(a),self:IsMemberPinned(a)),wm:PersonPriority(self:IsMemberFavorite(b),self:IsMemberPinned(b))
    if x~=y then return x<y end
    if a.online~=b.online then return a.online end
    if a.rankIndex~=b.rankIndex then return a.rankIndex<b.rankIndex end
    return a.key<b.key
  end)
  self.filtered=list
  if self.scroll and reset~=false then self.scroll:SetVerticalScroll(0)end
  self:RenderRoster()
  if self.room then self:LayoutRoomChrome();self.room:LayoutHub()end
end
function P:RefreshRoster()
  local active=grouped();local raid=active and IsInRaid and IsInRaid() or false
  local missingGUID=false
  local list,identities={},{};local online,ready=0,0;local leader;local roles={}
  local count=active and GetNumGroupMembers and GetNumGroupMembers() or 0
  if not safe(count) or type(count)~="number"then count=0 end
  local unresolvedCount=active and count<2
  if active and count==0 then count=(GetNumSubgroupMembers and GetNumSubgroupMembers() or 0)+1 end
  count=math.min(raid and 40 or 5,math.max(0,count))
  for i=1,count do
    local unit=raid and "raid"..i or i==1 and "player" or "party"..(i-1)
    local name=unitName(unit)
    if name~=""then
      local class,token;if UnitClass then class,token=UnitClass(unit)end
      local level=UnitLevel and UnitLevel(unit);if not safe(level) or type(level)~="number"or level<1 then level=nil end
      local role=UnitGroupRolesAssigned and text(UnitGroupRolesAssigned(unit)) or ""
      local isLeader=UnitIsGroupLeader and UnitIsGroupLeader(unit)
      local connected=unitOnline(unit)
      local status=GetReadyCheckStatus and text(GetReadyCheckStatus(unit))or ""
      if status=="ready"then ready=ready+1 end
      if readyLabels[status] then status=L(readyLabels[status]) end
      local rank=isLeader and (raid and L("Raid leader") or L("Party leader")) or role=="TANK" and L("Tank") or role=="HEALER" and L("Healer") or role=="DAMAGER" and L("Damage") or L("Member")
      if connected and self.readyCheck and status~=""then rank=rank.." · "..status end
      if isLeader then leader=name end
      roles[role]=(roles[role]or 0)+1
      if connected then online=online+1 end
      local guid=UnitGUID and text(UnitGUID(unit))or ""
      if guid=="" and UnitGUID then missingGUID=true end
      identities[#identities+1]=guid~="" and guid or name:lower()
      list[#list+1]={name=name,key=name:lower(),guid=guid,unit=unit,online=connected,class=text(class),classFile=text(token),level=level,
        rank=rank,rankIndex=isLeader and 0 or role=="TANK" and 1 or role=="HEALER" and 2 or 3,note="",zone="",status=status}
    end
  end
  -- A transient solo observation during login is not a departure. Expire
  -- this exception on the next event, without starting a polling timer.
  if self.starting and self.grouped and not active and not self.leftSinceRefresh then
    self.awaitingGroup=true
  end
  if self.awaitingGroup and self.restoreUntil and not self.waitingForRoster and GetTime()>self.restoreUntil then
    self.awaitingGroup=nil
  end
  local initial=not self.groupInitialized or self.awaitingGroup
  self.rosterComplete=active and not unresolvedCount and #list==count or not active and not self.awaitingGroup
  table.sort(identities);local fingerprint=table.concat(identities,";")
  local saved=state()
  if missingGUID and saved.fingerprint and saved.fingerprint~=fingerprint then self.rosterComplete=false end
  if active and initial and saved.fingerprint and not self.rosterComplete then
    self.waitingForRoster=true;self.rosterStatus=L("Waiting for party members…");return
  end
  -- A stable solo-to-group transition can arrive as a roster update alone.
  -- A matching first roster, even after a replayed join, is a restore.
  local returning=initial and saved.fingerprint==fingerprint and not self.leftSinceRefresh
  -- Leaving and the next complete roster can share one delayed refresh.
  local fromSolo=self.enteredWorld and not self.starting and self.canJoin and not initial
    and (not self.grouped or self.leftSinceRefresh)
  local joined=active and not returning and (self.joinRequested or fromSolo)
  -- A join may arrive after the first complete roster has already selected
  -- the session. Consume the visibility request without clearing it twice.
  local new=active and (self.leftSinceRefresh or not self.grouped and (joined or not initial) or initial and saved.fingerprint~=fingerprint)
  if not active and not self.joinRequested then self.canJoin=IsInGroup and not IsInGroup() end
  if active then
    if joined or self.starting or returning then self.canJoin=nil end
    if self.awaitingGroup and not joined and not self.starting then self.pendingRestore=true end
    -- Keep collapse and tab preferences, but do not carry an old Open
    -- into a new group, a deferred slot restore or the next reload.
    local changedAfterSolo=self.awaitingGroup and self.canJoin and not self.waitingForRoster
    local h=self.room
    if (joined or changedAfterSolo and not cfg().autoOpen) and not (h and (h.hub:IsShown() or h.tabMinimized)) then
      saved.open=false
    end
    self.joinRequested,self.awaitingGroup=nil,nil
  end
  self.waitingForRoster=nil
  if self.grouped and not active then self:SaveHistory(true)end
  if new then
    self:SaveHistory(true)
    saved.serial=(saved.serial or 0)+1;self.sessionKey="party:"..tostring(saved.serial)
    saved.lastSessionKey=self.sessionKey;self.currentGuild=self.sessionKey
    self.restoredFrame=nil;self.historyGeneration=(self.historyGeneration or 0)+1;self.restoringHistory=nil
    Core.db.char.partyRoomHistory=nil;self.hasRecentHistory=false;self.selectedMember=nil;self.selectedGuild=nil
    if self.frame then
      self.frame:Clear()
      local ui=Core:GetModule("UIManager")
      local w=ui:GetChatWindow(self.frame)
      local editor=w and ui:GetLayoutEditBox(w)
      if editor and not editor.disableActivate then
        if InCombatLockdown() then
          local draft=editor:GetText()
          self.pendingClearDraft=safe(draft) and {frame=self.frame,editor=editor,value=draft} or nil
        else editor:SetText("")end
      end
      if w and w.slidingMessageFrame.ReloadMessagesFromChatFrame then w.slidingMessageFrame:ReloadMessagesFromChatFrame()end
    end
    self:AcknowledgeMessages()
  elseif initial then self.sessionKey=saved.lastSessionKey or "party:0";self.currentGuild=self.sessionKey end
  local changedLabel=self.raid~=raid
  local changedGroup=self.grouped~=active
  self.groupInitialized=true;self.leftSinceRefresh=nil;self.grouped=active;self.raid=raid;self.channel=channel()
  if changedLabel and Core.RefreshFeatureOptions then Core:RefreshFeatureOptions("home",true) end
  if (changedLabel or changedGroup) and (not self.room or not self.room.hub:IsShown() or Core.Components.WindowManager:UsesMainGeometry(self.room)) then
    Core.Components.WindowManager:RefreshMinimizedTabs()
  end
  self.members=list;self.totalCount=#list;self.onlineCount=online;self.leader=leader;self.roles=roles;self.readyCount=ready
  for _,member in ipairs(list)do member.guildKey=self.sessionKey;theme():RememberPersonDetails(member.name,member)end
  theme():QueuePersonRefresh()
  if self.rosterComplete then saved.fingerprint=active and fingerprint or nil end
  self.hasRecentHistory=self.hasRecentHistory or Core.db.char.partyRoomHistory and #(Core.db.char.partyRoomHistory.lines or {})>0
  self.rosterStatus=active and L("No matching members.") or L("No party members.")
  if self.frame then
    if InCombatLockdown() and self.configuredType~=self.channel then self.pendingConfigure=true
    elseif self.configuredType~=self.channel then self:ConfigureFrame(self.frame,false)end
    if not self:CanSend() then Core:GetModule("UIManager"):ReleaseMessageInput(self.frame)end
  end
  self:FilterRoster(false)
  -- A new transcript can be necessary on reload without a new join.
  if joined and cfg().autoOpen and cfg().enabled then self:Open(true)end
end
function P:ScheduleRoster()
  if self.rosterScheduled then return end
  self.rosterScheduled=true
  C_Timer.After(.1,function()
    self.rosterScheduled=nil;self:RefreshRoster()
    if not self.waitingForRoster and self.pendingRestore and not InCombatLockdown()then self:RestoreWindow()end
    if not self.waitingForRoster and self.pendingOpen and not InCombatLockdown()then self:ResumeOpen()end
  end)
end
function P:ConfigureFrame(frame,created)
  self.frame=frame
  if self.closedSlots then self.closedSlots[frame]=nil end
  if created then
    if not (frame.RemoveAllMessageGroups or ChatFrame_RemoveAllMessageGroups) or not (frame.AddMessageGroup or ChatFrame_AddMessageGroup)then
      self.frame=nil;if FCF_Close then FCF_Close(frame)end;self:Report(L("Dedicated group chat is unavailable on this client."));return false
    end
    if frame.RemoveAllMessageGroups then frame:RemoveAllMessageGroups()else ChatFrame_RemoveAllMessageGroups(frame)end
    for _,kind in ipairs(GROUP_TYPES)do
      if frame.AddMessageGroup then frame:AddMessageGroup(kind)else ChatFrame_AddMessageGroup(frame,kind)end
    end
    if frame.RemoveAllChannels then frame:RemoveAllChannels()end
    frame.chatType=self.channel
  end
  -- Repair saved native slots too; leader traffic is a separate native category.
  for _,kind in ipairs(GROUP_TYPES)do
    if frame.AddMessageGroup then frame:AddMessageGroup(kind)elseif ChatFrame_AddMessageGroup then ChatFrame_AddMessageGroup(frame,kind)end
  end
  if frame.isDocked then FCF_UnDockFrame(frame)end
  local ui=Core:GetModule("UIManager");local window=ui:GetChatWindow(frame) or ui:CreateChatWindow(frame,false)
  ui:CreateChatEditBox(window)
  local input=ui:GetLayoutEditBox(window)
  if self.configuredType~=self.channel then self:ApplyInputChannel(input)end
  frame.chatType=self.channel;self.configuredType=self.channel;self.pendingConfigure=nil
  state().frameID=frame:GetID()
  self:RestoreHistory();ui:RefreshChatFrameLayout(frame)
  return true
end
local layout=P.LayoutWindow
function P:LayoutWindow(window)
  local handled=layout(self,window)
  if handled and self.column then
    if not self.conversationEmpty then self.conversationEmpty,self.conversationEmptyIcon=Core.Components.WindowManager:CreateEmptyConversation(self.column,"",{icon=false})end
    local empty=window.chatFrame:GetNumMessages()==0
    local prompt=self.grouped and L("No messages yet.\n\nGroup messages will appear here.") or L("Your next group starts here.\n\nJoin a party or raid to chat.")
    self.conversationEmpty:SetText(prompt)
    Core.Components.WindowManager:ApplyMessageFont(self.conversationEmpty)
    self.conversationEmpty:SetWidth(math.max(1,self.column:GetWidth()-theme():BodyPadding()*2));self.conversationEmpty:SetWordWrap(true)
    -- The layout column starts a dock height above the visible transcript.
    local label=self.conversationEmpty
    label:ClearAllPoints();label:SetPoint("CENTER",0,-Constants.DOCK_HEIGHT/2)
    if empty and self.grouped then
      local height,textHeight=self.column:GetHeight(),label:GetStringHeight()
      if not safe(height) or not safe(textHeight) or textHeight>height-Constants.DOCK_HEIGHT-2*theme():BodyPadding() then
        label:SetText(prompt:match("^[^\n]+"))
      end
    end
    label:SetShown(empty and self.grouped);self.conversationEmptyIcon:Hide()
    local input=Core:GetModule("UIManager"):GetLayoutEditBox(window)
    if input and not self:CanSend()then if input.ClearFocus then input:ClearFocus()end;input:Hide()end
  end
  return handled
end
local restoreWindow=P.RestoreWindow
function P:RestoreWindow()
  if self.waitingForRoster or InCombatLockdown()then self.pendingRestore=true;return end
  local show=self.grouped and grouped() and state().open==true or false
  self.pendingRestore=nil
  if show and not self:SavedFrame() then return self:Open(true)end
  restoreWindow(self,show)
  Core.Components.WindowManager:RefreshMinimizedTabs()
end
function P:ResumeOpen()
  local automatic,passive,history=self.pendingAutomatic,self.pendingPassive,self.pendingHistoryOpen
  local inMain=self.pendingOpenInMain;self.pendingOpenInMain=nil
  self.pendingOpen,self.pendingAutomatic,self.pendingPassive,self.pendingHistoryOpen=nil,nil,nil,nil
  if automatic and (not cfg().autoOpen or not grouped()) then return end
  self.openInMain=inMain
  self:Open(automatic,passive,history)
end
-- A late formation event or combat callback cannot undo a newer Close.
-- Keep a real solo-to-group transition eligible on the next join.
local function cancelJoinOpen(self)
  if self.grouped or grouped() then self.canJoin,self.joinRequested=nil,nil end
  if self.pendingAutomatic then self.pendingOpen,self.pendingAutomatic=nil,nil end
end
-- A closed room has no live tab. Keep the last saved placement for the next
-- join while open=false continues to suppress ordinary login restoration.
local saveRoomState=P.SaveRoomState
function P:SaveRoomState()
  local saved=state()
  local tabbed=saved.tabMinimized
  saveRoomState(self)
  if not saved.open then saved.tabMinimized=tabbed end
end
local closeRoom=P.CloseRoom
function P:CloseRoom()
  cancelJoinOpen(self)
  if not self.room then state().open=false end
  closeRoom(self)
end
function P:Open(automatic,passive,history)
  local inMain=self.openInMain or not automatic and (history or not passive) and self.room and self.room.tabMinimized
  self.openInMain=nil
  if not cfg().enabled then
    if not automatic and not passive then self:Report(L("Enable Party Chat in Sunder’s Chat settings first.")) end
    return
  end
  if automatic==true and not self.grouped then return end
  if not automatic then self.starting=nil;self.pendingRestore=nil end
  if not self.groupInitialized then self:RefreshRoster()end
  if self.waitingForRoster or InCombatLockdown() then
    -- Joining automatically must not replace an explicit archive request.
    if not automatic or not self.pendingOpen then
      self.pendingOpen,self.pendingAutomatic,self.pendingPassive,self.pendingHistoryOpen=true,automatic,passive,history
      self.pendingOpenInMain=inMain
    end
    if not automatic and InCombatLockdown() then self:Report(L("Party Chat will open after combat.")) end
    return
  end
  local minimized=false
  if automatic then minimized=not not state().minimized end
  local tabbed=automatic and state().tabMinimized
  local frame=self.frame or self:SavedFrame()
  local created=false
  if not frame then
    frame=self:OpenNativeRoom()
    if not frame then return end
    created=true
  end
  if not self:ConfigureFrame(frame,created)then return end
  self.pendingRestore=nil;frame:Show()
  local h=self:EnsureRoom();h.windowManuallyClosed=false
  if inMain then
    if history then self:ToggleHistory(true)end
    return Core.Components.WindowManager:SelectRoomTab(h,passive or not self:CanSend())
  end
  if h.tabGroup and not automatic and not passive and not Core.Components.WindowManager:SelectGroupTab(h,true) then return end
  if not automatic then Core.Components.WindowManager:RemoveMinimizedTab(h)end
  if tabbed then
    if not h.tabMinimized then Core.Components.WindowManager:SetTabMinimized(h,true)end
    return true
  end
  h.hub:Show()
  if history then self:ToggleHistory(true)
  elseif automatic then h:SetMinimized(minimized,true)
  elseif h.minimized then h:SetMinimized(false,true)end
  if not h.minimized then
    h.hubContent:Show()
    if not self.historyMode and h.hub:IsVisible() then self:AcknowledgeMessages() end
  end
  h:LayoutHub()
  if not automatic and not passive and self:CanSend()then Core:GetModule("UIManager"):SelectMessageInput(frame)end
  self:SaveRoomState()
  Core.Components.WindowManager:RefreshMinimizedTabs()
  return h.hub:IsShown()
end
function P:FilterMessage(frame,event)
  if frame==self.frame and cfg().enabled then return not self.grouped or not self:AcceptEvent(event)end
  -- Presentation-only suppression: leave native subscriptions and other tabs intact.
  local h=self.room
  return frame==_G.ChatFrame1 and self.frame~=nil and self.grouped and cfg().enabled and h~=nil
    and (h.hub:IsShown() or h.tabMinimized) and self:AcceptEvent(event) or false
end
function P:OnWindowClosed(frame)
  if self.frame~=frame then return end
  self:CancelRoomOpen()
  cancelJoinOpen(self)
  Core:GetModule("UIManager"):ReleaseMessageInput(frame)
  self:SaveHistory(true);self.historyGeneration=(self.historyGeneration or 0)+1
  self.restoringHistory,self.restoredFrame,self.pendingRoomHide=nil,nil,nil
  self.closedSlots=self.closedSlots or {};self.closedSlots[frame]=true
  state().frameID=nil;state().open=false
  if self.room and self.room.tabGroup then Core.Components.WindowManager:RemoveGroupMember(self.room) end
  if self.room then Core.Components.WindowManager:RemoveMinimizedTab(self.room);self.room.hub:Hide()end
  local window=Core:GetModule("UIManager"):GetChatWindow(frame);if window then self:ClearRoomLayout(window)end
  self.frame=nil;self.roomFrame=nil;self.configuredType=nil;self.pendingClearDraft=nil
  self:AcknowledgeMessages()
end
local saveNative=P.OnNativeMessage
function P:OnNativeMessage(frame)
  saveNative(self,frame)
  if self:IsRoom(frame) and self.conversationEmpty then self.conversationEmpty:Hide();self.conversationEmptyIcon:Hide()end
end
function P:OnGroupMessage(event,guid)
  if not cfg().enabled or not self.grouped or not self.frame then return end
  if not self:AcceptEvent(event)then return end
  local own=UnitGUID and UnitGUID("player")
  if safe(guid) and guid and own and guid==own then return end
  local h=self.room
  if self:IsRoomConversationVisible() then self:AcknowledgeMessages();return end
  local previous=self.unread or 0
  self.unread=math.min(9999,previous+1);self:UpdateUnread()
  if h and self.unread>previous then Core.Components.WindowManager:PulseRoomUnread(h,h.unreadBadge) end
end
function P:AcceptEvent(event)
  -- Raid Chat also receives the player's party. The editor still sends to
  -- the native channel selected by the active group or an explicit slash command.
  if event=="CHAT_MSG_PARTY" or event=="CHAT_MSG_PARTY_LEADER" then
    return self.channel=="PARTY" or self.raid
  end
  if self.channel=="INSTANCE_CHAT"then return event=="CHAT_MSG_INSTANCE_CHAT" or event=="CHAT_MSG_INSTANCE_CHAT_LEADER"end
  if self.channel=="RAID"then return event=="CHAT_MSG_RAID" or event=="CHAT_MSG_RAID_LEADER" or event=="CHAT_MSG_RAID_WARNING"end
  return false
end
function P:InitializeOpenPolicy()
  local options=cfg()
  if not options.autoOpenPolicyVersion then
    if not options.autoOpenConfigured then options.autoOpen=true end
    options.autoOpenPolicyVersion=1
  end
end
function P:OnEnable()
  self.roomEnabled=cfg().enabled
  self:InitializeOpenPolicy()
  self.starting,self.awaitingGroup=true,true
  self.enteredWorld=false;self.canJoin=nil;self.restoreUntil=nil
  local events=CreateFrame("Frame");self.events=events
  for _,event in ipairs({"GROUP_ROSTER_UPDATE","GROUP_JOINED","GROUP_FORMED","GROUP_LEFT","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYER_REGEN_ENABLED","UNIT_CONNECTION","UNIT_LEVEL","UNIT_NAME_UPDATE","PLAYER_ROLES_ASSIGNED","READY_CHECK","READY_CHECK_CONFIRM","READY_CHECK_FINISHED","ZONE_CHANGED_NEW_AREA","CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER","CHAT_MSG_RAID_WARNING","CHAT_MSG_INSTANCE_CHAT","CHAT_MSG_INSTANCE_CHAT_LEADER"})do pcall(events.RegisterEvent,events,event)end
  events:SetScript("OnEvent",function(_,event,...)
    if event:find("^CHAT_MSG_")then self:OnGroupMessage(event,select(12,...));return end
    if event=="PLAYER_LOGOUT"then self:SaveHistory();return end
    if event=="READY_CHECK"then self.readyCheck=true elseif event=="READY_CHECK_FINISHED"then self.readyCheck=nil end
    if event=="PLAYER_ENTERING_WORLD" then self.enteredWorld=true end
    if event=="GROUP_LEFT"then
      self.leftSinceRefresh=true;self.joinRequested=nil;self.awaitingGroup=nil
      self.canJoin=true
      if self.pendingAutomatic then self.pendingOpen,self.pendingAutomatic=nil,nil end
    elseif (event=="GROUP_JOINED" or event=="GROUP_FORMED") and self.enteredWorld and not self.starting and self.canJoin then
      self.joinRequested=true;self.canJoin=nil
    end
    if event=="PLAYER_REGEN_ENABLED"then
      self:FinishRoomHide()
      local pending=self.pendingClearDraft;self.pendingClearDraft=nil
      if pending and pending.frame==self.frame then
        local ui=Core:GetModule("UIManager")
        local w=ui:GetChatWindow(self.frame)
        local editor=w and ui:GetLayoutEditBox(w)
        if editor==pending.editor and not editor.disableActivate then
          local draft=editor:GetText()
          if safe(draft) and draft==pending.value then editor:SetText("")end
        end
      end
      if self.pendingRestore then self:RestoreWindow()end
      if self.pendingOpen then self:ResumeOpen()end
      if self.pendingConfigure and self.frame then self:ConfigureFrame(self.frame,false)end
      if self.pendingLayout and self.frame then self.pendingLayout=nil;Core:GetModule("UIManager"):RefreshChatFrameLayout(self.frame)end
    end
    self:ScheduleRoster()
  end)
  if ChatFrame_AddMessageEventFilter then
    self.messageFilter=self.messageFilter or function(frame,event)return self:FilterMessage(frame,event)end
    for _,event in ipairs({"CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER","CHAT_MSG_RAID_WARNING","CHAT_MSG_INSTANCE_CHAT","CHAT_MSG_INSTANCE_CHAT_LEADER"})do ChatFrame_AddMessageEventFilter(event,self.messageFilter)end
  end
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    self:SyncRoomEnabled()
    if not self.roomEnabled then return end
    -- RoomAccess resizes the active room. Floating rooms have their own bounds.
    if key=="frameWidth" or key=="frameHeight" then return end
    if self.room then self:LayoutRoomChrome();self.room:LayoutHub()end
  end)
  Core:Subscribe(Constants.EVENTS.UNLOCK_MOVER,function()if self.room and not self.room.tabMinimized then if self.room.minimized then self.room:SetMinimized(false,true)end;self.room.hubOverlay:Show()end end)
  Core:Subscribe(Constants.EVENTS.LOCK_MOVER,function()if self.room then self.room:StopHubMove();self.room.hubResize:FinishResize();self.room.hubOverlay:Hide()end end)
  Core.db.RegisterCallback(self,"OnDatabaseShutdown",function()self:SaveHistory()end)
  C_Timer.After(1,function()
    self:RefreshRoster()
    if self.awaitingGroup then
      -- An open solo history window carries no group identity. It must
      -- never override the opening preference when an actual party forms.
      if state().fingerprint then self.restoreUntil=GetTime()+SOLO_RESTORE_GRACE
      else self.awaitingGroup=nil end
    end
    if self.starting then self.starting=nil;self:RestoreWindow()end
  end)
end
Core:RegisterFeature("partyChat",{name="Party Chat",order=13,buildOptions=function()
  local function disabled()return not cfg().enabled end
  local args={
    intro={type="description",order=2.2,hidden=disabled,name="Use /sunder party to open the room. You can read past messages while solo."},
    open=P:RoomOpenOption(2),
    savingOff={type="description",order=6.4,hidden=function()return disabled() or cfg().remember end,name="Group history is off. You can still browse saved groups."},
    history=P:RoomOpenOption(6.5,"Browse previous groups",function()return P:Open(false,true,true)end),
    enabled={type="toggle",name="Enable Party Chat",order=1,get=function()return cfg().enabled end,set=function(_,v)
      cfg().enabled=v;P:SyncRoomEnabled()
    end},
    clearHistory={type="execute",name="Clear group history",order=9,arg="destructive",
      confirm=true,confirmText="Clear all saved group rooms and their current transcript for this character? The separate conversation log is managed through /sunder history.",
      func=function()
        P.historyGeneration=(P.historyGeneration or 0)+1
        P.restoringHistory=nil
        if P.frame and P.frame.Clear then P.frame:Clear() end
        Core.db.char.partyRoomArchive=nil
        Core.db.char.partyRoomHistory=nil
        P.archiveSnapshot=nil
        if P.historyPanel then P:SelectHistory(nil) end
      end},
    automatic={type="toggle",name="Only open the room manually",hidden=disabled,desc="Leave this off to open the room when you join a group. A minimized room stays minimized.",order=3,get=function()return not cfg().autoOpen end,set=function(_,v)cfg().autoOpen=not v;cfg().autoOpenConfigured=true;if not v and P.grouped then P:Open(true)end end},
    raids={type="toggle",name="Use this room for raids",order=4,hidden=disabled,get=function()return cfg().followRaid end,set=function(_,v)cfg().followRaid=v;P:ScheduleRoster()end},
    roster={type="toggle",name="Show the member list",order=5,hidden=disabled,get=function()return cfg().rosterShown end,set=function(_,v)P:SetRosterShown(v)end},
    collapse=P:CollapseOption(6),
    remember={type="toggle",name="Save messages and group members",order=7,hidden=disabled,get=function()return cfg().remember end,set=function(_,v)P.rosterRecordingReset=true;cfg().remember=v;if not v then P.historyGeneration=(P.historyGeneration or 0)+1;P.restoringHistory=nil end end},
    historyHelp={type="description",order=8,name="You can stop saving messages without losing previous groups. Clearing history removes saved groups and the current room transcript for this character. The separate log in /sunder history stays intact."},
  }
  if Core.AddDisclosure then
    Core:AddDisclosure(args,"manageHistory",6.6,"Manage history…","Hide history options",{"remember","historyHelp","clearHistory"})
  end
  return {type="group",args=args}
end})
