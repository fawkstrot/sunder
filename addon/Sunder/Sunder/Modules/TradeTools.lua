local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local L=Core.Translate or string.format

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end

local function validID(id)
  return readable(id) and type(id)=="number" and id>0 and id<=2147483647 and id%1==0
end

local function refresh()
  local room=T.room
  if room and room.hub:IsShown() then T:LayoutTradeBoard() end
end

function T:TradeAgeLimit()
  return self.shortTradeAge and 300 or 900
end

function T:ToggleTradeAge()
  self.shortTradeAge=not self.shortTradeAge
  refresh()
end

function T:TradeSenderColor(seller)
  local guid=seller and seller.guid
  if not readable(guid) or type(guid)~="string" or not guid:match("^Player%-") or not GetPlayerInfoByGUID then return end
  local ok,_,token=pcall(GetPlayerInfoByGUID,guid)
  if ok and readable(token) and type(token)=="string" and token~="" then
    return Core.Components.WindowManager:PersonColor(nil,{classFile=token})
  end
end

function T:IsWatchedItem(id)
  local items=Core.db.char.tradeWatchedItems
  return validID(id) and type(items)=="table" and items[id]==true
end

function T:TradeItemMatches(post)
  for _,item in ipairs(post.items) do
    if self:IsWatchedItem(item.id) then return true end
  end
  return false
end

-- Resolve trusted labels on demand, even after the original offer expires.
local function itemLabel(id)
  if C_Item and C_Item.GetItemNameByID then
    local ok,name=pcall(C_Item.GetItemNameByID,id)
    if ok and readable(name) and type(name)=="string" and name~="" then return name end
  end
  return L("Item %d",id)
end

function T:WatchedTradeItems()
  local items,rows=Core.db.char.tradeWatchedItems,{}
  if type(items)=="table" then
    for id in pairs(items) do
      if self:IsWatchedItem(id) then rows[#rows+1]={id=id,label=itemLabel(id)} end
    end
  end
  table.sort(rows,function(a,b)return a.id<b.id end)
  return rows
end

-- Keep the signal on the retained post. Eviction, expiry and GUID replacement
-- automatically drop it. Only IDs watched at receipt can keep a signal alive.
function T:ObserveTradeWatch(seller,post,kind)
  if kind~="new" and kind~="distinct" then return end
  if seller.hidden or not post.offer then self:RefreshTradeSignal();return end
  for _,item in ipairs(post.items) do
    if self:IsWatchedItem(item.id) then
      post.pendingWatches=post.pendingWatches or {}
      post.pendingWatches[item.id]=true
    end
  end
  self:RefreshTradeSignal(post)
end

function T:ClearTradeMatches(id)
  if not self.tradeBoard then self:RefreshTradeSignal();return end
  for _,seller in pairs(self.tradeBoard.sellers) do
    for _,post in ipairs(seller.posts) do
      local pending=post.pendingWatches
      if pending then
        if id then pending[id]=nil end
        if not id or not next(pending) then post.pendingWatches=nil end
      end
    end
  end
  self:RefreshTradeSignal()
end

-- A batch of visible matches needs one board check after the final row.
function T:AcknowledgeTradeMatches(post,defer)
  if not post then self:ClearTradeMatches();return end
  post.pendingWatches=nil
  if not defer then self:RefreshTradeSignal() end
end

function T:HasTradeMatches()
  local board=self.tradeBoard
  if not board or not Core.db.char.tradeWatchedItems then return false end
  local now,limit=GetTime(),board:Lifetime()
  for _,seller in pairs(board.sellers) do
    for _,post in ipairs(seller.posts) do
      if post.pendingWatches then
        if seller.hidden or now-post.last>=limit then
          post.pendingWatches=nil
        else
          for id in pairs(post.pendingWatches) do
            if self:IsWatchedItem(id) then return true end
          end
        end
      end
    end
  end
  return false
end

-- A watched offer isn't an unread conversation. Update the existing
-- headings only at the edges of this separate, session-local signal.
function T:RefreshTradeSignal(incoming)
  local fresh=incoming and incoming.pendingWatches
  if not fresh and not self.watchSignal then return end
  local visible=not not (fresh or self:HasTradeMatches())
  if visible==self.watchSignal then return end
  self.watchSignal=visible
  local wm=Core.Components.WindowManager
  if wm.RefreshMinimizedTabs then wm:RefreshMinimizedTabs() end
  local h=self.room
  if h and not h.tabMinimized and h.hub:IsShown() and self.LayoutRoomChrome then
    self:LayoutRoomChrome()
  end
end

function T:ToggleWatchedItem(id)
  if not validID(id) then return false end
  local char=Core.db.char
  if type(char.tradeWatchedItems)~="table" then char.tradeWatchedItems={} end
  local enabled=not self:IsWatchedItem(id)
  char.tradeWatchedItems[id]=enabled or nil
  if not enabled then
    self:ClearTradeMatches(id)
    if not next(char.tradeWatchedItems) then char.tradeWatchedItems=nil end
  end
  refresh()
  return enabled
end
