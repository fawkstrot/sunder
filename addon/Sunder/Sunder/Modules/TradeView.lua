-- One result per advertiser. Freeze the ordering (not the underlying records)
-- while reading, and revalidate both records on every activation.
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
local function accentLink(parent,text,run)
  local b=CreateFrame("Button",nil,parent)
  b:SetNormalFontObject("SunderWindowTitleFont")
  b:SetText(L(text))
  if run then b:SetScript("OnClick",run) end
  b:SetScript("OnEnter",function() b:GetFontString():SetTextColor(1,.94,.76) end)
  b:SetScript("OnLeave",function() b:GetFontString():SetTextColor(.94,.74,.46) end)
  return b
end
local function linkWidth(b)
  local width=actionWidth(b)
  b:GetFontString():SetTextColor(.94,.74,.46)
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
  if GameTooltip.IsOwned and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
end
local unavailable={}
local function valid(s,p)
  if not s or s==unavailable or T:GetBoard():Seller(s.key,GetTime())~=s then return false end
  if not p then return true end
  for _,candidate in ipairs(s.posts) do if candidate==p then return true end end
  return false
end
local function guard(button,row,run)
  button:SetScript("OnMouseDown",function(b)
    b.held=row.post and (row.post.id or row.post) or false
  end)
  button:SetScript("OnClick",function(b)
    local held=b.held
    b.held=nil
    if b:IsVisible() and row.post and (held==nil or held==(row.post.id or row.post)) and valid(row.seller,row.post) then
      run(row)
    end
  end)
end

local function release(b)
  if b.held~=nil then b.held=false end
end
local function retireItem(b)
  b:Hide()
  release(b)
  b.item=nil
  b:SetText("")
end
local function retire(r)
  if not r.post then return end
  r:Hide()
  release(r)
  r.seller,r.post=nil,nil
  r.pitch:SetText("");r.meta:SetText("")
  if r.name then r.name:SetText("");release(r.compare) end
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
local function info(s,p,detail,compact)
  local tags=p.tags
  local tag=tags.sell and L("WTS") or tags.buy and L("WTB") or tags.service and L("Service")
  local hint=(not compact and tag and tag.."  ·  " or "")..age(p)
  if p.count>1 then hint=hint..L("  ·  ×%d",p.count) end
  if not detail and #s.posts>1 then hint=hint..L("  ·  %d posts",#s.posts) end
  return hint
