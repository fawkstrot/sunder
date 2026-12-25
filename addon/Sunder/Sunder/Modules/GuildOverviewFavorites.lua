local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local wm=Core.Components.WindowManager
local function theme()return Core:GetModule("Whispers")end

local function current(row)
  local person=row.person
  if G.infoMode=="guild" and G.infoTab=="overview" and G.infoOverviewPane=="favorites"
    and row:IsVisible() and person and person.online and G.memberByName and G.memberByName[person.key]==person
    and G:IsMemberFavorite(person) then return person end
end

local function leave(row)
  wm:HideOwnedTooltip(row)
  wm:HighlightText(row.detail,false)
end

local function makeRow(list)
  local row=CreateFrame("Button",nil,list)
  row.favoriteSlot=#list.rows+1
  row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  local rule=row:CreateTexture(nil,"BORDER")
  rule:SetPoint("BOTTOMLEFT");rule:SetPoint("BOTTOMRIGHT");rule:SetHeight(1);rule:SetColorTexture(.65,.7,.75,.16)
  row.name=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  row.detail=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  for _,label in ipairs({row.name,row.detail})do
    label:SetWordWrap(false);label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE")
  end
  row:SetScript("OnEnter",function()
    local person=current(row)
    if not person then return end
    wm:HighlightText(row.detail,true)
    -- Native right-edge clamping can place a side hint on top of Whisper.
    GameTooltip:SetOwner(row,"ANCHOR_TOP")
    GameTooltip:AddLine("View member card",.95,.78,.46)
    local name=person.name:gsub("|","||")
    local detail=row.description:gsub("|","||")
    if row.name:GetText()~=name then GameTooltip:AddLine(wm:FormatPersonName(name,person),1,1,1)end
    if detail~="" and row.detail:GetText()~=detail then GameTooltip:AddLine(detail,.73,.78,.82,true)end
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  row:SetScript("OnLeave",leave)
  row:SetScript("OnMouseDown",function()row.pressed=row.person end)
  row:SetScript("OnClick",function()
    local person,pressed=current(row),row.pressed
    row.pressed=nil
    if person and (pressed==nil or pressed==person)then G:ShowMemberCard(person,row)end
  end)
  row.whisper=theme():IconButton(row,"whispers",function()
    return InCombatLockdown() and "Unavailable in combat" or "Whisper "..(row.person and row.person.name:gsub("|","||") or "")
  end,function()
    local person=current(row)
    if person then G:OpenWhisper(person)end
  end)
  row.whisper.windowSource=function()return row.person end
  row.whisper:SetPoint("RIGHT");row.whisper:SetSize(24,24);row.whisper.icon:SetSize(13,13)
  row:SetScript("OnHide",leave)
  return row
end

local function cancel(row)
  -- Keep a cancelled press distinct from a fresh keyboard or scripted click.
  if row.pressed then row.pressed=false end
  if row.whisper.pressedSource then row.whisper.pressedSource=true end
end

local function retire(row)
  cancel(row)
  row:Hide()
  row.person,row.description=nil,nil
  row.name:SetText("");row.detail:SetText("")
end

local function draw(row,person,width,height,top)
  local old=row.person
  local same=old and old~=person and old.guildKey==person.guildKey
    and old.key==person.key and old.guid==person.guid
  if old~=person then
    cancel(row)
    if not same then
      leave(row)
      wm:HideOwnedTooltip(row.whisper)
      row.whisper.hovered=nil
    end
  end
  row.person=person
  row:SetSize(width,height);row:SetPoint("TOPLEFT",0,-top)
  local r,g,b=theme():InterfaceAccent()
  row:GetHighlightTexture():SetVertexColor(r,g,b,.09)
  local member=wm:MemberListSize()
  local size=G:StyleGuildText(row.detail)
  local inset=math.floor((height-member-size-6)/2)
  local space=math.max(1,width-28)
  wm:ApplyMemberFont(row.name)
  row.name:SetPoint("TOPLEFT",0,-inset);row.name:SetSize(space,member+3)
  local color=wm:PersonColor(person.name,person)
  if color then row.name:SetTextColor(color.r,color.g,color.b)else row.name:SetTextColor(.88,.9,.94)end
  wm:FitPlainLabel(row.name,person.name,space)
  local detail=person.class or ""
  if (person.level or 0)>0 then detail=person.level..(detail~="" and " "..detail or "")end
  if (person.zone or "")~="" then detail=detail..(detail~="" and "  ·  " or "")..person.zone end
  row.description=detail
  row.detail:SetPoint("TOPLEFT",0,-inset-member-3);row.detail:SetSize(space,size+3)
  if not row.detail.sunderIdleColor then row.detail:SetTextColor(.71,.76,.82)end
  row.detail:SetText((detail:gsub("|","||")))
  if (person.zone or "")~="" and (space<size*16 or wm:TextWidth(row.detail,detail,size)>space) then
    detail=((person.level or 0)>0 and person.level.." · " or "")..person.zone
  end
  wm:FitPlainLabel(row.detail,detail,space)
  row.whisper:SetEnabled(not InCombatLockdown())
  wm:RefreshAction(row.whisper)
  row:Show()
  -- The roster publisher replaces records even for a stationary person.
  -- Keep an owned hint current without transferring it to a recycled slot.
  if same then
    wm:RefreshOwnedTooltip(row,row:GetScript("OnEnter"))
    wm:RefreshOwnedTooltip(row.whisper,row.whisper.ShowActionTooltip)
  end
end

local function render(list,offset,count,top,width)
  list.offset=offset
  for i=1,count do
    local row=list.rows[i] or makeRow(list)
    list.rows[i]=row
    local y=top+(i-1)*list.stride
    row.favoriteTop=list.top+y
    draw(row,list.people[offset+i],width,list.stride,y)
  end
  for i=count+1,#list.rows do
    if list.rows[i].person then retire(list.rows[i])end
  end
end

-- A right column scrolls independently by whole rows. Below the chart,
-- share the outer viewport so a narrow window has only one scrollbar.
local function scroll(list,offset)
  local total,page=#list.people,list.page
  offset=math.max(0,math.min(total-page,math.floor(offset+.5)))
  local width=list:GetWidth()-(total>page and wm:ScrollRightInset(0) or 0)
  render(list,offset,math.min(total,page),0,width)
  wm:UpdateScrollRail(list,total>page,list:GetHeight(),total,page,offset,scroll)
end
function G:ScrollStackedFavorites(p)
  local list=p.overviewList
  local y=p.scroll:GetVerticalScroll()-list.top
  local first=math.max(0,math.floor(y/list.stride))
  local last=math.min(#list.people,math.ceil((y+p.scroll:GetHeight())/list.stride))
  if list.offset==first and list.last==last then return end
  list.last=last
  render(list,first,math.max(0,last-first),first*list.stride,list:GetWidth())
end

function G:ResetOverviewFavorites(p)
  local list=p.overviewList
  if not list then return end
  list:Hide()
  list.people,list.guild,list.offset,list.returning,list.flow=nil,nil,nil,nil,nil
  for _,row in ipairs(list.rows)do retire(row)end
end

local function locate(people,target)
  if not target then return end
  for i,person in ipairs(people)do
    if person.key==target.key and person.guid==target.guid then return i end
  end
end

function G:LayoutOverviewFavorites(p,spec)
  local list=p.overviewList
  if not list then
    list=CreateFrame("Frame",nil,p.child);p.overviewList=list;list.rows={}
    list.empty=list:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
    list.empty:SetPoint("TOPLEFT",0,-5);list.empty:SetJustifyH("LEFT")
    list.empty:SetTextColor(.71,.76,.82);list.empty:SetText("No favorites online.")
    list:SetScript("OnHide",function()
      for _,row in ipairs(list.rows)do cancel(row)end
    end)
    list:SetScript("OnMouseWheel",function(_,delta)
      if not list.people or not list:IsVisible()then return end
      local offset=list.offset-delta
      if offset<0 or offset>#list.people-list.page then
        p.scroll:GetScript("OnMouseWheel")(p.scroll,delta)
      else scroll(list,offset)end
    end)
  end
  local size=self:StyleGuildText(list.empty)
  list:SetPoint("TOPLEFT",spec.x,-spec.top);list:SetSize(spec.width,spec.height)
  list.empty:SetWidth(spec.width);list.empty:SetShown(#spec.people==0)
  list.top,list.flow=spec.top,spec.stride~=nil
  list:EnableMouseWheel(not list.flow)
  local minimum=wm:MemberListSize()+size+9
  list.page=math.max(1,math.floor(spec.height/minimum))
  if #spec.people>0 then list.page=math.min(#spec.people,list.page)end
  list.stride=spec.stride or math.min(spec.height/list.page,minimum+25)
  local offset=list.guild==self.currentGuild and list.offset or 0
  local anchor=list.returning
  list.returning=nil
  local index
  if anchor then
    -- On Back, prefer the same person. If they left, retain their place
    -- or the nearest remaining row. An empty list still has a caption.
    index=locate(spec.people,anchor) or math.max(1,math.min(anchor.favoriteIndex,#spec.people))
    offset=index-math.min(anchor.favoriteSlot,list.page)
  elseif not list.flow and offset>0 and list.people~=spec.people then
    local first=locate(spec.people,list.people and list.people[offset+1])
    if first then offset=first-1 end
  end
  list.guild,list.people=self.currentGuild,spec.people
  list:Show()
  if list.flow then
    list.last=nil
    wm:UpdateScrollRail(list,false)
    self:ScrollStackedFavorites(p)
  else scroll(list,offset)end
  if not anchor then return end
  -- A user can resize the room while the card is open. Keep their
  -- scroll position only if the target fits in the new viewport.
  local height=p.scroll:GetHeight()
  if list.flow then
    local distance=math.max(0,math.min(anchor.favoriteOffset,height-list.stride))
    anchor.scroll=spec.top+(index-1)*list.stride-distance
  else
    local y=spec.top+(index-1-list.offset)*list.stride
    if y<anchor.scroll or y+list.stride>anchor.scroll+height then
      anchor.scroll=math.max(0,math.min(y,spec.top+spec.height-height))
    end
  end
end
