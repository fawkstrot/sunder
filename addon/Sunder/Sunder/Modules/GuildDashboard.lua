local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local function wm()return Core.Components.WindowManager end
local function theme()return Core:GetModule("Whispers")end
local SECTION_GAP=12
local function accessible(value)
  return (not _G.canaccessvalue or canaccessvalue(value)) and (not _G.issecretvalue or not issecretvalue(value))
end
local function readable(value)
  return accessible(value) and type(value)=="string" and not value:find("|K",1,true) and value or ""
end
local function text(value)
  return (readable(value):sub(1,4096):gsub("|","||"))
end
local columns={{"name","Name",.42},{"level","Level",.14,"Lvl"},{"rank","Rank",.2},{"zone","Location",.24,"Zone"}}
local function showFilterTip(b)
  G:ShowGuildFilterTip(b,b.tip)
end
local function setFilterTip(b,tip)
  if b.tip==tip then return end
  b.tip=tip
  wm():RefreshOwnedTooltip(b,showFilterTip)
end
local function filterButton(parent,label,callback)
  local b=CreateFrame("Button",nil,parent);b:SetNormalFontObject("SunderChatDockFont");b:SetText(label)
  wm():LayoutTextActionLabel(b)
  b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
  b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetPoint("BOTTOMRIGHT");b.indicator:SetHeight(1)
  function b:Refresh()
    wm():StyleFilterButton(self,self.selected,self.hovered,theme():InterfaceAccent())
    -- The three totals draw their own labels over the hidden button string.
    if self.value then
      wm():HighlightText(self.value,self.hovered,self.onlineValue and "online" or nil)
      wm():HighlightText(self.caption,self.hovered)
    end
  end
  b.SetFilterTip=setFilterTip
  b:SetScript("OnClick",callback)
  wm():BindFilterButton(b,b.Refresh,showFilterTip)
  return b
end
G.CreateGuildFilterButton=filterButton
local function changed(self)
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self:RefreshGuildDashboard()
end
function G:ResetGuildFilters()
  self.infoLevel=nil
  self.infoDirectoryEntry,self.infoDirectoryCap=nil,nil
  self.infoQuery,self.infoGroup,self.infoZone,self.infoScope="",nil,nil,nil
  self.infoFavorites,self.infoMyZone,self.infoPriorScope,self.infoPriorZone=nil,nil,nil,nil
  if not self.infoDrawer or not self.infoDrawer.search then return end
  self.infoDrawer.search:SetText("")
  self.infoDrawer.search.placeholder:Show()
end
function G:SetGuildDashboardTab(tab,keepFilters)
  if self.infoTab=="activity" and tab~="activity" and self.EndGuildVisit then self:EndGuildVisit(false)end
  if not keepFilters then self:ResetGuildFilters()end
  if tab=="overview" then self.infoOverviewPane=nil end
  self.infoTab=(tab=="members" or tab=="activity") and tab or "overview"
  self.infoExpandedMOTD=nil
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self.room:LayoutHub()
  if self.RefreshGuildNavigation then self:RefreshGuildNavigation()end
end
function G:OpenGuildDirectory(group,zone,scope)
  if not accessible(group) or not accessible(zone) then return end
  -- Pin the exact label and level boundaries of the bar that was clicked.
  -- A later cap or roster update must not silently change the directory filter.
  local chart=group and self.infoRosterModel
  self:ResetGuildFilters()
  if chart then
    self.infoDirectoryCap=chart.cap
    for _,entry in ipairs(chart.groups)do
      if entry.key==group then self.infoDirectoryEntry=entry;break end
    end
  end
  self.infoGroup,self.infoZone,self.infoScope=group,zone,scope or "online"
  if scope=="all" then self.infoScope=nil end
  self:SetGuildDashboardTab("members",true)
end
function G:EnsureGuildDashboard()
  local p=self.infoDrawer;if p.dashboardRows then return end
  p.sortButtons={};p.dashboardRows={};p.scopes={}
  p.search=CreateFrame("EditBox",nil,p);p.search:SetAutoFocus(false);p.search:SetFontObject("SunderChatDockFont")
  p.search:SetTextInsets(4,4,0,0)
  p.search.fill=p.search:CreateTexture(nil,"BACKGROUND");p.search.fill:SetAllPoints();p.search.fill:SetColorTexture(.36,.4,.44,.12)
  p.search.rule=p.search:CreateTexture(nil,"BORDER")
  p.search.rule:SetPoint("BOTTOMLEFT");p.search.rule:SetPoint("BOTTOMRIGHT")
  p.search.rule:SetHeight(1);p.search.rule:SetColorTexture(.68,.72,.78,.3)
  p.search.placeholder=p.search:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.search.placeholder:SetPoint("LEFT",4,0);p.search.placeholder:SetTextColor(.71,.75,.8);p.search.placeholder:SetWordWrap(false)
  p.search:SetScript("OnTextChanged",function(box)
    local query=readable(box:GetText())
    box.placeholder:SetShown(query=="")
    if self.infoQuery==query then return end
    self.infoQuery=query
    if self.infoMode=="guild" and self.infoTab=="members" then changed(self)end
  end)
  p.search:SetScript("OnEscapePressed",function(box)box:SetText("");box:ClearFocus()end)
  p.search:SetScript("OnEnterPressed",function(box)box:ClearFocus()end)
  for i,label in ipairs({"Everyone","Online","Offline"})do
    local scope=i==2 and "online" or i==3 and "offline" or nil
    p.scopes[i]=filterButton(p,label,function()
      self.infoScope=scope
      if scope~="online" then self.infoMyZone,self.infoPriorScope,self.infoPriorZone=nil,nil,nil end
      changed(self)
    end)
    p.scopes[i].tip=label
  end
  p.favorites=filterButton(p," ",function()
    self.infoFavorites=not self.infoFavorites
    changed(self)
  end)
  p.favorites.key="favorites";p.favorites.tip="Favorite members"
  p.favorites.icon=p.favorites:CreateTexture(nil,"ARTWORK")
  p.favorites.icon:SetSize(13,13);p.favorites.icon:SetPoint("CENTER")
  p.myZone=filterButton(p,"My zone",function()
    if self.infoMyZone then
      self.infoScope,self.infoPriorScope,self.infoMyZone=self.infoPriorScope,nil,nil
      self.infoZone,self.infoPriorZone=self.infoPriorZone,nil
    else
      self.infoPriorScope,self.infoScope,self.infoMyZone=self.infoScope,"online",true
      self.infoPriorZone,self.infoZone=self.infoZone,nil
    end
    changed(self)
  end)
  p.levelFilter=filterButton(p,"Near my level",function()
    self.infoLevel=not self.infoLevel
    changed(self)
  end)
  p.sortLabel=p:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  p.sortLabel:SetWordWrap(false);p.sortLabel:SetJustifyH("LEFT")
  p.directorySummary=p:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.directorySummary:SetWordWrap(false);p.directorySummary:SetJustifyH("RIGHT")
  p.clearFilter=wm():CreateTextAction(p,"Clear filters",function()self:ResetGuildFilters();changed(self)end,true)
  p.clearFilter.plate:Hide();p.clearFilter.indicator:Hide()
  for i,column in ipairs(columns)do
    local key=column[1]
    p.sortButtons[i]=filterButton(p,column[2],function()
      if (self.infoSort or "name")==key then self.infoDescending=not self.infoDescending else self.infoSort=key;self.infoDescending=false end
      changed(self)
    end)
    local b=p.sortButtons[i]
    b.plate:Hide();b.indicator:Hide()
    b.arrow=b:CreateTexture(nil,"ARTWORK");b.arrow:SetSize(10,10)
  end
  p.measure=p.child:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.measure:SetWordWrap(true);p.measure:Hide()
  p.scroll:HookScript("OnVerticalScroll",function()if self.infoMode=="guild" then self:RenderGuildDashboardRows()end end)
  p:HookScript("OnHide",function()p.search:ClearFocus()end)
