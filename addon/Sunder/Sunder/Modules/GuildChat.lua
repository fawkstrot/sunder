local Core, Constants = unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local TITLE="Guild Chat"
local MAX_MEMBERS=10000
local function accessible(v)
  return (not _G.canaccessvalue or _G.canaccessvalue(v)) and (not _G.issecretvalue or not _G.issecretvalue(v))
end
local function text(v)return accessible(v) and type(v)=="string" and not v:find("|K",1,true) and v or "" end
local function number(v,fallback)return accessible(v) and type(v)=="number" and v or fallback end
local function profile()return Core.db.profile.guildChat end
local function state()Core.db.char.guildChat=Core.db.char.guildChat or {};return Core.db.char.guildChat end
local function theme()return Core:GetModule("Whispers")end
local function guildName()return GetGuildInfo and text(GetGuildInfo("player")) or "" end
local function membership()
  if not IsInGuild then return end
  local joined=IsInGuild()
  if accessible(joined) then return joined end
end
local function guildKey()
  local name=guildName()
  if #name>256 or not name:find("%S") or name:find("[%c|]") then return end
  -- Forever can report a real zero-length realm. Preserve the historical
  -- name@ key, but never turn a missing or restricted realm into one.
  local realm=GetRealmName and GetRealmName()
  if not accessible(realm) or type(realm)~="string" then return end
  if realm=="" then
    if not Core.Whitelist:IsRegional() or membership()~=true then return end
  elseif #realm>256 or not realm:find("%S") or realm:find("[%c|]") then return end
  return name.."@"..realm
end
G.GuildKey=guildKey
local function refreshGuildSellers(event)
  local trade=Core:GetModule("TradeChat",true)
  if trade and trade.RefreshGuildSellers then trade:RefreshGuildSellers(event) end
end
local function native(frame,method,global,...)
  if frame[method] then frame[method](frame,...);return true end
  if _G[global] then _G[global](frame,...);return true end
end
local function savedSubscription(frame)
  -- Custom channels are stored separately from the message groups.
  if GetChatWindowChannels then
    local ok,channel=pcall(GetChatWindowChannels,frame:GetID())
    if not ok or not accessible(channel) or channel~=nil then return nil end
  end
  if not GetChatWindowMessages then
    if frame.ContainsMessageGroup then return frame:ContainsMessageGroup("GUILD") end
    return not not (frame.IsEventRegistered and frame:IsEventRegistered("CHAT_MSG_GUILD"))
  end
  local found=false
  local groups={pcall(GetChatWindowMessages,frame:GetID())}
  if not groups[1] then return nil end
  for i=2,#groups do
    if not accessible(groups[i]) or groups[i]~="GUILD" then return nil end
    found=true
  end
  return found
end
Core.defaults.profile.guildChat={enabled=true,rosterShown=true,publicNotes=true,offline=false,sort="rank",remember=true}
Core.Components.InstallRosterRoom(G,{id="guild",frameName="SunderGuildRoom",editKey="Sunder_GuildChat",settings="guild",nativeTitle="Guild Chat",nativeGroups={GUILD=true},
  title=function()return L("Guild Chat")end,caption=function()return guildName()end,inputChannel=function()return "GUILD"end,
  canReuseSavedFrame=function(frame)return savedSubscription(frame)~=nil end,
  subtitle=function(g)return g:GuildAnnouncement()end,
  state=state,profile=profile,scope=guildKey,historyKey="guildRoomHistory",historyTypes={"GUILD"},captureArrivals=true})


-- Unread is session-only and driven by incoming guild events, never history replay.
function G:UpdateUnread(skipTitleLayout)
  if self.guildTabs then self:RefreshGuildNavigation() end
  Core.Components.WindowManager:RefreshMinimizedTabs()
  local h=self.room;if not h then return end
  if h.unreadBadge then
    local widthChanged=Core.Components.WindowManager:StyleUnreadIndicator(h.unreadBadge,self.unread or 0)
    if widthChanged and not skipTitleLayout then self:LayoutRoomChrome() end
  end
end
function G:AcknowledgeMessages()
  self.closedUnreadLine=nil
  self.unread=0;self:UpdateUnread()
end
function G:CanRecallUnread()
  if not self.closedUnreadLine or not profile().remember then return false end
  local saved=Core.db.char.guildRoomHistory
  if saved and saved.key==guildKey() then
    for _,line in ipairs(saved.lines) do if line==self.closedUnreadLine then return true end end
  end
  return false
end
function G:OnGuildMessage(sender,guid,closedLine)
  if not profile().enabled or not (self.frame or closedLine) then return end
  local own=UnitGUID and UnitGUID("player")
  if accessible(guid) and own and guid==own then return end
  if closedLine then self.closedUnreadLine=closedLine end
  local h=self.room
  if self:IsRoomConversationVisible() then self:AcknowledgeMessages();return end
  local previous=self.unread or 0
  self.unread=math.min(9999,previous+1);self:UpdateUnread()
  if h and self.unread>previous then Core.Components.WindowManager:PulseRoomUnread(h,h.unreadBadge) end
end
function G:CollapseToward(edge)
  Core.Components.WindowManager:CollapseToward(self:EnsureRoom(),edge)
