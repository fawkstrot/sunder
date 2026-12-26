local Core = unpack(select(2,...))
local T = Core:GetModule("TradeChat")
local TP = Core:GetModule("TextProcessing")
-- Native zone IDs, never the local slot shown beside the name.
local function tradeZone(zone)
  return zone==2 or zone==42 -- Trade and Trade (Services)
end
local upper = strupper or string.upper

local function readable(v)
  return (not canaccessvalue or canaccessvalue(v)) and (not issecretvalue or not issecretvalue(v))
end

function T:GetBoard()
  if not self.tradeBoard then self.tradeBoard = Core.Components.NewTradeBoard() end
  return self.tradeBoard
end

-- Mirror Forever's TextToSpeechFrame lookup. A local slot is a lookup key,
-- never proof of the channel. Don't retry a conflicting result by name.
local function channelInfo(id,name)
  local info = C_ChatInfo.GetChannelInfoFromIdentifier(tostring(id))
  if readable(info) and not info and readable(name) then
    info = C_ChatInfo.GetChannelInfoFromIdentifier(name)
  end
  if readable(info) and info and readable(info.localID) and info.localID==id
    and readable(info.zoneChannelID) and type(info.zoneChannelID)=="number" then return info end
end

-- Session totals only. Never retain an exception, message or identity for debug.
local counts={other=0,unknown=0,unsafe=0,rejected=0,accepted=0,selling=0,buying=0,resolved=0,moved=0,closed=0,off=0,errors=0}
function T:TradeChannelDebug()
  return string.format("Trade General filter: other=%d unknown=%d unsafe=%d rejected=%d accepted=%d (resolved=%d selling=%d buying=%d) moved=%d closed=%d off=%d errors=%d",
    counts.other,counts.unknown,counts.unsafe,counts.rejected,counts.accepted,counts.resolved,
    counts.selling,counts.buying,counts.moved,counts.closed,counts.off,counts.errors)
end

-- A regional event may include the language and shard while the native
-- channel record gives only the base (or vice versa). Never equate two
-- different shards, and never accept a label as channel identity.
local function sameChannel(id,a,b)
  a,b=upper(a),upper(b)
  if a==b then return true end
  if not C_ChatInfo.IsChannelRegional then return false end
  local regional=C_ChatInfo.IsChannelRegional(id)
  if not readable(regional) or not regional then return false end
  if #a>#b then a,b=b,a end
  return #a>0 and b:sub(1,#a+3)==a.." - " and b:sub(#a+4):match("^%S.- %d+$")~=nil
end

-- Forever displays the city on local Trade. The event or the native record
-- may use just the base. Never equate two different city names.
local localBase="TRADE (LOCAL)"
local function localTradeName(name)
  if not readable(name) or type(name)~="string" then return end
  name=upper(name)
  if name==localBase or name:match("^TRADE %(LOCAL%) %- %S") then return name end
end

