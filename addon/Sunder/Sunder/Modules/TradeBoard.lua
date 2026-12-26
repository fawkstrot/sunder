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
  sell="wts wtsell fs sell sells selling vendo vendre vends verkaufe verkaufen продаю продам sprzedam",
  buy="wtb wtbuy purchase buy buying compro acheter achète achete kaufe kaufen куплю покупаю kupię",
  service="lfw services service craft crafts crafting crafter crafters enchanter enchanting enchants enchant "
    .."summon summons summoning port ports portal portals teleport boosts boost boosting carries carry "
    .."lockpicking locksmith lockboxes lockbox tailor tailoring blacksmith alchemist transmute cooldown encantador verzauberer крафт",
}
local tokens = {}
for scope,list in pairs(words) do
  for word in list:gmatch("[^ ]+") do tokens[word]=scope end
end
local function priced(body)
  if body:find("%d%s*gold%f[^a-z]") or body:find("%d%s*silver%f[^a-z]") or body:find("%d%s*copper%f[^a-z]") then return true end
  for word in body:gmatch("[a-z0-9_\128-\255]+") do
    if word:match("^%d+[gsc]$") or word:match("^%d+g%d+[sc]$")
      or word:match("^%d+s%d+c$") or word:match("^%d+g%d+s%d+c$") then return true end
  end
  return false
end

-- Interpret each symbol once, before case folding. A price question and a
-- bracketed item label must survive even when decorated with pictographs.
local symbolPattern="[\194-\244][\128-\191]+"
local symbols={}
local function mapSymbols(chars,to)
  for mark in chars:gmatch(symbolPattern) do symbols[mark]=to end
end
mapSymbols("？﹖¿❓❔⁉⁈⁇‽⸮؟","?")
mapSymbols("［【「『〔〖〘〚⟦❲｢〈《","[")
mapSymbols("］】」』〕〗〙〛⟧❳｣〉》","]")
mapSymbols("×→←⇒⇐↔➜➤▶▷►◄★☆✪✦✧✩✶✷✸✹✺✻✿❤♥♡⚔⚡☀☠☑✔✓◆◇●○■□▪▫‣•·⋅∙…"," ")
mapSymbols("«»–—‐‑‒―−“”‘’：，、。！｜～／＋－＝"," ")
local function punctuation(mark)
  local mapped=symbols[mark]
  if mapped then return mapped end
  -- Nonbreaking and typographic spaces, presentation selectors and emoji.
  if mark=="\194\160" or mark=="\226\128\175" or mark=="\226\129\160" or mark=="\227\128\128"
    or mark=="\239\187\191" or mark:match("^\226\128[\128-\141]")
    or mark:match("^\239\184[\128-\143]") or mark:match("^\240\159") then return " " end
  return mark
end

-- Only complete action markers can survive a plain bracket pair. A link's
-- label and payload are already absent. Keep digits so [WTS 15g] is no tag.
local markers={wts=true,wtb=true,wtt=true,lf=true,lfw=true,fs=true,pc=true,
  sell=true,selling=true,buy=true,buying=true,wtsell=true,wtbuy=true,
  forsale="for sale",pricecheck="pc"}
