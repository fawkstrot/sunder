-- One result per advertiser. Always update the live list, preserving the post
-- being read when scrolled. Recheck bindings before any row action.
local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local wm=Core.Components.WindowManager
local L=Core.Translate or string.format
local function font(label,size)
  return Core:GetModule("Fonts"):ApplyLabel(label,size,"messageFont")
end
local function box(f,parent,x,y,w,h)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
  f:SetSize(math.max(1,w),math.max(1,h))
end
local function label(parent,align)
  local f=parent:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  f:SetJustifyH(align or "LEFT")
  f:SetJustifyV("MIDDLE")
  f:SetWordWrap(false)
  return f
end
local function action(parent,text,run,filter)
  return wm:CreateTextAction(parent,L(text),run,filter)
end
local function measure(f)
  return math.ceil(f.GetUnboundedStringWidth and f:GetUnboundedStringWidth() or f:GetStringWidth())
end
local function actionWidth(b)
  wm:BindTitleButtonFont(b)
  wm:ApplyWindowTitle(b:GetFontString())
  wm:LayoutTextActionLabel(b)
  return measure(b:GetFontString())+14
end
local function accentLink(parent,text,run,show)
  local b=CreateFrame("Button",nil,parent)
  b:SetNormalFontObject("SunderWindowTitleFont")
  b:SetText(L(text))
  if run then b:SetScript("OnClick",run) end
  wm:BindTextFeedback(b,b:GetFontString(),show)
  return b
end
local function linkWidth(b)
  local width=actionWidth(b)
  b:GetFontString():SetTextColor(.94,.74,.46)
  wm:RefreshTextFeedback(b)
  return width
end
local function pitch(post,preview)
  if #post.items==0 then return post.display end
  -- Reserve escaped pipes before tinting only complete, model-validated links.
  if preview then
    return (post.display:gsub("||","\1"):gsub("|Hitem:[^|]+|h([^|]+)|h","|cff83d5fa%1|r"):gsub("\1","||"))
  end
  return (post.display:gsub("||","\1"):gsub("(|Hitem:[^|]+|h[^|]+|h)","|cff83d5fa%1|r"):gsub("\1","||"))
end
local function dismiss(row)
  wm:HideOwnedTooltip(row)
end
local function valid(s,p)
  return s and T:ValidTradeSeller(s,p)
end
local function whisper(row)
  if row.count and row.count.expanded then return row:TogglePosts() end
  if T:CanWhisperTradeSeller(row.seller,row.post) then
    dismiss(row)
    T:WhisperTradeSeller(row.seller,row.post)
  end
end
local function release(b)
  if b.held~=nil then b.held=false end
  if b.rightHeld~=nil then b.rightHeld=false end
  b.check,b.rightCheck,b.linkPress=nil,nil,nil
end

-- Keep the separate left and right presses tied to the live owner, even
-- when a profile or board switch can reuse both button and post number.
local function guard(button,row,run)
  button:RegisterForClicks("LeftButtonUp","RightButtonUp")
  button:HookScript("OnHide",release)
  button:HookScript("OnMouseDown",function(b,mouse)
    local s,p,board,profile=row.seller,row.post,T:GetBoard(),Core.db.profile
    local id=p and (p.id or p) or false
    local hidden,item=s and s.hidden,b.itemID
    local expanded=row.count and row.count.expanded
    local confirm=mouse~="RightButton" and not b.tradeLink and run==whisper and s and T:TradeWhisperGuard(s)
    local function check()
      return T:GetBoard()==board and Core.db.profile==profile and row.seller==s and row.post==p
        and (row.count and row.count.expanded)==expanded and s.hidden==hidden and b.itemID==item and (not confirm or confirm())
    end
    if mouse=="RightButton" then b.rightHeld,b.rightCheck=id,check
    elseif not mouse or mouse=="LeftButton" then
      b.held,b.check,b.linkPress=id,check,row==b and row.tradeLink~=nil
    end
  end)
  button:SetScript("OnClick",function(b,mouse)
    local held,check
    if mouse=="RightButton" then
      held,check=b.rightHeld,b.rightCheck
      b.rightHeld,b.rightCheck=nil,nil
    elseif not mouse or mouse=="LeftButton" then
      -- Native hyperlink dispatch owns this press regardless of whether
      -- the client delivers the button script before or after the link.
      if b.linkPress or b.tradeLink then return end
      held,check=b.held,b.check
      b.held,b.check=nil,nil
    else return end
    if not b:IsVisible() or not b:IsEnabled() or not row.post or not valid(row.seller,row.post) then return end
    if held~=nil and (held~=(row.post.id or row.post) or not check or not check()) then return end
    if mouse=="RightButton" then
      dismiss(b)
      T:TradePlayerMenu(row,row.seller,row.post)
    else run(row) end
  end)
end
local function watchButton(row)
  local b
  local function tip()
    return b.actionSelected and L("Stop watching %s",b.itemLabel or "") or L("Watch %s",b.itemLabel or "")
  end
  b=wm:CreateAction(row,"favorite",tip,function()end)
  b.icon:SetSize(12,12)
  b.plate:Hide()
  guard(b,row,function()
    if b.itemID then T:ToggleWatchedItem(b.itemID) end
  end)
  return b
end
local function showWatch(b,item)
  b.itemID,b.itemLabel=item and item.id,item and item.label
  b:SetShown(item~=nil)
  if item then
    wm:SetActionSelected(b,T:IsWatchedItem(item.id),"favorite")
    wm:RefreshOwnedTooltip(b,b.ShowActionTooltip)
  else
    wm:HideOwnedTooltip(b)
  end
end
local function retireItem(b)
  b:Hide()
  release(b)
  b.item,b.itemID,b.longLabel=nil,nil,nil
  if b.watch then showWatch(b.watch,nil);release(b.watch) end
  b:SetText("")
end
local function releasePresses(r)
  release(r)
  if r.name then
    release(r.watch);release(r.compare);release(r.count)
    wm:ClearTextFeedback(r.compare)
    wm:ClearTextFeedback(r.count)
  else
    release(r.whisper)
    wm:ClearTextFeedback(r.whisper)
    if r.hide then release(r.hide);wm:ClearTextFeedback(r.hide) end
    for _,b in ipairs(r.items) do
      release(b);release(b.watch)
      wm:ClearTextFeedback(b)
    end
  end
end
local function retire(r)
  if not r.post then return end
  r:Hide()
  releasePresses(r)
  r.seller,r.post=nil,nil
  r.pitch:SetText("");r.meta:SetText("")
  if r.name then
    T:StopTradeArrival(r,true)
    r.name:SetText("");r.count:SetText("")
    showWatch(r.watch,nil)
  end
  if r.whisper then r.whisper:Disable() end
  if r.items then
    for _,b in ipairs(r.items) do retireItem(b) end
  end