end
local function showDirectory(p,visible)
  for _,list in ipairs({p.sortButtons,p.scopes,{p.favorites,p.myZone,p.levelFilter,p.search,p.clearFilter,p.directorySummary,p.sortLabel}})do
    for _,control in ipairs(list)do control:SetShown(visible)end
  end
  if not visible then p.search:ClearFocus()end
end
function G:HideGuildDashboard()
  local p=self.infoDrawer;if not p or not p.dashboardRows then return end
  self:HideGuildCharts(p)
  for _,row in ipairs(p.dashboardRows)do
    row:Hide()
    row.spec=nil
    if row.pressedSpec then row.pressedSpec=true end
  end
  showDirectory(p,false)
end
local function place(control,x,y,width,height)
  control:ClearAllPoints()
  control:SetPoint("TOPLEFT",x,-y)
  control:SetSize(math.max(1,width),height)
end
local function applyTabard(p)
  local data=C_GuildInfo.GetGuildTabardInfo("player")
  if not accessible(data) or type(data)~="table" or not accessible(data.emblemFileID)
    or not data.emblemFileID or not accessible(data.emblemStyle) or not data.emblemStyle
    or not accessible(data.emblemColor) or not accessible(data.backgroundColor) or not accessible(data.borderColor) then return false end
  if not p.tabard then
    local banner=CreateFrame("Frame",nil,p)
    banner:SetSize(22,22)
    banner.background=banner:CreateTexture(nil,"BACKGROUND")
    banner.background:SetAllPoints()
    banner.background:SetAtlas("ui-hud-minimap-guildbanner-background-top")
    banner.border=banner:CreateTexture(nil,"ARTWORK")
    banner.border:SetAllPoints()
    banner.border:SetAtlas("ui-hud-minimap-guildbanner-border-top")
    banner.emblem=banner:CreateTexture(nil,"OVERLAY")
    banner.emblem:SetSize(16,16);banner.emblem:SetPoint("CENTER")
    p.tabard=banner
  end
  SetSmallGuildTabardTextures("player",p.tabard.emblem,p.tabard.background,p.tabard.border,data)
  return true
end
function G:HideGuildIdentity(p)
  if p.summary then p.summary:Hide()end
  if p.tabard then p.tabard:Hide()end
  if p.guildRank then p.guildRank:Hide()end
end
function G:LayoutGuildTabard(p,available,pad,inset,line,nameWidth)
  if available>=math.max(200,nameWidth+28) and C_GuildInfo and C_GuildInfo.GetGuildTabardInfo and _G.SetSmallGuildTabardTextures then
    local ok,valid=pcall(applyTabard,p)
    if ok and valid then
      place(p.tabard,pad,inset+(line-22)/2,22,22)
      p.tabard:Show()
      return 28
    end
  end
  if p.tabard then p.tabard:Hide()end
  return 0
end
local function levelRange()
  local level=UnitLevel and UnitLevel("player")
  if not accessible(level) or type(level)~="number" or level<=0 then return end
  local high=level+3
  local cap=G:GuildLevelCap()
  if cap then
    if level==cap then return level,level end
    high=math.min(high,cap)
  end
  return math.max(1,level-3),high
end
local function levelLabel(button)
  local low,high=levelRange()
  local capped=low and low==high
  button:SetText(capped and "Max level" or button.short and "Near level" or "Near my level")
  setFilterTip(button,not low and "Level unavailable." or capped and "Members at level "..high or "Levels "..low.."–"..high)
  return low,high
end
local function controlFont(button,size)
  local label=button:GetFontString()
  theme():WorkspaceFont(label,size,button)
  wm():LayoutTextActionLabel(button)
  return wm():TextWidth(label,button:GetText(),size)+10
end
local function stacked(width,size)
  return width<math.max(460,wm():MemberListSize()*30,size*31)
end

