local Core=unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local function theme()return Core:GetModule("Whispers")end
local function wm()return Core.Components.WindowManager end
local function safe(value,limit)
  if _G.canaccessvalue and not _G.canaccessvalue(value)then return ""end
  return type(value)=="string" and value:sub(1,limit or 1024):gsub("|","||") or ""
end
local function state()
  local s=Core.db.char.guildChat
  theme():MigratePersonFavorites()
  if s.favoriteGuild~=G.currentGuild then s.favoriteGuild=G.currentGuild;s.memberPins={}end
  s.memberPins=s.memberPins or {};return s
end
function G:IsMemberFavorite(member)
  state()
  return member and member.guildKey==self.currentGuild and theme():IsPersonFavorite(member.key)
end
function G:IsMemberPinned(member)
  return member and member.guildKey==self.currentGuild and state().memberPins[member.key]==true
end
function G:ToggleMemberPin(member)
  if not member or member.guildKey~=self.currentGuild then return end
  local pins=state().memberPins
  if pins[member.key]then pins[member.key]=nil else
    local count=0;for _ in pairs(pins)do count=count+1 end
    if count>=200 then self:Report(L("You can pin up to 200 guild members."));return end
    pins[member.key]=true
  end
  self:FilterRoster(false)
end
function G:ToggleMemberFavorite(member)
  if not member or member.guildKey~=self.currentGuild then return end
  state()
  if theme().RememberPersonDetails then theme():RememberPersonDetails(member.name,member)end
  theme():SetPersonFavorite(member.key,member.name,not self:IsMemberFavorite(member))
end
function G:SetRosterFilter(key)
  if key~="all" and key~="zone" and key~="favorites"then return end
  self.rosterFilter=key;self:FilterRoster()
end
function G:LayoutRosterFilters(top,width)
  if not self.rosterFilters then
    local bar=CreateFrame("Frame",nil,self.panel);self.rosterFilters=bar;bar.buttons={}
    for _,entry in ipairs({{"all",L("Online"),L("Online members; include offline members in settings.")},{"zone",L("Zone"),L("Online members in your current zone.")},{"favorites","",L("Your favorite guild members, including offline members.")}})do
      local key,label,tip=entry[1],entry[2],entry[3]
      local b=CreateFrame("Button",nil,bar);bar.buttons[#bar.buttons+1]=b;b.key=key
      b:SetNormalFontObject("SunderChatDockFont");b:SetText(label~="" and label or " ")
      b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
      b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetPoint("BOTTOMLEFT",3,0);b.indicator:SetPoint("BOTTOMRIGHT",-3,0);b.indicator:SetHeight(1)
      b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\favorite.tga");b.icon:SetSize(12,12);b.icon:SetPoint("CENTER");b.icon:SetShown(key=="favorites")
      local function style()wm():StyleFilterButton(b,(self.rosterFilter or "all")==key,b.hovered,theme():InterfaceAccent())end
      b:SetScript("OnEnter",function()
        b.hovered=true;style();GameTooltip:SetOwner(b,"ANCHOR_TOP")
        GameTooltip:AddLine(key=="favorites" and L("Favorite members") or b:GetText(),1,1,1)
        GameTooltip:AddLine(key=="all" and Core.db.profile.guildChat.offline and L("All members, including offline members.") or tip,.7,.75,.8,true)
        Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
      end)
      b:SetScript("OnLeave",function()b.hovered=nil;style();GameTooltip:Hide()end)
      b:SetScript("OnClick",function()self:SetRosterFilter(key)end)
    end
  end
  local bar=self.rosterFilters;local pad=theme():BodyPadding()
  local size=math.max(math.min(12,theme():InterfaceTextSize()),wm():PersonDetailSize(theme()))
  local height=math.max(22,size+6)
  bar:SetShown(not self.compact)
  if self.compact then return top end
  local first,zone=bar.buttons[1],bar.buttons[2]
  first:SetText(Core.db.profile.guildChat.offline and L("All") or L("Online"))
  local function measure(button)
    local label=button:GetFontString()
    theme():WorkspaceFont(label,size)
    local path,_,flags=label:GetFont()
    if path then label:SetFont(path,size,flags or "")end
    return wm():TextWidth(label,button:GetText(),size)+6
  end
  local firstWidth,zoneWidth=measure(first),measure(zone)
  -- Preserve a readable Zone label between two icon targets at the narrowest widths.
  pad=math.min(pad,math.max(0,math.floor((width-zoneWidth-32)/2)))
  local available=math.max(3,width-pad*2)
  bar:ClearAllPoints();bar:SetPoint("TOPLEFT",self.panel,"TOPLEFT",pad,-top);bar:SetSize(available,height)
  local starWidth=math.max(1,math.min(24,math.floor((available-zoneWidth)/2)))
  local room=available-starWidth
  local compact=firstWidth+zoneWidth>room
  first.icon:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\roster.tga");first.icon:SetShown(compact)
  first:GetFontString():SetShown(not compact)
  firstWidth=compact and starWidth or firstWidth+math.floor((room-firstWidth-zoneWidth)/2)
  local offset=0
  for _,b in ipairs(bar.buttons)do
    local cell=b==first and firstWidth or b==zone and room-firstWidth or starWidth
    b:ClearAllPoints();b:SetPoint("TOPLEFT",offset,0);b:SetSize(cell,height)
    local label=b:GetFontString()
    label:ClearAllPoints();label:SetPoint("CENTER",b,"CENTER",0,0);label:SetSize(math.max(1,cell-4),height-2)
    label:SetWordWrap(false);label:SetJustifyH("CENTER");label:SetJustifyV("MIDDLE")
    wm():StyleFilterButton(b,(self.rosterFilter or "all")==b.key,b.hovered,theme():InterfaceAccent())
    offset=offset+cell
  end
  return top+height+4
end
function G:EnsureGuildInfo()
  if self.infoDrawer then return end
  local panel=CreateFrame("Frame",nil,self.room.hubContent);self.infoDrawer=panel
  panel:SetFrameLevel(self.room.hubContent:GetFrameLevel()+12)
  panel:EnableMouse(true);wm():StyleInsetPanel(panel,self.room)
  panel.title=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.title:SetJustifyH("LEFT");panel.title:SetWordWrap(false);panel.title:SetTextColor(.84,.87,.91)
  panel.detail=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  panel.close=theme():IconButton(panel,"close",L("Close guild information"),function()self:CloseGuildInfo()end)
  panel.back=theme():IconButton(panel,"left",L("Guild overview"),function()self:ShowGuildInfo()end)
  local viewport=CreateFrame("Frame",nil,panel);panel.viewport=viewport;viewport:SetClipsChildren(true)
  local scroll=CreateFrame("ScrollFrame",nil,viewport);panel.scroll=scroll;scroll:SetAllPoints(viewport);scroll:SetClipsChildren(true)
  local child=CreateFrame("Frame",nil,scroll);panel.child=child;scroll:SetScrollChild(child)
  panel.body=child:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.body:SetJustifyH("LEFT");panel.body:SetWordWrap(true);panel.body:SetTextColor(.68,.72,.78)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel",function(_,delta)
    scroll:SetVerticalScroll(math.max(0,math.min(math.max(0,child:GetHeight()-scroll:GetHeight()),scroll:GetVerticalScroll()-delta*28)))
    wm():UpdateListScrollIndicator(scroll,child,true)
  end)
  panel.whisper=wm():CreateTextAction(panel,L("Whisper"),function()self:OpenWhisper(self:CardMember())end)
  panel.invite=wm():CreateTextAction(panel,L("Invite"),function()self:InviteMember(self:CardMember())end)
  panel.favorite=theme():IconButton(panel,"favorite",L("Favorite / unfavorite this person"),function()self:ToggleMemberFavorite(self:CardMember())end)
  panel:Hide()