end

local function offset(v,y)
  v.scroll:SetVerticalScroll(math.max(0,math.min(y,v.child:GetHeight()-v.scroll:GetHeight())))
end
local function age(p)
  local seconds=math.max(0,GetTime()-p.last)
  return seconds<60 and L("Now") or L("%dm ago",math.floor(seconds/60))
end
T.TradePitch,T.TradeAge=pitch,age
local function info(s,p,detail)
  local hint=age(p)
  if p.count>1 then hint=hint.."  ·  "..L("Posted %d times",p.count) end
  if not detail and #s.posts>1 then hint=hint..L("  ·  %d posts",#s.posts) end
  return hint
end
local compare
-- Keep the age intact at the smallest widths. A full repeat count is
-- always available on the offer's tooltip, even when it won't fit here.
local function detailMeta(r)
  r.meta:SetText(info(r.seller,r.post,true))
  if measure(r.meta)>r.meta:GetWidth() then r.meta:SetText(age(r.post)) end
end
local function showOffer(r)
  if not valid(r.seller,r.post) then return dismiss(r) end
  GameTooltip:SetOwner(r,"ANCHOR_RIGHT")
  if r.count and r.count.expanded then
    GameTooltip:AddLine(L("Hide recent posts").." · "..r.seller.name,1,1,1,true)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
    return
  end
  local c=T:TradeSenderColor(r.seller)
  GameTooltip:AddLine(r.seller.name,c and c.r or .85,c and c.g or .87,c and c.b or .91,true)
  -- Measure only visible text here. The full links are interactive in seller detail.
  GameTooltip:AddLine(((r.post.text or r.post.display):gsub("|","||")),.94,.95,.97,true)
  GameTooltip:AddLine(info(r.seller,r.post),.72,.76,.85,true)
  if InCombatLockdown() then GameTooltip:AddLine(L("Whisper is unavailable in combat."),.94,.74,.46,true) end
  local hint=T:CanWhisperTradeSeller(r.seller,r.post) and "Click to whisper. Right-click for player actions."
    or "Right-click for player actions."
  GameTooltip:AddLine(L(hint),.68,.72,.78,true)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end
local function tint(label,seller)
  local c=T:TradeSenderColor(seller)
  if c then label:SetTextColor(c.r,c.g,c.b) else label:SetTextColor(.81,.84,.89) end
end
local function disclosureTip(b)
  local r=b:GetParent()
  if not valid(r.seller,r.post) then return dismiss(b) end
  GameTooltip:SetOwner(b,"ANCHOR_TOP")
  GameTooltip:AddLine(L(b.expanded and "Hide recent posts" or "Show recent posts").." · "..r.seller.name,1,1,1,true)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end
local rowLabels
local function result(v,i)
  local r=v.rows[i]
  if r then return r end
  r=CreateFrame("Button",nil,v.child)
  v.rows[i]=r
  r.name,r.meta,r.pitch=label(r),label(r,"RIGHT"),label(r)
  r.count=accentLink(r,"1 post",nil,disclosureTip)
  local chevron=r.count:CreateTexture(nil,"ARTWORK")
  chevron:SetSize(10,10);chevron:SetPoint("RIGHT",r.count,"RIGHT",-5,0)
  r.count.chevron=chevron
  local text=r.count:GetFontString()
  text:ClearAllPoints();text:SetPoint("LEFT",r.count,"LEFT",3,0)
  text:SetJustifyH("LEFT");text:SetWordWrap(false)
  r.count:HookScript("OnEnter",function() chevron:SetAlpha(1) end)
  local function rest() chevron:SetAlpha(r.count.expanded and 1 or .73) end
  r.count:HookScript("OnLeave",rest);r.count:HookScript("OnHide",rest)
  r.selectedFill=r:CreateTexture(nil,"BACKGROUND")
  r.selectedFill:SetAllPoints();r.selectedFill:SetColorTexture(.79,.48,.12,.14)
  r.crest=r:CreateTexture(nil,"ARTWORK")
  r.crest:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\guild.tga")
  r.crest:SetVertexColor(.98,.78,.41)
  r.crest:SetSize(12,12)
  r.watch=watchButton(r)
  function r:RefreshTradeLabels()
    if self.post and self:IsVisible() then rowLabels(self,v) end
  end
  r.meta:SetTextColor(.68,.74,.81)
  r.pitch:SetTextColor(.93,.94,.96)
  r:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  r:GetHighlightTexture():SetVertexColor(1,.83,.5,.12)
  r.rule=r:CreateTexture(nil,"BACKGROUND")
  r.rule:SetColorTexture(.8,.83,.9,.13)
  r:SetScript("OnEnter",showOffer)
  r:SetScript("OnLeave",dismiss)
  r:SetScript("OnHide",dismiss)
  r.compare=accentLink(r,"Compare")
  guard(r.compare,r,function(row)compare(v,row.post.items[1])end)
  guard(r,r,whisper)
  function r.TogglePosts(row)
    if v.detail==row.seller then
      v.detail,v.match,v.order=nil,nil,nil
    else
      v.detail,v.match,v.order=row.seller,row.post,{row.post}
      v.reveal=true
    end
    T:LayoutTradeBoard()
    v.reveal=nil
  end
  guard(r.count,r,r.TogglePosts)
  return r
end

