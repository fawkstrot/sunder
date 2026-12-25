local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local function wm()return Core.Components.WindowManager end
local function theme()return Core:GetModule("Whispers")end
local SECTION_GAP,COLUMN_GAP=12,22
local OVERVIEW_COLUMN_MIN=240
local SUMMARY_GAP=8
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
  b:SetScript("OnClick",callback)
  wm():BindFilterButton(b,b.Refresh,showFilterTip)
  return b
end
local function changed(self)
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self:RefreshGuildDashboard()
end
function G:ResetGuildFilters()
  self.infoLevel=nil
  self.infoQuery,self.infoClass,self.infoZone,self.infoScope="",nil,nil,nil
  self.infoFavorites,self.infoMyZone,self.infoPriorScope,self.infoPriorZone=nil,nil,nil,nil
  if not self.infoDrawer or not self.infoDrawer.search then return end
  self.infoDrawer.search:SetText("")
  self.infoDrawer.search.placeholder:Show()
end
function G:SetGuildDashboardTab(tab,keepFilters)
  if self.infoTab=="activity" and tab~="activity" and self.EndGuildVisit then self:EndGuildVisit(false)end
  if not keepFilters then self:ResetGuildFilters()end
  self.infoTab=(tab=="members" or tab=="activity") and tab or "overview"
  self.infoExpandedMOTD=nil
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self.room:LayoutHub()
  if self.RefreshGuildNavigation then self:RefreshGuildNavigation()end
end
function G:OpenGuildDirectory(class,zone,scope)
  if not accessible(class) or not accessible(zone) then return end
  self:ResetGuildFilters()
  self.infoClass,self.infoZone,self.infoScope=class,zone,scope or "online"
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
  for _,row in ipairs(p.dashboardRows)do row:Hide()end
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
  self:HideGuildIdentity(p)
  return 0
end
function G:LayoutGuildIdentity(p,width,pad,inset,line)
  local available=width-pad*2
  local nameWidth=wm():TextWidth(p.title,p.guildName,p.guildNameSize)
  local offset=self:LayoutGuildTabard(p,available,pad,inset,line,nameWidth)
  local left=pad+offset
  available=available-offset
  p.title:ClearAllPoints();p.title:SetPoint("TOPLEFT",left,-inset)
  local top=inset+line+(inset>0 and 2 or 0)
  p.title:SetPoint("TOPRIGHT",-pad,-inset)
  if nameWidth>available then wm():FitPlainLabel(p.title,p.guildName:gsub("||","|"),available) end
  p.guildRankOffset=nameWidth+12
  p.guildTitleSpace=available
  return top