end
function G:CardMember()
  if self.infoGuild~=self.currentGuild then return end
  return self.infoMember and self.memberByName and self.memberByName[self.infoMember]
end
function G:CanInviteMember(member)
  if not member or not member.online or member.guildKey~=self.currentGuild or InCombatLockdown()then return false end
  local unit=UnitName and UnitName("player")
  if unit and member.name==unit then return false end
  local invite=C_PartyInfo and C_PartyInfo.InviteUnit or _G.InviteUnit
  if not invite then return false end
  if IsInGroup and IsInGroup()then return UnitIsGroupLeader and UnitIsGroupLeader("player") or UnitIsGroupAssistant and UnitIsGroupAssistant("player") or false end
  return true
end
function G:InviteMember(member)
  if not self:CanInviteMember(member)then return end
  local invite=C_PartyInfo and C_PartyInfo.InviteUnit or _G.InviteUnit
  invite(member.name)
end
function G:ShowGuildInfo()
  if not self.room then return end
  Core:GetModule("UIManager"):ReleaseMessageInput(self.frame)
  self.infoMode="guild";self.infoMember=nil;self:EnsureGuildInfo();self.infoDrawer.scroll:SetVerticalScroll(0);self:RoomContentChanged()
end
function G:ShowMemberCard(member)
  if not member or member.guildKey~=self.currentGuild then return end
  self.infoMode="member";self.infoMember=member.key;self.infoGuild=self.currentGuild;self:EnsureGuildInfo();self.infoDrawer.scroll:SetVerticalScroll(0);self:RoomContentChanged()
end
function G:ToggleGuildInfo()
  if self.infoMode=="guild"then self:CloseGuildInfo()else self:ShowGuildInfo()end
end
function G:CloseGuildInfo()
  self.infoMode=nil;self.infoMember=nil
  if self.infoDrawer then self.infoDrawer:Hide()end
  if self.room then self:RoomContentChanged()end