-- The first line belongs to the offer. Age, post count and repeated copies
-- have separate meanings. Only the tooltip includes the number of repeats.
rowLabels=function(r,v)
  local s,p=r.seller,r.post
  local x,y=5,r.inset+1
  local expanded=v.detail==s
  r.selectedFill:SetShown(expanded)
  r.pitch:SetShown(not expanded)
  r.meta:SetShown(not expanded)
  local new=T:IsTradeFresh(p,s)
  if new then r.meta:SetTextColor(1,.79,.36) else r.meta:SetTextColor(.68,.74,.81) end
  local stamp=new and L("New") or age(p)
  local other=p.offer==false and v.scope~="other"
  r.meta:SetText(other and L("Other · %s",stamp) or stamp)
  if other and measure(r.meta)>r.width*.37 then r.meta:SetText(stamp) end
  local right=math.min(r.width*.37,measure(r.meta)+3)
  if measure(r.meta)>right then r.meta:SetText("") end
  box(r.meta,r,r.width-right-3,y,right,v.size+3)
  local pitchWidth=math.max(1,r.width-right-x-15)
  box(r.pitch,r,x,y,pitchWidth,v.size+3)
  r.pitch:SetTextColor(other and .71 or .93,other and .76 or .94,other and .83 or .96)
  r.pitch:SetText(pitch(p,true))
  if p.text and measure(r.pitch)>pitchWidth then wm:FitPlainLabel(r.pitch,p.text,pitchWidth) end
  y=expanded and math.floor((r:GetHeight()-v.member-3)/2) or y+v.size+3
  local guild=r.crest:IsShown()
  if guild then
    box(r.crest,r,x,y+math.floor((v.member+3-12)/2),12,12)
    x=x+17
  end
  local available=math.max(1,r.content-x-9)
  r.name:SetText(s.name)
  local count=r.count
  count.expanded=expanded
  count:SetText(#s.posts==1 and L("1 post") or L("%d posts",#s.posts))
  local text=count:GetFontString()
  local multi=#s.posts>1
  local named=multi or expanded
  text:SetShown(named)
  local arrow=count.chevron
  arrow:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\"..(expanded and "collapse-up" or "collapse-down")..".tga")
  if named then arrow:SetVertexColor(1,.78,.42) else arrow:SetVertexColor(.68,.74,.81) end
  arrow:SetAlpha((expanded or count.actionHoverLabel) and 1 or .73)
  local cw=named and measure(text)+23 or 24
  if named and cw>available-34 then
    count:SetText(tostring(#s.posts))
    cw=math.max(24,measure(text)+23)
  end
  text:SetTextColor(1,count.expanded and .84 or .74,count.expanded and .46 or .56)
  wm:RefreshTextFeedback(count)
  local w=math.max(1,available-cw-6)
  box(r.name,r,x,y,w,v.member+3)
  wm:FitPlainLabel(r.name,s.name,w)
  local height=math.max(21,v.member+5)
  box(count,r,x+math.min(w,measure(r.name))+(named and 6 or 1),math.floor(y+(v.member+3-height)/2),cw,height)
  wm:RefreshOwnedTooltip(count,disclosureTip)
  wm:RefreshOwnedTooltip(r,showOffer)
end

local function singleItem(post)
  local first=post.items[1]
  if first then
    for i=2,#post.items do if post.items[i].id~=first.id then return end end
    return first
  end
end
-- Keep the fixed-height result pool. One bounded, variable-height block
-- between results has its own controls and does not consume pool slots.
local function listY(v,y)
  local gap=v.gap
  if not gap or y<=gap.top then return y end
  return math.max(gap.top,y-gap.height)
end
-- An explicit disclosure may have to bring the new actions into view.
-- Until the user scrolls, collapse and Compare go back to the original row.
local function readingY(v)
  local y=v.scroll:GetVerticalScroll()
  local gap=v.gap
  if gap and gap.adjusted==y then return gap.before end
  if gap and y>=gap.top and y<gap.top+gap.height then return gap.top-v.rowHeight end
  return listY(v,y)
end
local function render(v)
  local y=v.scroll:GetVerticalScroll()
  local h=v.rowHeight
  local first=math.floor(listY(v,y)/h)+1
  local last=math.min(#v.list,math.ceil(listY(v,y+v.scroll:GetHeight())/h))
  local width=v.child:GetWidth()
  local used=0
  -- Consecutive batches can move a pulsing offer to another button.
  -- Only carry live motion. The steady cue belongs to the post itself.
  local moving,acknowledged
  for _,row in ipairs(v.rows) do
    if row.arrivalMotion then
      moving=moving or {}
      moving[row.arrivalPost]=row.arrivalMotion
    end
  end
  for index=first,last do
    used=used+1
    local row=v.list[index]
    local r=result(v,used)
    local s,p=row.seller,row.post
    if r.post~=p then
      T:StopTradeArrival(r,true)
      releasePresses(r)
      dismiss(r)
    end
    r.seller,r.post=s,p
    local extra=v.gap and index>v.gap.index and v.gap.height or 0
    box(r,v.child,0,(index-1)*h+extra,width,h)
    wm:ApplyMemberFont(r.name)
    wm:ApplyMemberFont(r.meta,v.metaSize)
    wm:ApplyMemberFont(r.count:GetFontString(),v.metaSize,r.count)
    font(r.pitch,v.size)
    tint(r.name,s)
    r.crest:SetShown(T.IsGuildSeller and T:IsGuildSeller(s) or false)
    local item=singleItem(p)
    local count=item and v.counts[item.id] or 0
    local show=v.detail~=s and item and width>=136
    showWatch(r.watch,show and item or nil)
    local reserve=show and 24 or 0
    local control=math.max(21,v.member+5)
    local bottom=h-control-1
    if show then box(r.watch,r,width-reserve,bottom,reserve,control) end
    local direct=v.detail~=s and p.offer and count>1 and item.id~=v.itemID
    if direct then r.compare:SetText(L("Compare %d",count)) end
    local link=direct and linkWidth(r.compare) or 0
    direct=direct and width-link-reserve>=math.max(174,v.member*12)
    r.compare:SetShown(not not direct)
    if direct then
      box(r.compare,r,width-link-reserve-1,bottom,link,control)
      reserve=reserve+link+5
    end
    r.width,r.content,r.inset=width,width-reserve,v.rowInset
    box(r.rule,r,3,h-1,width-6,1)
    r:Show()
    -- An advertiser occupies one slot even after several matched posts.
    -- Scrolling can rebind this slot before the next batch. Newer posts
    -- are not represented by the displayed offer yet.
    if v.scope=="watched" and T.watchSignal then
      for _,offer in ipairs(s.posts) do
        if offer.pendingWatches and offer.id<=p.id and GetTime()-offer.last<T:TradeAgeLimit()
          and T:GetBoard():MatchesSearch(offer,v.query,v.itemID) then
          T:AcknowledgeTradeMatches(offer,true)
          acknowledged=true
        end
      end
    end
    rowLabels(r,v)
    local start=moving and moving[p] or v.arrivals and v.arrivals[p.id] and GetTime()
    T:StartTradeArrival(r,start)
  end
  if acknowledged then T:RefreshTradeSignal() end
  for i=used+1,#v.rows do
    retire(v.rows[i])
  end
  wm:UpdateListScrollIndicator(v.scroll,v.child,v:IsVisible())
end
local scopes={{"all","All"},{"sell","Selling"},{"buy","Buying"},{"service","Services"},
  {"other","Other"},{"watched","Watched"},{"guild","Guild"},{"hidden","Hidden"}}
local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end
local function change(v,query,scope,itemID)
  if v.pending then v.pending.arrivals=nil end
  for _,row in ipairs(v.rows) do T:StopTradeArrival(row,true) end
  v.detail,v.match,v.order=nil,nil,nil
  v.scope,v.query,v.itemID=scope,query,itemID
  v.reset=true
  offset(v,0)
  T:LayoutTradeBoard()
end
local function setSearch(v,text)
  v.programmatic=text
  v.writing=true
  v.search:SetText(text)
  v.writing=nil
end
-- Post numbers are unique for this board's lifetime. A saved position must
-- never keep an evicted seller, a withdrawn ad or a room's history alive.
local function remember(rows)
  local ids={}
  for i,row in ipairs(rows) do ids[i]=row.post.id end
  return ids
end
local function recall(v,ids,selection)
  local wanted={}
  for i,id in ipairs(ids) do wanted[id]=i end
  local rows,selected={}
  for _,s in pairs(T:GetBoard().sellers) do
    for _,p in ipairs(s.posts) do
      if selection==p.id then selected={seller=s,post=p} end
      local i=wanted[p.id]
      if i then
        rows[i]={seller=s,post=p}
      end
    end
  end
  -- Let refresh subtract missing rows above the reader's anchor.
  for i=1,#ids do rows[i]=rows[i] or {} end
  v.list=rows
  return selected
end
compare=function(v,item)
  if not v.origin then
    v.origin={scope=v.scope,query=v.query,offset=readingY(v),
      itemID=v.itemID,text=v.programmatic or v.query,ids=remember(v.list),step=v.rowHeight}
  end
  setSearch(v,item.label)
  change(v,"","all",item.id)
end
local function back(v)
  local from=v.origin
  if not from then return end
  v.detail,v.match,v.order,v.gap=nil,nil,nil,nil
  v.scope,v.query,v.restore,v.rowHeight=from.scope,from.query,from.offset,from.step
  recall(v,from.ids)
  v.origin,v.itemID=nil,from.itemID
  setSearch(v,from.text)
  T:LayoutTradeBoard()
end
function T:AfterTradeHide()
  if self.tradeView and self.tradeView:IsVisible() then self:LayoutTradeBoard() end
end
function T:ShowGuildTradeFilter()
  local v=self.tradeView
  if not v then return end
  self.shortTradeAge=nil
  v.origin,v.bookmark,v.restore=nil,nil,nil
  setSearch(v,"")
  change(v,"","guild")
end
-- Keep the native field clickable through the magnifier. Leave four
-- more units before the empty hint for the insertion point.
local searchLeft,searchRight=24,6
local hintLeft=searchLeft+4
local function styleSearch(field)
  local focused=field:HasFocus()
  local r,g,b=.66,.71,.79
  if focused then r,g,b=Core:GetModule("Whispers"):InterfaceAccent()
  elseif field.hovered then r,g,b=1,.93,.76 end
  wm:StyleInputFill(field,focused,field.hovered)
  field.icon:SetVertexColor(r,g,b)
  field.underline:SetColorTexture(r,g,b,focused and .76 or field.hovered and .5 or .28)
end
local function leaveSearch(field)
  field.hovered=nil
  styleSearch(field)
end
local function controls(v)
  v.empty=label(v,"CENTER")
  v.empty:SetWordWrap(true)
  v.empty:SetTextColor(.76,.8,.85)
  v.rule=v:CreateTexture(nil,"BACKGROUND")
  v.rule:SetColorTexture(.78,.57,.31,.42)
  local search=v.search
  search:SetFontObject("SunderChatDockFont")
  search:SetTextInsets(searchLeft,searchRight,0,0)
  search.icon=search:CreateTexture(nil,"ARTWORK")
  search.icon:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\search.tga")
  search.icon:SetSize(12,12)
  search.icon:SetPoint("LEFT",6,0)
  search.underline=search:CreateTexture(nil,"ARTWORK")
  search.underline:SetHeight(1)
  search.underline:SetPoint("BOTTOMLEFT")
  search.underline:SetPoint("BOTTOMRIGHT")
  search:SetScript("OnEnter",function(b)b.hovered=true;styleSearch(b)end)
  search:SetScript("OnLeave",leaveSearch)
  search:SetScript("OnHide",leaveSearch)
  search:SetScript("OnEditFocusGained",styleSearch)
  search:SetScript("OnEditFocusLost",styleSearch)
  search.hint=label(search)
  search.hint:SetTextColor(.7,.74,.8)
  search:SetScript("OnTextChanged",function(b,userInput)
    if v.writing then return end
    local text=b:GetText()
    if not readable(text) then return end
    -- EditBox may dispatch the programmatic update on the next frame.
    if not userInput and v.programmatic==text then return end
    v.programmatic=nil
    v.origin=nil
    text=text or ""
    local id,name=text:gsub("||","|"):match("|Hitem:(%d+)[^|]*|h(%[[^|]+%])|h")
    if id then
      setSearch(v,name)
      change(v,"",v.scope,tonumber(id))
    else
      change(v,text,v.scope)
    end
  end)
  v.clear=accentLink(v,"Clear",function()
    v.origin=nil
    setSearch(v,"")
    change(v,"","all")
  end)
  v.short=accentLink(v,"5m",function() if T.shortTradeAge then T:ToggleTradeAge() end end,function(b)
    GameTooltip:SetOwner(b,"ANCHOR_TOP")
    GameTooltip:AddLine(L("Showing the last 5 minutes. Click to show 15 minutes."),1,1,1,true)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  v.filters={}
  for _,entry in ipairs(scopes) do
    local scope=entry[1]
    local b=action(v,entry[2],function()
      if scope=="hidden" then v.origin=nil;setSearch(v,"");change(v,"",scope)
      else change(v,v.query,scope,v.itemID) end
    end,true)
    v.filters[scope]=b
    function b:Refresh()
      wm:StyleFilterButton(self,v.scope==scope,self.hovered,Core:GetModule("Whispers"):InterfaceAccent())
    end
    wm:BindFilterButton(b,b.Refresh)
  end
  v.more=action(v,"Filter…",function()
    Core:GetModule("Fonts"):CreateContextMenu(v.more,function(_,menu)
      for _,entry in ipairs(scopes)do
        local b=v.filters[entry[1]]
        if b.available then
          menu:CreateButton(L(entry[2]),function()
            if v.more:IsVisible() and b.available then b:GetScript("OnClick")(b) end
          end)
        end
      end
    end)
  end)
  v.back=accentLink(v,"Back",function()back(v)end)
  v:RegisterEvent("PLAYER_REGEN_DISABLED")
  v:RegisterEvent("PLAYER_REGEN_ENABLED")
  v:SetScript("OnEvent",function()
    if not v:IsVisible() then return end
    for _,r in ipairs(v.rows) do wm:RefreshOwnedTooltip(r,showOffer) end
    for _,r in ipairs(v.posts) do
      if r.post then r.whisper:SetEnabled(T:CanWhisperTradeSeller(r.seller,r.post)) end
    end
  end)
end

local function toolbar(v,pad,w,hidden,roomForBar)
  local width=w-pad*2
  v.back:SetShown(v.origin~=nil)
  v.short:SetShown(T.shortTradeAge==true)
  v.clear:SetShown(v.itemID~=nil or v.query~="" or v.scope~="all")
  local bar=v.control
  local filters=0
  for _,entry in ipairs(scopes) do
    local key=entry[1]
    local b=v.filters[key]
    b.available=(v.scope==key or
      (key~="hidden" or hidden>0) and (key~="watched" or Core.db.char.tradeWatchedItems~=nil) and key~="guild")
    b:SetShown(b.available)
    if b.available then
      b.cell=actionWidth(b)
      filters=filters+b.cell
    end
  end
  local left=0
  if v.back:IsShown() then
    left=linkWidth(v.back)+4
    box(v.back,v,pad,0,left-4,bar)
  end
  font(v.search,v.size)
  font(v.search.hint,v.size)
  local clear=v.clear:IsShown() and linkWidth(v.clear)+3 or 0
  local cue=v.short:IsShown() and linkWidth(v.short)+3 or 0
  local space=width-left-clear-cue
  local stack=space<filters+math.max(140,v.size*10)
  local short=roomForBar<bar*2+6
  local compact=filters>width or space<math.max(100,v.size*7) or (short and stack)
  local lowerCue=false
  v.more:SetShown(compact)
  if compact then
    wm:SetTextActionLabel(v.more,L("%s…",v.filters[v.scope]:GetText()))
    filters=actionWidth(v.more)
    stack=space<filters+(short and 82 or math.max(110,v.size*7))
    lowerCue=stack and cue>0 and space<math.max(100,v.size*7)
    if lowerCue then space=space+cue end
  end
  local searchWidth=space-(stack and 0 or filters+6)
  box(v.search,v,pad+left,0,searchWidth,bar)
  styleSearch(v.search)
  local hintWidth=searchWidth-hintLeft-searchRight
  box(v.search.hint,v.search,hintLeft,0,hintWidth,bar)
  v.search.hint:SetText(L("Search offers or paste an item"))
  if measure(v.search.hint)>hintWidth then v.search.hint:SetText(L("Search offers")) end
  if measure(v.search.hint)>hintWidth then v.search.hint:SetText(L("Search")) end
  v.search.hint:SetShown(v.query=="" and not v.itemID and measure(v.search.hint)<=hintWidth)
  local x=pad+left+searchWidth+3
  if clear>0 then box(v.clear,v,x,0,clear-3,bar);x=x+clear end
  local y=stack and bar+1 or 0
  if cue>0 then box(v.short,v,lowerCue and w-pad-cue+3 or x,lowerCue and y or 0,cue-3,bar) end
  x=stack and pad or w-pad-filters
  if compact then box(v.more,v,x,y,stack and width-(lowerCue and cue or 0) or filters,bar) end
  for _,entry in ipairs(scopes) do
    local b=v.filters[entry[1]]
    if compact then b:Hide()
    elseif b.available then
      local cell=b.cell*(stack and width/filters or 1)
      box(b,v,x,y,cell,bar)
      b:Refresh()
      x=x+cell
    end
  end
  return y+bar+5
end

local function detailLink(row,link,text)
  if not readable(link) or not readable(text) or type(link)~="string" or type(text)~="string" or
    not row:IsVisible() or not row:IsEnabled() or not valid(row.seller,row.post) then return end
  if link:sub(1,10)=="sunderweb:" then
    local url=Core:GetModule("TextProcessing"):WebAddressFromLink(link,text)
    if url and row.pitch:GetText():find("|H"..link.."|h"..url.."|h",1,true) then return url,true end
  elseif link:match("^item:") or link:match("^spell:") or link:match("^enchant:") or link:match("^trade:") then
    -- Require a complete, unescaped link from this validated post.
    for payload,title in row.post.display:gsub("||",""):gmatch("|H([^|]+)|h(%[[^|]+%])|h") do
      local markup="|H"..payload.."|h"..title.."|h"
      if payload==link and (text==title or text==markup) then return markup end
    end
  end
end

local function activate(row,link,text,button)
  if not readable(button) or button~="LeftButton" then return end
  local held=row.held
  local check=row.check
  row.held,row.check,row.linkPress=nil,nil,true
  if held~=nil and (not row.post or held~=row.post.id or not check or not check()) then return end
  local target,web=detailLink(row,link,text)
  if not target then return end
  if web then Core:GetModule("ChatCopy"):ShowWebAddress(target)
  elseif SetItemRef then SetItemRef(link,target,button) end
end

local function leaveLink(row,link)
  if readable(link) and (not link or link==row.tradeLink) then row.tradeLink=nil end
  if row.hotLink then Core:GetModule("Hyperlinks"):HideLinkHint(row,link) end
end

local function enterLink(row,link,text,...)
  leaveLink(row)
  if detailLink(row,link,text) then
    -- A native link still owns the click when hint geometry is unavailable.
    row.tradeLink=link
    Core:GetModule("Hyperlinks"):ShowLinkHint(row,link,text,row.pitch,...)
  end
end

local function compareHint(b)
  if not b.longLabel then return dismiss(b) end
  GameTooltip:SetOwner(b,"ANCHOR_TOP")
  GameTooltip:AddLine(b.longLabel,1,1,1,true)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end

local function detailPost(v,i,p,width,y)
  -- Inset the entire post before measuring. Its right edge stays aligned
  -- with the board, including when the message wraps or actions stack.
  local indent=width<390 and 12 or 20
  width=width-indent
  local r=v.posts[i]
  if not r then
    r=CreateFrame("Button",nil,v.child)
    guard(r,r,whisper)
    local function tip(b)
      if not valid(r.seller,r.post) then return dismiss(b) end
      GameTooltip:SetOwner(b,"ANCHOR_TOP")
      GameTooltip:AddLine(b:GetText().." · "..r.seller.name,1,1,1,true)
      if b==r.whisper and InCombatLockdown() then
        GameTooltip:AddLine(L("Whisper is unavailable in combat."),.94,.74,.46,true)
      end
      Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
      GameTooltip:Show()
    end
    r.whisper=accentLink(r,"Whisper",nil,tip)
    r.whisper:SetScript("OnEnable",function(b)b:SetAlpha(1)end)
    r.whisper:SetScript("OnDisable",function(b)b:SetAlpha(.35)end)
    r.whisper.actionTooltip=tip
    guard(r.whisper,r,whisper)
    if i==1 then
      r.hide=accentLink(r,"Hide",nil,tip)
      v.hide=r.hide
      r.hide.actionTooltip=tip
      guard(r.hide,r,function(row)T:HideTradeSeller(row.seller,row.post)end)
    end
    v.posts[i]=r
    r.items={}
    r.meta,r.pitch=label(r),label(r)
    r.pitch:SetWordWrap(true)
    r.pitch:SetJustifyV("TOP")
    if r.pitch.SetNonSpaceWrap then r.pitch:SetNonSpaceWrap(true) end
    r.meta:SetTextColor(.68,.74,.81)
    local line=r:CreateTexture(nil,"BORDER")
    line:SetPoint("BOTTOMLEFT",8,0);line:SetPoint("BOTTOMRIGHT",-5,0)
    line:SetHeight(1);line:SetColorTexture(.95,.74,.53,.24)
    local edge=r:CreateTexture(nil,"BORDER")
    edge:SetPoint("TOPLEFT",r,"TOPLEFT",-6,0)
    edge:SetPoint("BOTTOMLEFT",r,"BOTTOMLEFT",-6,0)
    edge:SetWidth(1);edge:SetColorTexture(.9,.65,.34,.64)
    local tick=r:CreateTexture(nil,"BORDER")
    tick:SetPoint("LEFT",r.meta,"LEFT",-13,0)
    tick:SetSize(8,1);tick:SetColorTexture(.9,.65,.34,.68)
    local wash=r:CreateTexture(nil,"BACKGROUND")
    wash:SetAllPoints();wash:SetColorTexture(.55,.34,.08,.037)
    wm:BindTextFeedback(r,r.meta)
    r:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    r:GetHighlightTexture():SetVertexColor(1,.77,.41,.07)
    r.pitch:SetTextColor(.94,.95,.97)
    if r.SetHyperlinksEnabled then
      r:SetHyperlinksEnabled(true)
      r:SetScript("OnHyperlinkClick",activate)
      r:SetScript("OnHyperlinkEnter",enterLink)
      r:SetScript("OnHyperlinkLeave",leaveLink)
      r:HookScript("OnHide",function(row) leaveLink(row) end)
      r:HookScript("OnDisable",leaveLink)
    end
  end
  if r.post~=p or r.pitch:GetWidth()~=width-10 then leaveLink(r) end
  if r.post~=p then
    wm:ClearTextFeedback(r)
    releasePresses(r)
  end
  r.seller,r.post=v.detail,p
  wm:ApplyMemberFont(r.meta,v.metaSize)
  font(r.pitch,v.size)
  if r.hotLink then Core:GetModule("Hyperlinks"):RefreshLinkHint(r) end
  r.whisper:SetEnabled(T:CanWhisperTradeSeller(r.seller,p))
  local w=math.min(width-11,linkWidth(r.whisper))
  local x=width-3
  if r.hide then
    wm:SetTextActionLabel(r.hide,r.seller.hidden and L("Restore") or L("Hide"),r.hide.actionTooltip)
    local hide=math.min(width-11,actionWidth(r.hide))
    r.hide:GetFontString():SetTextColor(.7,.75,.81);wm:RefreshTextFeedback(r.hide)
    x=x-hide
    box(r.hide,r,x,1,hide,v.control)
    x=x-4
  end
  local top=v.postHeading
  r.meta:SetText(age(p))
  local stacked=x-w-14<measure(r.meta)
  local extra=r.hide and x-w<8 and v.control+3 or 0
  box(r.whisper,r,stacked and 8 or x-w,1+extra,w,v.control)
  top=top+extra
  box(r.meta,r,8,stacked and top or 1,stacked and width-12 or x-w-14,top-extra-3)
  if stacked then top=top+v.metaSize+7 end
  detailMeta(r)
  r.pitch:ClearAllPoints()
  r.pitchTop=top
  r.pitch:SetPoint("TOPLEFT",r,"TOPLEFT",8,-top)
  r.pitch:SetWidth(width-10)
  r.pitch:SetHeight(0)
  r.pitch:SetText(Core:GetModule("TextProcessing"):DecorateWebLinks(pitch(p)))
  local height=math.max(v.size+4,math.ceil(r.pitch:GetStringHeight())+3)
  r.pitch:SetHeight(height)
  local bottom=height+top+3
  local used,seen=0,{}
  for _,item in ipairs(p.items)do
    if not seen[item.id] then
      seen[item.id]=true
      used=used+1
      local b=r.items[used]
      if not b then
        b=accentLink(r,"Compare",nil,compareHint)
        r.items[used]=b
        b.watch=watchButton(r)
        guard(b,r,function()compare(v,b.item)end)
      end
      b.item,b.itemID=item,item.id
      local title=L("Compare %s",item.label)
      b:SetText(title)
      local wanted=linkWidth(b)
      local w=math.min(width-36,wanted)
      box(b,r,8,bottom,w,v.control)
      b.longLabel=wanted>w and title or nil
      if b.longLabel then wm:FitPlainLabel(b:GetFontString(),title,math.max(1,w-7)) end
      box(b.watch,r,w+11,bottom,24,v.control)
      showWatch(b.watch,item)
      b:Show()
      wm:RefreshOwnedTooltip(b,compareHint)
      bottom=bottom+v.control+3
    end
  end
  for j=used+1,#r.items do retireItem(r.items[j]) end
  box(r,v.child,indent,y,width,bottom+4)
  r:Show()
  return y+bottom+4
end

local function refresh(v,board,now,oldHeight)
  local scope=v.scope
  local hidden=scope=="hidden"
  local custom=hidden or scope=="watched" or scope=="guild"
  local limit=T:TradeAgeLimit()
  local function accepts(seller,post)
    if now-post.last>=limit then return false end
    if hidden then return seller.hidden end
    if scope=="watched" then return post.offer and T:TradeItemMatches(post) end
    if scope=="guild" then return post.offer and T:IsGuildSeller(seller) end
    -- Compare opens All with an origin. Manual searches and Other still
    -- include someone asking about the item, below any actual offers.
    if v.origin and scope=="all" then return post.offer end
    return true
  end
  local rows=board:Rows(v.query,custom and "all" or scope,v.itemID,now,hidden,accepts)
  -- Stay pinned to the top at rest, including during hover. Once the user
  -- scrolls away, preserve the top post and the fraction already scrolled.
  local y=v.restore or v.scroll:GetVerticalScroll()
  local gap=v.gap
  local adjusted=not v.reset and gap and gap.adjusted==y
  if adjusted then y=gap.before end
  local inside=gap and y>=gap.top and y<gap.top+gap.height
  local depth=inside and y-gap.top
  y=listY(v,y)
  if inside then y=gap.top-oldHeight end
  v.restore=y
  local selected
  if v.detail and valid(v.detail,v.match) then
    for i,row in ipairs(rows) do
      if row.seller==v.detail then selected=i;break end
    end
  end
  if not selected then v.detail,v.match,v.order=nil,nil,nil end
  v.gap=selected and {index=selected,reveal=v.reveal or adjusted}
  if inside and selected then
    if not v.reveal then v.gap.depth=depth end
    v.restore=(selected-1)*oldHeight
  elseif not v.reset and y>0 and #v.list>0 and #rows>0 then
    local first=math.min(#v.list,math.floor(y/oldHeight)+1)
    local positions={}
    for i,row in ipairs(rows) do positions[row.post]=i end
    local index
    for i=first,#v.list do
      index=positions[v.list[i].post]
      if index then break end
    end
    if not index then
      for i=first-1,1,-1 do
        index=positions[v.list[i].post]
        if index then break end
      end
    end
    if index then v.restore=(index-1)*oldHeight+y%oldHeight end
  end
  v.list,v.reset=rows,nil
end

local function releaseView(v)
  leaveSearch(v.search)
  if v.pending then v.pending.changed,v.pending.arrivals=nil,nil end
  if v.ticker and v.ticker.Cancel then v.ticker:Cancel() end
  v.pending,v.ticker,v.detail,v.match,v.order=nil,nil,nil,nil,nil
  v.list,v.nextExpiry,v.counts={},nil,{}
  for _,r in ipairs(v.rows) do retire(r) end
  for _,r in ipairs(v.posts) do retire(r) end
end
local function suspend(v)
  if v.wake then return end
  T:ParkTradeInput(true)
  v.suspendGeneration=(v.suspendGeneration or 0)+1
  v.wake=true
  v.search:ClearFocus()
  if v.detail or v.scroll:GetVerticalScroll()>0 then
    local mark={ids=remember(v.list),offset=v.scroll:GetVerticalScroll()}
    if v.detail then
      mark.selection=v.match and v.match.id or false
      mark.order={}
      for i,p in ipairs(v.order or {}) do mark.order[i]=p.id end
    end
    v.bookmark=mark
  end
  releaseView(v)
end
local function resume(v)
  local mark=v.bookmark
  v.wake,v.bookmark=nil,nil
  if not mark then return end
  local r=recall(v,mark.ids,mark.selection)
  v.restore=mark.offset
  if mark.selection~=nil then
    v.detail,v.match=r and r.seller,r and r.post
    if v.match then
      v.order={}
      local byID={}
      for _,p in ipairs(v.detail.posts) do byID[p.id]=p end
      for _,id in ipairs(mark.order) do
        if byID[id] then v.order[#v.order+1]=byID[id] end
      end
    end
  end
end
local function create(parent)
  local v=CreateFrame("Frame",nil,parent)
  v.rows,v.list,v.scope,v.query={},{},"all",""
  v:SetClipsChildren(true)
  local scroll=CreateFrame("ScrollFrame",nil,v)
  v.scroll=scroll
  scroll:SetClipsChildren(true)
  v.child=CreateFrame("Frame",nil,scroll)
  scroll:SetScrollChild(v.child)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel",function(_,delta)
    local step=v.detail and math.min(v.rowHeight,math.max(1,scroll:GetHeight()-v.size-4)) or v.rowHeight
    offset(v,scroll:GetVerticalScroll()-delta*step)
    render(v)
  end)
  scroll.afterRailScroll=function()render(v)end
  v.search=CreateFrame("EditBox",nil,v)
  v.search:SetAutoFocus(false)
  v.search:SetMaxLetters(512)
  v.posts={};controls(v)
  v.search:SetScript("OnEscapePressed",function(b)b:ClearFocus()end)
  v.search:SetScript("OnEnterPressed",function(b)b:ClearFocus()end)
  v:SetScript("OnHide",suspend)
  -- UIParent can return without an Open or a room layout. Drop a pending
  -- paint at hide and rebuild from live records once when actually visible.
  v:SetScript("OnShow",function()
    if v.wake and T.tradeView==v and v:IsVisible() and T:IsTradeOpen() and not T.room.minimized then
      T:LayoutTradeBoard()
    end
  end)
  return v
end

local function emptyNotice(self,v)
  local search=v.query~="" or v.itemID
  if v.scope=="sell" or v.scope=="buy" then
    local sell=v.scope=="sell"
    if search then
      return sell and "No sellers match this search." or "No buyers match this search.", "No matches."
    elseif self.shortTradeAge then
      if sell then return "No sellers in the last 5 minutes.", "No sellers in 5m." end
      return "No buyers in the last 5 minutes.", "No buyers in 5m."
    end
    if sell then return "No recent sellers. Try All.", "No recent sellers." end
    return "No recent buyers. Try All.", "No recent buyers."
  end
  if search or v.scope~="all" then return "No offers match these filters.", "No matches." end
  local status=self:TradeChannelStatus()
  if status=="away" then return "You’re outside the Trade channel.", "Not in Trade." end
  if status=="joined" then return "Waiting for Trade offers.", "Waiting for offers." end
  return "No recent offers. New posts will appear here when you receive Trade in General.", "No recent Trade offers."
end

function T:LayoutTradeBoard()
  local parent=self.room.hubContent
  local v=self.tradeView or create(parent)
  self.tradeView=v
  local pad=wm:BodyPadding()
  local top=self.room:HeaderHeight()+pad
  local w,h=parent:GetWidth(),parent:GetHeight()-top-pad
  h=h-self:LayoutTradeInput(w,pad)
  box(v,parent,0,top,w,h)
  if not v:IsVisible() then suspend(v);return end
  if v.wake then resume(v) end
  v.member,v.size=wm:MemberListSize(),Core.db.profile.messageFontSize or 13
  local minimum=v.member+v.size+11
  v.rowHeight=v.rowHeight or minimum
  v.metaSize=math.max(wm:MemberDetailSize(),math.ceil(math.min(v.member,v.size)*.90))
  local now,board=GetTime(),self:GetBoard()
  refresh(v,board,now,v.rowHeight)
  -- Count distinct advertisers for each item across all categories once per
  -- layout. Wheel and rail movement only bind visible rows.
  local lastSeller={}
  v.counts={}
  v.nextExpiry=nil
  local lifetime,limit=board.Lifetime and board:Lifetime(),self:TradeAgeLimit()
  for _,seller in pairs(board.sellers or {}) do
    for _,post in ipairs(seller.posts) do
      if lifetime then v.nextExpiry=math.min(v.nextExpiry or math.huge,post.last+lifetime) end
      if not seller.hidden and now-post.last<limit then
        if self.shortTradeAge then v.nextExpiry=math.min(v.nextExpiry or math.huge,post.last+limit) end
        if post.offer then
          for _,item in ipairs(post.items) do
            if lastSeller[item.id]~=seller then
              v.counts[item.id]=(v.counts[item.id] or 0)+1
              lastSeller[item.id]=seller
            end
          end
        end
      end
    end
  end
  -- Use compact toolbar insets before sacrificing any reading space.
  -- Only the exceptional short view borrows from the lower margin. Keep
  -- the full text inset on both sides and the room's actual size intact.
  local inset=math.min(pad,wm:HeaderTitleInset())
  v.control=math.max(24,wm:WindowTitleSize()+6,v.size+6)
  -- Opening a seller needs room for the name, actions and first line of
  -- the offer. Compact the filters before clipping the selected heading.
  v.postHeading=math.max(v.metaSize+11,v.control+4)
  local opening=minimum+(v.detail and v.postHeading+v.size+4 or 0)
  local upper=math.max(0,pad-3)
  local lower=math.max(0,pad-5)
  local strip=toolbar(v,inset,w,board:HiddenCount(),h+upper+lower-opening)
  box(v.rule,v,inset,strip-3,w-2*inset,1)
  local needed=strip+opening
  if h<needed then
    local above=math.min(upper,needed-h)
    local below=math.min(lower,needed-h-above)
    top,h=top-above,h+above+below
    box(v,parent,0,top,w,h)
  end
  local available=h-strip
  -- Fit whole offers at rest. Share spare pixels between rows instead
  -- of leaving the beginning of a name against the lower border.
  local slots=math.floor(available/minimum)
  local step=slots>0 and math.min(minimum+8,math.floor(available/slots)) or minimum
  -- A tall font can leave a strip larger than the usual rounding error.
  -- Clip the list to whole rows, but let expanded posts use every line.
  local fitted=slots*step
  if slots>0 and (not v.detail or fitted>=opening and available-fitted<=12) then available=fitted end
  if v.restore and step~=v.rowHeight then v.restore=v.restore/v.rowHeight*step end
  v.rowHeight,v.rowInset=step,math.floor((step-minimum)/2)
  box(v.scroll,v,pad,strip,w-pad,available)
  local width=math.max(1,w-pad-wm:ScrollRightInset(pad))
  local total,used=#v.list*v.rowHeight,0
  if v.detail then
    -- Keep the selected pitch first. Append later offers below the text
    -- being read instead of inserting them under the pointer.
    local remaining,order={},{}
    for _,p in ipairs(v.detail.posts) do remaining[p]=true end
    for _,p in ipairs(v.order) do
      if remaining[p] then order[#order+1]=p;remaining[p]=nil end
    end
    for _,p in ipairs(v.detail.posts) do if remaining[p] then order[#order+1]=p end end
    v.order=order
    local gap=v.gap
    gap.top=gap.index*v.rowHeight
    local bottom=gap.top
    for i,p in ipairs(order) do bottom=detailPost(v,i,p,width,bottom) end
    gap.height=bottom-gap.top
    total=total+gap.height
    if gap.depth then v.restore=gap.top+math.min(gap.depth,gap.height-1)
    elseif v.restore>=gap.top then v.restore=v.restore+gap.height
    elseif gap.reveal then
      local show=math.min(v.posts[1].pitchTop+v.size+4,available-18)
      local adjust=gap.top+show-available
      if adjust>v.restore then
        gap.before,gap.adjusted=v.restore,adjust
        v.restore=adjust
      end
    end
    used=#order
  end
  for i=used+1,#v.posts do retire(v.posts[i]) end
  v.empty:SetShown(total==0)
  if total==0 then
    -- A complete offer can fit where the longer channel hint cannot.
    -- Measure after wrapping and try the full text again on each resize.
    local full,short=emptyNotice(self,v)
    font(v.empty,v.size)
    box(v.empty,v,pad,strip,w-2*pad,h-strip)
    v.empty:SetText(L(full))
    if v.empty:GetStringHeight()+4>h-strip or v.empty.IsTruncated and v.empty:IsTruncated() then
      v.empty:SetText(L(short))
    end
  end
  v.child:SetSize(width,math.max(1,total))
  if v.scroll.UpdateScrollChildRect then v.scroll:UpdateScrollChildRect() end
  offset(v,v.restore or v.scroll:GetVerticalScroll())
  v.restore=nil
  render(v)
  if v:IsVisible() and total>0 and not v.ticker then
    v.ticker=C_Timer.NewTicker(15,function()
      if v:IsVisible() then T:LayoutTradeBoard() end
    end)
  elseif total==0 and v.ticker then
    if v.ticker.Cancel then v.ticker:Cancel() end
    v.ticker=nil
  end
end

function T:FocusTradeSearch()
  local v=self.tradeView
  if not v or not v:IsVisible() then return end
  v.search:SetFocus()
end
function T:TradeBoardChanged(seller,post,kind,previous)
  if self.ObserveTradeUnread then self:ObserveTradeUnread(seller,post,kind) end
  local v=self.tradeView
  if not v or not v:IsVisible() then return end
  -- Only confirmed repeats leave ordering, membership and search untouched.
  -- Any new terms or invalidation in the same batch win over this shortcut.
  local repeatPost=kind=="repeat" and seller and post
    and (not self.shortTradeAge or previous and post.last-previous<self:TradeAgeLimit())
  local token=v.pending or {changed={}}
  if not repeatPost then token.changed=nil
  elseif token.changed then token.changed[post]=true end
  if (kind=="new" or kind=="distinct") and post and post.offer and post.id and not seller.hidden
    and v.scroll:GetVerticalScroll()==0 then
    token.arrivals=token.arrivals or {}
    token.arrivals[post.id]=true
  end
  if v.pending then return end
  v.pending=token
  C_Timer.After(.1,function()
    if token~=v.pending then return end
    v.pending=nil
    if not v:IsVisible() then return end
    if not token.changed or not v.nextExpiry or GetTime()>=v.nextExpiry then
      v.arrivals=v.scroll:GetVerticalScroll()==0 and token.arrivals or nil
      T:LayoutTradeBoard()
      v.arrivals=nil
      return
    end
    for _,r in ipairs(v.rows) do
      if r:IsShown() and token.changed[r.post] then rowLabels(r,v) end
    end
    for _,r in ipairs(v.posts) do
      if r:IsShown() and token.changed[r.post] then detailMeta(r) end
    end
  end)
end

-- Disable/profile changes retire every pooled reference, including a pending press.
function T:ResetTradeView()
  local v=self.tradeView
  if not v then return end
  v.search:ClearFocus()
  setSearch(v,"")
  releaseView(v)
  v.itemID,v.gap,v.restore=nil,nil,nil
  v.query,v.scope,v.reset="","all",nil
  v.origin,v.bookmark,v.wake=nil,nil,nil
  offset(v,0)
end
