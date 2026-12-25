-- Aggregate only the sanitized roster published by GuildChat. The same key
-- drives both the Overview charts and the matching rows in Members.
local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local function integer(n)
  return (not canaccessvalue or canaccessvalue(n)) and (not issecretvalue or not issecretvalue(n))
    and type(n)=="number" and n>=0 and n<math.huge and n==math.floor(n)
end
local function text(value)
  return (value or ""):sub(1,4096):gsub("|","||")
end

function G:GuildLevelCap()
  if not GetMaxPlayerLevel then return end
  local ok,cap=pcall(GetMaxPlayerLevel)
  if not ok or not integer(cap) or cap==0 then return end
  local player=UnitLevel and UnitLevel("player")
  if not integer(player) or player<=cap then return cap end
end

-- The cap stands alone, followed by the preceding two ten-level bands.
-- Without a verified cap use natural decades, never the highest roster level.
local function levelBand(level,cap)
  if not integer(level) or level==0 then return "Level unavailable",0 end
  local low,high
  if cap and level<=cap then
    if level==cap then return tostring(cap),cap end
    if level>=cap-10 then low,high=math.max(1,cap-10),cap-1
    elseif level>=cap-20 then low,high=math.max(1,cap-20),cap-11
    else low,high=1,cap-21 end
  else
    local base=math.floor(level/10)*10
    low,high=math.max(1,base,cap and cap+1 or 1),base+9
  end
  return low==high and tostring(low) or low.."–"..high,low
end
function G:GuildGroupKey(person,mode,cap)
  if mode=="level" then return levelBand(person.level,cap) end
  if mode=="rank" then
    local index=person.rankIndex
    if integer(index) and index<999 then return index,index end
    -- GuildChat uses 999 for a missing index. A real rank named "0"
    -- must never match rank number zero or a missing name.
    if (person.rank or ""):find("%S") then return "name:"..person.rank,999 end
    return "rank:unknown",1000
  end
  if (person.classFile or "")~="" then return person.classFile end
  if (person.class or "")~="" then return person.class end
  return "class:unknown"
end

local function group(mode,key,order,person)
  local row={key=key,order=order,count=0,total=0}
  if mode=="class" then
    row.classFile=person.classFile
    local label=person.class
    if not label or label=="" then label=(_G.LOCALIZED_CLASS_NAMES_MALE or {})[key] end
    row.plain=label and label~="" and label or "Unknown class"
  elseif mode=="rank" then
    row.plain=(person.rank or ""):find("%S") and person.rank or "Rank unavailable"
  else
    row.plain=key
  end
  row.label=text(row.plain)
  return row
end
local function byCount(a,b)
  if a.count~=b.count then return a.count>b.count end
  return a.label<b.label
end
local function byRank(a,b)
  if a.order~=b.order then return a.order<b.order end
  return a.label<b.label
end
local function byLevel(a,b)return a.order>b.order end

function G:GuildDashboardModel()
  local mode=self.infoGrouping or "class"
  local key=self.infoTab=="overview" and self.infoGroup or nil
  local location=self.infoTab=="overview" and self.infoZone or nil
  local cap=mode=="level" and self:GuildLevelCap() or nil
  local cached=self.infoRosterModel
  if cached and self.infoRosterSource==self.members and cached.mode==mode and cached.key==key
    and cached.location==location and cached.cap==cap then return cached end
  local model={mode=mode,key=key,location=location,cap=cap,online=0,total=0,groups={},zones={},maximum=0}
  local groups,zones={},{}
  for _,person in ipairs(self.members or {})do
    model.total=model.total+1
    if person.online then model.online=model.online+1 end
    local id,order=self:GuildGroupKey(person,mode,cap)
    local zone=(person.zone or "")~="" and person.zone or "Location unavailable"
    -- Each axis is filtered by the opposite axis only. Ranks and levels
    -- are ordered semantically, so their tallest bar needn't be first.
    if not location or person.online and location==zone then
      local entry=groups[id]
      if not entry then
        entry=group(mode,id,order,person)
        groups[id]=entry
        model.groups[#model.groups+1]=entry
      end
      entry.total=entry.total+1
      if person.online then
        entry.count=entry.count+1
        model.maximum=math.max(model.maximum,entry.count)
      end
    end
    if person.online and (not key or id==key) then
      local entry=zones[zone]
      if not entry then
        entry={key=zone,plain=zone,label=text(zone),count=0,people={}}
        zones[zone]=entry
        model.zones[#model.zones+1]=entry
      end
      entry.count=entry.count+1
      if #entry.people<3 then entry.people[#entry.people+1]=person end
    end
  end
  model.selected=groups[key] or zones[location]
  local manager=Core.Components.WindowManager
  for _,entry in ipairs(model.zones)do
    local names={}
    for _,person in ipairs(entry.people)do names[#names+1]=manager:FormatPersonName(text(person.name),person)end
    entry.preview=table.concat(names,", ")..(entry.count>#names and " +"..(entry.count-#names) or "")
  end
  table.sort(model.groups,mode=="rank" and byRank or mode=="level" and byLevel or byCount)
  table.sort(model.zones,byCount)
  self.infoRosterSource,self.infoRosterModel=self.members,model
  return model
end