local function layoutDirectory(self,p,left,width,top,size,height)
  local font=math.min(width<350 and 13 or 15,height-5,math.max(11,size))
  local bar={p.scopes[1],p.scopes[2],p.scopes[3],p.favorites,p.myZone,p.levelFilter}
  p.levelFilter.short=width<420
  levelLabel(p.levelFilter)
  local total=0
  for _,button in ipairs(bar)do
    local measured=controlFont(button,font)
    button.minWidth=button==p.favorites and 24 or button==p.levelFilter and math.max(measured,font*(button.short and 5 or 7)) or measured
    total=total+button.minWidth
  end
  if total>width then
    local b=p.scopes[1]
    total=total-b.minWidth;b:SetText("All");b.minWidth=controlFont(b,font);total=total+b.minWidth
  end
  if total>width then
    font=math.max(10,math.floor(font*width/total))
    total=0
    for _,button in ipairs(bar)do
      button.minWidth=button==p.favorites and 21 or controlFont(button,font)
      total=total+button.minWidth
    end
  end
  local single=width>=total+230
  local searchLine=single and width-total-10 or width
  wm():SetTextActionLabel(p.clearFilter,searchLine>=380 and "Clear filters" or "Clear")
  local clear=controlFont(p.clearFilter,font)
  local summary=math.min(searchLine*.33,142)
  local search=searchLine-clear-summary-12
  local searchHeight=math.max(height,math.min(size+4,p:GetHeight()-top-height*2-26))
  place(p.search,left,top,search,searchHeight)
  if searchHeight<size+2 then
    theme():WorkspaceFont(p.search,font);theme():WorkspaceFont(p.search.placeholder,font)
  else
    self:StyleGuildText(p.search);self:StyleGuildText(p.search.placeholder)
  end
  p.search.placeholder:SetText(search>size*10 and "Search members…" or "Search")
  p.search.placeholder:SetWidth(math.max(1,search-8))
  place(p.directorySummary,left+search+4,top,summary,searchHeight)
  theme():WorkspaceFont(p.directorySummary,font);p.directorySummary:SetTextColor(.8,.84,.89)
  place(p.clearFilter,left+searchLine-clear,top,clear,searchHeight)
  local x=single and left+searchLine+10 or left
  local y=single and top or top+searchHeight+2
  for _,button in ipairs(bar)do
    local cell=single and button.minWidth or button.minWidth*width/total
    place(button,x,y,cell,height)
    x=x+cell
  end
  top=single and top+searchHeight or y+height
  local dataWidth=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0))
  local compact=stacked(dataWidth,size)
  p.sortLabel:SetShown(compact)
  local prefix=compact and math.min(57,width*.18) or 0
  if compact then
    place(p.sortLabel,left,top,prefix,height)
    theme():WorkspaceFont(p.sortLabel,font)
    p.sortLabel:SetTextColor(.73,.76,.8)
  end
  x=compact and left+prefix or p.pad
  for i,b in ipairs(p.sortButtons)do
    local cell=compact and (width-prefix)/4 or dataWidth*columns[i][3]
    b:SetText(columns[i][2])
    if controlFont(b,font)+12>cell then b:SetText(columns[i][4] or columns[i][2])end
    b.columnFont=font
    b:GetFontString():SetJustifyH("LEFT")
    place(b,x,top,cell,height)
    x=x+cell
  end
  return top+height
end
function G:LayoutGuildDashboard(width,pad,size,top)
  self:EnsureGuildDashboard();local p=self.infoDrawer
  if self.infoMode~="guild" then self:HideGuildDashboard();return end
  local tab=self.infoTab or "overview"
  local available=math.max(1,width-pad*2)
  p.child:SetWidth(available);p.messageSize=size
  showDirectory(p,tab=="members")
  if tab=="members" then
    p.scopes[1]:SetText("Everyone")
    local height=math.max(18,math.min(p:GetHeight()<245 and 19 or 24,math.floor((p:GetHeight()-top-40)/3)))
    -- Keep all filter targets usable even with large transcript insets.
    local inset=math.min(pad,math.max(0,(width-300)/2))
    top=layoutDirectory(self,p,inset,width-inset*2,top+2,size,height)
  end
  local bottom=math.max(0,math.min(pad,p:GetHeight()-top-32))
  p.viewport:ClearAllPoints();p.viewport:SetPoint("TOPLEFT",pad,-top);p.viewport:SetPoint("BOTTOMRIGHT",-pad,bottom)
end
-- Preserve the sorted snapshot across search edits and filter changes.
local function sortedMembers(self)
  local key,descending=self.infoSort or "name",self.infoDescending
  local cache=self.infoSorted
  if cache and cache.source==self.members and cache.key==key and cache.descending==descending then return cache.list end
  local list={}
  for i,person in ipairs(self.members or {})do list[i]=person end
  table.sort(list,function(a,b)
    local x,y=a[key],b[key]
    if key=="rank" then x,y=a.rankIndex or 999,b.rankIndex or 999
    elseif key=="level" then x,y=tonumber(x) or 0,tonumber(y) or 0
    else x,y=(x or ""):lower(),(y or ""):lower() end
    if x==y then return a.name<b.name end
    if descending then return x>y end;return x<y
  end)
  self.infoSorted={source=self.members,key=key,descending=descending,list=list}
  return list
end
-- An empty native response is authoritative. Only an unavailable reader
-- can fall back to the old API without resurrecting cleared text.
local function guildDescription()
  local get=C_GuildInfo and C_GuildInfo.GetInfoText
  if get then
    local ok,value=pcall(get)
    if ok then
      if not accessible(value) then return ""end
      if type(value)=="string" then return value:find("%S") and readable(value) or ""end
    end
  end
  if GetGuildInfoText then
    local ok,value=pcall(GetGuildInfoText)
    if ok and readable(value):find("%S") then return value end
  end
  return ""
