local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local lifetime,pulse=30,3

-- Repeats renew retention and the ordinary age, never the New marker.
function T:IsTradeFresh(post,seller)
  return not not (seller and not seller.hidden and post and post.offer and post.id
    and post.first and GetTime()<post.first+lifetime)
end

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

function T:StopTradeArrival(row,silent)
  if not row.arrivalID then return end
  row:SetScript("OnUpdate",nil)
  if row.arrivalTimer then
    row.arrivalTimer:Cancel()
    row.arrivalTimer=nil
  end
  row.arrivalEdge:Hide()
  if row.slideDuration then slide(row,0) end
  row.arrivalID,row.arrivalPost,row.slideDuration,row.arrivalMotion=nil,nil,nil,nil
  if not silent and row.RefreshTradeLabels then row:RefreshTradeLabels() end
end

local function update(row)
  local post=row.post
  if post~=row.arrivalPost or not row:IsVisible() or not T:IsTradeFresh(post,row.seller) then
    T:StopTradeArrival(row)
    return
  end
  if row.arrivalTimer then return end
  local now=GetTime()
  local age=now-post.first
  if age>=pulse or Core.GetChatMotion and Core:GetChatMotion()~="normal" then row.arrivalMotion=nil end
  local duration=row.slideDuration
  if duration then
    local remaining=row.arrivalMotion and math.max(0,1-(now-row.arrivalMotion)/duration) or 0
    slide(row,6*remaining^3)
    if remaining==0 then row.slideDuration=nil end
  end
  if row.arrivalMotion then
    -- Ease the last swell into the same quiet edge used without motion.
    local intensity=.7+.24*math.cos((now-row.arrivalMotion)*2*math.pi)
    row.arrivalEdge:SetAlpha(.8+(intensity-.8)*math.min(1,pulse-age))
    return
  end
  row.arrivalEdge:SetAlpha(.8)
  row:SetScript("OnUpdate",nil)
  -- Recheck the first receipt deadline if the frame clock trails the timer.
  local timer
  timer=C_Timer.NewTimer(post.first+lifetime-now,function()
    if row.arrivalTimer~=timer then return end
    row.arrivalTimer=nil
    update(row)
  end)
  row.arrivalTimer=timer
end

local function hidden(row)
  T:StopTradeArrival(row,true)
end

-- Batch processing can consume most of the short slide. Time the slide
-- from first display, but time both cutoffs from the actual receipt.
function T:StartTradeArrival(row,motionStart)
  local post=row.post
  if not row:IsVisible() or not self:IsTradeFresh(post,row.seller) then
    return self:StopTradeArrival(row,true)
  end
  if row.arrivalPost==post then return update(row) end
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
  row.arrivalID,row.arrivalPost=post.id,post
  if motionStart then
    local duration=Core.ChatDuration and Core:ChatDuration(.18) or .18
    if duration>0 then
      row.arrivalMotion,row.slideDuration=motionStart,duration
      row:SetScript("OnUpdate",update)
    end
  end
  row.arrivalEdge:Show()
  update(row)
end