local function localTradeRecord(info,name)
  local zone=info.zoneChannelID
  if zone<=0 or not readable(info.channelType) or type(info.channelType)~="number"
    or info.channelType~=Enum.PermanentChatChannelType.Zone then return false end
  local a,b=localTradeName(info.name),localTradeName(name)
  if not a or not b then return false end
  if a~=b then
    if a~=localBase and b~=localBase then return false end
    -- A language and shard can look like a city. Only a regional slot may
    -- omit that suffix, even if the event uses a known Trade zone ID.
    local suffix=(a==localBase and b or a):sub(#localBase+4)
    if suffix:find("%d") and not sameChannel(info.localID,a,b) then return false end
    if suffix:find(" - ",1,true) or suffix:find("%s$") then return false end
  end
  if C_ChatInfo.GetGeneralChannelID then
    local general=C_ChatInfo.GetGeneralChannelID()
    if not readable(general) or general==zone then return false end
  end
  return true
end

local function isTrade(zone,id,name)
  if not readable(zone) then return false,"unknown" end
  if tradeZone(zone) then return true end
  if type(zone)~="number" or zone<0 then return false,"unknown" end
  if zone>0 and not localTradeName(name) then return false,"other" end
  -- Native channel routing also matches the base name when arg7 is zero.
  -- Require the current official zone record for that same slot and name.
  if not readable(id) or type(id)~="number" or id<=0
    or not readable(name) or type(name)~="string" or name=="" then return false,"unknown" end
  local info = channelInfo(id,name)
  if not info then return false,"unknown" end
  if zone~=0 and zone~=info.zoneChannelID then return false,"other" end
  if localTradeName(name) then return localTradeRecord(info,name),"other" end
  if not tradeZone(info.zoneChannelID) then return false,"other" end
  if not readable(info.name) or type(info.name)~="string" or not sameChannel(id,info.name,name)
    or not readable(info.channelType) or type(info.channelType)~="number" then return false,"unknown" end
  if info.channelType~=Enum.PermanentChatChannelType.Zone then return false,"other" end
  return true
end

local function channelStatus()
  local list = {GetChannelList()}
  local uncertain = #list == 0 or #list % 3 ~= 0
  for i=1,#list,3 do
    local id,disabled = list[i],list[i+2]
    if not readable(id) or not readable(disabled) then return "unknown" end
    local info = channelInfo(id,list[i+1])
    if not info then
      uncertain = true
    elseif not disabled and (tradeZone(info.zoneChannelID) or localTradeRecord(info,list[i+1])) then
      if not C_ChatInfo.IsChannelRegional or not C_ChatInfo.IsChannelRegional(id)
        or C_ChatInfo.IsRegionalServiceAvailable() then return "joined" end
    end
  end
  return uncertain and "unknown" or "away"
end

function T:TradeChannelStatus()
  local ok,status = pcall(channelStatus)
  return ok and status or "unknown"
end

-- The board also receives Services and Local. Neither is an outgoing target,
-- even if a conflicting record reports the regular Trade zone ID.
local function postName(name)
  return readable(name) and type(name)=="string" and name:find("%S")
    and not localTradeName(name) and not upper(name):match("^TRADE %(SERVICES%)")
end

-- Keep a value snapshot, never the client's mutable record. A regional
-- shard can be named only in the joined list, the record or the header.
-- A change in any source requires the player to review the destination.
local function postTarget(requested,...)
  local count = select("#",...)
  if count%3~=0 then return end
  local slot,joined,record
  local seen = {}
  for i=1,count,3 do
    local id,name,disabled = select(i,...)
    if not readable(id) or type(id)~="number" or id<=0 or id%1~=0 or seen[id]
      or not readable(name) or type(name)~="string"
      or not readable(disabled) or type(disabled)~="boolean" then return end
    seen[id] = true
    if not disabled and (not requested or requested==id) then
      local info = channelInfo(id,name)
      if info and (requested or info.zoneChannelID==2) then
        if slot or not readable(info.channelType) or not readable(info.name)
          or type(info.name)~="string" or not info.name:find("%S") or not sameChannel(id,name,info.name) then return end
        if not requested and (info.channelType~=Enum.PermanentChatChannelType.Zone
          or not postName(name) or not postName(info.name)) then return end
        slot,joined,record = id,name,info
      end
    end
  end
  if not slot then return end
  local regional = C_ChatInfo.IsChannelRegional(slot)
  if not readable(regional) or type(regional)~="boolean" then return end
  if regional then
    local available = C_ChatInfo.IsRegionalServiceAvailable()
    if not readable(available) or available~=true then return end
  end
  -- Check the numeric instance against the native header before allowing
  -- a missing language and shard suffix on a confirmed regional channel.
  local id,header,instance,community = GetChannelName(slot)
  if not readable(id) or id~=slot or not readable(header) or type(header)~="string" or not header:find("%S")
    or not readable(community) or type(community)~="boolean"
    or not readable(instance) or type(instance)~="number" or instance<0 or instance%1~=0 then return end
  if not requested and (not postName(header) or community) then return end
  if not readable(record.instanceID) or (record.instanceID~=nil and record.instanceID~=instance) then return end
  local name = header
  if instance>0 then
    local shard = name:match(" %- %S.- (%d+)$")
    if shard and tonumber(shard)~=instance then return end
    if not shard and (upper(name)~=upper(joined) or upper(name)~=upper(record.name)) then
      name = name.." "..instance
    end
  end
  if not sameChannel(slot,joined,name) or not sameChannel(slot,record.name,name) then return end
  return {slot=slot, joined=joined, name=record.name, header=header, regional=regional,
    instance=instance, recordInstance=record.instanceID, community=community,
    zone=record.zoneChannelID, kind=record.channelType, manual=requested}
end

local function currentPostTarget(requested)
  return postTarget(requested,GetChannelList())
end

-- No argument selects regular Trade. A number is only used for an explicit
-- /N inside that editor and must still be joined and independently verified.
function T:TradePostTarget(requested)
  if not readable(requested) or (requested~=nil and (type(requested)~="number" or requested<=0)) then return end
  local ok,channel = pcall(currentPostTarget,requested)
  if ok then return channel end
end

function T:MatchesPostTarget(saved,id)
  if not saved or not readable(id) or saved.slot~=id then return false end
  local live = self:TradePostTarget(saved.manual)
  return live and live.slot==saved.slot and live.joined==saved.joined
    and live.name==saved.name and live.header==saved.header and live.regional==saved.regional
    and live.instance==saved.instance and live.recordInstance==saved.recordInstance
    and live.community==saved.community and live.zone==saved.zone and live.kind==saved.kind
end

local function activityChanged(key)
  local guild = Core:GetModule("GuildChat",true)
  if guild and guild.MemberActivityChanged then guild:MemberActivityChanged(key) end
end

local function refreshShortcut()
  local wm = Core.Components.WindowManager
  if wm and wm.RefreshMinimizedTabs then wm:RefreshMinimizedTabs() end
end

-- New receipts can only extend deadlines. Keep one wake even if a repeat,
-- removal or profile reset makes it early. Scan the bounded board only at wake.
local wakeAt
local function expireShortcut()
  wakeAt = nil
  local board,now = T.tradeBoard,GetTime()
  if not board or T.disabled then return end
  board:Prune(now)
  if T.RecheckTradeOffers then T:RecheckTradeOffers() end
  local oldest
  for _,seller in pairs(board.sellers) do
    for _,post in ipairs(seller.posts) do
      if not oldest or post.last<oldest then oldest = post.last end
    end
  end
  if oldest then
    wakeAt = oldest + board:Lifetime()
    C_Timer.After(math.max(.01,wakeAt-now),expireShortcut)
  else
    refreshShortcut()
  end
  -- Member cards schedule their own excerpt deadlines. The Activity
  -- shortcut can change at any expiry, even with no card selected.
  local guild=Core:GetModule("GuildChat",true)
  if not C_Timer.NewTimer then pcall(activityChanged)
  elseif guild and guild.GuildOffersChanged then pcall(guild.GuildOffersChanged,guild) end
  if T.watchSignal then T:RefreshTradeSignal() end
  if T:IsTradeOpen() then T:TradeBoardChanged() end
end

local function allowed(name,guid)
  local byName = C_FriendList.IsIgnored(name)
  if not readable(byName) or byName ~= false then return false end
  local byGuid = C_FriendList.IsIgnoredByGuid(guid)
  return readable(byGuid) and byGuid == false
end

-- The native filter is invoked once per frame. Keep only numerical delivery
-- IDs for re-entry, never a second copy of the message or author.
-- Reports apply to this login, including after profile changes.
local reported,reportOrder = {},{}
local deliveries = {}
function T:ResetTradeChannel()
  self.tradeBoard,self.lastTradeStatus = nil,nil
  if self.RecheckTradeOffers then self:RecheckTradeOffers() end
  deliveries = {}
  if self.ClearTradeMatches then self:ClearTradeMatches() end
  pcall(activityChanged)
  -- An outstanding timer captures no board or author. It can wake early
  -- for the next session and will retire if no offers remain.
end

local function receive(frame,event,text,name,_,_,_,_,zone,id,base,_,line,guid)
  if T.disabled or not ChatFrame1 or frame ~= ChatFrame1 or event ~= "CHAT_MSG_CHANNEL" then return false end
  local cfg = Core.db.profile.tradeChat
  if not cfg or not cfg.enabled then return false end
  local trade,reason = isTrade(zone,id,base)
  if not trade then return false,reason end
  if not readable(line) or type(line)~="number" or line<=0
    or not readable(text) or type(text)~="string" or not readable(name) or type(name)~="string"
    or not readable(guid) or type(guid)~="string" or guid=="" then return false,"unsafe" end
  if reported[guid] then return false,"unsafe" end
  local censored = C_ChatInfo.IsChatLineCensored(line)
  if not readable(censored) or censored ~= false or not allowed(name,guid)
    or TP:IsMessageBlacklisted(text) then return false,"unsafe" end

  local board = T:GetBoard()

  local slot = line % 128
  local entry = deliveries[slot]
  local now = GetTime()
  if not entry or entry.line ~= line or entry.time ~= now then
    entry = {line=line,time=now}
    deliveries[slot] = entry
    -- A lazy reader may already have pruned the board before the timer fires.
    local hadOffers = board.size>0 and ((wakeAt and now<wakeAt) or board:HasOffers(now))
    local seller,post,kind,previous = board:Observe(name,guid,text,now)
    if not seller or not post or not kind then return false,"rejected" end
    if T.RecheckTradeOffers then T:RecheckTradeOffers(kind=="repeat" and post) end
    if T.ObserveTradeWatch then T:ObserveTradeWatch(seller,post,kind) end
    pcall(activityChanged,seller.key)
    if not wakeAt and C_Timer and C_Timer.After then
      C_Timer.After(board:Lifetime(),expireShortcut)
      wakeAt = now + board:Lifetime()
    end
    if not hadOffers then refreshShortcut() end
    local open = T:IsTradeOpen()
    if open then T:TradeBoardChanged(seller,post,kind,previous) end
    entry.accepted = true
    counts.accepted = counts.accepted+1
    if post.tags.sell then counts.selling = counts.selling+1 end
    if post.tags.buy then counts.buying = counts.buying+1 end
    if not tradeZone(zone) then counts.resolved = counts.resolved+1 end
    if not open then return false,"closed" end
    if cfg.moveToTrade~=true then return false,"off" end
    return true,"moved"
  end
  return entry.accepted and cfg.moveToTrade==true and T:IsTradeOpen()
end

local function filter(...)
  local ok,move,reason = pcall(receive,...)
  if not ok then counts.errors = counts.errors+1; return false end
  if reason then counts[reason] = counts[reason]+1 end
  return move == true
end

local function refreshTrade()
  refreshShortcut()
  if T:IsTradeOpen() then T:TradeBoardChanged() end
end

local function offersRemoved()
  deliveries = {}
  if T.RecheckTradeOffers then T:RecheckTradeOffers() end
  if T.watchSignal then T:RefreshTradeSignal() end
  pcall(activityChanged)
  refreshTrade()
end

function T:RecheckTradeBlacklist()
  local board = self.tradeBoard
  if not board or not Core.db.profile.messageBlacklistEnabled then return end
  local changed = false
  for key,seller in pairs(board.sellers) do
    for i=#seller.posts,1,-1 do
      if TP:IsMessageBlacklisted(seller.posts[i].raw) then
        board:RemovePost(seller,i)
        changed = true
      end
    end
    if #seller.posts==0 then board:Remove(key) end
  end
  if changed then offersRemoved() end
end

local function onEvent(_,event,guid)
  if T.disabled or not Core.db.profile.tradeChat.enabled then return end
  if event == "CHANNEL_UI_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "CHAT_REGIONAL_STATUS_CHANGED" then
    if T.RecheckTradeInput then T:RecheckTradeInput() end
    local status = T:TradeChannelStatus()
    if status == T.lastTradeStatus then return end
    T.lastTradeStatus = status
    refreshTrade()
    return
  end
  local report = event == "PLAYER_REPORT_SUBMITTED"
  if report then
    if not readable(guid) or type(guid)~="string" or guid=="" then return end
    if not reported[guid] then
      if #reportOrder >= 128 then reported[table.remove(reportOrder,1)] = nil end
      reportOrder[#reportOrder+1],reported[guid] = guid,true
    end
  end
  local board = T.tradeBoard
  if not board then return end
  local removed = false
  for key,seller in pairs(board.sellers) do
    local remove = report and seller.guid==guid
    if not report then
      local ok,permitted = pcall(allowed,seller.name,seller.guid)
      remove = not ok or not permitted
    end
    if remove then
      board:Remove(key)
      removed = true
    end
  end
  if removed then offersRemoved() end
end

function T:InitTradeChannel()
  if self.tradeEvents then return end
  local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
  if not add then return end
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_REPORT_SUBMITTED")
  events:RegisterEvent("IGNORELIST_UPDATE")
  events:RegisterEvent("CHANNEL_UI_UPDATE")
  if C_EventUtils and C_EventUtils.IsEventValid and C_EventUtils.IsEventValid("CHAT_REGIONAL_STATUS_CHANGED") then
    events:RegisterEvent("CHAT_REGIONAL_STATUS_CHANGED")
  end
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:SetScript("OnEvent",function(...) pcall(onEvent,...) end)
  add("CHAT_MSG_CHANNEL",filter)
  self.tradeEvents = events
end
