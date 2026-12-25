-- Session-only context for a native character conversation. TradeActions owns
-- the exact post and recipient. Never insert the offer into chat or the editor.
local Core=unpack(select(2,...))
local W,T,ui=Core:GetModule("Whispers"),Core:GetModule("TradeChat"),Core:GetModule("UIManager")
local wm=Core.Components.WindowManager
local L=Core.Translate or string.format

local function tooltip(owner,frame,post,action)
  local seller,current=T:TradeOfferFor(frame)
  if not seller or current~=post then return end
  GameTooltip:SetOwner(owner,"ANCHOR_TOP")
  GameTooltip:AddLine(action or L("Trade"),1,.8,.42)
  GameTooltip:AddLine(((post.text or post.display):gsub("|","||")),.94,.95,.97,true)
  GameTooltip:AddLine(T.TradeAge(post).."  ·  "..L("Only visible to you"),.72,.76,.8)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function style(button) wm:StyleHeaderAction(button) end
local function shop(parent,action)
  local b=wm:CreateAction(parent,"trade","Show offer",action,style)
  b.actionSelected,b.selectedIconKey=true,"trade"
  wm:RefreshAction(b)
  return b
end

local function clickMark(b)
  local frame,post=b.frame,b.post
  local _,current,collapsed=T:TradeOfferFor(frame)
  if not post or current~=post then return end
  if not W:IsConversationDisplayed(frame,true) then
    if InCombatLockdown() then return end
    local claim=W:CanClaimContactInput(ui:GetChatWindow(frame),T.tradeView and T.tradeView.search)
    W:SelectConversation(frame,false,not claim)
    if not collapsed then return end
  end
  T:ToggleTradeOffer(frame,post)
end

function W:TradeMarker(row,frame)
  local mark=row.tradeMark
  local _,post=T:TradeOfferFor(frame)
  if not post then
    if mark then mark:Hide();mark.frame,mark.post=nil,nil end
    return
  end
  if not mark then
    mark=shop(row,clickMark)
    mark:SetSize(18,18)
    mark.windowSource=function() return mark.post end
    function mark:ShowActionTooltip()
      local _,_,collapsed=T:TradeOfferFor(self.frame)
      local hide=not collapsed and W:IsConversationDisplayed(self.frame,true)
      tooltip(self,self.frame,self.post,hide and L("Hide offer") or L("Show offer"))
    end
    row.tradeMark=mark
  end
  if mark.post~=post then wm:HideOwnedTooltip(mark) end
  mark.frame,mark.post=frame,post
  return mark
end

local function personRow(frame)
  local record=W.records and W.records[frame]
  if not record or record.placement~="hub" then return end
  local host=W:HubFor(frame)
  local tab=host.hubTabs and host.hubTabs[frame]
  if tab and tab.pinRecord==record and host:IsConversationList() then return tab,host end
end

local function label(parent,color)
  local f=parent:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  f:SetTextColor(unpack(color))
  f:SetWordWrap(false)
  f:SetJustifyH("LEFT")
  f:SetJustifyV("MIDDLE")
  return f
end

local function stopAge(strip)
  if strip.timer then strip.timer:Cancel();strip.timer=nil end
end

local function updateAge(strip)
  stopAge(strip)
  if not strip.post or not strip:IsVisible() or not strip.age:IsShown() then return end
  strip.age:SetText(T.TradeAge(strip.post))
  local delay=60-math.max(0,GetTime()-strip.post.last)%60
  strip.timer=C_Timer.NewTimer(delay+.04,function() updateAge(strip) end)
end

function W:RefreshTradeAge(frame,post)
  local window=ui:GetChatWindow(frame)
  local strip=window and window.tradeStrip
  if strip and strip.post==post then updateAge(strip) end
end

function W:TradePrompt(frame)
  local seller=T:TradeOfferFor(frame)
  if not seller then return end
  local renderer=ui:GetSlidingMessageFrame(frame)
  if not renderer or not renderer.transcriptHeader then return end
  local top,bottom=wm:ContainedEditorSpace(renderer:GetParent(),renderer.layoutEditBox)
  return L("No messages with %s yet.",seller.name),top+(renderer.transcriptInset or 0),bottom
end

local function hasMark(strip)
  local tab=personRow(strip.frame)
  return tab and tab:IsShown() and tab.tradeMark and tab.tradeMark:IsShown()
end

-- Filters change without resizing the conversation. Only update the inset
-- if the visible way to reopen a collapsed pin actually changed.
function W:SyncTradeMarker(frame)
  local window=ui:GetChatWindow(frame)
  local strip=window and window.tradeStrip
  if strip and strip.collapsed and strip.restore:IsShown()~=(not hasMark(strip)) then
    window.slidingMessageFrame:RefreshLayoutGeometry()
    W:HubFor(frame):RefreshConversationEmptyState()
  end
end

