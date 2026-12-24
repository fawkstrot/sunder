local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local L=Core.Translate or string.format
local EMPTY={}
local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end
local function validText(value)
  return readable(value) and type(value)=="string" and #value<=256 and value:find("%S") and not value:find("[%c|]")
end
local function integer(value,min,max)
  return readable(value) and type(value)=="number" and value>=min and value<=max and value==math.floor(value)
end

-- Index the occupied ranks only. Unknown or conflicting rank evidence cannot
-- establish a promotion, but it need not hide independent level changes.
local function ranks(snapshot,saved)
  if type(snapshot)~="table" or not integer(snapshot.count,1,10000) or type(snapshot.members)~="table" then return end
  local names,indices,count,consistent={},{},0,true
  for key,item in pairs(snapshot.members) do
    count=count+1
    if count>snapshot.count or not validText(key) or (saved and Core.Whitelist:Identity(key)~=key) or type(item)~="table"
      or not integer(item[1],1,999) or not integer(item[2],0,998) or not validText(item[3]) then return end
    local index,label=item[2],item[3]
    if names[index] and names[index]~=label or indices[label] and indices[label]~=index then consistent=false end
    names[index],indices[label]=label,index
  end
  if count==snapshot.count then return {names=names,indices=indices,consistent=consistent} end
end
local function stableRanks(before,after)
  if not before.consistent or not after.consistent then return false end
  for index,label in pairs(after.names)do
    if before.names[index] and before.names[index]~=label or before.indices[label] and before.indices[label]~=index then return false end
  end
  return true
end
local function difference(old,item,promotions)
  if not old then return L("New member") end
  local promoted=promotions and item[2]<old[2] and promotions[item[2]]==item[3]
  local milestone=math.floor(item[1]/10)*10
  if milestone>old[1] then
    if promoted then return L("Promoted · Reached level %d",milestone) end
    return L("Reached level %d",milestone)
  end
  if promoted then return L("Promoted to %s",item[3]) end
end

function G:EndGuildVisit(changedGuild,confirmedGuild)
  self.guildVisit=nil
  -- nil is unavailable. Only a different readable guild or a confirmed
  -- departure (false) invalidates the last complete visit.
  if not changedGuild or confirmedGuild==nil then return end
  local char=Core.db.char
  if type(char.guildVisit)=="table" and readable(char.guildVisit.guild) and char.guildVisit.guild~=confirmedGuild then char.guildVisit=nil end
end

function G:ObserveGuildVisit()
  local members,guild,char=self.completeRoster,self.currentGuild,Core.db.char
  if not members or members~=self.members or self.infoMode~="guild" or self.infoTab~="overview"
    or not self.infoDrawer or not self.infoDrawer:IsVisible() or self.room.minimized then return EMPTY end
  local name=GetGuildInfo and GetGuildInfo("player")
  local realm=GetRealmName and GetRealmName()
  if not validText(name) or not validText(realm) or guild~=name.."@"..realm then return EMPTY end
  local visit=self.guildVisit
  if visit and visit.char==char and visit.guild==guild then
    if visit.source==members then return visit.rows end
  else visit=nil end

  local snapshot={guild=guild,count=#members,members={}}
  local keys,guids={},{}
  for i,person in ipairs(members)do
    if not validText(person.name) then return EMPTY end
    local key=Core.Whitelist:Identity(person.name)
    if not key or snapshot.members[key] or person.guildKey~=guild then return EMPTY end
    local guid=person.guid
    if not readable(guid) then return EMPTY end
    if guid~=nil then
      if not validText(guid) or guids[guid] then return EMPTY end
      guids[guid]=true
    end
    keys[i]=key
    snapshot.members[key]={person.level,person.rankIndex,person.rank}
  end
  local after=ranks(snapshot)
  if not after then return EMPTY end
  if not visit then
    visit={char=char,guild=guild,changes={}}
    local old=char.guildVisit
    local before=type(old)=="table" and readable(old.guild) and old.guild==guild and ranks(old,true)
    if before then
      local promotions=stableRanks(before,after) and before.names
      for i,key in ipairs(keys) do
        local label=difference(old.members[key],snapshot.members[key],promotions)
        if label then visit.changes[key]={label=label,guid=members[i].guid} end
      end
    end
    char.guildVisit=snapshot
    self.guildVisit=visit
  end
  -- Refresh the action targets without counting roster churn as another visit.
  local rows={}
  for i,key in ipairs(keys)do
    local change=visit.changes[key]
    if change and change.guid==members[i].guid then rows[#rows+1]={person=members[i],label=change.label} end
  end
  visit.source,visit.rows=members,rows
  return rows
end