end
local compare
local function result(v,i)
  local r=v.rows[i]
  if r then return r end
  r=CreateFrame("Button",nil,v.child)
  v.rows[i]=r
  r.name,r.meta,r.pitch=label(r),label(r,"RIGHT"),label(r)
  r.name:SetTextColor(1,.83,.54)
  r.meta:SetTextColor(.68,.74,.81)
  r.pitch:SetTextColor(.93,.94,.96)
  r:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  r:GetHighlightTexture():SetVertexColor(1,.83,.5,.12)
  r.rule=r:CreateTexture(nil,"BACKGROUND")
  r.rule:SetColorTexture(.8,.83,.9,.13)
  r:SetScript("OnEnter",function()
    if not valid(r.seller,r.post) then return end
    GameTooltip:SetOwner(r,"ANCHOR_RIGHT")
    GameTooltip:AddLine(r.seller.name,1,.83,.54,true)
    GameTooltip:AddLine(pitch(r.post),.94,.95,.97,true)
    GameTooltip:AddLine(info(r.seller,r.post),.72,.76,.85,true)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave",dismiss)
  r:SetScript("OnHide",dismiss)
  r.compare=accentLink(r,"Compare")
  guard(r.compare,r,function(row)compare(v,row.post.items[1])end)
  guard(r,r,function(row)
    v.detail,v.match,v.saved=row.seller,row.post,v.scroll:GetVerticalScroll()
    v.order={row.post}
    v.search:ClearFocus()
    offset(v,0)
    T:LayoutTradeBoard()
  end)
  return r
end
local function rowLabels(r,member)
  -- A new digit can change the space left for the name.
  local content,s,p=r.content,r.seller,r.post
  r.name:SetText(s.name)
  r.meta:SetText(info(s,p))
  if measure(r.meta)+measure(r.name)+32>content then r.meta:SetText(info(s,p,false,true)) end
  -- Keep a complete count or age. The hover and detail retain every term.
  if measure(r.meta)+4>content*.50 then r.meta:SetText(p.count>1 and L("×%d",p.count) or age(p)) end
  local right=math.min(content*.5,measure(r.meta)+4)
  box(r.name,r,3,r.inset+2,content-right-16,member+3)
  box(r.meta,r,content-right-3,r.inset+2,right,member+3)
  wm:FitPlainLabel(r.name,s.name,r.name:GetWidth())
  if measure(r.meta)>right then r.meta:SetText("") end
end
local function render(v)
  local y=v.scroll:GetVerticalScroll()
  local h=v.rowHeight
  local first=math.floor(y/h)+1
  local last=math.min(#v.list,math.ceil((y+v.scroll:GetHeight())/h))
  local width=v.child:GetWidth()
  local used=0
  if not v.detail then
    for index=first,last do
      used=used+1
      local row=v.list[index]
      local r=result(v,used)
      local s,p=row.seller,row.post
      if r.post~=p then dismiss(r) end
      r.seller,r.post=s,p
      box(r,v.child,0,(index-1)*h,width,h)
      wm:ApplyMemberFont(r.name)
      wm:ApplyMemberFont(r.meta,v.metaSize)
      font(r.pitch,v.size)
      local id=#p.items==1 and p.items[1].id
      local direct=id and id~=v.itemID and (v.counts[id] or 0)>1
      local link=direct and linkWidth(r.compare) or 0
      direct=direct and width-link>=math.max(286,v.member*18)
      r.compare:SetShown(not not direct)
      if direct then box(r.compare,r,width-link-1,0,link,h-1) end
      local content=width-(direct and link+6 or 0)
      r.content,r.inset=content,v.rowInset
      rowLabels(r,v.member)
      box(r.pitch,r,3,v.rowInset+v.member+5,content-6,v.size+3)
      box(r.rule,r,3,h-1,width-6,1)
      r.pitch:SetText(pitch(p,true))
      if p.text and measure(r.pitch)>content-6 then
        wm:FitPlainLabel(r.pitch,p.text,content-6)
      end
      r:Show()
    end
  end
  for i=used+1,#v.rows do
    retire(v.rows[i])
  end
  wm:UpdateListScrollIndicator(v.scroll,v.child,v:IsVisible())
end
local scopes={{"all","All"},{"sell","Selling"},{"buy","Buying"},{"service","Services"},{"other","Other"},{"hidden","Hidden"}}
local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end
local function change(v,query,scope,itemID)
  v.detail,v.match,v.saved,v.buffered,v.order=nil,nil,nil,nil,nil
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
local function recall(v,ids)
  local wanted={}
  for i,id in ipairs(ids) do wanted[id]=i end
  local rows={}
  for _,s in pairs(T:GetBoard().sellers) do
    for _,p in ipairs(s.posts) do
      local i=wanted[p.id]
      if i then
        rows[i]={seller=s,post=p}
      end
    end
  end
  -- Let refresh subtract missing rows above the reader's anchor.
  for i=1,#ids do rows[i]=rows[i] or {} end
  v.list=rows
  return wanted
end
compare=function(v,item)
  if not v.origin then
    v.origin={scope=v.scope,query=v.query,offset=v.saved or v.scroll:GetVerticalScroll(),
      itemID=v.itemID,text=v.programmatic or v.query,ids=remember(v.list),step=v.rowHeight}
  end
  setSearch(v,item.label)
  change(v,"","all",item.id)
end
local function back(v)
  if not v.detail and v.origin then
    local from=v.origin
    v.scope,v.query,v.restore,v.rowHeight=from.scope,from.query,from.offset,from.step
    recall(v,from.ids)
    v.origin,v.itemID,v.buffered=nil,from.itemID,nil
    setSearch(v,from.text)
    T:LayoutTradeBoard()
    return
  end
  v.detail,v.match,v.order=nil,nil,nil
  v.restore=v.saved
  v.saved=nil
  T:LayoutTradeBoard()
end
local function controls(v)
  v.empty=label(v,"CENTER")
  v.empty:SetWordWrap(true)
  v.empty:SetTextColor(.76,.8,.85)
  v.rule=v:CreateTexture(nil,"BACKGROUND")
  v.rule:SetColorTexture(.78,.57,.31,.42)
  local search=v.search
  search:SetFontObject("SunderChatDockFont")
  search.fill=search:CreateTexture(nil,"BACKGROUND")
  search.fill:SetAllPoints()
  search.fill:SetColorTexture(.045,.052,.07,.68)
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
  v.new=action(v,"New offers",function()change(v,v.query,v.scope,v.itemID)end,true)
  v.filters={}
  for _,entry in ipairs(scopes) do
    local scope=entry[1]
    local b=action(v,entry[2],function()
      if scope=="hidden" then setSearch(v,"");change(v,"",scope)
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
  v.who=label(v,"CENTER")
  v.who:SetTextColor(1,.83,.54)
  v.hide=action(v,"Hide")
  v.whisper=action(v,"Whisper")
  v.whisper:RegisterEvent("PLAYER_REGEN_DISABLED")
  v.whisper:RegisterEvent("PLAYER_REGEN_ENABLED")
  v.whisper:SetScript("OnEvent",function(button)
    if button:IsVisible() then button:SetEnabled(not InCombatLockdown() and valid(v.detail,v.match)) end
  end)
  local function contactTip(b)
    if not valid(v.detail,v.match) then return end
    GameTooltip:SetOwner(b,"ANCHOR_TOP")
    GameTooltip:AddLine(b:GetText().." · "..v.detail.name,1,1,1,true)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end
  v.whisper:SetScript("OnEnter",contactTip)
  v.whisper:SetScript("OnHide",dismiss)
  v.hide:SetScript("OnEnter",contactTip)
  v.hide:SetScript("OnHide",dismiss)
  guard(v.hide,v,function()
    T:GetBoard():SetHidden(v.detail.key,not v.detail.hidden)
    local guild=Core:GetModule("GuildChat",true)
    if guild and guild.MemberActivityChanged then guild:MemberActivityChanged() end
    back(v)
  end)
  guard(v.whisper,v,function()
    if InCombatLockdown() then return end
    local target=v.detail.name
    Core:GetModule("Whispers"):OpenSavedFavorite({key=target:lower(),target=target})
  end)
end

local function toolbar(v,pad,w,hidden,roomForBar)
  local s=v.detail
  local width=w-pad*2
  local reading=s~=nil
  v.seller,v.post=s,v.match
  v.back:SetShown(reading or v.origin~=nil)
  v.hide:SetShown(reading and s~=unavailable)
  v.whisper:SetShown(reading and s~=unavailable)
  v.search:SetShown(not reading)
  v.new:SetShown(not reading and v.buffered~=nil)
  v.clear:SetShown(not reading and (v.itemID~=nil or v.query~="" or v.scope~="all"))
  v.who:SetShown(reading and s~=unavailable)
  if not reading or s==unavailable then v.who:SetText("") end
  local bar=math.max(24,wm:WindowTitleSize()+6,not reading and v.size+6 or 0)
  v.control=bar
  local filters=0
  for _,entry in ipairs(scopes) do
    local b=v.filters[entry[1]]
    b.available=not reading and (entry[1]~="hidden" or hidden>0 or v.scope=="hidden")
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
  if reading then
    v.more:Hide()
    if s==unavailable then return bar+5 end
    v.hide:SetText(s.hidden and L("Restore") or L("Hide"))
    v.whisper:SetEnabled(not InCombatLockdown())
    wm:ApplyMemberFont(v.who)
    v.who:SetText(s.name)
    local hide=actionWidth(v.hide)
    local whisper=actionWidth(v.whisper)
    local right=hide+whisper+8
    local line=math.max(bar,v.member+4)
    local narrow=width-left-right<math.max(128,measure(v.who)+10)
      and (bar+line+5<=roomForBar or width-left-right<80)
    local shift=narrow and 0 or math.floor((line-bar)/2)
    box(v.back,v,pad,shift,left-4,bar)
    box(v.hide,v,w-pad-hide,shift,hide,bar)
    box(v.whisper,v,w-pad-right+4,shift,whisper,bar)
    box(v.who,v,narrow and pad or pad+left,narrow and bar or 0,narrow and width or width-left-right,line)
    wm:FitPlainLabel(v.who,s.name,v.who:GetWidth())
    return (narrow and bar+line or line)+5
  end
  font(v.search,v.size)
  font(v.search.hint,v.size)
  if v.new:IsShown() then
    v.new:SetText(L("%d new",v.buffered))
    wm:StyleFilterButton(v.new,true,false,Core:GetModule("Whispers"):InterfaceAccent())
  end
  local clear=v.clear:IsShown() and linkWidth(v.clear)+3 or 0
  local cue=v.new:IsShown() and actionWidth(v.new)+3 or 0
  local space=width-left-clear-cue
  local stack=space<filters+math.max(140,v.size*10)
  local short=roomForBar<bar*2+6
  local compact=filters>width or space<math.max(100,v.size*7) or (short and stack)
  local lowerCue=false
  v.more:SetShown(compact)
  if compact then
    v.more:SetText(L("%s…",v.filters[v.scope]:GetText()))
    filters=actionWidth(v.more)
    stack=space<filters+(short and 82 or math.max(110,v.size*7))
    lowerCue=stack and cue>0 and space<math.max(100,v.size*7)
    if lowerCue then space=space+cue end
  end
  local searchWidth=space-(stack and 0 or filters+6)
  box(v.search,v,pad+left,0,searchWidth,bar)
  box(v.search.hint,v.search,6,0,searchWidth-12,bar)
  v.search.hint:SetText(L("Search offers or paste an item"))
  if measure(v.search.hint)>searchWidth-12 then v.search.hint:SetText(L("Search offers")) end
  if measure(v.search.hint)>searchWidth-12 then v.search.hint:SetText(L("Search")) end
  v.search.hint:SetShown(v.query=="" and not v.itemID)
  local x=pad+left+searchWidth+3
  if clear>0 then box(v.clear,v,x,0,clear-3,bar);x=x+clear end
  local y=stack and bar+1 or 0
  if cue>0 then box(v.new,v,lowerCue and w-pad-cue+3 or x,lowerCue and y or 0,cue-3,bar) end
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

local function activate(row,link,text,button)
  if not readable(link) or not readable(text) or not readable(button) or button~="LeftButton" or
    type(link)~="string" or type(text)~="string" or not row:IsVisible() or not valid(row.seller,row.post) then return end
  local display=row.pitch:GetText()
  if link:sub(1,10)=="sunderweb:" then
    local url=Core:GetModule("TextProcessing"):WebAddressFromLink(link,text)
    if url and display:find("|H"..link.."|h"..url.."|h",1,true) then Core:GetModule("ChatCopy"):ShowWebAddress(url) end
  elseif SetItemRef and (link:match("^item:") or link:match("^spell:") or link:match("^enchant:")) then
    -- Require a complete, unescaped link from this validated post.
    for payload,title in row.post.display:gsub("||",""):gmatch("|H([^|]+)|h(%[[^|]+%])|h") do
      local markup="|H"..payload.."|h"..title.."|h"
      if payload==link and (text==title or text==markup) then SetItemRef(link,markup,button);return end
    end
  end
end

local function detailPost(v,i,p,width,y)
  local r=v.posts[i]
  if not r then
    r=CreateFrame("Frame",nil,v.child)
    v.posts[i]=r
    r.items={}
    r.meta,r.pitch=label(r),label(r)
    r.pitch:SetWordWrap(true)
    r.pitch:SetJustifyV("TOP")
    if r.pitch.SetNonSpaceWrap then r.pitch:SetNonSpaceWrap(true) end
    r.meta:SetTextColor(.97,.79,.52)
    r.pitch:SetTextColor(.94,.95,.97)
    if r.SetHyperlinksEnabled then
      r:SetHyperlinksEnabled(true)
      r:SetScript("OnHyperlinkClick",activate)
    end
  end
  r.seller,r.post=v.detail,p
  wm:ApplyMemberFont(r.meta,v.metaSize)
  font(r.pitch,v.size)
  r.meta:SetText(info(v.detail,p,true))
  local top=v.metaSize+11
  box(r.meta,r,2,2,width-4,top-5)
  r.pitch:ClearAllPoints()
  r.pitch:SetPoint("TOPLEFT",r,"TOPLEFT",2,-top)
  r.pitch:SetWidth(width-4)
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
        b=accentLink(r,"Compare")
        r.items[used]=b
        guard(b,r,function()compare(v,b.item)end)
      end
      b.item=item
      b:SetText(L("Compare %s",item.label))
      box(b,r,2,bottom,math.min(width-4,linkWidth(b)),v.control)
      b:Show()
      bottom=bottom+v.control+3
    end
  end
  for j=used+1,#r.items do retireItem(r.items[j]) end
  box(r,v.child,0,y,width,bottom+9)
  r:Show()
  return y+bottom+9
end

local function refresh(v,board,now,oldHeight)
  local hidden=v.scope=="hidden"
  local rows=board:Rows(v.query,hidden and "all" or v.scope,v.itemID,now,hidden)
  if hidden then
    local subset={}
    for _,r in ipairs(rows) do if r.seller.hidden then subset[#subset+1]=r end end
    rows=subset
  end
  if not v.reset and #v.list>0 and (v.buffered or v.detail or v.restore or v.scroll:IsMouseOver() or v.scroll:GetVerticalScroll()>0) then
    local current,kept={},{}
    for _,row in ipairs(rows)do current[row.seller]=row.post end
    local y=v.saved or v.restore or v.scroll:GetVerticalScroll()
    local first=math.floor(y/oldHeight)+1
    for index,old in ipairs(v.list) do
      if index==first then
        -- Preserve the visible seller through expiry above the viewport
        -- and keep the same partial row when font metrics change.
        local adjust=(#kept+(y%oldHeight)/oldHeight)*v.rowHeight
        if v.detail then v.saved=adjust else v.restore=adjust end
      end
      local p=current[old.seller]
      if p and valid(old.seller,old.post) then
        kept[#kept+1]=old
        if p==old.post then current[old.seller]=nil end
      end
    end
    local count=0
    for _ in pairs(current)do count=count+1 end
    if #kept>0 then
      v.list,v.buffered=kept,count>0 and count or nil
      return
    end
  end
  v.list,v.reset,v.buffered=rows,nil,nil
end

local function releaseView(v)
  if v.pending then v.pending.changed=nil end
  if v.ticker and v.ticker.Cancel then v.ticker:Cancel() end
  v.pending,v.ticker,v.detail,v.match,v.order=nil,nil,nil,nil,nil
  v.list,v.seller,v.post,v.nextExpiry,v.counts={},nil,nil,nil,{}
  v.who:SetText("")
  release(v.whisper);release(v.hide)
  for _,r in ipairs(v.rows) do retire(r) end
  for _,r in ipairs(v.posts) do retire(r) end
end
local function suspend(v)
  if v.wake then return end
  v.wake=true
  v.search:ClearFocus()
  if v.detail or v.buffered or v.scroll:GetVerticalScroll()>0 then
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
  local indexes=recall(v,mark.ids)
  v.restore=mark.offset
  if mark.selection~=nil then
    local r=v.list[indexes[mark.selection]]
    v.detail,v.match=r and r.seller or unavailable,r and r.post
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
  v.search:SetTextInsets(6,6,0,0)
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

function T:LayoutTradeBoard()
  local parent=self.room.hubContent
  local v=self.tradeView or create(parent)
  self.tradeView=v
  local pad=wm:BodyPadding()
  local top=self.room:HeaderHeight()+pad
  local w,h=parent:GetWidth(),parent:GetHeight()-top-pad
  box(v,parent,0,top,w,h)
  if not v:IsVisible() then suspend(v);return end
  if v.wake then resume(v) end
  v.member,v.size=wm:MemberListSize(),Core.db.profile.messageFontSize or 13
  local minimum=v.member+v.size+11
  v.rowHeight=v.rowHeight or minimum
  v.metaSize=math.max(wm:MemberDetailSize(),math.ceil(math.min(v.member,v.size)*.90))
  local now,board=GetTime(),self:GetBoard()
  refresh(v,board,now,v.rowHeight)
  if v.detail and not valid(v.detail,v.match) then
    v.detail,v.match,v.order=unavailable,nil,nil
  end
  -- Count competing terms across the live, unfiltered board once per
  -- layout. Wheel and rail movement only bind visible rows.
  local lastPost={}
  v.counts={}
  v.nextExpiry=nil
  local lifetime=board.Lifetime and board:Lifetime()
  for _,seller in pairs(board.sellers or {}) do
    for _,post in ipairs(seller.posts) do
      if lifetime then v.nextExpiry=math.min(v.nextExpiry or math.huge,post.last+lifetime) end
      if not seller.hidden then
        for _,item in ipairs(post.items) do
          if lastPost[item.id]~=post then
            v.counts[item.id]=(v.counts[item.id] or 0)+1
            lastPost[item.id]=post
          end
        end
      end
    end
  end
  -- Use compact toolbar insets before sacrificing any reading space.
  -- Only the exceptional short view borrows from the lower margin. Keep
  -- the full text inset on both sides and the room's actual size intact.
  local inset=math.min(pad,wm:HeaderTitleInset())
  local firstLine=v.detail and v.metaSize+v.size+15 or minimum
  local upper=math.max(0,pad-3)
  local lower=math.max(0,pad-5)
  local strip=toolbar(v,inset,w,board:HiddenCount(),h+upper+lower-firstLine)
  box(v.rule,v,inset,strip-3,w-2*inset,1)
  local needed=strip+firstLine
  if h<needed then
    local above=math.min(upper,needed-h)
    local below=math.min(lower,needed-h-above)
    top,h=top-above,h+above+below
    box(v,parent,0,top,w,h)
  end
  local available=h-strip
  if not v.detail then
    -- Fit whole offers at rest. Share spare pixels between rows instead
    -- of leaving the beginning of a name against the lower border.
    local slots=math.floor(available/minimum)
    local step=slots>0 and math.min(minimum+8,math.floor(available/slots)) or minimum
    if slots>0 and available-slots*step<=12 then available=slots*step end
    if v.restore and step~=v.rowHeight then v.restore=v.restore/v.rowHeight*step end
    v.rowHeight,v.rowInset=step,math.floor((step-minimum)/2)
  end
  box(v.scroll,v,pad,strip,w-pad,available)
  local width=math.max(1,w-pad-wm:ScrollRightInset(pad))
  local total,used=0,0
  if v.detail==unavailable then
    v.hide:Disable()
    v.whisper:Disable()
    v.empty:SetText(L("This offer is no longer available."))
  elseif v.detail then
    v.hide:Enable()
    -- Keep the selected pitch first. Append later offers below the text
    -- being read instead of inserting them under the pointer.
    local remaining,order={},{}
    for _,p in ipairs(v.detail.posts) do remaining[p]=true end
    for _,p in ipairs(v.order) do
      if remaining[p] then order[#order+1]=p;remaining[p]=nil end
    end
    for _,p in ipairs(v.detail.posts) do if remaining[p] then order[#order+1]=p end end
    v.order=order
    for i,p in ipairs(order) do total=detailPost(v,i,p,width,total) end
    used=#order
  else
    total=#v.list*v.rowHeight
    if total==0 then
      local status=self:TradeChannelStatus()
      if v.query~="" or v.itemID or v.scope~="all" then v.empty:SetText(L("No offers match these filters."))
      elseif status=="away" then v.empty:SetText(L("You’re outside the Trade channel."))
      elseif status=="joined" then v.empty:SetText(L("Waiting for Trade offers."))
      else v.empty:SetText(L("No recent offers. New posts will appear here when you receive Trade in General.")) end
    end
  end
  for i=used+1,#v.posts do retire(v.posts[i]) end
  v.empty:SetShown(total==0)
  font(v.empty,v.size)
  box(v.empty,v,pad,strip,w-2*pad,h-strip)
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
  if v.detail then back(v) end
  v.search:SetFocus()
end
function T:TradeBoardChanged(seller,post,kind)
  local v=self.tradeView
  if not v or not v:IsVisible() then return end
  -- Only confirmed repeats leave ordering, membership and search untouched.
  -- Any new terms or invalidation in the same batch win over this shortcut.
  local repeatPost=kind=="repeat" and seller and post
  if v.pending then
    if not repeatPost then v.pending.changed=nil
    elseif v.pending.changed then v.pending.changed[post]=true end
    return
  end
  local token={changed=repeatPost and {[post]=true} or nil}
  v.pending=token
  C_Timer.After(.1,function()
    if token~=v.pending then return end
    v.pending=nil
    if not v:IsVisible() then return end
    if not token.changed or not v.nextExpiry or GetTime()>=v.nextExpiry then
      T:LayoutTradeBoard()
      return
    end
    for _,r in ipairs(v.detail and v.posts or v.rows) do
      if r:IsShown() and token.changed[r.post] then
        if v.detail then r.meta:SetText(info(r.seller,r.post,true))
        else rowLabels(r,v.member) end
      end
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
  v.itemID,v.saved,v.restore,v.buffered=nil,nil,nil,nil
  v.query,v.scope,v.reset="","all",nil
  v.origin,v.bookmark,v.wake=nil,nil,nil
  offset(v,0)
end
