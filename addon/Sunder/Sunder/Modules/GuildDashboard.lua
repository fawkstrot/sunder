local Core=unpack(select(2,...))
local G=Core:GetModule("GuildChat")
local function wm()return Core.Components.WindowManager end
local function theme()return Core:GetModule("Whispers")end
local SECTION_GAP,COLUMN_GAP=12,22
local OVERVIEW_COLUMN_MIN=240
local SUMMARY_GAP=8
local function text(value)
  if _G.canaccessvalue and not canaccessvalue(value)then return ""end
  return type(value)=="string" and value:sub(1,4096):gsub("|","||") or ""
end
local columns={{"name","Name",.42},{"level","Level",.14,"Lvl"},{"rank","Rank",.2},{"zone","Location",.24,"Zone"}}
local function filterButton(parent,label,callback)
  local b=CreateFrame("Button",nil,parent);b:SetNormalFontObject("SunderChatDockFont");b:SetText(label)
  wm():LayoutTextActionLabel(b)
  b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
  b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetPoint("BOTTOMLEFT");b.indicator:SetPoint("BOTTOMRIGHT");b.indicator:SetHeight(1)
  function b:Refresh()wm():StyleFilterButton(self,self.selected,self.hovered,theme():InterfaceAccent())end
  b:SetScript("OnClick",callback)
  wm():BindFilterButton(b,b.Refresh,function()
    if not b.tip then return end
    GameTooltip:SetOwner(b,"ANCHOR_TOP")
    GameTooltip:AddLine(b.tip,.8,.83,.88,true)
    Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
    GameTooltip:Show()
  end)
  return b
end
local function changed(self)
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self:RefreshGuildDashboard()
end
local function resetFilters(self)
  self.infoQuery,self.infoClass,self.infoZone,self.infoScope="",nil,nil,nil
  self.infoFavorites,self.infoMyZone,self.infoPriorScope,self.infoPriorZone=nil,nil,nil,nil
  self.infoDrawer.search:SetText("")
  self.infoDrawer.search.placeholder:Show()
end
function G:SetGuildDashboardTab(tab)
  self.infoTab=tab=="members" and tab or "overview"
  self.infoDashboardStamp=nil
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self.room:LayoutHub()
end
function G:OpenGuildDirectory(class,zone,scope)
  resetFilters(self)
  self.infoClass,self.infoZone,self.infoScope=class,zone,scope or "online"
  if scope=="all" then self.infoScope=nil end
  self:SetGuildDashboardTab("members")
