-- A live receipt owns its temporary cue only while its original row is visible.
local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local lifetime=3

-- Move text within the row. Never move a button beneath the pointer. If layout
-- replaced the anchor mid-slide, use the new position as the resting point.
local function offset(label,row,dx)
  local point,parent,relative,x,y=label:GetPoint(1)
  if parent~=row or point~="TOPLEFT" then return end
  if label.tradeSlideX and math.abs(x-label.tradeSlideX)<.001 then x=label.tradeRestX end
  label.tradeRestX=dx~=0 and x or nil
  label.tradeSlideX=dx~=0 and x+dx or nil
  label:SetPoint(point,row,relative,x+dx,y)
end

local function slide(row,dx)
  offset(row.pitch,row,dx)
  offset(row.name,row,dx)
end

function T:TradeArrivalAge(row)
  if row.arrivalEnd then return lifetime-(row.arrivalEnd-GetTime()) end
  return row.arrivalTime
end

function T:StopTradeArrival(row,silent)
  if not row.arrivalID then return end
  row:SetScript("OnUpdate",nil)
  if row.arrivalTimer then
    row.arrivalTimer:Cancel()
    row.arrivalTimer,row.arrivalEnd=nil,nil
  end
  row.arrivalEdge:Hide()
  if row.slideDuration then slide(row,0) end
  row.arrivalID,row.arrivalTime,row.slideDuration,row.arrivalMotion=nil,nil,nil,nil
  if not silent and row.RefreshTradeLabels then row:RefreshTradeLabels() end
end

local function update(row,elapsed)
  local age=T:TradeArrivalAge(row)+elapsed
  if not row.post or row.post.id~=row.arrivalID or not row:IsVisible() or age>=lifetime then
    T:StopTradeArrival(row)
    return
  end
  if row.arrivalTimer then return end
  row.arrivalTime=age
  if Core.GetChatMotion and Core:GetChatMotion()~="normal" then row.arrivalMotion=false end
  local duration=row.slideDuration
  if duration then
    local remaining=row.arrivalMotion and math.max(0,1-age/duration) or 0
    slide(row,6*remaining^3)
    if remaining==0 then row.slideDuration=nil end
  end
  if row.arrivalMotion then
    row.arrivalEdge:SetAlpha(.7+.24*math.cos(age*2*math.pi))
    return
  end
  row.arrivalEdge:SetAlpha(.8)
  row:SetScript("OnUpdate",nil)
  local delay=lifetime-age
  row.arrivalEnd=GetTime()+delay
  local timer
  timer=C_Timer.NewTimer(delay,function()
    if row.arrivalTimer~=timer then return end
    row.arrivalTimer,row.arrivalEnd=nil,nil
    T:StopTradeArrival(row)
  end)
  row.arrivalTimer=timer
end

local function hidden(row)
  T:StopTradeArrival(row)
end

function T:StartTradeArrival(row,postID,elapsed)
  if not postID or not row.post or row.post.id~=postID or not row:IsVisible() then return end
  if row.arrivalID==postID then return update(row,0) end
  self:StopTradeArrival(row,true)
  if not row.arrivalEdge then
    local edge=row:CreateTexture(nil,"OVERLAY")
    edge:SetColorTexture(1,.72,.24,1)
    edge:SetWidth(2)
    edge:SetPoint("TOPLEFT",row,"TOPLEFT",0,-2)
    edge:SetPoint("BOTTOMLEFT",row,"BOTTOMLEFT",0,2)
    row.arrivalEdge=edge
    row:HookScript("OnHide",hidden)
  end
  row.arrivalID,row.arrivalTime=postID,elapsed or 0
  local duration=Core.ChatDuration and Core:ChatDuration(.18) or .18
  row.arrivalMotion=duration>0
  row.slideDuration=duration>0 and duration or nil
  row.arrivalEdge:Show()
  if row.arrivalMotion then row:SetScript("OnUpdate",update) end
  update(row,0)
end