local function layout(strip,width)
  -- A detached tab, a horizontal tab and a filtered-out row have no name
  -- action. Keep a compact reveal target on the conversation in those cases.
  local collapsed=strip.collapsed
  local fallback=collapsed and not hasMark(strip)
  strip.restore:SetShown(not not fallback)
  strip:SetShown(not collapsed)
  if collapsed then return fallback and 22 or 0 end
  local size=wm:ApplyMessageFont(strip.label)
  local height=math.max(27,size+16)
  strip:SetSize(width,height)
  local back,age=strip.back,strip.age
  local caption=back.countLabel
  wm:ApplyMessageFont(caption)
  local full=wm:TextWidth(caption,L("Trade"),size)+35
  local wide=width>=full+size*20
  local lead=wide and full or 28
  caption:SetShown(wide)
  back:SetSize(lead,height-1)
  back.iconOffsetX=14-lead/2
  back.icon:ClearAllPoints();back.icon:SetPoint("CENTER",back.iconOffsetX,0)
  wm:RefreshAction(back)
  strip.divider:SetHeight(height-14)
  local reserved=28
  local meta=math.max(11,size-1)
  Core:GetModule("Fonts"):ApplyLabel(age,meta,"messageFont")
  age:SetText(L("%dm ago",14))
  local ageWidth=wm:TextWidth(age,age:GetText(),meta)+2
  age:SetWidth(ageWidth)
  local showAge=wide and width>=lead+ageWidth+size*22
  age:SetShown(showAge)
  if showAge then reserved=reserved+ageWidth+9 end
  local space=math.max(1,width-lead-reserved-9)
  strip.label:SetWidth(space)
  local pitch=T.TradePitch(strip.post,true)
  strip.label:SetText(pitch)
  if wm:TextWidth(strip.label,pitch,size)>space then wm:FitPlainLabel(strip.label,strip.post.text,space) end
  if showAge then
    age:SetText(T.TradeAge(strip.post))
    if not strip.timer then updateAge(strip) end
  else stopAge(strip) end
  return height
end

local function release(strip)
  strip:Hide()
  strip.restore:Hide()
  strip.label:SetText("")
  strip.window.tradeStrip=nil
  strip.frame,strip.post,strip.window,strip.collapsed=nil,nil,nil,nil
  local renderer=strip:GetParent()
  renderer.transcriptHeader,renderer.transcriptInset=nil,nil
end

local function createStrip(renderer)
  local strip=CreateFrame("Frame",nil,renderer)
  strip:Hide()
  strip.Layout,strip.Release=layout,release
  strip:SetPoint("BOTTOMLEFT",renderer,"TOPLEFT",0,0)
  strip:EnableMouse(true)
  local fill=strip:CreateTexture(nil,"BACKGROUND")
  fill:SetAllPoints();fill:SetColorTexture(.55,.34,.08,.08)
  local rule=strip:CreateTexture(nil,"BORDER")
  rule:SetPoint("BOTTOMLEFT");rule:SetPoint("BOTTOMRIGHT")
  rule:SetHeight(1);rule:SetColorTexture(.93,.62,.22,.38)
  local function source() return strip.post end
  local function toggle() T:ToggleTradeOffer(strip.frame,strip.post) end
  local back=shop(strip,function() T:ReturnToTrade(strip.frame,strip.post) end)
  back:SetPoint("LEFT")
  local caption=label(back,{1,.8,.42})
  caption:SetText(L("Trade"));caption:SetPoint("LEFT",back,"LEFT",25,0)
  back.countLabel=caption
  function back:ShowActionTooltip() tooltip(self,strip.frame,strip.post,L("Back to Trade")) end
  local divider=strip:CreateTexture(nil,"ARTWORK")
  divider:SetPoint("LEFT",back,"RIGHT");divider:SetWidth(1)
  divider:SetColorTexture(.95,.75,.42,.38)
  strip.back,strip.divider=back,divider
  strip.label=label(strip,{.95,.92,.87})
  strip.label:SetPoint("LEFT",divider,"RIGHT",8,0)
  local collapse=wm:CreateAction(strip,"close","Hide offer",toggle,style)
  collapse:SetSize(24,24);collapse:SetPoint("RIGHT")
  strip.collapse=collapse
  strip.age=label(strip,{.65,.69,.75})
  strip.age:SetJustifyH("RIGHT")
  strip.age:SetPoint("RIGHT",collapse,"LEFT",-4,0)
  local restore=shop(renderer,toggle)
  restore:Hide();restore:SetSize(28,22)
  restore:SetPoint("BOTTOMLEFT",renderer,"TOPLEFT")
  function restore:ShowActionTooltip() tooltip(self,strip.frame,strip.post,L("Show offer")) end
  strip.restore=restore
  back.windowSource,collapse.windowSource,restore.windowSource=source,source,source
  strip:SetScript("OnShow",updateAge)
  strip:SetScript("OnEnter",function() tooltip(strip,strip.frame,strip.post) end)
  strip:SetScript("OnLeave",function() wm:HideOwnedTooltip(strip) end)
  strip:SetScript("OnHide",function() stopAge(strip);wm:HideOwnedTooltip(strip) end)
  return strip
end

function W:RefreshTradeOffer(frame)
  local row,host=personRow(frame)
  if row then host:LayoutPersonDetails(row) end
  local window=ui:GetChatWindow(frame)
  local renderer=window and window.slidingMessageFrame
  if not renderer or renderer.chatFrame~=frame then return end
  local _,post,collapsed=T:TradeOfferFor(frame)
  if post then
    local strip=renderer.tradeStrip or createStrip(renderer)
    if strip.post~=post then
      stopAge(strip)
      wm:HideOwnedTooltip(strip);wm:HideOwnedTooltip(strip.back);wm:HideOwnedTooltip(strip.restore)
    end
    strip.frame,strip.post,strip.window,strip.collapsed=frame,post,window,collapsed
    window.tradeStrip,renderer.tradeStrip,renderer.transcriptHeader=strip,strip,strip
  elseif window.tradeStrip then window.tradeStrip:Release()
  else return end
  renderer:RefreshLayoutGeometry()
  if not host and W:IsGrouped(frame) then host=W:HubFor(frame) end
  if host and host.selected==frame then host:RefreshConversationEmptyState() end
end