end
function G:EnsureGuildDashboard()
  local p=self.infoDrawer;if p.tabs then return end
  p.tabs={};p.sortButtons={};p.dashboardRows={};p.scopes={}
  for i,entry in ipairs({{"overview","Overview"},{"members","Members"}})do
    local key=entry[1];p.tabs[i]=filterButton(p,entry[2],function()self:SetGuildDashboardTab(key)end);p.tabs[i].key=key
  end
  p.search=CreateFrame("EditBox",nil,p);p.search:SetAutoFocus(false);p.search:SetFontObject("SunderChatDockFont")
  p.search:SetTextInsets(4,4,0,0)
  p.search.fill=p.search:CreateTexture(nil,"BACKGROUND");p.search.fill:SetAllPoints();p.search.fill:SetColorTexture(1,1,1,.055)
  p.search.placeholder=p.search:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.search.placeholder:SetPoint("LEFT",4,0);p.search.placeholder:SetTextColor(.71,.75,.8);p.search.placeholder:SetWordWrap(false)
  p.search:SetScript("OnTextChanged",function(box)
    local query=box:GetText() or ""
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
  p.myZone.tip="Online members in your current zone"
  p.directorySummary=p:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.directorySummary:SetWordWrap(false);p.directorySummary:SetJustifyH("RIGHT")
  p.clearFilter=wm():CreateTextAction(p,"Clear filters",function()resetFilters(self);changed(self)end)
  for i,column in ipairs(columns)do
    local key=column[1]
    p.sortButtons[i]=filterButton(p,column[2],function()
      if (self.infoSort or "name")==key then self.infoDescending=not self.infoDescending else self.infoSort=key;self.infoDescending=false end
      changed(self)
    end)
  end
  p.measure=p.child:CreateFontString(nil,"OVERLAY","SunderChatDockFont");p.measure:SetWordWrap(true);p.measure:Hide()
  p.scroll:HookScript("OnVerticalScroll",function()if self.infoMode=="guild" then self:RenderGuildDashboardRows()end end)
  p:HookScript("OnHide",function()p.search:ClearFocus();GameTooltip:Hide()end)
end
local function showDirectory(p,visible)
  for _,list in ipairs({p.sortButtons,p.scopes,{p.favorites,p.myZone,p.search,p.clearFilter,p.directorySummary}})do
    for _,control in ipairs(list)do control:SetShown(visible)end
  end
  if not visible then p.search:ClearFocus()end
end
function G:HideGuildDashboard()
  local p=self.infoDrawer;if not p or not p.tabs then return end
  for _,list in ipairs({p.tabs,p.dashboardRows})do for _,row in ipairs(list)do row:Hide()end end
  showDirectory(p,false)
end
local function place(control,x,y,width,height)
  control:ClearAllPoints()
  control:SetPoint("TOPLEFT",x,-y)
  control:SetSize(math.max(1,width),height)
end
local function controlFont(button,size)
  local label=button:GetFontString()
  theme():WorkspaceFont(label,size,button)
  wm():LayoutTextActionLabel(button)
  return wm():TextWidth(label,button:GetText(),size)+10
end
local function layoutDirectory(self,p,left,width,top,size,height)
  local font=math.min(width<350 and 13 or 15,height-5,math.max(11,size))
  local bar={p.scopes[1],p.scopes[2],p.scopes[3],p.favorites,p.myZone}
  local total=0
  for _,button in ipairs(bar)do
    local measured=controlFont(button,font)
    button.minWidth=button==p.favorites and 24 or measured
    total=total+button.minWidth
  end
  if total>width then
    local b=p.scopes[1]
    total=total-b.minWidth;b:SetText("All");b.minWidth=controlFont(b,font);total=total+b.minWidth
  end
  local single=width>=total+460
  local searchLine=single and width-total-10 or width
  p.clearFilter:SetText(searchLine>=380 and "Clear filters" or "Clear")
  local clear=controlFont(p.clearFilter,font)
  local summary=math.min(searchLine*.4,180)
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
  x=left
  for i,b in ipairs(p.sortButtons)do
    local cell=width*columns[i][3]
    b:SetText(columns[i][2])
    if controlFont(b,font)>cell then b:SetText(columns[i][4] or columns[i][2])end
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
  local title=wm():WindowTitleSize()
  local nav=p:GetHeight()<170 and math.max(18,title+2) or math.max(22,title+5)
  for i,b in ipairs(p.tabs)do
    place(b,pad+(i-1)*available/2,top,available/2,nav);b:Show()
    wm():BindTitleButtonFont(b);wm():ApplyWindowTitle(b:GetFontString());wm():LayoutTextActionLabel(b)
    b.selected=b.key==tab;b:Refresh()
  end
  top=top+nav
  showDirectory(p,tab=="members")
  if tab=="members" then
    p.scopes[1]:SetText("Everyone")
    local height=math.max(18,math.min(25,math.floor((p:GetHeight()-top-40)/3)))
    -- Keep all filter targets usable even with large transcript insets.
    local inset=math.min(pad,math.max(0,(width-300)/2))
    top=layoutDirectory(self,p,inset,width-inset*2,top+2,size,height)
  end
  local bottom=math.max(0,math.min(pad,p:GetHeight()-top-32))
  p.viewport:ClearAllPoints();p.viewport:SetPoint("TOPLEFT",pad,-top);p.viewport:SetPoint("BOTTOMRIGHT",-pad,bottom)
  p.child:SetWidth(available);p.messageSize=size
end
function G:GuildDashboardModel()
  if self.infoRosterSource==self.members and self.infoRosterModel then return self.infoRosterModel end
  local model={online=0,total=0,classes={},zones={}};local classes,zones={},{}
  for _,person in ipairs(self.members or {})do
    model.total=model.total+1
    local key=(person.classFile or "")~="" and person.classFile or person.class
    if key and key~="" then
      local entry=classes[key]
      if not entry then
        local label=text(person.class)
        if label=="" then label=text((_G.LOCALIZED_CLASS_NAMES_MALE or {})[person.classFile]) end
        entry={key=key,label=label~="" and label or "Unknown class",classFile=person.classFile,count=0,total=0};classes[key]=entry
      end
      entry.total=entry.total+1;if person.online then entry.count=entry.count+1 end
    end
    if person.online then
      model.online=model.online+1
      local zone=(person.zone or "")~="" and person.zone or "Location unavailable"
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
local function guildDescription()
  local get=GetGuildInfoText or C_GuildInfo and C_GuildInfo.GetGuildInfoText
  if get then
    local ok,value=pcall(get)
    if ok and text(value)~="" and not value:find("|K",1,true) then return value end
  end
  return ""
end
function G:GuildDashboardSpecs(motd,description,rank,zone)
  local rows={}
  local function add(kind,label,extra)local row=extra or {};row.kind=kind;row.label=label;rows[#rows+1]=row end
  if self.infoTab~="members" then
    local model=self:GuildDashboardModel()
    local function section(id,title,raw,empty)
      add("heading",title,{section=id})
      add("text",raw~="" and self:GuildLinkText(raw) or empty,{raw=raw,section=id})
    end
    section("motd","Message of the day",motd,"No message of the day.")
    section("description","Guild information",description,"No guild information has been provided.")
    if rank~="" then add("text","Your rank · "..rank)end
    add("stats","",{model=model})
    add("heading","Class presence",{section="classes",caption="Online / total members"})
    for _,entry in ipairs(model.classes)do add("class",entry.label,{entry=entry,maximum=math.max(1,entry.total),section="classes"})end
    if #model.classes==0 then add("text","Class information is not available yet.",{section="classes"})end
    add("heading","Where members are",{section="locations",caption="Online members by location"})
    for _,entry in ipairs(model.zones)do add("zone",entry.label,{entry=entry,section="locations"})end
    if #model.zones==0 then add("text","No members are currently online.",{section="locations"})end
  else
    local query=(self.infoQuery or ""):lower()
    local order=self.rosterOrder
    for _,person in ipairs(sortedMembers(self))do
      if (not self.infoClass or self.infoClass==((person.classFile or "")~="" and person.classFile or person.class))
        and (not self.infoZone or self.infoZone==person.zone or self.infoZone=="Location unavailable" and (person.zone or "")=="")
        and (not self.infoScope or self.infoScope=="online" and person.online or self.infoScope=="offline" and not person.online)
        and (not self.infoMyZone or zone~="" and zone==person.zone)
        and (not self.infoFavorites or (order and order.members==self.members and order.favorites[person])
          or (not order or order.members~=self.members) and self:IsMemberFavorite(person))
        and self:MatchesGuildMember(person,query) then
        add("member",person.name,{person=person,key=person.key,guild=person.guildKey})
      end
    end
    self.infoResultCount=#rows
    if #rows==0 then add("text","No members match these filters. Try clearing filters or changing the presence filter.")end
  end
  return rows
end
local function measure(p,value,width,minimum)
  p.measure:SetWidth(math.max(1,width));p.measure:SetText(value)
  return math.max(minimum,math.ceil(p.measure:GetStringHeight())+2)
end
local function layoutSpecs(self,p,width,size)
  local top,title,member=0,wm():WindowTitleSize(),wm():MemberListSize()
  local twoColumns=self.infoTab~="members" and width>=math.max(OVERVIEW_COLUMN_MIN,size*22)*2+COLUMN_GAP
  local columnWidth=twoColumns and (width-COLUMN_GAP)/2 or width
  local sectionBottom={}
  self:StyleGuildText(p.measure)
  p.measure:SetWordWrap(true)
  if p.measure.SetNonSpaceWrap then p.measure:SetNonSpaceWrap(true)end
  for index,row in ipairs(self.infoDashboardSpecs)do
    local split=twoColumns and (row.section=="classes" or row.section=="locations")
    row.order=index;row.x=split and row.section=="locations" and columnWidth+COLUMN_GAP or 0
    row.width=split and columnWidth or width
    row.top=split and sectionBottom[row.section] or top
    if row.kind=="stats" then row.height=title+size+34
    elseif row.kind=="text" then row.height=measure(p,row.label,row.width,size+3)+8
    elseif row.kind=="heading" then
      row.gap=index==1 and 6 or SECTION_GAP
      row.captionHeight=row.caption and measure(p,row.caption,row.width,size+3) or 0
      row.height=row.gap+title+row.captionHeight+9
    elseif row.kind=="member" then row.height=math.max(member,size)+size+10
    else
      local entry=row.entry
      row.count=row.kind=="class" and (entry.count.." / "..entry.total) or (entry.count.." Online")
      p.measure:SetText(row.count)
      row.countWidth=math.min(row.width*.55,wm():TextWidth(p.measure,row.count,size)+8)
      row.line=measure(p,row.label,row.width-row.countWidth-8,size+4)
      row.previewHeight=row.kind=="zone" and measure(p,entry.preview,row.width,size+3) or 0
      row.height=row.line+(row.kind=="class" and 18 or row.previewHeight+9)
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
function G:RefreshGuildDashboard()
  local p=self.infoDrawer;self:EnsureGuildDashboard();p.body:Hide()
  p.back:Hide();p.whisper:Hide();p.invite:Hide();p.favorite:Hide();p.detail:Hide()
  local width=math.max(1,p.child:GetWidth()-wm():ScrollRightInset(0))
  local size=p.messageSize or Core.db.profile.messageFontSize or 13
  local zone,motd,description,rank="","","",""
  if self.infoTab=="members" then
    for i,b in ipairs(p.scopes)do
      b.selected=i==1 and not self.infoScope or i==2 and self.infoScope=="online" or i==3 and self.infoScope=="offline"
      b:Refresh()
    end
    p.myZone.selected=self.infoMyZone;p.myZone:Refresh()
    p.favorites.selected=self.infoFavorites;p.favorites:Refresh()
    p.clearFilter:SetEnabled(self.infoClass~=nil or self.infoZone~=nil or self.infoScope~=nil or self.infoFavorites==true or (self.infoQuery or "")~="")
    for i,b in ipairs(p.sortButtons)do
      b.selected=(self.infoSort or "name")==columns[i][1];b.tip="Sort by "..columns[i][2]:lower()..(b.selected and self.infoDescending and " (descending)" or " (ascending)");b:Refresh()
    end
    if self.infoMyZone then zone=self:CurrentZone()end
  else
    motd=self:GuildAnnouncement() or ""
    description=guildDescription()
    local _,value=GetGuildInfo("player");rank=text(value)
  end
  local stamp=table.concat({self.infoTab or "overview",self.infoQuery or "",self.infoClass or "",self.infoZone or "",
    self.infoScope or "",self.infoSort or "",tostring(self.infoDescending),tostring(self.infoFavorites),tostring(self.infoMyZone),
    tostring(Core.db.profile.guildChat.publicNotes),zone,width,size,wm():WindowTitleSize(),wm():MemberListSize(),
    Core.db.profile.messageFont or "",motd,description,rank},"\0")
  if stamp~=self.infoDashboardStamp or self.infoSnapshot~=self.members or self.infoOrder~=self.rosterOrder or self.infoDashboardGuild~=self.currentGuild then
    self.infoDashboardSpecs=self:GuildDashboardSpecs(motd,description,rank,zone)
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
    if context=="" and self.infoClass then
      for _,entry in ipairs(self:GuildDashboardModel().classes)do if entry.key==self.infoClass then context=wm():FormatPersonName(entry.label,entry);break end end
    end
    local count=tostring(self.infoResultCount or 0)
    p.directorySummary:SetText(context~="" and count.." · "..context or count..(self.infoResultCount==1 and " result" or " results"))
  end
  self:RenderGuildDashboardRows();wm():UpdateListScrollIndicator(p.scroll,p.child,p:IsShown())
end
local function renderMember(row,spec,width,size)
  local person=spec.person
  local member=wm():MemberListSize()
  local compact=width<math.max(460,member*30,size*31)
  local detail=compact and math.min(size,14) or size
  local second=math.max(member,size)+6
  local alpha=person.online and 1 or .76
  local name,level,rank,location=unpack(row.labels)
  wm():ApplyMemberFont(name)
  local color=wm():PersonColor(person.name,person)
  if color then name:SetTextColor(color.r,color.g,color.b) end
  name:SetText(wm():FormatPersonName(person.name,person))
  level:SetText(person.level and person.level>0 and tostring(person.level) or "")
  rank:SetText(text(person.rank))
  location:SetText(person.online and text(person.zone) or "Offline")
  -- In narrow rooms the name gets a full line alongside the level.
  -- Rank and location move beside the class on the supporting line.
  local x=0
  for i,label in ipairs(row.labels)do
    local y,cell=(spec.height-detail-3)/2,width*columns[i][3]
    if i==1 then y=3;if compact then cell=width*.84 end end
    if i~=1 and compact then
      theme():WorkspaceFont(label,detail)
      if i==2 then y=4;cell=width*.16
      else y=second;x=width*(i==3 and .33 or .64);cell=width*(i==3 and .31 or .36)end
    end
    place(label,x,y,cell-4,i==1 and member+4 or detail+3)
    label:SetAlpha(alpha);label:Show()
    x=x+cell
  end
  place(row.sub,0,second,width*(compact and .33 or columns[1][3])-4,detail+3)
  wm():StylePersonDetail(theme(),row.sub,{class=person.class,classFile=person.classFile,online=person.online},nil,detail)
  row.sub:SetTextColor(.73,.79,.84);row.sub:SetAlpha(alpha)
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
      row.track=row:CreateTexture(nil,"BACKGROUND");row.track:SetHeight(3);row.track:SetPoint("BOTTOMLEFT",0,7);row.track:SetPoint("BOTTOMRIGHT",0,7);row.track:SetColorTexture(1,1,1,.045)
      row.bar=row:CreateTexture(nil,"BACKGROUND");row.bar:SetPoint("BOTTOMLEFT",0,7);row.bar:SetHeight(3)
      row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetHeight(1);row.rule:SetColorTexture(.65,.7,.75,.08)
      for i=1,4 do row.labels[i]=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")end
      row.sub=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      for i,label in ipairs({"Online","Offline","Members"})do
        local b=wm():CreateTextAction(row,label,function()
          if not row.spec or row.spec.kind~="stats" or self.infoMode~="guild" or not p:IsVisible()
            or self.currentGuild~=self.infoDashboardGuild or self.members~=self.infoSnapshot then return end
          self:OpenGuildDirectory(nil,nil,i==1 and "online" or i==2 and "offline" or "all")
        end)
        b.value=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont");b.value:SetPoint("TOPLEFT",8,-9);b.value:SetPoint("TOPRIGHT",-8,-9);b.value:SetJustifyH("LEFT");b.value:SetWordWrap(false)
        b.caption=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont");b.caption:SetPoint("BOTTOMLEFT",8,9);b.caption:SetPoint("BOTTOMRIGHT",-8,9);b.caption:SetJustifyH("LEFT");b.caption:SetWordWrap(false);b.caption:SetText(label)
        row.stats[i]=b
      end
      row:SetScript("OnMouseDown",function()row.pressedSpec=row.spec end)
      row:SetScript("OnClick",function()
        local current=row.spec
        local pressed=row.pressedSpec;row.pressedSpec=nil
        if not current or pressed and pressed~=current or self.infoMode~="guild" or not p:IsVisible()
          or self.currentGuild~=self.infoDashboardGuild or self.members~=self.infoSnapshot then return end
        if current.kind=="class" then self:OpenGuildDirectory(current.entry.key,nil,current.entry.count>0 and "online" or "all")
        elseif current.kind=="zone" then self:OpenGuildDirectory(nil,current.entry.key)
        elseif current.kind=="member" then
          local person=self.memberByName and self.memberByName[current.key]
          if person and person==current.person and person.guildKey==current.guild and current.guild==self.currentGuild then self:ShowMemberCard(person)end
        end
      end)
      row:SetScript("OnEnter",function()
        local current=row.spec
        if not current or self.infoMode~="guild" or not p:IsShown()then return end
        if current.kind=="member" then
          local person=self.memberByName and self.memberByName[current.key]
          if person~=current.person or not self:IsCurrentMember(person) then return end
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(wm():FormatPersonName(person.name,person),1,1,1)
          GameTooltip:AddLine((person.level and person.level>0 and person.level.." · " or "")..text(person.class),.7,.75,.8)
          GameTooltip:AddLine(text(person.rank).." · "..(person.online and text(person.zone) or "Offline"),.65,.7,.75)
          if Core.db.profile.guildChat.publicNotes and person.note~="" then GameTooltip:AddLine(text(person.note),.65,.7,.75,true)end
          Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
        elseif current.kind=="class" or current.kind=="zone" then
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(current.label,.9,.92,.94);GameTooltip:AddLine(current.kind=="class" and (current.entry.count.." Online / "..current.entry.total.." members") or current.entry.preview,.75,.8,.85,true);GameTooltip:AddLine("Click to view members",.65,.7,.75);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
        end
        if current.kind=="member" or current.kind=="class" or current.kind=="zone" then row.fill:SetColorTexture(1,1,1,.04)end
      end)
      row:SetScript("OnLeave",function()row.fill:SetColorTexture(1,1,1,row.baseAlpha or 0);GameTooltip:Hide()end)
      row:SetScript("OnHide",function()row.fill:SetColorTexture(0,0,0,0);row.spec=nil;self:BindGuildLinks(row,row.labels[1],nil) end)
    end
    if row.spec~=spec and GameTooltip.IsOwned and GameTooltip:IsOwned(row)then GameTooltip:Hide()end
    row.spec=spec;row:ClearAllPoints();row:SetPoint("TOPLEFT",spec.x or 0,-spec.top);row:SetSize(width,spec.height)
    row.baseAlpha=spec.kind=="member" and spec.order%2==0 and .018 or 0
    row.fill:SetColorTexture(1,1,1,row.baseAlpha);row.bar:Hide();row.track:Hide();row.sub:Hide();row.sub:SetAlpha(1);row.sub:SetTextColor(.6,.67,.73)
    row.rule:SetShown(spec.kind=="member");row.rule:ClearAllPoints();row.rule:SetPoint("BOTTOMLEFT");row.rule:SetPoint("BOTTOMRIGHT");row.rule:SetColorTexture(.65,.7,.75,.06)
    for _,b in ipairs(row.stats)do b:Hide()end
    for _,label in ipairs(row.labels)do label:Hide();label:ClearAllPoints();label:SetWordWrap(false);label:SetJustifyH("LEFT");label:SetJustifyV("TOP");label:SetTextColor(.72,.76,.81);self:StyleGuildText(label);label:SetAlpha(1)end
    local first=row.labels[1]
    if not spec.raw or spec.raw=="" then self:BindGuildLinks(row,first,nil)end
    if spec.kind=="stats" then
      local counts={spec.model.online,spec.model.total-spec.model.online,spec.model.total}
      local cell=(width-SUMMARY_GAP*2)/3
      for i,b in ipairs(row.stats)do
        b:ClearAllPoints();b:SetPoint("TOPLEFT",(i-1)*(cell+SUMMARY_GAP),0);b:SetSize(math.max(1,cell),spec.height-6);b:GetFontString():Hide()
        wm():ApplyWindowTitle(b.value);b.value:SetHeight(title+5);b.value:SetText(counts[i])
        local r,g,blue=theme():InterfaceAccent();b.value:SetTextColor(i==1 and r or .84,i==1 and g or .87,i==1 and blue or .91)
        theme():WorkspaceFont(b.caption,math.min(size,math.max(10,math.floor((cell-16)/4.8))));b.caption:SetHeight(size+3);b.caption:SetTextColor(.75,.8,.85);b:Show()
      end
    elseif spec.kind=="member" then
      renderMember(row,spec,width,size)
    else
      first:SetPoint("TOPLEFT",0,-4);first:SetWidth(width);first:SetText(spec.label);first:SetAlpha(1);first:SetHeight(spec.height-4);first:Show()
      if spec.kind=="text" then
        first:SetWordWrap(true);first:SetTextColor(.86,.88,.91)
        if first.SetNonSpaceWrap then first:SetNonSpaceWrap(true)end
        if spec.raw and spec.raw~="" then self:BindGuildLinks(row,first,spec.raw)end
      elseif spec.kind=="heading" then
        first:ClearAllPoints();first:SetPoint("TOPLEFT",0,-spec.gap);first:SetHeight(title+5);wm():ApplyWindowTitle(first);first:SetTextColor(.88,.86,.78)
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
          row.bar:SetWidth(math.max(1,width*spec.entry.count/spec.maximum));row.bar:SetColorTexture(color and color.r or .68,color and color.g or .58,color and color.b or .36,.65);row.bar:SetShown(spec.entry.count>0)
        else
          place(row.sub,0,spec.line+6,width,spec.previewHeight)
          self:StyleGuildText(row.sub);row.sub:SetWordWrap(true);row.sub:SetText(spec.entry.preview);row.sub:SetTextColor(.75,.8,.85);row.sub:Show()
        end
      end
    end
    row:Show()
    end
  end
  for i=slot+1,#p.dashboardRows do p.dashboardRows[i]:Hide()end
end
