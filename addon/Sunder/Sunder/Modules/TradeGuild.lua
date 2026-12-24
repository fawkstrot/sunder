local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local G=Core:GetModule("GuildChat")

local function readable(v)
  return (not canaccessvalue or canaccessvalue(v)) and (not issecretvalue or not issecretvalue(v))
end

local function currentGuild()
  if IsInGuild then
    local joined=IsInGuild()
    if not readable(joined) or not joined then return end
  end
  local key=G:GuildKey()
  if key and key==G.currentGuild and not G.awaitingGuildRoster then return key end
end

local function changed()
  if T:IsTradeOpen() then T:TradeBoardChanged() end
  G:MemberActivityChanged()
end

-- One demand-driven index per roster update. When the Guild room is active
-- reuse its complete snapshot. A closed room needs no shell or roster request.
local observed,index
local function nativeCount()
  local ok,n=pcall(GetNumGuildMembers,true)
  if ok and readable(n) and type(n)=="number" and n>0 and n<=10000 and n==math.floor(n) then return n end
end
local function nativeMember(i)
  local ok,name,_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,guid=pcall(GetGuildRosterInfo,i)
  if ok then return name,guid end
end
local function membership()
  local guild=currentGuild()
  if not guild then return end
  local roster=G.completeRoster
  if not roster and G.room and (G.room.tabMinimized or G.room.hub:IsVisible()) then return end
  if index and index.guild==guild then return index.members end
  if not roster and observed~=guild then return end
  local scan={guild=guild}
  index=scan
  local count=roster and #roster or nativeCount()
  if not count or count==0 then return end
  local immediate=roster and count<=100
  local members,first={},1
  local function chunk()
    if index~=scan then return end
    if currentGuild()~=guild or not T:IsRoomEnabled() or roster and G.completeRoster~=roster then
      index=nil
      return
    end
    local last=math.min(first+99,count)
    for i=first,last do
      local name,guid
      if roster then
        local p=roster[i]
        if p.guildKey~=guild then return end
        name,guid=p.name,p.guid
      else
        name,guid=nativeMember(i)
      end
      if not readable(name) or not readable(guid) then return end
      local key=Core.Whitelist:Identity(name)
      if not key or members[key] or guid~=nil and (type(guid)~="string" or guid=="" or guid:find("[%s|%c]")) then return end
      members[key]=guid or true
    end
    first=last+1
    if first<=count then C_Timer.After(0,chunk);return end
    if not roster and nativeCount()~=count then return end
    scan.members=members
    if not immediate then changed() end
  end
  if immediate then chunk();return scan.members end
  C_Timer.After(0,chunk)
end

function T:RefreshGuildSellers(event)
  index=nil
  -- A complete room scan is also evidence for deferred requests after
  -- Guild closes and releases its roster. Keep only the guild key.
  local guild=currentGuild()
  if event=="GUILD_ROSTER_UPDATE" or G.completeRoster then observed=guild
  elseif guild~=observed then observed=nil end
  if self.tradeBoard and self.tradeBoard.size>0 then changed() end
end

local function matches(members,seller)
  local guid=members[seller.key]
  return not seller.hidden and guid~=nil and (guid==true or not seller.guid or guid==seller.guid)
end

function T:IsGuildSeller(seller)
  local board=self.tradeBoard
  if not seller or seller.hidden or not board or not self:IsRoomEnabled()
      or board:Seller(seller.key,GetTime())~=seller then return false end
  local members=membership()
  return members~=nil and matches(members,seller)
end

function T:GuildOfferCount()
  local board=self.tradeBoard
  if not board or board.size==0 or not self:IsRoomEnabled() then return 0 end
  local members=membership()
  if not members then return 0 end
  local count,now=0,GetTime()
  for key in pairs(board.sellers) do
    local seller=board:Seller(key,now)
    if seller and matches(members,seller) then
      for _,post in ipairs(seller.posts) do
        if post.offer then count=count+1;break end
      end
    end
  end
  return count
end

function T:OpenGuildOffers()
  -- Open already selects a tabbed Trade room without claiming input.
  if InCombatLockdown() or self:GuildOfferCount()==0 then return false end
  if G.room and G.room.inMain and not self:IsTradeOpen() then self.openInMain=true end
  if not self:Open(false) then return false end
  self:ShowGuildTradeFilter()
  return true
end