end
function G:Report(message)Core:GetModule("Config"):Print(message)end
function G:IsRoom(frame)return self.frame==frame and profile().enabled end
function G:RecordClosedMessage(body,sender,lineID,guid)
  local settings=profile()
  if self.frame or not settings.enabled or not settings.remember then return end
  local key=guildKey()
  local info=ChatTypeInfo and ChatTypeInfo.GUILD
  body,sender=text(body),text(sender)
  if not key or not info or body=="" or sender=="" then return end

  local label="["..sender.."]"
  if GetPlayerLink then label=GetPlayerLink(sender,label,number(lineID),"GUILD") end
  -- Keep the message body separate from the format string, including literal percent signs.
  local value=label..": "..body
  if CHAT_GUILD_GET then value=CHAT_GUILD_GET:format(label)..body end
  local limit=512*1024
  if #value>limit then return end
  local saved=Core.db.char.guildRoomHistory
  if not saved or saved.key~=key then saved={key=key,lines={}};Core.db.char.guildRoomHistory=saved end
  local lines=saved.lines
  local player=UnitGUID and UnitGUID("player")
  local safeGuid=accessible(guid) and type(guid)=="string" and guid or nil
  local wm=Core.Components.WindowManager
  lines[#lines+1]={value,info.r,info.g,info.b,typeID=info.id,receivedAt=GetServerTime(),
    own=safeGuid~=nil and accessible(player) and safeGuid==player,sender=sender,classFile=wm.RememberSender and wm:RememberSender(sender,safeGuid)}
  local bytes=0
  for index=#lines,1,-1 do
    bytes=bytes+#lines[index][1]
    if #lines-index>=200 or bytes>limit then
      for _=1,index do table.remove(lines,1) end
      break
    end
  end
  if self.RememberActivityGuid then self:RememberActivityGuid(lines[#lines],guid)end
  return lines[#lines]
end
local function clearRoster(self)
  self.completeRoster=nil;self.rosterOrder=nil;self.infoDashboardStamp=nil
  self.members={};self.filtered={};self.memberByName={};self.onlineCount=0;self.totalCount=0
end
local function isOnline(value)
  if not accessible(value) then return end
  if value==true or value==1 then return true end
  if value==false or value==0 then return false end
end
local function rosterGuid(value)
  if not accessible(value) then return false end
  if value==nil then return nil end
  return text(value)~="" and value or false
end
local function memberIdentity(name)
  if not accessible(name) or type(name)~="string" then return end
  if Core.Whitelist then return Core.Whitelist:Identity(name) end
  return name:lower()
end
local function rosterSlot(index)
  local ok,name,_,_,_,_,_,_,_,online,_,_,_,_,_,_,_,guid=pcall(GetGuildRosterInfo,index)
  if not ok or not text(name):find("%S") or name:find("[%c|]") then return end
  return memberIdentity(name),isOnline(online),rosterGuid(guid)
end
function G:IsCurrentMember(person)
  if not person or not self.currentGuild or person.guildKey~=self.currentGuild
    or not self.memberByName or self.memberByName[person.key]~=person or guildKey()~=self.currentGuild
    or not person.rosterIndex or not GetGuildRosterInfo then return false end
  -- A row can outlive a departure or a reorder while the next scan is queued
  -- or yielding. Recheck just its native slot, never scan the list on a click.
  local key,online,guid=rosterSlot(person.rosterIndex)
  return key~=nil and key==memberIdentity(person.name) and online~=nil and online==person.online and guid~=false and guid==person.guid
end
-- Session only. The roster index is a hint, never the identity.
function G:HasGuildReminder(person)
  return self.guildReminders and self.guildReminders.watches[memberIdentity(person.name)]
end
function G:ToggleGuildReminder(person)
  if not profile().enabled or not self:IsCurrentMember(person) or person.online~=false then return end
  local group=self.guildReminders or {guild=self.currentGuild,watches={}}
  local pending=group.watches
  local key=memberIdentity(person.name)
  if not key then return end
  if pending[key] then pending[key]=nil
  else pending[key]={key=key,index=person.rosterIndex,guid=person.guid,name=person.name} end
  self.guildReminders=next(pending) and group or nil
  self:RefreshGuildInfo()
end

local function onlineCountMatches(value,actual)
  return accessible(value) and (value==nil or value==actual)
end

local function checkReturns(self)
  local group=self.guildReminders
  if not profile().enabled then self.guildReminders=nil;self.returnScan=nil;return end
  if not group or group.guild~=self.currentGuild or guildKey()~=group.guild then return end
  local pending=group.watches
  if not GetGuildRosterInfo or not GetNumGuildMembers then return end
  local guild=self.currentGuild
  local ok,count,expectedOnline=pcall(GetNumGuildMembers,true)
  count=ok and number(count,0) or 0
  if count<1 or count>MAX_MEMBERS or count~=math.floor(count) then return end
  if not accessible(expectedOnline) or expectedOnline~=nil and
    (type(expectedOnline)~="number" or expectedOnline<0 or expectedOnline>count or expectedOnline~=math.floor(expectedOnline)) then return end
  local missing={}
  local function verify(key,watch,index,online,guid)
    if guid==false or guid==nil and watch.guid then return end
    if watch.guid and guid~=watch.guid then pending[key]=nil;return end
    watch.index=index
    watch.guid=guid
    if online and expectedOnline~=0 then
      pending[key]=nil
      self:Report(L("%s is online.",watch.name))
    end
  end
  -- Snapshot references so cancellation or rearming between batches never
  -- redirects an old result. A newer roster event retires the entire scan.
  local watches,displaced={},{}
  for _,watch in pairs(pending)do watches[#watches+1]=watch end
  local token={}
  self.returnScan=token
  local function active()
    return self.guildReminders==group and self.returnScan==token and profile().enabled and guildKey()==guild
  end
  local function finish()
    self.returnScan=nil
    if not next(pending) then self.guildReminders=nil end
  end
  local function batch(list,check,done)
    local index=1
    local function step()
      if not active() then return end
      local last=math.min(#list,index+99)
      for i=index,last do
        local watch=list[i]
        if pending[watch.key]==watch then check(watch)end
      end
      index=last+1
      if index<=#list then C_Timer.After(0,step) else done() end
    end
    step()
  end

  -- Search once for all displaced watches. Never infer departure from a
  -- partial or duplicate roster. Confirm a moved slot again before notifying.
  local seen,found,onlineCount={},{},0
  local function confirm(watch)
    local key=watch.key
    if not found[key] then pending[key]=nil;return end
    local name,online,guid=rosterSlot(found[key])
    if name==key then verify(key,watch,found[key],online,guid) end
  end
  local index=1
  local function search()
    if not active() then return end
    local last=math.min(count,index+99)
    for i=index,last do
      local key,online,guid=rosterSlot(i)
      if not key or seen[key] or online==nil or guid==false then finish();return end
      if online then onlineCount=onlineCount+1 end
      seen[key]=true
      if missing[key] then found[key]=i end
    end
    index=last+1
    if index<=count then C_Timer.After(0,search);return end
    local success,total,currentOnline=pcall(GetNumGuildMembers,true)
    if not success or number(total,0)~=count or not onlineCountMatches(expectedOnline,onlineCount)
      or not onlineCountMatches(currentOnline,onlineCount) then finish();return end
    C_Timer.After(0,function()batch(displaced,confirm,finish)end)
  end
  local function check(watch)
    local key,online,guid=rosterSlot(watch.index)
    if key==watch.key and watch.index<=count then verify(key,watch,watch.index,online,guid)
    elseif key or watch.index>count then
      missing[watch.key]=true
      displaced[#displaced+1]=watch
    end
  end
  batch(watches,check,function()
    if #displaced>0 then C_Timer.After(0,search) else finish() end
  end)
end

local function scheduleReturns(self)
  if not self.currentGuild or not self.guildReminders or self.returnScheduled then return end
  self.returnScheduled=true
  self.returnScan=nil
  C_Timer.After(.1,function()
    self.returnScheduled=nil
    checkReturns(self)
  end)
end
-- Opening the room can observe a membership change before PLAYER_GUILD_UPDATE.
-- Retire the old native transcript before a save can use the new guild key.
local function syncGuild(self)
  local key=guildKey()
  -- A restricted or missing guild name invalidates live targets, but only a
  -- confirmed departure should discard a saved visit during login/reload.
  local confirmed,joined=key
  if not key then
    joined=membership()
    if joined==false then
      confirmed=false
      -- Refreshing the unread badge can remove the selected tab before
      -- the event handler sees it. Remember the receiver while still live.
      if self:IsReceiveRoomOpen() then self.waitingForGuild=true end
    end
  end
  -- A guild name can change before the native roster cache does. Keep
  -- the last readable identity through temporary lookup failures.
  if confirmed~=nil then
    if self.lastKnownGuild~=nil and self.lastKnownGuild~=confirmed then
      self.awaitingGuildRoster=true
    end
    self.lastKnownGuild=confirmed
  end
  -- Pause scans while the guild name is unavailable. A confirmed leave can
  -- arrive on a later event with both the old and new live keys still nil.
  if self.guildReminders then
    if self.guildReminders.guild~=key then self.returnScan=nil end
    if not profile().enabled or confirmed~=nil and confirmed~=self.guildReminders.guild then
      self.guildReminders=nil;self.returnScan=nil
    end
  end
  if not key and IsInGuild and joined~=false and self.currentGuild then
    -- A missing name during a roster refresh is not a guild change. Keep
    -- the transcript and its owner. No roster actions or saves until the
    -- readable key returns. A different key still clears this receiver.
    local covered=self.infoMode
    self:DismissGuildInfo(true)
    self.rosterGeneration=(self.rosterGeneration or 0)+1
    self.selectedMember,self.selectedGuild=nil,nil
    clearRoster(self)
    self:RenderRoster()
    if covered and self.room then self:RoomContentChanged() end
    return
  end
  if self.currentGuild==key then
    if key then self:ResumeRoomHistory() end
    if key and self.frame and self.historyWaitingForGuild==self.frame then
      self.historyWaitingForGuild=nil
      self:ScheduleReceiverRepair()
    end
    if confirmed==false and self.EndGuildVisit then self:EndGuildVisit(true,false)end
    return key
  end
  self:DismissGuildInfo(true,confirmed)
  self.historyGeneration=(self.historyGeneration or 0)+1;self.restoringHistory=nil
  self.historyArrivals=nil
  self.historyWaitingForGuild=nil
  self.rosterGeneration=(self.rosterGeneration or 0)+1
  self.selectedMember=nil;self.selectedGuild=nil
  if self.frame then
    self.frame:Clear();self.restoredFrame=nil
    local window=Core:GetModule("UIManager"):GetChatWindow(self.frame)
    local renderer=window and window.slidingMessageFrame
    if renderer and renderer.ReloadMessagesFromChatFrame then renderer:ReloadMessagesFromChatFrame()end
  end
  self.currentGuild=key;clearRoster(self)
  self:AcknowledgeMessages()
  if self.search then self.search:SetText("")end
  self:RenderRoster()
  return key
end
function G:RefreshRoster()
  local key=syncGuild(self)
  self.rosterGeneration=(self.rosterGeneration or 0)+1
  local generation=self.rosterGeneration
  self.completeRoster=nil;self.rosterDirty=nil
  if key and self.awaitingGuildRoster then
    self.rosterStatus=L("Waiting for the guild roster…")
    self:RenderRoster();self:RefreshGuildInfo();return
  end
  if not key or not GetGuildRosterInfo or not GetNumGuildMembers then
    clearRoster(self)
    self.rosterStatus=not key and L("Join a guild to enter its chat room.") or L("Guild roster is unavailable on this client.")
    self:RenderRoster();self:RefreshGuildInfo();return
  end
  local ok,count,expectedOnline=pcall(GetNumGuildMembers,true)
  count=ok and number(count,0) or 0
  local complete=count>0 and count<=MAX_MEMBERS and count==math.floor(count)
  count=math.max(0,math.min(MAX_MEMBERS,count))
  local members,seen={},{};local onlineCount=0;local index=1
  local function chunk()
    if generation~=self.rosterGeneration or key~=guildKey() or not self.panel or not self.room or not (self.room.hub:IsVisible() or self.room.tabMinimized) then return end
    local last=math.min(count,index+99)
    for i=index,last do
      -- The officer-note return is deliberately ignored; it never enters our model.
      local success,name,rank,rankIndex,level,class,zone,note,_,online,status,classFile,_,_,_,_,_,guid=pcall(GetGuildRosterInfo,i)
      name=text(name)
      if success and name~="" and not seen[name:lower()] then
        seen[name:lower()]=true
        local present=isOnline(online)
        if present==nil or number(level,0)<=0 or not text(rank):find("%S") or number(rankIndex,-1)<0
          or not name:find("%S") or rosterGuid(guid)==false then complete=false end
        present=present or false
        if present then onlineCount=onlineCount+1 end
        members[#members+1]={name=name,key=name:lower(),guildKey=key,rosterIndex=i,guid=rosterGuid(guid),rank=text(rank),rankIndex=number(rankIndex,999),
          level=number(level,0),class=text(class),classFile=text(classFile),zone=text(zone),note=text(note):gsub("[\r\n]"," "),online=present,
          status=accessible(status) and status or nil}
      end
    end
    index=last+1
    if index<=count then C_Timer.After(0,chunk) else
      self.members=members;self.onlineCount=onlineCount;self.totalCount=#members
      if complete and #members==count and not self.rosterDirty then
        local success,total,currentOnline=pcall(GetNumGuildMembers,true)
        if success and number(total,0)==count and onlineCountMatches(expectedOnline,onlineCount)
          and onlineCountMatches(currentOnline,onlineCount) then self.completeRoster=members end
      end
      Core.Components.WindowManager:RefreshMinimizedTabs()
      self.rosterStatus=#members==0 and L("Waiting for the guild roster…") or nil
      self:FilterRoster(false)
      self:RefreshGuildNavigation()
      if self.completeRoster then refreshGuildSellers() end
    end
  end
  chunk()
end
function G:ScheduleRoster(request)
  self.completeRoster=nil;self.rosterDirty=true
  if not self.panel or not self.room or not (self.room.hub:IsVisible() or self.room.tabMinimized) then return end
  if request and (not self.lastRosterRequest or GetTime()-self.lastRosterRequest>=10) then
    self.lastRosterRequest=GetTime()
    local fetch=C_GuildInfo and C_GuildInfo.GuildRoster or _G.GuildRoster
    if fetch then pcall(fetch) end
  end
  if self.rosterScheduled then return end
  self.rosterScheduled=true
  C_Timer.After(.2,function()self.rosterScheduled=nil;if self.room and (self.room.hub:IsVisible() or self.room.tabMinimized) then self:RefreshRoster() end end)
end
function G:CurrentZone()
  if GetRealZoneText then
    local zone=GetRealZoneText()
    if not accessible(zone) then return "" end
    if zone~=nil then return text(zone) end
  end
  return GetZoneText and text(GetZoneText()) or ""
end
function G:MatchesGuildMember(member,query)
  if not query or query=="" then return true end
  -- Native scans replace member records. Keep optional notes separate so switching
  -- their visibility takes effect immediately in both searches.
  if not member.searchText then
    member.searchText=table.concat({member.name,member.rank or "",member.class or "",member.zone or ""}," "):lower()
  end
  if member.searchText:find(query,1,true) then return true end
  if not profile().publicNotes then return false end
  member.searchNote=member.searchNote or (member.note or ""):lower()
  return member.searchNote:find(query,1,true)~=nil
end
local function buildRosterOrder(self,members,sort)
  local order={members=members,sort=sort,guild=self.currentGuild,sorted={},favorites={}}
  local priority={}
  for i,member in ipairs(members)do
    order.sorted[i]=member
    local favorite=self:IsMemberFavorite(member)
    order.favorites[member]=favorite
    priority[member]=Core.Components.WindowManager:PersonPriority(favorite,self:IsMemberPinned(member))
  end
  table.sort(order.sorted,function(a,b)
    if priority[a]~=priority[b] then return priority[a]<priority[b] end
    if a.online~=b.online then return a.online end
    if sort=="rank" and a.rankIndex~=b.rankIndex then return a.rankIndex<b.rankIndex end
    return a.key<b.key
  end)
  return order
end
function G:FilterRoster(resetScroll)
  local settings,order=profile(),self.rosterOrder
  local members=self.members or {}
  local changed=not order or order.members~=members or order.guild~=self.currentGuild
  if changed then
    self.memberByName={}
    for _,member in ipairs(members)do self.memberByName[member.key]=member end
    if theme().QueuePersonRefresh then theme():QueuePersonRefresh()end
  end
  -- Scans, pin changes and shared Whispers favorite changes all preserve scroll.
  if changed or resetScroll==false or order.sort~=settings.sort then
    order=buildRosterOrder(self,members,settings.sort)
    self.rosterOrder=order
  end
  local list,query,filter={},(self.query or ""):lower(),self.rosterFilter or "all"
  local zone=filter=="zone" and self:CurrentZone()
  for _,member in ipairs(order.sorted)do
    local visible=settings.offline or member.online
    if filter=="favorites" then visible=order.favorites[member]
    elseif filter=="zone" then visible=member.online and zone~="" and member.zone==zone end
    if visible and self:MatchesGuildMember(member,query) then list[#list+1]=member end
  end
  self.filtered=list
  if self.scroll and resetScroll~=false and self.scroll:IsVisible() and self.scroll:GetVerticalScroll()~=0 then
    self.scroll:SetVerticalScroll(0)
  end
  if order.filter==filter and order.offline==settings.offline and order.publicNotes==settings.publicNotes then
    self:RenderRoster()
    return
  end
  order.filter,order.offline,order.publicNotes=filter,settings.offline,settings.publicNotes
  self.infoDashboardStamp=nil
  if self.room then self:LayoutRoomChrome();self.room:LayoutHub() else self:RenderRoster() end
end
function G:OpenWhisper(member)
  if not self:IsCurrentMember(member) or not member.online or InCombatLockdown() then return end
  theme():OpenSavedFavorite({key=member.key,target=member.name})
end
function G:EnsureGuildReceiver(frame)
  local saved=savedSubscription(frame)
  if saved==nil then return false end
  if InCombatLockdown() and frame:IsProtected() then self.pendingReceiverRepair=true;return false end
  self.pendingReceiverRepair=nil
  if not saved then
    if frame.ContainsMessageGroup and frame:ContainsMessageGroup("GUILD") and AddChatWindowMessages then
      -- The in-memory list still has Guild. Restore only its persisted entry.
      AddChatWindowMessages(frame:GetID(),"GUILD")
    elseif not native(frame,"AddMessageGroup","ChatFrame_AddMessageGroup","GUILD") then
      return false
    end
  end
  if frame.IsEventRegistered and not frame:IsEventRegistered("CHAT_MSG_GUILD") then
    if frame.RegisterForMessages and frame.ContainsMessageGroup and not frame:ContainsMessageGroup("GUILD") then
      -- The cache has Guild, so reload it without appending another saved group.
      frame:RegisterForMessages("GUILD")
    else
      frame:RegisterEvent("CHAT_MSG_GUILD")
    end
  end
  return not frame.IsEventRegistered or frame:IsEventRegistered("CHAT_MSG_GUILD")
end
function G:IsReceiveRoomOpen()
  local h=self.room
  return profile().enabled and self.frame and h and (h.hub:IsShown() or h.tabMinimized)
end
function G:CanContinueHistory(frame)
  -- A native slot can be renamed or reused between replay chunks.
  return self.configuredFrame==frame and self:SavedFrame()==frame and savedSubscription(frame)==true
end
function G:ScheduleReceiverRepair()
  if self.receiverRepairScheduled or not (self.waitingForFrame or self.waitingForGuild and guildKey()
    or self:IsReceiveRoomOpen()) then return end
  -- Both native updates can run before the cache and dock have settled.
  -- Coalesce the burst, and discard this callback if the owner changes.
  local ticket,frame={},self.frame
  self.receiverRepairScheduled=ticket
  C_Timer.After(0,function()
    if self.receiverRepairScheduled~=ticket then return end
    self.receiverRepairScheduled=nil
    if self.waitingForFrame or self.waitingForGuild then self:RestoreWindow();return end
    if self.frame~=frame or not self:IsReceiveRoomOpen() or self:SavedFrame()~=frame then return end
    if self:EnsureGuildReceiver(frame) then
      if frame.isDocked then Core:GetModule("UIManager"):RefreshChatFrameLayout(frame) end
      if self.frame==frame and self.configuredFrame==frame and self.currentGuild then
        local key=guildKey()
        if not key then self.historyWaitingForGuild=frame;return end
        if key~=self.currentGuild then return end
        self:RestoreHistory(true)
      end
    end
  end)
end
-- The dock hook can schedule layout before the cache repair runs. In
-- either order inspect the native selection before the shared undock.
local layoutRoom=G.LayoutWindow
function G:LayoutWindow(window)
  local frame=window.chatFrame
  if not frame.isDocked or frame~=self.roomFrame or not self:IsRoom(frame) then return layoutRoom(self,window) end
  if InCombatLockdown() then self.pendingLayout=true;return true end
  if self:SavedFrame()~=frame then return true end
  local manager=Core.Components.WindowManager
  local selectTab=self.room.tabMinimized and manager:ShouldRestoreRoomTab(frame)
  local handled=layoutRoom(self,window)
  if selectTab and not frame.isDocked then manager:SelectRoomTab(self.room,true) end
  return handled
end
function G:FilterMessage(frame,event)
  local source=self.frame
  if event~="CHAT_MSG_GUILD" or frame~=_G.ChatFrame1 or not self:IsReceiveRoomOpen()
    or source==frame or self.configuredFrame~=source
    or not (source.IsEventRegistered and source:IsEventRegistered(event)) then return false end
  local window=Core:GetModule("UIManager"):GetChatWindow(source)
  local renderer=window and window.slidingMessageFrame
  return renderer and renderer.roomLabelOwner==self and renderer:IsShown() or false
end
function G:ConfigureFrame(frame,created)
  local firstConfiguration=self.configuredFrame~=frame
  if self.closedSlots then self.closedSlots[frame]=nil end
  syncGuild(self)
  self.frame=frame
  if created then
    if not native(frame,"RemoveAllMessageGroups","ChatFrame_RemoveAllMessageGroups") then
      self.frame=nil;if FCF_Close then FCF_Close(frame)end;self:Report(L("This client cannot create a dedicated guild chat window."));return false
    end
    native(frame,"RemoveAllChannels","ChatFrame_RemoveAllChannels")
    if frame.isDocked then FCF_UnDockFrame(frame)end
    frame:ClearAllPoints();frame:SetPoint("CENTER",UIParent,"CENTER",80,70);frame:SetSize(760,380)
    if FCF_SavePositionAndDimensions then FCF_SavePositionAndDimensions(frame)end
  end
  if not self:EnsureGuildReceiver(frame) then
    self.frame=nil
    if created and FCF_Close then FCF_Close(frame)end
    self:Report(L("Guild Chat could not subscribe its native window to Guild messages."))
    return false
  end
  frame.chatType="GUILD"
  frame:SetClampedToScreen(true)
  local ui=Core:GetModule("UIManager")
  local window=ui:GetChatWindow(frame) or ui:CreateChatWindow(frame,false)
  ui:CreateChatEditBox(window)
  local input=window.editBox
  if self.configuredFrame~=frame then self:ApplyInputChannel(input)end
  self.configuredFrame=frame
  -- The native slot may have rendered its login MOTD before Guild claimed it.
  if firstConfiguration and window.slidingMessageFrame.ReloadMessagesFromChatFrame then window.slidingMessageFrame:ReloadMessagesFromChatFrame()end
  if not frame.sunderGuildHooks then
    frame.sunderGuildHooks=true
    frame:HookScript("OnShow",function()if self.frame==frame then if not self.room then state().open=true end;self:ScheduleRoster(true)end end)
    frame:HookScript("OnHide",function()if self.frame==frame then if not self.room then state().open=false end;self:SaveHistory()end end)
  end
  state().frameID=frame:GetID()
  ui:RefreshChatFrameLayout(frame)
  self:RestoreHistory()
  return true
end
function G:CanOpenRoom()
  return profile().enabled and (guildKey()~=nil or self:IsReceiveRoomOpen() and IsInGuild and membership()~=false)
end
local function cancelRestore(self)
  self.startingRestore,self.pendingRestore,self.waitingForGuild=nil,nil,nil
  self.waitingForFrame,self.receiverRepairScheduled=nil,nil
  self.historyWaitingForGuild=nil
end
function G:Open(passive)
  local inMain=self.openInMain or not passive and self.room and self.room.tabMinimized
  self.openInMain=nil
  if not profile().enabled then self:Report(L("Enable Guild Chat in Sunder's Chat settings first."));return end
  if not syncGuild(self) then if not passive then self:Report(L("Join a guild to open its Guild Chat room."))end;return end
  cancelRestore(self)
  local frame=self.frame or self:SavedFrame();local created=false
  if InCombatLockdown() and (inMain or not frame or frame:IsProtected()) then
    self.pendingOpen,self.pendingOpenInMain,self.pendingPassive=true,inMain,passive
    self:Report(L("Guild Chat will open after combat."));return
  end
  if not frame then
    frame=self:OpenNativeRoom()
    if not frame then return end
    created=true
  end
  if not self:ConfigureFrame(frame,created)then return end
  if frame.isDocked then FCF_UnDockFrame(frame)end
  frame:Show();state().open=true
  local h=self:EnsureRoom();h.windowManuallyClosed=false
  if h.tabGroup and not passive and not Core.Components.WindowManager:SelectGroupTab(h,true) then return end
  if not passive and self.infoMode then self:DismissGuildInfo() end
  if inMain then return Core.Components.WindowManager:SelectRoomTab(h,passive)end
  Core.Components.WindowManager:RemoveMinimizedTab(h)
  if h.minimized then h:SetMinimized(false,true)end
  h.hub:Show();h.hubContent:Show()
  Core:GetModule("UIManager"):RefreshChatFrameLayout(frame)
  if self:IsRoomConversationVisible() then self:AcknowledgeMessages() end
  if not passive then Core:GetModule("UIManager"):SelectMessageInput(frame)end
  self:ScheduleRoster(true)
  return h.hub:IsShown()
end
function G:OnWindowClosed(frame)
  if self.frame~=frame then return end
  self:SaveHistory(true)
  cancelRestore(self)
  self:CancelRoomOpen()
  self:DismissGuildInfo()
  self.pendingRoomHide=nil
  self.closedSlots=self.closedSlots or {};self.closedSlots[frame]=true
  self.historyGeneration=(self.historyGeneration or 0)+1
  self.rosterGeneration=(self.rosterGeneration or 0)+1
  state().open=false;state().frameID=nil
  if self.room and self.room.tabGroup then Core.Components.WindowManager:RemoveGroupMember(self.room) end
  if self.room then Core.Components.WindowManager:RemoveMinimizedTab(self.room);self.room.hub:Hide()end
  if self.panel then self.panel:Hide();self.column:Hide();self.surface:Hide()end
  local window=Core:GetModule("UIManager"):GetChatWindow(frame)
  if window then
    self:ClearRoomLayout(window)
  end
  self.completeRoster=nil;self.rosterOrder=nil;self.infoDashboardStamp=nil;self.memberByName=nil
  self.frame=nil;self.panel=nil;self.members=nil;self.restoredFrame=nil;self.configuredFrame=nil;self.roomFrame=nil;self.restoringHistory=nil
end
-- Native MOTD uses the GUILD type too, but is a fresh login notice, not history.
local function startupNotice(value)
  local template=text(GUILD_MOTD_TEMPLATE)
  if template=="" then return false end
  local ok,formatted=pcall(string.format,template,"SUNDER_MOTD_TOKEN")
  if not ok then return false end
  local before,after=formatted:match("^(.-)SUNDER_MOTD_TOKEN(.-)$")
  if not before then return false end
  local function escape(s)return (s:gsub("(%W)","%%%1"))end
  return value:match("^"..escape(before)..".*"..escape(after).."$")~=nil
end
function G:IsStartupNotice(value)return startupNotice(text(value))end
local restoreRoom=G.RestoreWindow
function G:RestoreWindow()
  local pending=self.waitingForFrame
  cancelRestore(self)
  if not profile().enabled or self.room and self.room.inMain and self.room.tabMinimized then return end
  if not guildKey() then self.waitingForGuild=true;return end
  if InCombatLockdown() then self.pendingRestore=true;self.waitingForFrame=pending;return end
  -- A combat disable can leave a retired body attached until the dock's
  -- regen callback. If we run first, finish that same teardown here.
  local manager=Core.Components.WindowManager
  if self.room and self.room.inMain and manager.activeRoomTab==self.room then manager:LeaveRoomTab() end
  -- A previous Close can have left the dedicated slot behind. For that
  -- migration only accept the explicit mapping. A late cache update must
  -- still pass all the normal identity and subscription checks.
  local saved=state()
  local legacy=saved.open==false and saved.frameID
  local candidates=pending or {}
  local frame,recovered=self:SavedFrame(not pending and candidates or nil)
  if not frame or legacy and recovered or pending and not pending[frame] then
    if next(candidates) then self.waitingForFrame=candidates end
    return
  end
  local mounted=saved.open and saved.tabMinimized and saved.minimized==false
  local selectTab=manager:ShouldRestoreRoomTab(frame,mounted)
  if not legacy and not selectTab then return restoreRoom(self,nil,frame,recovered) end
  if not self:ConfigureFrame(frame,false) then return end
  frame:Show()
  local host=self:EnsureRoom()
  if selectTab and manager:SelectRoomTab(host,true) then return end
  manager:SetTabMinimized(host,true)
end
function G:OnDisable()
  self.events=nil
  cancelRestore(self)
  self:CancelRoomOpen()
  self.guildReminders=nil;self.returnScan=nil
end
function G:OnRoomEnabledChanged(enabled)
  if enabled then
    self:RestoreWindow()
  else
    self.guildReminders=nil;self.returnScan=nil
    cancelRestore(self)
    if self.panel then self.panel:Hide();self.column:Hide();self.surface:Hide() end
  end
  if self.pendingRoomHide then self.pendingLayout=true
  elseif self.frame then Core:GetModule("UIManager"):RefreshChatFrameLayout(self.frame) end
end
function G:OnEnable()
  self.roomEnabled=profile().enabled
  local events=CreateFrame("Frame");self.events=events
  self.historyShutdown=nil
  local function shutdown()
    -- Either AceDB or the room may see logout first. Checkpoint the live
    -- tail once, before cancelling the pending receiver repair.
    if self.events~=events or self.historyShutdown then return end
    self:SaveHistory(true)
    self.historyShutdown=true
    cancelRestore(self)
    self.guildReminders,self.returnScan=nil,nil
  end
  for _,event in ipairs({"CHAT_MSG_GUILD","IGNORELIST_UPDATE","GUILD_ROSTER_UPDATE","PLAYER_GUILD_UPDATE","GUILD_MOTD","SETTINGS_LOADED","UPDATE_CHAT_WINDOWS","UPDATE_FLOATING_CHAT_WINDOWS","PLAYER_ENTERING_WORLD","PLAYER_LOGOUT","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","ZONE_CHANGED","ZONE_CHANGED_NEW_AREA","GROUP_ROSTER_UPDATE"})do pcall(events.RegisterEvent,events,event)end
  if events.RegisterUnitEvent then events:RegisterUnitEvent("UNIT_LEVEL","player")
  else events:RegisterEvent("UNIT_LEVEL") end
  events:SetScript("OnEvent",function(_,event,unit,...)
    if self.events~=events then return end
    if event=="UNIT_LEVEL" then
      if accessible(unit) and unit=="player" and self.infoMode=="guild" and self.infoTab=="members"
        and self.infoDrawer and self.infoDrawer:IsVisible() and not self.room.minimized then
        self:RefreshGuildDashboard()
      end
      return
    end
    if event=="CHAT_MSG_GUILD" then
      if not self.frame then syncGuild(self) end
      local sender,_,_,_,_,_,_,_,_,lineID,guid=...
      local closedLine=self:RecordClosedMessage(unit,sender,lineID,guid)
      self:OnGuildMessage(sender,guid,closedLine)
      if self.MemberActivityChanged then self:MemberActivityChanged(text(sender)) end
      return
    end
    if event=="IGNORELIST_UPDATE" then
      if self.MemberActivityChanged then self:MemberActivityChanged() end
      return
    end
    if event=="SETTINGS_LOADED" or event=="UPDATE_CHAT_WINDOWS" or event=="UPDATE_FLOATING_CHAT_WINDOWS" then
      self:ScheduleReceiverRepair();return
    end
    if event=="PLAYER_ENTERING_WORLD" then self:ScheduleReceiverRepair()end
    if event=="PLAYER_LOGOUT" then shutdown();return end
    if event=="PLAYER_REGEN_DISABLED"then if self.RefreshGuildInfo then self:RefreshGuildInfo()end;return end
    if event=="PLAYER_REGEN_ENABLED" then
      self:FinishRoomHide()
      if self.pendingRestore then self.pendingRestore=nil;self:RestoreWindow()end
      if self.pendingOpen then
        local passive=self.pendingPassive
        self.openInMain=self.pendingOpenInMain
        self.pendingOpen,self.pendingOpenInMain,self.pendingPassive=nil,nil,nil
        self:Open(passive)
      end
      if self.pendingLayout and self.frame then self.pendingLayout=nil;Core:GetModule("UIManager"):RefreshChatFrameLayout(self.frame)end
      if self.pendingReceiverRepair then self:ScheduleReceiverRepair()end
      if self.RefreshGuildInfo then self:RefreshGuildInfo()end
      return
    end
    if event=="PLAYER_GUILD_UPDATE" and (not accessible(unit) or unit and unit~="player") then return end
    syncGuild(self)
    local membershipEvent=event=="PLAYER_GUILD_UPDATE" or event=="PLAYER_ENTERING_WORLD" or event=="GUILD_ROSTER_UPDATE"
    if membershipEvent then
      if self.currentGuild and self.waitingForGuild then self:RestoreWindow()
      elseif self.currentGuild and self.waitingForFrame then self:ScheduleReceiverRepair()
      elseif self.lastKnownGuild==false and self:IsReceiveRoomOpen() then
        self:CloseRoom()
        self.waitingForGuild=true
      end
    end
    if event=="GUILD_ROSTER_UPDATE" and self.currentGuild then
      self.awaitingGuildRoster=nil
      scheduleReturns(self)
    end
    if event=="GUILD_MOTD" and self.room then self.room:LayoutHub()end
    self:ScheduleRoster(false)
    if membershipEvent then refreshGuildSellers(event) end
  end)
  local util=_G.ChatFrameUtil
  local addFilter=util and util.AddMessageEventFilter or _G.ChatFrame_AddMessageEventFilter
  if addFilter then addFilter("CHAT_MSG_GUILD",function(frame,event)return self:FilterMessage(frame,event)end)end
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    self:SyncRoomEnabled()
    if not self.roomEnabled then return end
    -- RoomAccess resizes the active room. Floating rooms have their own bounds.
    if key=="frameWidth" or key=="frameHeight" then return end
    if self.frame then self:LayoutRoomChrome();Core:GetModule("UIManager"):RefreshChatFrameLayout(self.frame)end
  end)
  Core:Subscribe(Constants.EVENTS.UNLOCK_MOVER,function()if self.room and not self.room.tabMinimized then if self.room.hub:IsShown() and self.room.minimized then self.room:SetMinimized(false,true)end;self.room.hubOverlay:Show()end end)
  Core:Subscribe(Constants.EVENTS.LOCK_MOVER,function()
    if self.room then self.room:StopHubMove();self.room.hubResize:FinishResize();self.room.hubOverlay:Hide()end
  end)
  Core.db.RegisterCallback(self,"OnDatabaseShutdown",shutdown)
  self.startingRestore=events
  C_Timer.After(1,function()if self.startingRestore==events then self:RestoreWindow()end end)
end
Core:RegisterFeature("guildChat",{name="Guild Chat",order=12,buildOptions=function()
  local function disabled()return not profile().enabled end
  local function listHidden()return disabled() or not profile().rosterShown end
  local function refresh()if G.frame then Core:GetModule("UIManager"):RefreshChatFrameLayout(G.frame);G:FilterRoster()end end
  return {type="group",args={
    intro={type="description",order=2.2,hidden=disabled,name="Use /sunder guild or Ctrl-click the minimap button. Overview shows who’s online and where. Find people in Members and check favorites and roster changes in Activity."},
    open=G:RoomOpenOption(2),
    enabled={type="toggle",name="Enable Guild Chat",order=1,get=function()return profile().enabled end,set=function(_,v)
      profile().enabled=v;G:SyncRoomEnabled()
    end},
    collapse=G:CollapseOption(2.5),
    roster={type="toggle",name="Show the member list",order=3,hidden=disabled,desc="Select a member for details. Double-click an online member to whisper.",get=function()return profile().rosterShown end,set=function(_,v)G:SetRosterShown(v)end},
    notes={type="toggle",name="Show public guild notes",order=6,hidden=disabled,desc="Include public notes in member details, tooltips and member list searches.",get=function()return profile().publicNotes end,set=function(_,v)profile().publicNotes=v;refresh()end},
    offline={type="toggle",name="Include offline members",desc="The Favorites list always includes offline members. The current zone filter only shows online members.",order=4,hidden=listHidden,get=function()return profile().offline end,set=function(_,v)profile().offline=v;refresh()end},
    sort={type="select",name="Sort members by",desc="Favorites, pins and online status take priority over this order.",order=5,hidden=listHidden,values={rank="Guild rank, then name",name="Player name"},get=function()return profile().sort end,set=function(_,v)profile().sort=v;refresh()end},
    remember={type="toggle",name="Remember recent guild messages",order=8,hidden=disabled,get=function()return profile().remember end,set=function(_,v)
      profile().remember=v
      if not v then G.historyGeneration=(G.historyGeneration or 0)+1;G.restoringHistory=nil;G.historyArrivals=nil end
      if G.MemberActivityChanged then G:MemberActivityChanged() end
    end},
    help={type="description",order=9,hidden=disabled,name="This only affects recent messages in this guild room. Use /sunder history to browse the separate conversation log for this character."},
  }}
end})
