local Core = unpack(select(2, ...))
local TP = Core:GetModule("TextProcessing")
local Board = {}
Board.__index = Board
local MAX_SELLERS, MAX_POSTS, LIFETIME = 250, 8, 900
-- Lua 5.1 locale classes and lower can corrupt individual UTF-8 bytes.
local lower = strlower or function(s) return (s:gsub("[A-Z]",string.lower)) end

function Board:Lifetime() return LIFETIME end

function Core.Components.NewTradeBoard()
  return setmetatable({sellers={}, hidden={}, size=0, serial=0}, Board)
end

local function readable(v)
  return (not canaccessvalue or canaccessvalue(v)) and (not issecretvalue or not issecretvalue(v))
end

local function validTime(t)
  return readable(t) and type(t)=="number" and t>=0 and t<math.huge
end

-- Classification is advisory. Tokenize once, excluding labels and link payloads.
local words = {
  sell="wts fs sell sells selling vendo vendre vends verkaufe verkaufen продаю продам sprzedam",
  buy="wtb purchase buy buying compro acheter achète achete kaufe kaufen куплю покупаю kupię",
  service="lfw services service craft crafts crafting crafter crafters enchanter enchanting enchants enchant "
    .."summon summons summoning port ports portal portals teleport boosts boost boosting carries carry "
    .."lockpicking locksmith lockboxes lockbox tailor tailoring blacksmith alchemist transmute cooldown encantador verzauberer крафт",
}
local tokens = {}
for scope,list in pairs(words) do
  for word in list:gmatch("[^ ]+") do tokens[word]=scope end
end
local function classify(body)
  local text=" "..lower(body):gsub("："," "):gsub("[^a-z\128-\255]+"," ").." "
  local tags={sell=false,buy=false,service=false}
  for word in text:gmatch("[^ ]+") do
    local scope=tokens[word]
    if scope then tags[scope]=true end
  end
  local function has(phrase) return text:find(phrase,1,true)~=nil end
  if has(" taking offers ") or has(" for sale ") or has(" w t s ") or has("出售") or has("판매") then tags.sell=true end
  if has(" paying for ") or has(" w t b ") or has("收购") or has("求购") or has("삽니다") then tags.buy=true end
  if has(" l f w ") or has(" looking for work ") or has(" can make ")
    or has(" your mats ") or has(" tips welcome ") or has("代工") then tags.service=true end
  return tags
end