end
function G:RefreshGuildInfo()
  if not self.infoMode or not self.infoDrawer then return end
  local p=self.infoDrawer;local person=self:CardMember();local lines={}
  local function section(label,value)
    value=safe(value,4096);if value~=""then lines[#lines+1]="|cffc0c7d0"..label.."|r\n"..value end
  end
  if self.infoMode=="member"then
    self:HideGuildDashboard();p.body:Show()
    p.title:SetText(person and wm():FormatPersonName(safe(person.name),person) or L("Member unavailable"))
    wm():StylePersonDetail(theme(),p.detail,person)
    if person then
      section(L("Status"),person.online and L("Online") or L("Offline"))
      section(L("Zone"),person.zone);section(L("Guild rank"),person.rank)
      if Core.db.profile.guildChat.publicNotes then section(L("Public note"),person.note)end
    else section(L("Roster changed"),L("This member is no longer in the current guild roster."))end
  else
    self:RefreshGuildDashboard();return
  end
  p.back:SetShown(self.infoMode=="member")
  p.whisper:SetShown(self.infoMode=="member");p.invite:SetShown(self.infoMode=="member");p.favorite:SetShown(self.infoMode=="member")
  p.whisper:SetEnabled(person and person.online and not InCombatLockdown() or false)
  p.invite:SetEnabled(self:CanInviteMember(person))
  p.favorite:SetEnabled(person~=nil);wm():SetActionSelected(p.favorite,self:IsMemberFavorite(person),"favorite")
  p.body:SetText(table.concat(lines,"\n\n"));theme():WorkspaceFont(p.body,theme():InterfaceTextSize())
  p.body:SetJustifyH("LEFT");p.body:SetJustifyV("TOP");p.body:SetWordWrap(true);p.body:SetHeight(0)
  local textHeight=math.max(1,p.body:GetStringHeight())
  p.body:SetHeight(textHeight);p.child:SetHeight(textHeight+8)
  p.scroll:SetVerticalScroll(math.max(0,math.min(p.scroll:GetVerticalScroll(),p.child:GetHeight()-p.scroll:GetHeight())))
  wm():UpdateListScrollIndicator(p.scroll,p.child,true)
end
function G:LayoutGuildInfo(sidebar,top,height)
  if not self.infoMode then self.room.minimumContentHeight=nil;if self.infoDrawer then self.infoDrawer:Hide()end;return 0,false end
  self:EnsureGuildInfo()
  local p=self.infoDrawer;wm():StyleInsetPanel(p,self.room);local room=self.room.hub:GetWidth()-sidebar
  local replace=self.infoMode=="guild" or room<520;local width=replace and room or 280
  p.insetRule:SetShown(not replace)
  local pad=theme():BodyPadding();local size=theme():InterfaceTextSize()
  p:ClearAllPoints();p:SetPoint("TOPRIGHT",self.room.hubContent,"TOPRIGHT",0,-top);p:SetSize(math.max(1,width),math.max(1,height-top));p:Show()
  p.close:ClearAllPoints();p.close:SetPoint("TOPRIGHT",-pad,-pad);p.close:SetSize(22,22)
  p.back:ClearAllPoints();p.back:SetPoint("TOPLEFT",pad,-pad);p.back:SetSize(22,22)
  local titleLeft=pad+(self.infoMode=="member" and 26 or 0)
  p.title:ClearAllPoints();p.title:SetPoint("TOPLEFT",titleLeft,-pad);p.title:SetPoint("TOPRIGHT",-pad-26,-pad);p.title:SetHeight(size+4);theme():WorkspaceFont(p.title,size)
  if self.infoMode=="member"then p.title:SetJustifyH("LEFT");p.title:SetWordWrap(false)end
  p.detail:ClearAllPoints();p.detail:SetPoint("TOPLEFT",titleLeft,-pad-size-8);p.detail:SetPoint("TOPRIGHT",-pad,-pad-size-8);p.detail:SetHeight(size+3);wm():ApplyPersonDetailFont(theme(),p.detail)
  local footer=self.infoMode=="member" and 38 or pad
  p.viewport:ClearAllPoints();p.viewport:SetPoint("TOPLEFT",pad,-pad-size*2-18);p.viewport:SetPoint("BOTTOMRIGHT",-pad,footer)
  p.child:SetWidth(math.max(1,width-pad*2));p.body:ClearAllPoints();p.body:SetPoint("TOPLEFT");p.body:SetWidth(math.max(1,width-pad*2-wm():ScrollRightInset(0)))
  p.whisper:ClearAllPoints();p.whisper:SetPoint("BOTTOMLEFT",pad,pad);p.whisper:SetSize(math.max(1,(width-pad*2-34)/2),24)
  p.invite:ClearAllPoints();p.invite:SetPoint("LEFT",p.whisper,"RIGHT",4,0);p.invite:SetSize(math.max(1,(width-pad*2-34)/2),24)
  p.favorite:ClearAllPoints();p.favorite:SetPoint("BOTTOMRIGHT",-pad,pad);p.favorite:SetSize(24,24)
  for _,button in ipairs({p.whisper,p.invite})do
    theme():WorkspaceFont(button:GetFontString(),size)
  end
  self:LayoutGuildDashboard(width,pad,size)
  local minimum=self.room.minimumContentHeight
  if minimum and height<minimum then self.room.hub:SetHeight(minimum);p:SetHeight(minimum-top) end
  self:RefreshGuildInfo()
  if p.scroll.UpdateScrollChildRect then p.scroll:UpdateScrollChildRect()end
  return replace and 0 or width,replace
end
