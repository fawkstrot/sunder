local Core = unpack(select(2,...))
local Manager, Dock = Core.Components.WindowManager, Core.Components.ChatDockMixin

local function profile()
  return Core.db.GetCurrentProfile and Core.db:GetCurrentProfile() or "Default"
end

local function savedOrder()
  local char=Core.db.char
  local orders=char and char.chatMainOrder
  return orders and orders[profile()]
end

local function frameID(frame)
  return Manager:GroupFrameID(frame)
end

local function roomID(button)
  return button.roomID
end

local function memberID(value)
  if type(value)=="string" then return value end
  if not value then return end
  -- Room hosts inherit AceAddon's GetName as well.
  if value.hostId or value==Core:GetModule("Whispers") then return Manager:GroupID(value) end
  if value.GetName then return frameID(value) end
end

-- Rank only identities, never localized labels or reusable button objects.
-- Keep the normal projection order for new arrivals without a saved slot.
local function orderBy(ranks,items,id)
  if not ranks or #items<2 then return end
  local positions={}
  for i,item in ipairs(items) do positions[item]=ranks[id(item)] or (ranks.count+i) end
  table.sort(items,function(a,b)return positions[a]<positions[b] end)
end

function Dock:OrderMainFrames(frames)
  local order=savedOrder()
  self.mainTabRanks=nil
  if type(order)~="table" or #order==0 then return end
  local ranks={count=#order}
  for i,id in ipairs(order) do
    ranks[id]=i
  end
  self.mainTabRanks=ranks
  orderBy(ranks,frames,frameID)
end

function Dock:OrderMainRooms(buttons)
  orderBy(self.mainTabRanks,buttons,roomID)
end

-- Return a whole group in one operation, including members whose native
-- registration or room shortcut will only appear on the next refresh.
local function place(members,before,reorder)
  local dock=Core:GetModule("UIManager").dock
  if not dock or not Core.db.char or #members==0 then return false end
  local insert,seen={},{}
  for i,value in ipairs(members) do
    local id=memberID(value)
    if not id or seen[id] then return false end
    seen[id],insert[i]=true,id
  end
  local target=memberID(before)
  if before and (not target or seen[target]) then return false end
  local order,known={},{}
  local function add(id)
    if id and not seen[id] then
      seen[id]=true
      order[#order+1]=id
    end
  end
  for _,id in ipairs(savedOrder() or {}) do add(id) end
  for _,frame in ipairs(dock:GetOrderedDockFrames()) do
    local id=frameID(frame)
    if id then known[id]=frame;add(id) end
  end
  for _,button in ipairs(dock.preparedRoomTabs or {}) do
    known[button.roomID]=button.host or button.roomID
    add(button.roomID)
  end
  local function current(id,value)
    return known[id] and (value==id or value==known[id])
  end
  if target and not current(target,before) then return false end
  if reorder and not current(insert[1],members[1]) then return false end
  local at=#order+1
  for i,id in ipairs(order) do if id==target then at=i;break end end
  for i,id in ipairs(insert) do table.insert(order,at+i-1,id) end
  local char=Core.db.char
  char.chatMainOrder=char.chatMainOrder or {}
  char.chatMainOrder[profile()]=order
  dock:UpdateTabOrder()
  return true
end

function Manager:PlaceMainMembers(members,before)
  return place(members,before,false)
end

function Manager:ReorderMainTab(source,before)
  if not source then return false end
  return place({source},before,true)
end

local function slotID(button)
  if button.chatFrame then return frameID(button.chatFrame) end
  return (button.source or button).roomID
end

-- Keep Blizzard's scroll span, complete native slots and the selected room
-- reservation. Interleave only the admitted slots inside that same span.
function Dock:PositionMainTabs(first,span,drag)
  self.mainGeneralX=nil
  if not self.mainTabRanks or drag then return end
  local slots={}
  for _,frame in ipairs(self.nativeTabFrames) do
    local tab=_G[frame:GetName().."Tab"]
    local x=self.nativeTabOffsets[frame]
    if x<first+span and x+tab:GetWidth()>first then
      slots[#slots+1]=tab
    else
      tab:SetPoint("LEFT",self.scrollFrame.child,"LEFT",x,0)
    end
  end
  for _,button in ipairs(self.preparedRoomTabs or {}) do
    if button:IsShown() then slots[#slots+1]=button end
  end
  orderBy(self.mainTabRanks,slots,slotID)
  local x=first
  for _,button in ipairs(slots) do
    button:SetPoint("LEFT",self.scrollFrame.child,"LEFT",x,0)
    if button==_G.ChatFrame1Tab then self.mainGeneralX=x end
    if button.roomID then button.tabX=x end
    x=x+button:GetWidth()+1
  end
end

function Dock:OrderMainOverflow(rows)
  orderBy(self.mainTabRanks,rows,slotID)
end

function Dock:MainOverflowCurrent(rows)
  if not self.mainTabRanks then return end
  local native,room,rank=0,0,0
  for _,row in ipairs(rows) do
    local nextRank=self.mainTabRanks[slotID(row)] or math.huge
    if nextRank<rank then return false end
    rank=nextRank
    if row.chatFrame then
      native=native+1
      if row.chatFrame~=self.hiddenNativeTabs[native] then return false end
    else
      room=room+1
      local source=self.hiddenRoomTabs[room]
      if not source or row.source~=source or row.host~=source.host or row.controller~=source.controller
        or row.profile~=Core.db.profile or row.character~=Core.db.char or row.savedGroup~=source.savedGroup
        or row:GetText()~=source.roomLabel then return false end
    end
  end
  return true
end