-- Keep the full original link for display. Ignore only the per-copy unique ID,
-- viewer level and specialization in the item signature, never gems or bonuses.
local function linkKey(payload)
  local kind,fields=payload:match("^(%a+):(.+)$")
  if kind~="item" and kind~="spell" and kind~="enchant" then return end
  local parts={}
  for value in (fields..":"):gmatch("([^:]*):") do
    if #value>11 or (value~="" and not value:match("^%-?%d+$")) then return end
    parts[#parts+1]=value
  end
  local id=tonumber(parts[1])
  if not id or id<=0 or id>2147483647 then return end
  if kind~="item" then
    if #parts==1 then return payload end
    return
  end
  for i=8,math.min(10,#parts) do parts[i]="" end
  return "item:"..table.concat(parts,":"),id
end

-- Fold ordinary prose, but keep the exact destinations a reader could copy.
-- Stripping colors can join or split words at the edge of an address.
local function destinations(text)
  local addresses=TP:WebAddresses(text)
  if addresses and #addresses>0 then return table.concat(addresses,"\3") end
end

-- Only balanced colors, escaped pipes and complete supported links can take
-- a line out of General. Control bytes are reserved for signature delimiters.
local function parse(raw)
  if type(raw)~="string" or #raw>2048 or raw:find("[%z\1-\31\127]") then return end
  local visible,signature,body,items,display={},{},{},{},{}
  local cursor,colored=1,false
  while cursor<=#raw do
    local pipe=raw:find("|",cursor,true) or #raw+1
    local plain=raw:sub(cursor,pipe-1)
    display[#display+1]=plain
    if pipe>#raw then cursor=pipe
    else
      local code=raw:sub(pipe+1,pipe+1)
      cursor=pipe+2
      if code=="|" then plain=plain.."|"; display[#display+1]="||"
      elseif code=="c" and not colored and raw:match("^%x%x%x%x%x%x%x%x",cursor) then
        colored=true
        cursor=cursor+8
      elseif code=="c" and not colored and raw:match("^nIQ%d:",cursor) then
        colored=true
        cursor=cursor+5
      elseif code=="r" and colored then colored=false
      elseif code~="H" then return end
    end
    visible[#visible+1]=plain
    signature[#signature+1]=plain
    body[#body+1]=plain
    if raw:sub(pipe,pipe+1)=="|H" then
      local payload,label,after=raw:match("^([^|]+)|h(%[[^|%[%]]+%])|h()",cursor)
      if not payload or not label:find("[^ %[%]]") then return end
      local key,id=linkKey(payload)
      if not key then return end
      if id then items[#items+1]={id=id,link=raw:sub(pipe,after-1),label=label} end
      display[#display+1]=raw:sub(pipe,after-1)
      visible[#visible+1]=label
      signature[#signature+1]="\1"..key.."\2"..label
      body[#body+1]=" "
      cursor=after
    end
  end
  local text=table.concat(visible)
  if colored or not text:find("[^ ]") then return end
  local key=lower(table.concat(signature)):gsub(" +"," "):gsub("^ ",""):gsub(" $","")
  local shown=table.concat(display)
  local links=destinations(shown)
  if links then key=key.."\3"..links end
  if raw~=shown then
    local original=destinations(raw)
    if original and original~=links then key=key.."\4"..original end
  end
  return {raw=raw,display=shown,text=text,signature=key,items=items,tags=classify(table.concat(body))}
end

function Board:Remove(key)
  if not readable(key) or type(key)~="string" then return end
  if self.sellers[key] then
    self.sellers[key]=nil
    self.size=self.size-1
    return true
  end
end

function Board:Seller(key,now)
  if not readable(key) or type(key)~="string" then return end
  local seller=self.sellers[key]
  if not seller or not validTime(now) then return end
  for i=#seller.posts,1,-1 do
    if now-seller.posts[i].last>=LIFETIME then table.remove(seller.posts,i) end
  end
  if #seller.posts>0 then return seller end
  self:Remove(key)
end

function Board:Prune(now)
  for key in pairs(self.sellers) do self:Seller(key,now) end
end

function Board:HasOffers(now)
  for key in pairs(self.sellers) do
    if self:Seller(key,now) then return true end
  end
  return false
end

-- Session hides survive expiry and are bounded independently of live posts.
function Board:SetHidden(key,hidden)
  if not readable(key) or type(key)~="string" then return end
  local seller=self.sellers[key]
  if not readable(hidden) or type(hidden)~="boolean" then return end
  if hidden and seller and not self.hidden[key] then
    local count,oldest=0,nil
    for k,seq in pairs(self.hidden) do
      count=count+1
      if not oldest or seq<self.hidden[oldest] then oldest=k end
    end
    if count>=MAX_SELLERS then self:SetHidden(oldest,false) end
    self.serial=self.serial+1
    self.hidden[key]=self.serial
  elseif not hidden then self.hidden[key]=nil end
  if seller then seller.hidden=not not hidden end
  return seller
end

function Board:HiddenCount(now)
  if not readable(now) then return 0 end
  if now then self:Prune(now) end
  local n=0
  for key in pairs(self.hidden) do if self.sellers[key] then n=n+1 end end
  return n
end

function Board:Observe(name,guid,raw,now)
  if not readable(name) or not readable(guid) or not readable(raw) or not validTime(now) then return end
  if guid=="" then guid=nil end
  if guid~=nil and (type(guid)~="string" or #guid>128 or guid:find("[%s|%c]")) then return end
  local key,label=Core.Whitelist:Identity(name)
  if not key then return end
  local post=parse(raw)
  if not post then return end
  local seller=self:Seller(key,now)
  if seller and guid and seller.guid and seller.guid~=guid then
    self:Remove(key)
    seller=nil
  end
  local kind=seller and "distinct" or "new"
  if not seller then
    if self.size>=MAX_SELLERS then
      self:Prune(now)
      if self.size>=MAX_SELLERS then
        local oldest
        for _,s in pairs(self.sellers) do
          if not oldest or s.posts[1].id<oldest.posts[1].id then oldest=s end
        end
        self:Remove(oldest.key)
      end
    end
    seller={key=key,name=label,guid=guid,posts={},hidden=not not self.hidden[key]}
    self.sellers[key]=seller
    self.size=self.size+1
  end
  seller.guid=guid or seller.guid
  for _,prior in ipairs(seller.posts) do
    if prior.signature==post.signature then
      prior.last,prior.count=now,prior.count+1
      return seller,prior,"repeat"
    end
  end
  self.serial=self.serial+1
  post.id,post.first,post.last,post.count=self.serial,now,now,1
  post.search=lower(label.." "..post.text)
  table.insert(seller.posts,1,post)
  if #seller.posts>MAX_POSTS then table.remove(seller.posts) end
  return seller,post,kind
end

local function matches(post,terms,scope,itemID)
  local tags=post.tags
  if scope=="other" then
    if tags.sell or tags.buy or tags.service then return false end
  elseif scope and scope~="all" and not tags[scope] then return false end
  for _,term in ipairs(terms) do if not post.search:find(term,1,true) then return false end end
  if itemID then
    for _,item in ipairs(post.items) do if item.id==itemID then return true end end
    return false
  end
  return true
end

function Board:Rows(query,scope,itemID,now,showHidden)
  local rows,terms={},{}
  if not readable(query) or not readable(scope) or not readable(itemID)
    or not readable(showHidden) or not validTime(now) then return rows end
  if query~=nil and (type(query)~="string" or #query>2048) then return rows end
  for term in lower(query or ""):gmatch("[^ ]+") do terms[#terms+1]=term end
  self:Prune(now)
  for _,seller in pairs(self.sellers) do
    if showHidden==true or not seller.hidden then
      for _,post in ipairs(seller.posts) do
        if matches(post,terms,scope,itemID) then
          rows[#rows+1]={seller=seller,post=post}
          break
        end
      end
    end
  end
  table.sort(rows,function(a,b) return a.post.id>b.post.id end)
  return rows
end