end
local function levelRange()
  local level=UnitLevel and UnitLevel("player")
  if not accessible(level) or type(level)~="number" or level<=0 then return end
  local high=level+3
  if GetMaxPlayerLevel then
    local ok,cap=pcall(GetMaxPlayerLevel)
    if ok and accessible(cap) and type(cap)=="number" and cap>=level then
      if level==cap then return level,level end
      high=math.min(high,cap)
    end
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
function G:GuildDashboardModel()
  local class=self.infoTab=="overview" and self.infoClass or nil
  local location=self.infoTab=="overview" and self.infoZone or nil
  if self.infoRosterSource==self.members and self.infoRosterModel and self.infoRosterModel.class==class
    and self.infoRosterModel.location==location then return self.infoRosterModel end
  local model={class=class,location=location,online=0,total=0,classes={},zones={}};local classes,zones={},{}
  for _,person in ipairs(self.members or {})do
    model.total=model.total+1
    local key=(person.classFile or "")~="" and person.classFile or person.class
    local zone=(person.zone or "")~="" and person.zone or "Location unavailable"
    if key and key~="" and (not location or person.online and location==zone) then
      local entry=classes[key]
      if not entry then
        local label=text(person.class)
        if label=="" then label=text((_G.LOCALIZED_CLASS_NAMES_MALE or {})[person.classFile]) end
        entry={key=key,label=label~="" and label or "Unknown class",classFile=person.classFile,count=0,total=0};classes[key]=entry
      end
      entry.total=entry.total+1;if person.online then entry.count=entry.count+1 end
    end
    if person.online then model.online=model.online+1 end
    if person.online and (not class or key==class) then
      local entry=zones[zone]
      if not entry then entry={key=zone,label=text(zone),count=0,people={}};zones[zone]=entry end
      entry.count=entry.count+1
      if #entry.people<3 then entry.people[#entry.people+1]=person end
    end
  end
  for _,entry in pairs(classes)do model.classes[#model.classes+1]=entry end
  for _,entry in pairs(zones)do
    local names={}
    for _,person in ipairs(entry.people)do names[#names+1]=wm():FormatPersonName(text(person.name),person)end
    entry.preview=table.concat(names,", ")..(entry.count>#names and " +"..(entry.count-#names) or "")
    model.zones[#model.zones+1]=entry
  end
  local function sort(a,b)if a.count~=b.count then return a.count>b.count end;return a.label<b.label end
  table.sort(model.classes,sort);table.sort(model.zones,sort)
  self.infoRosterSource,self.infoRosterModel=self.members,model;return model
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
function G:GuildDashboardSpecs(motd,description,visits,zone,rank,offers,low,high)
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
    local model=self:GuildDashboardModel()
    if model.total>0 and accessible(self.onlineCount) and accessible(self.totalCount) then add("stats","",{model=model})end
    if motd~="" then
      if self.infoExpandedMOTD then
        add("motd","Message of the day",{action="Less",section="motd"})
        add("text",self:GuildLinkText(motd),{raw=motd,section="motd"})
      else
        add("motd",motd:sub(1,4096):gsub("%s+"," "),{action="More",section="motd",preview=true})
      end
    end
    local selected=model.location and text(model.location)
    for _,entry in ipairs(model.classes)do if entry.key==model.class then selected=entry.label end end
    if model.class or model.location then
      add("selection",selected or text(model.class),{action="Clear"})
    end
    if #model.classes>0 then
      add("heading",model.location and "Classes here" or "Online / total by class",{section="classes"})
      for _,entry in ipairs(model.classes)do
        local maximum=model.location and model.classes[1].count or entry.total
        add("class",entry.label,{entry=entry,maximum=math.max(1,maximum),localCount=model.location,section="classes",selected=model.class==entry.key})
      end
    end
    if #model.zones>0 then
      add("heading","Where members are",{section="locations"})
      for _,entry in ipairs(model.zones)do add("zone",entry.label,{entry=entry,section="locations",selected=model.location==entry.key})end
    end
    if rank and rank~="" then add("text",rank,{section="rank"})end
    if description~="" then
      add("heading","Guild information",{section="description"})
      add("text",self:GuildLinkText(description),{raw=description,section="description"})
    end
  else
    local query=(self.infoQuery or ""):lower()
    local order=self.rosterOrder
    for _,person in ipairs(sortedMembers(self))do
      if (not self.infoClass or self.infoClass==((person.classFile or "")~="" and person.classFile or person.class))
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
local function layoutSpecs(self,p,width,size)
  local top,title,member=0,wm():WindowTitleSize(),wm():MemberListSize()
  local rowHeight=member+(stacked(width,size) and math.min(size,14) or size)+8
  -- Let the directory fill a page in complete identities. Overview is free-flowing text.
  local height=p.scroll:GetHeight()
  local page=math.floor(height/rowHeight)
  if page>=2 then rowHeight=height/page end
  local twoColumns=self.infoTab~="members" and width>=math.max(OVERVIEW_COLUMN_MIN,size*13,title*12)*2+COLUMN_GAP
  local columnWidth=twoColumns and (width-COLUMN_GAP)/2 or width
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
  local nameWidth,countWidth=0,0
  for _,row in ipairs(self.infoDashboardSpecs)do
    if row.kind=="class" then
      local entry=row.entry
      row.count=row.localCount and tostring(entry.count) or entry.count.." / "..entry.total
      nameWidth=math.max(nameWidth,textWidth(row.label)+4)
      countWidth=math.max(countWidth,textWidth(row.count)+4)
    end
  end
  local graphWidth=columnWidth-nameWidth-countWidth-24
  for index,row in ipairs(self.infoDashboardSpecs)do
    local split=twoColumns and (row.section=="classes" or row.section=="locations")
    if twoColumns and not split then top=math.max(top,sectionBottom.classes or 0,sectionBottom.locations or 0)end
    row.order=index;row.x=split and row.section=="locations" and columnWidth+COLUMN_GAP or 0
    row.width=split and columnWidth or width
    row.top=split and sectionBottom[row.section] or top
    if row.kind=="stats" then row.height=math.max(title,size)+9
    elseif row.action then row.height=math.max(title,size)+10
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
    else
      local entry=row.entry
      if row.kind=="class" and graphWidth>=48 then
        row.line=size+4;row.height=row.line+8
        row.nameWidth,row.countWidth,row.graphWidth=nameWidth,countWidth,graphWidth
      else
        row.count=row.count or tostring(entry.count)
        row.countWidth=math.min(row.width*.55,textWidth(row.count)+8)
        row.line=measure(p,row.label,row.width-row.countWidth-8,size+4)
        row.previewHeight=row.kind=="zone" and measure(p,entry.preview,row.width,size+3) or 0
        row.height=row.line+(row.kind=="class" and 11 or row.previewHeight+9)
      end
    end
    if split then sectionBottom[row.section]=row.top+row.height else top=row.top+row.height end
  end
  if twoColumns then
    top=math.max(top,sectionBottom.classes or 0,sectionBottom.locations or 0)
    table.sort(self.infoDashboardSpecs,function(a,b)if a.top~=b.top then return a.top<b.top end;return a.order<b.order end)
  end
  local visibleEnd=0
  for _,row in ipairs(self.infoDashboardSpecs)do visibleEnd=math.max(visibleEnd,row.top+row.height);row.visibleEnd=visibleEnd end
  p.child:SetHeight(math.max(1,top))
end
-- Rank can change without a layout pass. Keep the full guild name and
-- move the rank into the scrolling content when the header is crowded.
local function playerRank(p)
  if p.guildRank then p.guildRank:Hide() end
  local _,value=GetGuildInfo("player")
  local rank=text(value)
  if rank:find("%S") then
    if not p.guildRank then
      p.guildRank=p:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
      p.guildRank:SetJustifyH("LEFT")
    end
    local label=p.guildRank
    wm():ApplyWindowTitle(label)
    label:SetTextColor(.61,.66,.72)
    label:SetText("Your rank · "..rank)
    local width=wm():TextWidth(label,label:GetText(),wm():WindowTitleSize())
    if p.guildRankOffset+width>p.guildTitleSpace then label:Hide();return "|cffabb7c4"..label:GetText().."|r" end
    label:ClearAllPoints();label:SetPoint("LEFT",p.title,"LEFT",p.guildRankOffset,0)
    label:SetSize(width,p.title:GetHeight());label:Show()
  end
  return ""
end
function G:RefreshGuildDashboard()
  local p=self.infoDrawer;self:EnsureGuildDashboard();p.body:Hide()
  p.back:Hide();p.whisper:Hide();p.invite:Hide();p.favorite:Hide();p.detail:Hide()
  local width=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0))
  local size=p.messageSize or Core.db.profile.messageFontSize or 13
  local zone,motd,description,visits="","",""
  local rank=""
  local low,high,offers
  if self.infoTab=="members" then
    for i,b in ipairs(p.scopes)do
      b.selected=i==1 and not self.infoScope or i==2 and self.infoScope=="online" or i==3 and self.infoScope=="offline"
      b:Refresh()
    end
    low,high=levelLabel(p.levelFilter)
    p.levelFilter.selected=self.infoLevel;p.levelFilter:Refresh()
    p.clearFilter:SetEnabled(self.infoLevel==true or self.infoClass~=nil or self.infoZone~=nil or self.infoScope~=nil or self.infoFavorites==true or (self.infoQuery or "")~="")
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
    rank=playerRank(p)
    motd=readable(self:GuildAnnouncement())
    description=guildDescription()
  end
  local stamp=table.concat({self.infoTab or "overview",self.infoQuery or "",self.infoClass or "",self.infoZone or "",
    self.infoScope or "",self.infoSort or "",tostring(self.infoDescending),tostring(self.infoFavorites),tostring(self.infoMyZone),
    tostring(Core.db.profile.guildChat.publicNotes),zone,width,size,wm():WindowTitleSize(),wm():MemberListSize(),
    tostring(accessible(self.onlineCount) and accessible(self.totalCount)),tostring(self.infoLevel),low or "",high or "",offers or "",tostring(self.infoExpandedMOTD),
    Core.db.profile.messageFont or "",motd,description,rank,tostring(self.infoAllVisits),
    self.infoTab=="members" and p.scroll:GetHeight() or ""},"\0")
  if visits~=self.infoVisitRows or stamp~=self.infoDashboardStamp or self.infoSnapshot~=self.members or self.infoOrder~=self.rosterOrder or self.infoDashboardGuild~=self.currentGuild then
    self.infoVisitRows=visits
    self.infoDashboardSpecs=self:GuildDashboardSpecs(motd,description,visits,zone,rank,offers,low,high)
    layoutSpecs(self,p,width,size)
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
    if self.infoClass then
      for _,entry in ipairs(self:GuildDashboardModel().classes)do
        if entry.key==self.infoClass then
          context=wm():FormatPersonName(entry.label,entry)..(context~="" and " · "..context or "")
          break
        end
      end
    end
    local count=tostring(self.infoResultCount or 0)
    p.directorySummary:SetText(context~="" and count.." · "..context or count..(self.infoResultCount==1 and " result" or " results"))
  end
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
  elseif kind=="class" then wm():HighlightText(second,hover)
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
  if b.kind=="class" or b.kind=="zone" then return a.entry.key==b.entry.key end
  return b.kind=="favorites" or b.expand or b.action and a.action==b.action
end

function G:RenderGuildDashboardRows()
  local p=self.infoDrawer;if not p or self.infoMode~="guild" or not p:IsShown()then return end
  local specs=self.infoDashboardSpecs or {};local offset=p.scroll:GetVerticalScroll();local bottom=offset+p.scroll:GetHeight()
  local lo,hi=1,#specs
  while lo<=hi do local mid=math.floor((lo+hi)/2);if specs[mid].visibleEnd<=offset then lo=mid+1 else hi=mid-1 end end
  local width=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0));local size=p.messageSize or 13;local title=wm():WindowTitleSize();local slot=0
  for index=lo,#specs do
    local spec=specs[index];if spec.top>=bottom then break end
    if spec.top+spec.height>offset then
    local width=spec.width or width
    slot=slot+1;local row=p.dashboardRows[slot]
    if not row then
      row=CreateFrame("Button",nil,p.child);p.dashboardRows[slot]=row;row.labels={};row.stats={}
      row.fill=row:CreateTexture(nil,"BACKGROUND");row.fill:SetAllPoints()
      row.track=row:CreateTexture(nil,"BACKGROUND");row.track:SetColorTexture(1,1,1,.105)
      row.bar=row:CreateTexture(nil,"BORDER")
      row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetHeight(1);row.rule:SetColorTexture(.65,.7,.75,.08)
      for i=1,4 do row.labels[i]=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")end
      row.star=row:CreateTexture(nil,"ARTWORK");row.star:SetSize(11,11);row.star:SetPoint("LEFT")
      row.star:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\favorite-filled.tga")
      row.sub=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      for i,label in ipairs({"Online","Offline","Members"})do
        local b=filterButton(row,label,function()
          if not row.spec or row.spec.kind~="stats" or self.infoMode~="guild" or not p:IsVisible()
            or self.currentGuild~=self.infoDashboardGuild or self.members~=self.infoSnapshot then return end
          self:OpenGuildDirectory(nil,nil,i==1 and "online" or i==2 and "offline" or "all")
        end)
        b.value=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont");b.value:SetJustifyH("LEFT");b.value:SetWordWrap(false)
        b.caption=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont");b.caption:SetJustifyH("LEFT");b.caption:SetWordWrap(false);b.caption:SetText(label)
        b.tip=label;b:Refresh();row.stats[i]=b
      end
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
        elseif current.kind=="class" or current.kind=="zone" then
          local class=current.kind=="class" and current.entry.key or self.infoClass
          local zone=current.kind=="zone" and current.entry.key or self.infoZone
          if class and zone or current.selected or current.entry.count==0 then
            self:OpenGuildDirectory(class,zone,current.entry.count>0 and "online" or "all")
          else
            self.infoClass,self.infoZone=class,zone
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
        elseif current.kind=="class" or current.kind=="zone" then
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(current.label,.9,.92,.94)
          local entry=current.entry
          if current.kind=="class" then
            GameTooltip:AddLine(entry.count.." Online / "..entry.total.." members",.75,.8,.85)
          else
            -- Keep the action below the same three names as the inline preview.
            for i,person in ipairs(entry.people) do
              local name=wm():FormatPersonName(text(person.name),person)
              if i==#entry.people and entry.count>i then name=name.." +"..(entry.count-i) end
              GameTooltip:AddLine(name,.75,.8,.85)
            end
          end
          local drill=current.selected or current.entry.count==0 or self.infoClass and current.kind=="zone" or self.infoZone and current.kind=="class"
          GameTooltip:AddLine(drill and "Click to view members" or current.kind=="class" and "Show locations for this class" or "Show classes here",.65,.7,.75);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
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
      row:SetScript("OnHide",function()leave();row.fill:SetColorTexture(0,0,0,0);row.spec=nil;self:BindGuildLinks(row,row.labels[1],nil) end)
    end
    local previous=row.spec
    local same=sameTarget(previous,spec)
    if previous and row.hovered then
      shadeRow(row,false)
      if not same then row.hovered=nil end
    end
    row.spec=spec;row:ClearAllPoints();row:SetPoint("TOPLEFT",spec.x or 0,-spec.top);row:SetSize(width,spec.height)
    row.star:Hide();row.fill:SetColorTexture(0,0,0,0)
    row.bar:Hide();row.track:Hide();row.sub:Hide();row.sub:SetAlpha(1);row.sub:SetTextColor(.6,.67,.73)
    row.rule:SetShown(spec.kind=="member" and not spec.section);row.rule:ClearAllPoints();row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetColorTexture(.65,.7,.75,.06)
    if spec.kind~="stats" then for _,b in ipairs(row.stats)do b:Hide()end end
    for _,label in ipairs(row.labels)do label:Hide();label:ClearAllPoints();label:SetWordWrap(false);label:SetJustifyH("LEFT");label:SetJustifyV("TOP");label:SetTextColor(.72,.76,.81);self:StyleGuildText(label);label:SetAlpha(1)end
    local first=row.labels[1]
    if not spec.raw or spec.raw=="" then self:BindGuildLinks(row,first,nil)end
    if spec.kind=="stats" then
      local counts={spec.model.online,spec.model.total-spec.model.online,spec.model.total}
      local cell=(width-SUMMARY_GAP*2)/3
      for i,b in ipairs(row.stats)do
        wm():HighlightText(b.value,false);wm():HighlightText(b.caption,false)
        b.onlineValue=i==1
        if i==1 then setFilterTip(b,self:GuildCountText())end
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(i-1)*(cell+SUMMARY_GAP),0);b:SetSize(math.max(1,cell),spec.height);b:GetFontString():Hide()
        wm():ApplyWindowTitle(b.value);b.value:SetHeight(title+5);b.value:SetText(tostring(counts[i]))
        b.value:SetTextColor(i==1 and .48 or .84,i==1 and .88 or .87,i==1 and .58 or .91)
        local valueWidth=wm():TextWidth(b.value,tostring(counts[i]),title)+4
        place(b.value,0,0,valueWidth,spec.height);b.value:SetJustifyV("MIDDLE")
        b.caption:ClearAllPoints();b.caption:SetPoint("BOTTOMLEFT",valueWidth,0)
        b.caption:SetWidth(math.max(1,cell-valueWidth));b.caption:SetJustifyV("MIDDLE")
        theme():WorkspaceFont(b.caption,math.min(size,math.max(10,math.floor((cell-valueWidth)/4.8))));b.caption:SetHeight(spec.height);b.caption:SetTextColor(.75,.8,.85);b:Show()
        b:Refresh()
      end
    elseif spec.action then
      local action=row.labels[2]
      wm():ApplyWindowTitle(action);action:SetText(spec.action);action:SetTextColor(theme():InterfaceAccent())
      local right=wm():TextWidth(action,spec.action,title)+6
      place(action,width-right,0,right,spec.height);action:SetJustifyV("MIDDLE");action:SetJustifyH("RIGHT");action:Show()
      place(first,0,0,width-right-6,spec.height);first:SetJustifyV("MIDDLE")
      if spec.preview then wm():FitPlainLabel(first,spec.label,width-right-8)else first:SetText(spec.label)end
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
      else
        local color=spec.kind=="class" and wm():PersonColor(nil,spec.entry)
        first:SetTextColor(color and color.r or .8,color and color.g or .83,color and color.b or .86)
        first:SetHeight(spec.line);first:SetWordWrap(true)
        local count=row.labels[2];count:SetPoint("TOPRIGHT",0,-4);count:SetHeight(size+3);count:SetJustifyH("RIGHT");count:SetAlpha(1)
        count:SetText(spec.count)
        count:SetWidth(spec.countWidth);count:Show();first:SetWidth(math.max(1,width-spec.countWidth-8))
        if spec.kind=="class" then
          first:SetAlpha(spec.entry.count>0 and 1 or .8);count:SetAlpha(spec.entry.count>0 and 1 or .8);row.track:Show()
          local barWidth=spec.graphWidth or width
          local x=spec.nameWidth and spec.nameWidth+12 or 0
          local y=spec.graphWidth and math.floor((spec.height-4)/2) or spec.height-7
          if spec.nameWidth then first:SetWidth(spec.nameWidth);first:SetWordWrap(false)end
          place(row.track,x,y,barWidth,4)
          place(row.bar,x,y,barWidth*spec.entry.count/spec.maximum,4)
          row.bar:SetColorTexture(color and color.r or .68,color and color.g or .58,color and color.b or .36,.85)
          row.bar:SetShown(spec.entry.count>0)
        else
          place(row.sub,0,spec.line+6,width,spec.previewHeight)
          self:StyleGuildText(row.sub);row.sub:SetWordWrap(true);row.sub:SetText(spec.entry.preview);row.sub:SetTextColor(.75,.8,.85);row.sub:Show()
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