end
function G:GuildDashboardSpecs(motd,description,visits,zone,rank,offers,low,high,model)
  local rows={}
  local function add(kind,label,extra)local row=extra or {};row.kind=kind;row.label=label;rows[#rows+1]=row end
  if self.infoTab=="activity" then
    if offers and offers>0 then
      local label=offers==1 and "1 guildmate in Trade" or offers.." guildmates in Trade"
      add("trade",label,{action="View offers",preview=true})
    end
    local order=self.rosterOrder
    local hasFavorites=false
    for _,person in ipairs(self.members or {})do
      local marked
      if order and order.members==self.members then marked=order.favorites[person]
      else marked=self:IsMemberFavorite(person)end
      if marked then
        if not hasFavorites then
          add("favorites","All favorites",{section="favorites"})
          hasFavorites=true
        end
        if person.online then
          add("member",person.name,{person=person,key=person.key,guild=person.guildKey,section="favorites"})
        end
      end
    end
    if not hasFavorites then add("text","No favorite members yet.")
    elseif rows[#rows].kind=="favorites" then add("text","No favorites online.")end
    if visits and #visits>0 then
      local expand=#visits>3
      add("visits",expand and (self.infoAllVisits and "Show less" or "Show all ("..#visits..")") or "",{section="visits",expand=expand})
      for i=1,math.min(#visits,self.infoAllVisits and #visits or 3)do
        local change=visits[i]
        local person=change.person
        add("member",person.name,{person=person,key=person.key,guild=person.guildKey,section="visits",change=text(change.label)})
      end
    end
    if not visits or #visits==0 then add("text","No recent roster changes to show.")end
  elseif self.infoTab~="members" then
    if motd~="" then
      if self.infoExpandedMOTD then
        add("motd","Message of the day",{action="Less",section="motd"})
        add("text",self:GuildLinkText(motd),{raw=motd,section="motd"})
      else
        add("motd",motd:sub(1,4096):gsub("%s+"," "),{action="More",section="motd",preview=true})
      end
    end
    if model.selected then add("selection",model.selected.plain,{action="Clear",preview=true})end
    add("selectors","",{section="groups",control=true})
    for _,entry in ipairs(model.groups)do
      local maximum=model.location and model.maximum or entry.total
      add("group",entry.label,{entry=entry,mode=model.mode,maximum=math.max(1,maximum),
        localCount=model.location,section="groups",selected=model.key==entry.key})
    end
    if #model.groups==0 then add("text","No roster information yet.",{section="groups"})end
    add("selectors","",{section="locations",control=true})
    if self.infoOverviewPane=="favorites" then
      add("onlineFavorites","",{people=self:GuildOverviewFavorites(),section="locations",control=true})
    elseif #model.zones==0 then
      add("text","No members online.",{section="locations"})
    else
      for _,entry in ipairs(model.zones)do
        add("zone",entry.label,{entry=entry,mode=model.mode,section="locations",selected=model.location==entry.key})
      end
    end
    if rank and rank~="" then add("text",rank,{section="rank"})end
    if description~="" then
      add("heading","Guild information",{section="description"})
      add("text",self:GuildLinkText(description),{raw=description,section="description"})
    end
  else
    local query=(self.infoQuery or ""):lower()
    local order=self.rosterOrder
    local cap=self.infoDirectoryCap
    for _,person in ipairs(sortedMembers(self))do
      if (not self.infoGroup or self.infoGroup==self:GuildGroupKey(person,self.infoGrouping,cap))
        and (not self.infoZone or self.infoZone==person.zone or self.infoZone=="Location unavailable" and (person.zone or "")=="")
        and (not self.infoScope or self.infoScope=="online" and person.online or self.infoScope=="offline" and not person.online)
        and (not self.infoLevel or low and person.level and person.level>=low and person.level<=high)
        and (not self.infoMyZone or zone~="" and zone==person.zone)
        and (not self.infoFavorites or (order and order.members==self.members and order.favorites[person])
          or (not order or order.members~=self.members) and self:IsMemberFavorite(person))
        and self:MatchesGuildMember(person,query) then
        add("member",person.name,{person=person,key=person.key,guild=person.guildKey})
      end
    end
    self.infoResultCount=#rows
    if #rows==0 then
      local empty="No members match these filters. Try clearing filters or changing the presence filter."
      if self.infoMyZone and zone=="" then empty="Your current zone is unavailable. Turn off My zone to see other members."end
      add("text",empty)
    end
  end
  return rows
end
local function measure(p,value,width,minimum)
  p.measure:SetWidth(math.max(1,width));p.measure:SetText(value)
  return math.max(minimum,math.ceil(p.measure:GetStringHeight())+2)
end
local function layoutSpecs(self,p,width,size,model)
  local top,title,member=0,wm():WindowTitleSize(),wm():MemberListSize()
  local rowHeight=member+(stacked(width,size) and math.min(size,14) or size)+8
  -- Let the directory fill a page in complete identities. Overview is free-flowing text.
  local height=p.scroll:GetHeight()
  local page=math.floor(height/rowHeight)
  if page>=2 then rowHeight=height/page end
  local chart=model and self:MeasureGuildCharts(p,width,height,size,model)
  p.chartLayout=chart
  local twoColumns=chart and chart.split
  local sectionBottom={}
  self:StyleGuildText(p.measure)
  p.measure:SetWordWrap(true)
  if p.measure.SetNonSpaceWrap then p.measure:SetNonSpaceWrap(true)end
  -- Align the bars across the whole column. Long localized labels or counts
  -- can take a separate line without competing with the graph.
  local function textWidth(value)
    p.measure:SetText(value)
    return wm():TextWidth(p.measure,value,size)
  end
  local nameWidth,countWidth,iconWidth=0,0,0
  local below=0
  for _,row in ipairs(self.infoDashboardSpecs)do
    if row.kind=="group" then
      local entry=row.entry
      if not chart.tight and entry.classFile and CLASS_ICON_TCOORDS then
        local coords=CLASS_ICON_TCOORDS[entry.classFile]
        if type(coords)=="table" and #coords==4 then row.iconCoords=coords;iconWidth=24 end
      end
      row.count=row.localCount and tostring(entry.count) or entry.count.." / "..entry.total
      nameWidth=math.max(nameWidth,textWidth(row.label)+4)
      countWidth=math.max(countWidth,textWidth(row.count)+4)
    elseif chart and not chart.tight and (row.section=="rank" or row.section=="description") then
      below=below+(row.kind=="heading" and SECTION_GAP+title+9 or measure(p,row.label,width,size+3)+8)
    end
  end
  local gap=chart and chart.tight and 7 or 12
  local graphWidth=chart and chart.left-nameWidth-countWidth-iconWidth-gap*2
  for index,row in ipairs(self.infoDashboardSpecs)do
    local split=twoColumns and (row.section=="groups" or row.section=="locations")
    if twoColumns and not split then top=math.max(top,sectionBottom.groups or 0,sectionBottom.locations or 0)end
    local right=split and row.section=="locations"
    row.order=index;row.x=right and chart.left+chart.gap or 0
    row.width=right and chart.right or split and chart.left or width
    row.top=split and sectionBottom[row.section] or top
    if row.kind=="selectors" then
      row.gap=chart.tight and 2 or 6
      row.height=row.gap+math.max(21,title+(chart.tight and 9 or 15))
      chart[row.section.."Header"]=row
      if row.section=="groups" then
        local remaining=math.max(0,height-row.top-row.height-4-math.min(below,96))
        chart.step=math.max(size+(chart.tight and 7 or 15),math.min(chart.tight and 28 or 46,math.floor(remaining/math.max(1,chart.groups))))
      end
    elseif row.kind=="onlineFavorites" then
      local minimum=member+size+9
      if split then
        local available=height-row.top-math.min(below,96)-4
        local desired=math.min(#row.people,6)*(minimum+(chart.tight and 5 or 25))
        row.height=math.max(minimum,math.min(available,desired))
      else
        row.stride=minimum+4
        row.height=math.max(#row.people,1)*row.stride
      end
      chart.list=row
    elseif row.action then row.height=math.max(title,size)+(chart and not chart.tight and 20 or 10)
    elseif row.kind=="favorites" or row.kind=="visits" then row.height=title+20
    elseif row.section=="favorites" or row.section=="visits" then
      row.detail=row.change or text(row.person.zone)
      row.left=row.section=="favorites" and 17 or 0
      if stacked(width,size) then
        row.nameHeight=member+4
        row.detailWidth=width-row.left
        row.height=row.nameHeight+measure(p,row.detail,row.detailWidth,size+3)+6
      else
        row.detailWidth=math.floor(width*(row.change and .52 or .45))
        row.height=measure(p,row.detail,row.detailWidth,math.max(member,size)+3)+6
      end
    elseif row.kind=="text" then row.height=measure(p,row.label,row.width,size+3)+8
    elseif row.kind=="heading" then
      row.gap=split and 4 or SECTION_GAP
      row.captionHeight=row.caption and measure(p,row.caption,row.width,size+3) or 0
      row.height=row.gap+title+row.captionHeight+9
    elseif row.kind=="member" then row.height=rowHeight
    elseif row.kind=="group" then
      row.iconWidth=iconWidth
      if graphWidth>=36 then
        row.line=size+4;row.height=chart.step
        row.nameWidth,row.countWidth,row.graphWidth=nameWidth,countWidth,graphWidth
        row.graphLeft=iconWidth+nameWidth+gap
      else
        row.countWidth=math.min(row.width*.55,countWidth+4)
        row.line=measure(p,row.label,row.width-iconWidth-row.countWidth-8,size+4)
        row.height=row.line+14
      end
    elseif row.kind=="zone" then
      row.count=tostring(row.entry.count)
      row.countWidth=math.min(row.width*.55,textWidth(row.count)+8)
      row.line=measure(p,row.label,row.width-row.countWidth-8,size+4)
      row.previewHeight=chart.tight and 0 or measure(p,row.entry.preview,row.width,size+3)
      row.height=row.line+row.previewHeight+(chart.tight and 10 or 20)
    end
    if split then sectionBottom[row.section]=row.top+row.height else top=row.top+row.height end
  end
  if twoColumns then
    chart.bottom=math.max(sectionBottom.groups or 0,sectionBottom.locations or 0)
    top=math.max(top,chart.bottom)
    table.sort(self.infoDashboardSpecs,function(a,b)if a.top~=b.top then return a.top<b.top end;return a.order<b.order end)
  end
  local visibleEnd=0
  for _,row in ipairs(self.infoDashboardSpecs)do visibleEnd=math.max(visibleEnd,row.top+row.height);row.visibleEnd=visibleEnd end
  p.child:SetHeight(math.max(1,top))
end
function G:RefreshGuildDashboard()
  local p=self.infoDrawer;self:EnsureGuildDashboard();p.body:Hide()
  p.back:Hide();p.whisper:Hide();p.invite:Hide();p.favorite:Hide();p.detail:Hide()
  local width=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0))
  local size=p.messageSize or Core.db.profile.messageFontSize or 13
  local zone,motd,description,visits="","",""
  local rank=""
  local low,high,offers,model
  if self.infoTab=="members" then
    for i,b in ipairs(p.scopes)do
      b.selected=i==1 and not self.infoScope or i==2 and self.infoScope=="online" or i==3 and self.infoScope=="offline"
      b:Refresh()
    end
    low,high=levelLabel(p.levelFilter)
    p.levelFilter.selected=self.infoLevel;p.levelFilter:Refresh()
    p.clearFilter:SetEnabled(self.infoLevel==true or self.infoGroup~=nil or self.infoZone~=nil or self.infoScope~=nil or self.infoFavorites==true or (self.infoQuery or "")~="")
    p.myZone.selected=self.infoMyZone;p.myZone:Refresh()
    p.favorites.selected=self.infoFavorites;p.favorites:Refresh()
    p.sortLabel:SetText("Sort by")
    for i,b in ipairs(p.sortButtons)do
      b.selected=(self.infoSort or "name")==columns[i][1]
      local tip="Sort by "..columns[i][2]:lower()
      b.arrow:SetShown(b.selected)
      if b.selected then
        tip=tip..(self.infoDescending and " (descending)" or " (ascending)")
        local x=wm():TextWidth(b:GetFontString(),b:GetText(),b.columnFont or size)+6
        b.arrow:ClearAllPoints();b.arrow:SetPoint("LEFT",math.min(x,b:GetWidth()-11),0)
        b.arrow:SetTexture(self.infoDescending and "Interface\\AddOns\\Sunder\\Media\\Icons\\collapse-down.tga"
          or "Interface\\AddOns\\Sunder\\Media\\Icons\\collapse-up.tga")
        b.arrow:SetVertexColor(theme():InterfaceAccent())
      end
      setFilterTip(b,tip)
      b:Refresh()
    end
    if self.infoMyZone then zone=readable(self:CurrentZone())end
    setFilterTip(p.myZone,self.infoMyZone and zone=="" and "Zone unavailable." or "Online in your zone")
  elseif self.infoTab=="activity" then
    if self.ObserveGuildVisit and self.infoMode=="guild" and p:IsVisible() and not self.room.minimized then
      visits=self:ObserveGuildVisit()
      if self.RefreshGuildNavigation then self:RefreshGuildNavigation()end
    end
    local trade=Core:GetModule("TradeChat",true)
    if trade and trade.GuildOfferCount then offers=trade:GuildOfferCount()end
    if self.infoDashboardGuild~=self.currentGuild then self.infoAllVisits=nil end
  else
    model=self:GuildDashboardModel()
    -- A guild roster can refresh while a selection is on screen. Retire a
    -- vanished group or an empty location rather than leaving an orphaned filter.
    if (model.key or model.location) and not model.selected then
      self.infoGroup,self.infoZone=nil,nil
      model=self:GuildDashboardModel()
    end
    rank=self:RefreshGuildIdentity(p,model)
    motd=readable(self:GuildAnnouncement())
    description=guildDescription()
  end
  local stamp=table.concat({self.infoTab or "overview",self.infoQuery or "",tostring(self.infoGroup or ""),self.infoZone or "",
    self.infoGrouping or "class",self.infoOverviewPane or "locations",model and model.cap or "",
    self.infoScope or "",self.infoSort or "",tostring(self.infoDescending),tostring(self.infoFavorites),tostring(self.infoMyZone),
    tostring(Core.db.profile.guildChat.publicNotes),zone,width,size,wm():WindowTitleSize(),wm():MemberListSize(),
    tostring(accessible(self.onlineCount) and accessible(self.totalCount)),tostring(self.infoLevel),low or "",high or "",offers or "",tostring(self.infoExpandedMOTD),
    Core.db.profile.messageFont or "",motd,description,rank,tostring(self.infoAllVisits),
    p.scroll:GetHeight(),Core.db.profile.windowTitleFont or "",Core.db.profile.memberListFont or ""},"\0")
  if visits~=self.infoVisitRows or stamp~=self.infoDashboardStamp or self.infoSnapshot~=self.members or self.infoOrder~=self.rosterOrder or self.infoDashboardGuild~=self.currentGuild then
    self.infoVisitRows=visits
    self.infoDashboardSpecs=self:GuildDashboardSpecs(motd,description,visits,zone,rank,offers,low,high,model)
    layoutSpecs(self,p,width,size,model)
    self.infoDashboardStamp,self.infoSnapshot,self.infoOrder=stamp,self.members,self.rosterOrder
    self.infoDashboardGuild=self.currentGuild
    p.dashboardHeight=p.child:GetHeight()
  elseif p.dashboardHeight then
    -- The member card shares the scroll child and changes its measured height.
    p.child:SetHeight(p.dashboardHeight)
  end
  p.scroll:SetVerticalScroll(math.max(0,math.min(p.scroll:GetVerticalScroll(),p.child:GetHeight()-p.scroll:GetHeight())))
  if self.infoTab=="members" then
    local context=self.infoZone and text(self.infoZone) or ""
    local entry=self.infoDirectoryEntry
    if entry then
      local label=entry.label
      local first=self.infoDashboardSpecs[1].person
      if self.infoGrouping=="rank" and first and (first.rank or ""):find("%S") then label=text(first.rank)end
      context=wm():FormatPersonName(label,entry)..(context~="" and " · "..context or "")
    end
    local count=tostring(self.infoResultCount or 0)
    p.directorySummary:SetText(context~="" and count.." · "..context or count..(self.infoResultCount==1 and " result" or " results"))
  end
  self:PresentGuildCharts(p)
  self:RenderGuildDashboardRows();wm():UpdateListScrollIndicator(p.scroll,p.child,p:IsShown())
end
local function renderMember(row,spec,width,size)
  local person=spec.person
  local member=wm():MemberListSize()
  local compact=stacked(width,size)
  local detail=compact and math.min(size,14) or size
  local inset=math.floor(math.max(0,spec.height-member-detail-8)/2)
  local second=member+4+inset
  local alpha=person.online and 1 or .76
  local name,level,rank,location=unpack(row.labels)
  wm():ApplyMemberFont(name)
  local color=wm():PersonColor(person.name,person)
  if color then name:SetTextColor(color.r,color.g,color.b) end
  name:SetText(wm():FormatPersonName(person.name,person))
  level:SetText(person.level and person.level>0 and tostring(person.level) or "")
  rank:SetText(text(person.rank))
  location:SetText(person.online and text(person.zone) or "Offline")
  if compact then
    place(name,0,2+inset,width,member+3)
    name:SetAlpha(alpha);name:Show()
    level:Hide();rank:Hide()
    local split=math.floor(width*.40)
    place(location,split,second,width-split,detail+3)
    theme():WorkspaceFont(location,detail);location:SetJustifyH("RIGHT")
    location:SetAlpha(alpha);location:Show()
    place(row.sub,0,second,split-3,detail+3)
    wm():StylePersonDetail(theme(),row.sub,person,nil,detail)
  else
    local x=0
    for i,label in ipairs(row.labels)do
      local cell=width*columns[i][3]
      place(label,x+3,i==1 and 2+inset or (spec.height-detail-3)/2,cell-6,i==1 and member+4 or detail+3)
      label:SetAlpha(alpha);label:Show()
      x=x+cell
    end
    place(row.sub,3,second,width*columns[1][3]-6,detail+3)
    wm():StylePersonDetail(theme(),row.sub,{class=person.class,classFile=person.classFile,online=person.online},nil,detail)
  end
  row.sub:SetTextColor(.73,.79,.84);row.sub:SetAlpha(alpha)
end
local function showMemberTip(row)
  local current=row.spec
  local person=G.memberByName and G.memberByName[current.key]
  if person~=current.person or not G:IsCurrentMember(person) then wm():HideOwnedTooltip(row);return end
  GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(wm():FormatPersonName(person.name,person),1,1,1)
  GameTooltip:AddLine((person.level and person.level>0 and person.level.." · " or "")..text(person.class),.7,.75,.8)
  GameTooltip:AddLine(text(person.rank).." · "..(person.online and text(person.zone) or "Offline"),.65,.7,.75)
  if Core.db.profile.guildChat.publicNotes and person.note~="" then GameTooltip:AddLine(text(person.note),.65,.7,.75,true)end
  if current.section then GameTooltip:AddLine("View member",.95,.78,.46)end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
end
local function shadeRow(row,hover)
  local spec=row.spec
  if not spec then return end
  local first,second=row.labels[1],row.labels[2]
  local kind=spec.kind
  -- Keep names and class bars in their identity colors. Their adjacent
  -- status, number or location carries the pointer cue instead.
  if kind=="member" then
    if spec.section then wm():HighlightText(second,hover)
    else
      wm():HighlightText(row.sub,hover)
      for i=2,4 do wm():HighlightText(row.labels[i],hover)end
    end
  elseif kind=="group" then wm():HighlightText(second,hover)
  elseif kind=="zone" or spec.action then
    wm():HighlightText(first,hover);wm():HighlightText(second,hover)
  elseif kind=="favorites" or spec.expand then wm():HighlightText(first,hover)
  else return end
  if row.spec and row.spec.selected then
    local r,g,b=theme():InterfaceAccent()
    row.fill:SetColorTexture(r,g,b,hover and .15 or .05)
  else
    row.fill:SetColorTexture(1,.77,.41,hover and .09 or 0)
  end
end

local function sameTarget(a,b)
  if a==b then return true end
  if not a or a.kind~=b.kind or a.section~=b.section then return false end
  if b.kind=="member" then
    return a.guild==b.guild and a.key==b.key and a.person.guid==b.person.guid
  end
  if b.kind=="group" or b.kind=="zone" then return a.mode==b.mode and a.entry.key==b.entry.key end
  return b.kind=="favorites" or b.expand or b.action and a.action==b.action
end

function G:RenderGuildDashboardRows()
  local p=self.infoDrawer;if not p or self.infoMode~="guild" or not p:IsShown()then return end
  local specs=self.infoDashboardSpecs or {};local offset=p.scroll:GetVerticalScroll();local bottom=offset+p.scroll:GetHeight()
  if p.overviewList and p.overviewList.flow and p.overviewList:IsShown()then self:ScrollStackedFavorites(p)end
  local lo,hi=1,#specs
  while lo<=hi do local mid=math.floor((lo+hi)/2);if specs[mid].visibleEnd<=offset then lo=mid+1 else hi=mid-1 end end
  local width=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0));local size=p.messageSize or 13;local title=wm():WindowTitleSize();local slot=0
  for index=lo,#specs do
    local spec=specs[index];if spec.top>=bottom then break end
    if not spec.control and spec.top+spec.height>offset then
    local width=spec.width or width
    slot=slot+1;local row=p.dashboardRows[slot]
    if not row then
      row=CreateFrame("Button",nil,p.child);p.dashboardRows[slot]=row;row.labels={}
      row.fill=row:CreateTexture(nil,"BACKGROUND");row.fill:SetAllPoints()
      row.track=row:CreateTexture(nil,"BACKGROUND");row.track:SetColorTexture(1,1,1,.105)
      row.bar=row:CreateTexture(nil,"BORDER")
      row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetHeight(1);row.rule:SetColorTexture(.65,.7,.75,.08)
      for i=1,4 do row.labels[i]=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")end
      row.star=row:CreateTexture(nil,"ARTWORK");row.star:SetSize(11,11);row.star:SetPoint("LEFT")
      row.star:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\favorite-filled.tga")
      row.sub=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      row:SetScript("OnMouseDown",function()row.pressedSpec=row.spec end)
      row:SetScript("OnClick",function()
        local current=row.spec
        local pressed=row.pressedSpec;row.pressedSpec=nil
        if not current or pressed and pressed~=current or self.infoMode~="guild" or not p:IsVisible()
          or self.currentGuild~=self.infoDashboardGuild or self.members~=self.infoSnapshot then return end
        if current.kind=="visits" and current.expand then
          self.infoAllVisits=not self.infoAllVisits
          self:RefreshGuildDashboard()
        elseif current.kind=="favorites" then
          self:ResetGuildFilters();self.infoFavorites=true;self:SetGuildDashboardTab("members",true)
        elseif current.kind=="motd" then
          self.infoExpandedMOTD=not self.infoExpandedMOTD;changed(self)
        elseif current.kind=="trade" then
          local trade=Core:GetModule("TradeChat",true)
          if trade and trade.OpenGuildOffers then trade:OpenGuildOffers()end
        elseif current.kind=="selection" then self:ResetGuildFilters();changed(self)
        elseif current.kind=="group" or current.kind=="zone" then
          local group=current.kind=="group" and current.entry.key or self.infoGroup
          local zone=current.kind=="zone" and current.entry.key or self.infoZone
          if group and zone or current.selected or current.entry.count==0 then
            self:OpenGuildDirectory(group,zone,current.entry.count>0 and "online" or "all")
          else
            self.infoGroup,self.infoZone=group,zone
            self.infoOverviewPane=nil
            changed(self)
          end
        elseif current.kind=="member" then
          local person=self.memberByName and self.memberByName[current.key]
          if person and person==current.person and person.guildKey==current.guild and current.guild==self.currentGuild then self:ShowMemberCard(person,current)end
        end
      end)
      row.ShowDashboardHint=function()
        local current=row.spec
        if not current or self.infoMode~="guild" or not p:IsShown()then return end
        if current.kind=="member" then
          showMemberTip(row)
        elseif current.kind=="group" or current.kind=="zone" then
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(current.label,.9,.92,.94)
          local entry=current.entry
          if current.kind=="group" then
            local detail=current.localCount and entry.count.." Online" or entry.count.." Online / "..entry.total.." members"
            GameTooltip:AddLine(detail,.75,.8,.85)
          else
            -- Keep the action below the same three names as the inline preview.
            for i,person in ipairs(entry.people) do
              local name=wm():FormatPersonName(text(person.name),person)
              if i==#entry.people and entry.count>i then name=name.." +"..(entry.count-i) end
              GameTooltip:AddLine(name,.75,.8,.85)
            end
          end
          local drill=current.selected or current.entry.count==0 or self.infoGroup and current.kind=="zone" or self.infoZone and current.kind=="group"
          local mode=current.mode
          local group=mode=="level" and "level range" or mode=="rank" and "rank" or "class"
          local set=mode=="level" and "levels" or mode=="rank" and "ranks" or "classes"
          local action=current.kind=="group" and "Show locations for this "..group or "Show "..set.." here"
          GameTooltip:AddLine(drill and "Click to view members" or action,.65,.7,.75)
          Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
        end
      end
      row:SetScript("OnEnter",function()
        if not row.spec or self.infoMode~="guild" or not p:IsShown() then return end
        row:ShowDashboardHint()
        row.hovered=true
        shadeRow(row,true)
      end)
      local function leave()
        row.hovered=nil;shadeRow(row,false);wm():HideOwnedTooltip(row)
      end
      row:SetScript("OnLeave",leave)
      row:SetScript("OnHide",function()
        leave();row.fill:SetColorTexture(0,0,0,0);row.spec=nil
        if row.pressedSpec then row.pressedSpec=true end
        self:BindGuildLinks(row,row.labels[1],nil)
      end)
    end
    local previous=row.spec
    local same=sameTarget(previous,spec)
    if row.pressedSpec and row.pressedSpec~=spec then row.pressedSpec=true end
    if previous and row.hovered then
      shadeRow(row,false)
      if not same then row.hovered=nil end
    end
    row.spec=spec;row:ClearAllPoints();row:SetPoint("TOPLEFT",spec.x or 0,-spec.top);row:SetSize(width,spec.height)
    row.star:Hide();row.fill:SetColorTexture(0,0,0,0)
    if row.classIcon then row.classIcon:Hide()end
    row.bar:Hide();row.track:Hide();row.sub:Hide();row.sub:SetAlpha(1);row.sub:SetTextColor(.6,.67,.73)
    row.rule:SetShown(spec.kind=="member");row.rule:ClearAllPoints();row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetColorTexture(.65,.7,.75,.06)
    for _,label in ipairs(row.labels)do label:Hide();label:ClearAllPoints();label:SetWordWrap(false);label:SetJustifyH("LEFT");label:SetJustifyV("TOP");label:SetTextColor(.72,.76,.81);self:StyleGuildText(label);label:SetAlpha(1)end
    local first=row.labels[1]
    if not spec.raw or spec.raw=="" then self:BindGuildLinks(row,first,nil)end
    if spec.action then
      local action=row.labels[2]
      wm():ApplyWindowTitle(action);action:SetText(spec.action);action:SetTextColor(theme():InterfaceAccent())
      local right=wm():TextWidth(action,spec.action,title)+6
      place(action,width-right,0,right,spec.height);action:SetJustifyV("MIDDLE");action:SetJustifyH("RIGHT");action:Show()
      local left=0
      if spec.kind=="motd" and spec.preview and not p.chartLayout.tight then
        local tag=row.sub
        wm():ApplyWindowTitle(tag);tag:SetText("Guild message")
        local labelWidth=wm():TextWidth(tag,tag:GetText(),title)+3
        place(tag,0,0,labelWidth,spec.height);tag:SetJustifyH("LEFT");tag:SetJustifyV("MIDDLE")
        tag:SetTextColor(.97,.79,.49);tag:Show()
        left=labelWidth+14
      end
      place(first,left,0,width-right-left-6,spec.height);first:SetJustifyV("MIDDLE")
      if spec.preview then wm():FitPlainLabel(first,spec.label,width-right-left-8)else first:SetText(spec.label)end
      first:SetTextColor(.86,.88,.91);first:Show()
      if spec.kind=="motd" then row.rule:SetColorTexture(.75,.52,.28,.5);row.rule:Show()end
    elseif spec.kind=="favorites" or spec.kind=="visits" then
      place(first,0,5,width,spec.height-5)
      wm():ApplyWindowTitle(first);first:SetJustifyV("MIDDLE");first:SetJustifyH("RIGHT")
      first:SetText(spec.label);first:SetTextColor(theme():InterfaceAccent());first:Show()
      local nextRow=specs[index+1]
      if nextRow and nextRow.section==spec.section then
        place(row.sub,0,5,width*.58,spec.height-5)
        wm():ApplyWindowTitle(row.sub);row.sub:SetWordWrap(false);row.sub:SetJustifyV("MIDDLE")
        row.sub:SetText(spec.kind=="favorites" and "Online favorites" or "Since your last visit");row.sub:SetTextColor(.96,.78,.49);row.sub:Show()
      end
    elseif spec.section=="favorites" or spec.section=="visits" then
      local person=spec.person
      local left=spec.left
      local nameHeight=spec.nameHeight or spec.height
      if left>0 then
        row.star:ClearAllPoints();row.star:SetPoint("TOPLEFT",0,-(nameHeight-11)/2)
        row.star:SetVertexColor(theme():InterfaceAccent());row.star:Show()
      end
      place(first,left,0,width-left-(spec.nameHeight and 0 or spec.detailWidth+6),nameHeight)
      wm():ApplyMemberFont(first);first:SetJustifyV("MIDDLE")
      local color=wm():PersonColor(person.name,person)
      if color then first:SetTextColor(color.r,color.g,color.b)else first:SetTextColor(.88,.9,.94)end
      first:SetText(wm():FormatPersonName(person.name,person));first:Show()
      local location=row.labels[2]
      local top=spec.nameHeight or 0
      place(location,width-spec.detailWidth,top,spec.detailWidth,spec.height-top-(spec.nameHeight and 6 or 0))
      location:SetJustifyH(spec.nameHeight and "LEFT" or "RIGHT");location:SetJustifyV("MIDDLE")
      location:SetWordWrap(true);location:SetText(spec.detail);location:Show()
    elseif spec.kind=="member" then
      renderMember(row,spec,width,size)
    elseif spec.kind=="group" or spec.kind=="zone" then
      self:DrawGuildChartRow(row,spec,size)
    else
      first:SetPoint("TOPLEFT",0,-4);first:SetWidth(width);first:SetText(spec.label);first:SetAlpha(1);first:SetHeight(spec.height-4);first:Show()
      if spec.kind=="text" then
        if spec.section=="motd" then row.rule:SetColorTexture(.75,.52,.28,.5);row.rule:Show()end
        first:SetWordWrap(true);first:SetTextColor(.86,.88,.91)
        if first.SetNonSpaceWrap then first:SetNonSpaceWrap(true)end
        if spec.raw and spec.raw~="" then self:BindGuildLinks(row,first,spec.raw)end
      elseif spec.kind=="heading" then
        first:ClearAllPoints();first:SetPoint("TOPLEFT",0,-spec.gap);first:SetHeight(title+5);wm():ApplyWindowTitle(first);first:SetTextColor(.96,.78,.49)
        if spec.caption then
          place(row.sub,0,spec.gap+title+7,width,spec.captionHeight)
          self:StyleGuildText(row.sub);row.sub:SetWordWrap(true);row.sub:SetText(spec.caption);row.sub:SetTextColor(.72,.78,.84);row.sub:Show()
        end
      end
    end
    shadeRow(row,row.hovered)
    row:Show()
    if previous and previous~=spec then
      if same and row.hovered then
        wm():RefreshOwnedTooltip(row,row.ShowDashboardHint)
      else wm():HideOwnedTooltip(row)end
    end
    end
  end
  for i=slot+1,#p.dashboardRows do p.dashboardRows[i]:Hide()end
end
