local Core=unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local function readable(v)
  return (not canaccessvalue or canaccessvalue(v)) and (not issecretvalue or not issecretvalue(v))
end
local function identity(name)
  if readable(name) then return Core.Whitelist:Identity(name) end
end
local function excerpt(value,now,at)
  value=value:gsub("%s+"," "):match("^%s*(.-)%s*$")
  if value=="" then return end
  if #value>160 then
    local cut=161
    while value:byte(cut)>=128 and value:byte(cut)<192 do cut=cut-1 end
    value=value:sub(1,cut-1).."..."
  end
  if not readable(at) or type(at)~="number" or not (at>=0 and at<=now) then return value end
  local age=now-at
  local when=age<60 and L("Now") or age<3600 and L("%dm ago",math.floor(age/60))
    or age<86400 and L("%dh ago",math.floor(age/3600)) or L("%dd ago",math.floor(age/86400))
  return when.."  "..value
end

-- Evidence lives only as long as the bounded recall row or its native replay
-- receipt. Never write a GUID into SavedVariables or key it by a reused ID.
local evidence=setmetatable({}, {__mode="k"})
function G:RememberActivityGuid(line,guid)
  if not line then return end
  if not readable(guid) or guid~=nil and type(guid)~="string" then
    evidence[line]=false
  elseif guid and guid~="" then
    evidence[line]={guid=guid}
  end
end
function G:BindRestoredActivity(line,person)
  if person then evidence[person]=evidence[line] end
end
function G:TrackActivitySender(line,person,event,payload)
  if person and evidence[person]~=nil then
    evidence[line]=evidence[person]
    return
  end
  if not readable(event) then evidence[line]=false;return end
  if event~="CHAT_MSG_GUILD" then return end
  if not readable(payload) or type(payload)~="table" or canaccesstable and not canaccesstable(payload)
    or not readable(payload[2]) or not readable(payload[12]) or not readable(payload[1]) then
    evidence[line]=false
    return
  end
  local sender,guid=payload[2],payload[12]
  local key=identity(sender)
  local bodyOnly=payload[1]==line[1]
  if (sender or bodyOnly) and not key or guid and type(guid)~="string" then evidence[line]=false;return end
  evidence[line]={key=key,guid=guid~="" and guid or nil,bodyOnly=bodyOnly}
end

-- Never search a message for a player link to establish authorship.
local function guildBody(line,key,guid)
  if not readable(line) or type(line)~="table" or not readable(line.typeID)
    or line.typeID~=ChatTypeInfo.GUILD.id or not readable(line.own) or line.own then return end
  local source=evidence[line]
  if source==false or source and source.guid and guid and source.guid~=guid then return end
  if (source and source.key or identity(line.sender))~=key then return end
  local raw=line[1]
  if not readable(raw) or type(raw)~="string" or #raw>4096 or raw:find("|K",1,true) then return end
  local tp=Core:GetModule("TextProcessing",true)
  if not tp or not tp.PlainMessageText or tp:IsMessageBlacklisted(raw) then return end
  local plain=tp:PlainMessageText(raw)
  if not (source and source.bodyOnly) then
    plain=plain:gsub("^%[%d%d?:%d%d[^%]]*%]%s*","")
    local header,body=plain:match("^([^:]+):%s*(.*)$")
    local sender=header and (header:match("%[([^%]]+)%]%s*$") or plain:match("^([^:]+):%s"))
    if sender then
      if identity(sender)~=key then return end
      plain=body
    elseif raw:find("|Hplayer:",1,true) then return end
  end
  return plain
end

local function visible(g)
  return g.infoMode=="member" and g.infoDrawer and g.infoDrawer:IsVisible()
end
function G:ResetMemberActivity()
  if self.activityExpiry then self.activityExpiry:Cancel();self.activityExpiry=nil end
end
local function showingActivity(g)
  return g.infoTab=="activity" and g.infoMode=="guild" and g.infoDrawer and g.infoDrawer:IsVisible()
    and g.room and not g.room.minimized
end

function G:GuildOffersChanged()
  if not showingActivity(self) or self.offerUpdatePending then return end
  self.offerUpdatePending=true
  C_Timer.After(.15,function()
    self.offerUpdatePending=nil
    if showingActivity(self) then self:RefreshGuildDashboard() end
  end)
end

function G:MemberActivityChanged(sender)
  self:GuildOffersChanged()
  if not visible(self) or self.activityPending then return end
  if not readable(sender) then return end
  local key=identity(self.infoMember)
  if sender and identity(sender)~=key then
    -- A different advertiser can evict this seller from a full board.
    if not self.activityExpiry then return end
    local t=Core:GetModule("TradeChat",true)
    if t and t.tradeBoard and t.tradeBoard.sellers[key] then return end
  end
  -- The native room coalesces recall writes for 0.2 seconds.
  self.activityPending=true
  local function refresh()
    self.activityPending=nil
    if visible(self) then self:RefreshGuildInfo() end
  end
  C_Timer.After(.3,function()
    -- A second burst may have queued another write during the delay.
    if visible(self) and self.historyScheduled then C_Timer.After(.25,refresh) else refresh() end
  end)
end

function G:AddMemberActivity(person,section)
  self:ResetMemberActivity()
  local settings=Core.db.profile
  if not settings.guildChat.enabled or not self:IsCurrentMember(person) then return end
  local key=identity(person.name)
  if not key then return end
  if C_FriendList and C_FriendList.IsIgnored then
    local ignored=C_FriendList.IsIgnored(person.name)
    if not readable(ignored) or ignored~=false then return end
  end
  if person.guid and C_FriendList and C_FriendList.IsIgnoredByGuid then
    local ignored=C_FriendList.IsIgnoredByGuid(person.guid)
    if not readable(ignored) or ignored~=false then return end
  end
  local saved=settings.guildChat.remember and Core.db.char.guildRoomHistory
  if saved and saved.key==self.currentGuild and type(saved.lines)=="table" then
    local entries,now={},GetServerTime()
    for i=#saved.lines,math.max(1,#saved.lines-199),-1 do
      local line=saved.lines[i]
      local body=guildBody(line,key,person.guid)
      if body then entries[#entries+1]=excerpt(body,now,line.receivedAt) end
      if #entries==3 then break end
    end
    if #entries>0 then section(L("Recent guild messages"),table.concat(entries,"\n")) end
  end
  local t=settings.tradeChat and settings.tradeChat.enabled and Core:GetModule("TradeChat",true)
  local board=t and not t.disabled and t.tradeBoard
  if not board then return end
  local now=GetTime()
  local seller=board:Seller(key,now)
  if not seller or seller.hidden or person.guid and seller.guid and person.guid~=seller.guid then return end
  local entries,expires={},math.huge
  for _,post in ipairs(seller.posts) do
    if post.offer then
      entries[#entries+1]=excerpt(post.text,now,post.last)
      expires=math.min(expires,post.last+board:Lifetime())
      if #entries==3 then break end
    end
  end
  if #entries==0 then return end
  section(L("Recent Trade offers"),table.concat(entries,"\n"))
  if visible(self) and C_Timer.NewTimer then
    self.activityExpiry=C_Timer.NewTimer(math.max(.1,expires-now),function()
      self.activityExpiry=nil
      if visible(self) then self:RefreshGuildInfo() end
    end)
  end
end