local function bracketMarker(label)
  local actions={}
  for part in label:sub(2,-2):gmatch("[^/|,&+]+") do
    local key=part:gsub("[^a-z0-9\128-\255]","")
    local marker=markers[key]
    if not marker then return " " end
    actions[#actions+1]=marker==true and key or marker
  end
  return " "..table.concat(actions," ").." "
end
local function intentText(body)
  -- Ignore web destinations and plain labels.
  local urls=TP:WebAddresses(body)
  if urls and #urls>0 then
    local pieces,start={},1
    for _,url in ipairs(urls) do
      local first,last=body:find(url,start,true)
      pieces[#pieces+1]=body:sub(start,first-1)
      start=last+1
    end
    pieces[#pieces+1]=body:sub(start)
    body=table.concat(pieces," ")
  end
  if body:find("[\128-\255]") then body=body:gsub(symbolPattern,punctuation) end
  body=lower(body):gsub("%b[]",bracketMarker)
  -- WTSx10 and WTBx 5. Require a number, never just a keyword prefix.
  return (body:gsub("%f[a-z\128-\255](wt[sb])x%s*(%d)","%1 %2"))
end

local someone={anyone=true,anybody=true,someone=true,somebody=true}
local function classify(body)
  body=intentText(body)
  local text=" "..body:gsub("[^a-z\128-\255]+"," ").." "
  local tags={sell=false,buy=false,service=false}
  local function has(phrase) return text:find(phrase,1,true)~=nil end
  local first=text:match("[^ ]+")
  -- A valuation can quote a price and a profession without offering either.
  if first=="pc" or has(" price check ") or has(" pricecheck ") or text:find("^ +how much ")
    or ((first=="is" or first=="are" or first=="what") and (has(" worth ") or has(" fair price ")))
    or text:find("^ +thanks for ") or text:find("^ +thank you for ") then return tags,false end
  if has(" taking offers ") or has(" for sale ") or has(" w t s ") or has("出售") or has("판매") then tags.sell=true end
  if text:find(" lf buyers? ") or text:find(" looking for buyers? ") then tags.sell=true end
  -- "Anyone selling?" describes the other player's role. A call to
  -- "buy now" on a listing is also addressed to the reader.
  local prior,second,third,payment
  for word,after in text:gmatch("([^ ]+)()") do
    local scope=tokens[word]
    if someone[prior] and word=="selling" then scope="buy"
    elseif someone[prior] and word=="buying" then scope="sell"
    elseif word=="buy" and tags.sell and prior~="to" and prior~="will" and prior~="i"
      and text:sub(after,after+4)==" now " then
      scope=nil
    elseif word=="paying" or word=="pay" then
      -- Only the subject of this payment matters. An unrelated "no one"
      -- later in an ad must not cancel a purchase.
      local subject,before=prior,second
      if prior=="is" or prior=="will" or prior=="was" then subject,before=second,third end
      if subject~="not" and subject~="nobody" and not (subject=="one" and before=="no") then
        if word=="paying" and text:sub(after,after+4)==" for " then scope="buy"
        elseif (word=="paying" and (not prior or prior=="am")) or (word=="pay" and prior=="will") then payment=true end
      end
    end
    if scope then tags[scope]=true end
    third,second,prior=second,prior,word
  end
  if text:find(" lf sellers? ") or text:find(" looking for sellers? ") then tags.buy=true end
  if has(" w t b ") or has("收购") or has("求购") or has("삽니다") then tags.buy=true end
  -- Bare prices are ambiguous. A price plus an explicit offer or payment
  -- phrase can tell us the direction even without a WTS or WTB prefix.
  local offer=tags.sell or tags.buy or has(" wtt ") or has(" w t t ") or has(" trading ") or has(" want to trade ")
  if not offer then
    local price=not body:find("?",1,true) and priced(body)
    if payment and price then
      tags.buy=true
    elseif price and (has(" obo ") or has(" or best offer ")) then
      tags.sell=true
    end
    offer=tags.buy or price or has(" lf ") or has(" l f ") or has(" looking for ")
  end
  -- A profession or portal mentioned in conversation is weak evidence alone.
  if has(" lfw ") or has(" l f w ") or has(" looking for work ") or has(" can make ")
    or has(" your mats ") or has(" tips welcome ") or has("代工") then
    tags.service=true
  elseif tags.service then
    tags.service=offer or tokens[first]=="service" or has(" offering ")
      or has(" can ") or has(" opening ") or has(" busco ") or has(" free ")
      or has(" need ") or has(" available ")
  end
  return tags,offer or tags.service
end

-- ItemString places the crafter after bonuses, modifier pairs and three
-- relic bonus lists. Never accept a player token in a different field.
local function validCrafter(parts,index)
  if #parts~=index+1 then return false end
  local cursor=13
  for group=1,5 do
    local field=parts[cursor]
    if not field or (field~="" and not field:match("^%d+$")) then return false end
    local count=tonumber(field) or 0
    cursor=cursor+1+count*(group==2 and 2 or 1)
  end
  return cursor==index
end

-- Profession links use either a player GUID and two IDs or the older
-- ranked format with a hexadecimal owner and an encoded recipe list.
local function validProfession(fields)
  local realm,guid,spell,skill=fields:match("^Player%-(%d+)%-(%x+):(%d+):(%d+)$")
  if realm then
    return #realm<=5 and #guid==8 and #spell<=10 and #skill<=10
      and tonumber(spell)>0 and tonumber(spell)<=2147483647 and tonumber(skill)>0 and tonumber(skill)<=2147483647
  end
  local id,rank,cap,owner=fields:match("^(%d+):(%d+):(%d+):(%x+):[A-Za-z0-9+/]+=?=?$")
  return id and #id<=10 and tonumber(id)>0 and tonumber(id)<=2147483647
    and #rank<=5 and #cap<=5 and tonumber(rank)<=tonumber(cap) and tonumber(cap)>0 and #owner<=16
end

-- Keep the full original link for display. Ignore only the per-copy unique ID,
-- viewer level and specialization in the item signature, never gems or bonuses.
local function linkKey(payload)
  local kind,fields=payload:match("^(%a+):(.+)$")
  if kind=="trade" and validProfession(fields) then return payload end
  if kind~="item" and kind~="spell" and kind~="enchant" then return end
  local parts,crafter={}
  for value in (fields..":"):gmatch("([^:]*):") do
    if #value>11 or (value~="" and not value:match("^%-?%d+$")) then
      if kind~="item" or crafter or not value:match("^Player%-%d%d?%d?%d?%d?%-%x%x%x%x%x%x%x%x$") then return end
      crafter=#parts+1
    end
    parts[#parts+1]=value
  end
  if crafter and not validCrafter(parts,crafter) then return end
  local id=tonumber(parts[1])
  if not id or id<=0 or id>2147483647 then return end
  if kind~="item" then
    if #parts==1 or (#parts==2 and parts[2]=="0") then return payload end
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
  local cursor,colored,professions=1,false,nil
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
      elseif code=="c" and not colored and raw:match("^nIQ%d|Hitem:",cursor) then
        colored="item"
        cursor=cursor+4
      elseif code=="r" and colored then colored=false
      elseif code~="H" then return end
    end
    visible[#visible+1]=plain
    signature[#signature+1]=plain
    body[#body+1]=plain
    if raw:sub(pipe,pipe+1)=="|H" then
      local payload,label,after=raw:match("^([^|]+)|h(%[[^|%[%]]+%])|h()",cursor)
      if not payload or not label:find("[^ %[%]]") then return end
      if colored=="item" and raw:sub(after,after+1)~="|r" then return end
      local key,id=linkKey(payload)
      if not key then return end
      if payload:sub(1,6)=="trade:" then
        -- Recipe encodings are case-sensitive even when the ad is not.
        professions=professions or {}
        professions[#professions+1]=payload
      end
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
  if professions then key=key.."\5"..table.concat(professions,"\5") end
  local shown=table.concat(display)
  local links=destinations(shown)
  if links then key=key.."\3"..links end
  if raw~=shown then
    local original=destinations(raw)
    if original and original~=links then key=key.."\4"..original end
  end
  local tags,offer=classify(table.concat(body))
  return {raw=raw,display=shown,text=text,signature=key,items=items,tags=tags,offer=offer}
end

-- Keep only live post IDs. Reading the board drops the entire set at once.
function Board:ClearUnread()
  self.pendingOffers,self.unread=nil,0
end

function Board:MarkUnread(post)
  self.pendingOffers=self.pendingOffers or {}
  if self.pendingOffers[post.id] then return end
  self.pendingOffers[post.id]=true
  self.unread=(self.unread or 0)+1
end

local function retire(board,post)
  if board.pendingOffers and board.pendingOffers[post.id] then
    board.pendingOffers[post.id]=nil
    board.unread=board.unread-1
  end
end

function Board:RemovePost(seller,index)
  retire(self,table.remove(seller.posts,index))
end

function Board:Remove(key)
  if not readable(key) or type(key)~="string" then return end
  if self.sellers[key] then
    for _,post in ipairs(self.sellers[key].posts) do retire(self,post) end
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
    if now-seller.posts[i].last>=LIFETIME then self:RemovePost(seller,i) end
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
    for _,post in ipairs(seller.posts) do retire(self,post) end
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
      local previous=prior.last
      prior.last,prior.count=now,prior.count+1
      return seller,prior,"repeat",previous
    end
  end
  self.serial=self.serial+1
  post.id,post.first,post.last,post.count=self.serial,now,now,1
  post.search=lower(label.." "..post.text)
  table.insert(seller.posts,1,post)
  if #seller.posts>MAX_POSTS then self:RemovePost(seller,#seller.posts) end
  return seller,post,kind
end

local function matches(post,terms,scope,itemID)
  local tags=post.tags
  if scope=="other" then
    if post.offer then return false end
  elseif scope and scope~="all" and not tags[scope] then return false end
  for _,term in ipairs(terms) do if not post.search:find(term,1,true) then return false end end
  if itemID then
    for _,item in ipairs(post.items) do if item.id==itemID then return true end end
    return false
  end
  return true
end

local function termsFor(query)
  local terms={}
  for term in lower(query or ""):gmatch("[^ ]+") do terms[#terms+1]=term end
  return terms
end

-- A single display row may represent several watched offers. Filtered-out
-- items must keep their signal until a search that includes them is viewed.
function Board:MatchesSearch(post,query,itemID)
  return matches(post,termsFor(query),"all",itemID)
end

function Board:Rows(query,scope,itemID,now,showHidden,accepts)
  local rows={}
  if not readable(query) or not readable(scope) or not readable(itemID)
    or not readable(showHidden) or not validTime(now) or not readable(accepts)
    or (accepts~=nil and type(accepts)~="function") then return rows end
  if query~=nil and (type(query)~="string" or #query>2048) then return rows end
  local terms=termsFor(query)
  self:Prune(now)
  for _,seller in pairs(self.sellers) do
    if showHidden==true or not seller.hidden then
      local choice
      for _,post in ipairs(seller.posts) do
        if matches(post,terms,scope,itemID) and (not accepts or accepts(seller,post)) then
          if post.offer then choice=post; break end
          choice=choice or post
        end
      end
      if choice then rows[#rows+1]={seller=seller,post=choice} end
    end
  end
  table.sort(rows,function(a,b)
    if a.post.offer~=b.post.offer then return a.post.offer end
    return a.post.id>b.post.id
  end)
  return rows
end
