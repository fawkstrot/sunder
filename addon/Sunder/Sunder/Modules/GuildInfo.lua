local Core=unpack(select(2,...))
local L=Core.Translate or string.format
local G=Core:GetModule("GuildChat")
local function theme()return Core:GetModule("Whispers")end
local function wm()return Core.Components.WindowManager end
local function safe(value,limit)
  if _G.canaccessvalue and not _G.canaccessvalue(value) or _G.issecretvalue and _G.issecretvalue(value)then return ""end
  return type(value)=="string" and value:sub(1,limit or 1024):gsub("|","||") or ""
end
-- Announcements are plain player text. Only Sunder's validated, visible web
-- addresses can become actions. Never pass guild-provided markup to SetItemRef.
function G:GuildLinkText(value)
  local text=safe(value,4096)
  local processor=Core:GetModule("TextProcessing",true)
  return processor and processor:DecorateWebLinks(text) or text
end

local function guildAddress(row,link,text)
  local label=row.guildWebLabel
  if not label or G.infoMode~="guild" or G.infoTab~="overview" or not row:IsVisible()
    or not G.currentGuild or G.currentGuild~=row.guildWebOwner then return end
  if _G.canaccessvalue and (not canaccessvalue(link) or not canaccessvalue(text))
    or _G.issecretvalue and (issecretvalue(link) or issecretvalue(text)) then return end
  if type(link)~="string" or link:sub(1,10)~="sunderweb:" then return end
  local url=Core:GetModule("TextProcessing"):WebAddressFromLink(link,text)
  if url and (label:GetText() or ""):find("|H"..link.."|h"..url.."|h",1,true) then return url end
end

local function clickGuildLink(row,link,text,button)
  if button~="LeftButton" then return end
  local url=guildAddress(row,link,text)
  if url then Core:GetModule("ChatCopy"):ShowWebAddress(url) end
end
local function enterGuildLink(row,link,text,...)
  if not guildAddress(row,link,text) then return end
  Core:GetModule("Hyperlinks"):ShowLinkHint(row,link,text,row.guildWebLabel,...)
end
local function leaveGuildLink(row,link)
  Core:GetModule("Hyperlinks"):HideLinkHint(row,link)
end
function G:BindGuildLinks(row,label,source)
  local text=source and self:GuildLinkText(source)
  if text then label:SetText(text) end
  local active=text and text:find("|Hsunderweb:",1,true) and row.SetHyperlinksEnabled
  if active and not row.guildWebBound then
    row.guildWebBound=true
    row:SetScript("OnHyperlinkClick",clickGuildLink)
    row:SetScript("OnHyperlinkEnter",enterGuildLink)
    row:SetScript("OnHyperlinkLeave",leaveGuildLink)
  end
  if row.guildWebBound then
    if row.guildWebLabel and (row.guildWebLabel~=label or row.guildWebText~=text or row.guildWebOwner~=self.currentGuild) then
      leaveGuildLink(row)
    elseif row.hotLink then
      Core:GetModule("Hyperlinks"):RefreshLinkHint(row)
    end
    row.guildWebText=active and text or nil
    row:SetHyperlinksEnabled(not not active)
    row.guildWebLabel=active and label or nil
    row.guildWebOwner=active and self.currentGuild or nil
  end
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
  if not self:IsCurrentMember(member) then return end
  local pins=state().memberPins
  if pins[member.key]then pins[member.key]=nil else
    local count=0;for _ in pairs(pins)do count=count+1 end
    if count>=200 then self:Report(L("You can pin up to 200 guild members."));return end
    pins[member.key]=true
  end
  self:FilterRoster(false)
end
function G:ToggleMemberFavorite(member)
  if not self:IsCurrentMember(member) then return end
  state()
  if theme().RememberPersonDetails then theme():RememberPersonDetails(member.name,member)end
  theme():SetPersonFavorite(member.key,member.name,not self:IsMemberFavorite(member))
end
function G:SetRosterFilter(key)
  if key~="all" and key~="zone" and key~="favorites"then return end
  self.rosterFilter=key;self:FilterRoster()
end
-- One short line also works for an icon-only filter. A second, wrapped
-- description can otherwise inherit the width of a one-word heading.
function G:ShowGuildFilterTip(button,tip)
  if not tip then return end
  GameTooltip:SetOwner(button,"ANCHOR_TOP")
  GameTooltip:AddLine(tip,.8,.83,.88)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
  GameTooltip:Show()
end
function G:RosterFilterHeight()return math.max(22,theme():ConversationFontSize()+6)end
function G:LayoutRosterFilters(top,width)
  if not self.rosterFilters then
    local bar=CreateFrame("Frame",nil,self.panel);self.rosterFilters=bar;bar.buttons={}
    for _,entry in ipairs({
      {"all",L("Online"),L("Online members only. Enable offline members in Guild settings.")},
      {"zone",L("Zone"),L("Online in your zone")},
      {"favorites","",L("Favorites, including offline members")},
    })do
      local key,label,tip=entry[1],entry[2],entry[3]
      local b=CreateFrame("Button",nil,bar);bar.buttons[#bar.buttons+1]=b;b.key=key
      b:SetNormalFontObject("SunderChatDockFont");b:SetText(label~="" and label or " ")
      b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
      b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetPoint("BOTTOMLEFT",3,0);b.indicator:SetPoint("BOTTOMRIGHT",-3,0);b.indicator:SetHeight(1)
      b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\favorite.tga");b.icon:SetSize(12,12);b.icon:SetPoint("CENTER");b.icon:SetShown(key=="favorites")
      local function style()wm():StyleFilterButton(b,(self.rosterFilter or "all")==key,b.hovered,theme():InterfaceAccent())end
      wm():BindFilterButton(b,style,function()
        self:ShowGuildFilterTip(b,key=="all" and Core.db.profile.guildChat.offline and L("All members, including offline members.") or tip)
      end)
      b:SetScript("OnClick",function()self:SetRosterFilter(key)end)
    end
  end
  local bar=self.rosterFilters;local pad=theme():BodyPadding()
  local size=theme():ConversationFontSize()
  local height=self:RosterFilterHeight()
  bar:SetShown(not self.compact)
  if self.compact then return top end
  local first,zone=bar.buttons[1],bar.buttons[2]
  first:SetText(Core.db.profile.guildChat.offline and L("All") or L("Online"))
  local function measure(button)
    local label=button:GetFontString()
    theme():ApplyConversationFont(label,button)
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
-- The scroll child already reserves both body insets. Extend only the
-- viewport so the rail sits at the drawer edge without rewrapping rows.
function G:LayoutGuildViewport(p,pad,top,bottom)
  p.viewport:ClearAllPoints()
  p.viewport:SetPoint("TOPLEFT",pad,-top)
  p.viewport:SetPoint("BOTTOMRIGHT",0,bottom)
end

function G:EnsureGuildInfo()
  if self.infoDrawer then return end
  local panel=CreateFrame("Frame",nil,self.room.hubContent);self.infoDrawer=panel
  panel:SetFrameLevel(self.room.hubContent:GetFrameLevel()+12)
  panel:EnableMouse(true);wm():StyleInsetPanel(panel,self.room)
  panel.title=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.title:SetJustifyH("LEFT");panel.title:SetWordWrap(false);panel.title:SetTextColor(.84,.87,.91)
  panel.memberRule=panel:CreateTexture(nil,"ARTWORK")
  panel.memberRule:SetColorTexture(.72,.48,.24,.48);panel.memberRule:SetHeight(1)
  panel.detail=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  panel.close=theme():IconButton(panel,"close",L("Close guild information"),function()self:CloseGuildInfo()end)
  panel.back=theme():IconButton(panel,"left",function()
    local tab=self.directoryAnchor and self.directoryAnchor.tab
    return tab=="activity" and L("Back to Activity") or tab=="overview" and L("Back to Overview") or L("Back to Members")
  end,function()self:ReturnToMembers()end)
  local viewport=CreateFrame("Frame",nil,panel);panel.viewport=viewport;viewport:SetClipsChildren(true)
  local scroll=CreateFrame("ScrollFrame",nil,viewport);panel.scroll=scroll;scroll:SetAllPoints(viewport);scroll:SetClipsChildren(true)
  local child=CreateFrame("Frame",nil,scroll);panel.child=child;scroll:SetScrollChild(child)
  panel.body=child:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.body:SetJustifyH("LEFT");panel.body:SetWordWrap(true);panel.body:SetTextColor(.68,.72,.78)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel",function(_,delta)
    local row=self.infoMode=="guild" and self.infoTab=="members" and self.infoDashboardSpecs and self.infoDashboardSpecs[1]
    local position=scroll:GetVerticalScroll()
    if row and row.kind=="member" then
      position=(math.floor(position/row.height+.5)-delta)*row.height
    else
      position=position-delta*28
    end
    scroll:SetVerticalScroll(math.max(0,math.min(child:GetHeight()-scroll:GetHeight(),position)))
    wm():UpdateListScrollIndicator(scroll,child,true)
  end)
  -- A roster refresh can update a card in place. Opening another card or
  -- hiding this one must retire presses before the same controls are reused.
  local function press(button) button.pressedCard=panel.cardRevision end
  local function recipient(button)
    local held=button.pressedCard
    button.pressedCard=nil
    if button:IsVisible() and (not held or held==panel.cardRevision) then return self:CardMember() end
  end
  panel.whisper=wm():CreateTextAction(panel,L("Whisper"),function()self:OpenWhisper(recipient(panel.whisper))end)
  panel.invite=wm():CreateTextAction(panel,L("Invite"),function()self:InviteMember(recipient(panel.invite))end)
  panel.remind=wm():CreateTextAction(panel,L("Notify when online"),function()self:ToggleGuildReminder(recipient(panel.remind))end)
  panel.favorite=theme():IconButton(panel,"favorite",L("Favorite / unfavorite this person"),function()self:ToggleMemberFavorite(recipient(panel.favorite))end)
  panel.cardRevision=0
  for _,button in ipairs({panel.whisper,panel.invite,panel.remind,panel.favorite}) do
    button:HookScript("OnMouseDown",press)
  end
  panel:SetScript("OnHide",function()
    panel.cardRevision=panel.cardRevision+1
    if self.infoMode and self.EndGuildVisit then self:EndGuildVisit(false) end
    if self.infoMode=="member" and self.ResetMemberActivity then self:ResetMemberActivity()end
  end)
  panel:Hide()
end
-- Resolve the active card by key. Each action checks its live slot exactly once,
-- including when called directly from a roster row instead of this card.
function G:CardMember()
  if self.infoMode~="member" or self.infoGuild~=self.currentGuild then return end
  local person=self.infoMember and self.memberByName and self.memberByName[self.infoMember]
  if person and person.guid==self.infoGuid then return person end
end
local function canInvite(member)
  if not member or not member.online or InCombatLockdown()then return false end
  local unit=UnitName and UnitName("player")
  if unit and member.name==unit then return false end
  local invite=C_PartyInfo and C_PartyInfo.InviteUnit or _G.InviteUnit
  if not invite then return false end
  if IsInGroup and IsInGroup()then return UnitIsGroupLeader and UnitIsGroupLeader("player") or UnitIsGroupAssistant and UnitIsGroupAssistant("player") or false end
  return true
end
function G:CanInviteMember(member)
  return self:IsCurrentMember(member) and canInvite(member)
end
function G:InviteMember(member)
  if not self:CanInviteMember(member)then return end
  local invite=C_PartyInfo and C_PartyInfo.InviteUnit or _G.InviteUnit
  invite(member.name)
end
function G:GuildInfoFullWidth()
  return self.infoMode=="guild" or self.infoMode=="member" and self.directoryAnchor~=nil
end
function G:CanSend()
  return not self.infoMode or not self:GuildInfoFullWidth() and self.column and self.column:IsShown()
end
function G:ShowGuildInfo(tab)
  if not self.room then return end
  Core:GetModule("UIManager"):ReleaseMessageInput(self.frame)
  if self.infoMode=="member" and self.ResetMemberActivity then self:ResetMemberActivity()end
  self.infoTab=tab or "overview";self.directoryAnchor=nil;self.infoOverviewPane=nil
  self.infoMode="guild";self.infoMember=nil
  self:EnsureGuildInfo()
  self:EnsureGuildDashboard()
  self:ResetGuildFilters()
  self.infoDrawer.scroll:SetVerticalScroll(0)
  self:RoomContentChanged()
end
function G:ShowMemberCard(member,source)
  if not self:IsCurrentMember(member) then return end
  self:EnsureGuildInfo()
  local p=self.infoDrawer
  p.cardRevision=p.cardRevision+1
  if self.infoMode=="guild" then
    local scroll=p.scroll:GetVerticalScroll()
    local anchor={scroll=scroll,key=member.key,tab=self.infoTab}
    if not source then
      for _,row in ipairs(p.dashboardRows or {})do
        if row.spec and row.spec.key==member.key then source=row.spec;break end
      end
    end
    if source and source.favoriteSlot and source.person==member then
      anchor.favoriteSlot,anchor.guid=source.favoriteSlot,member.guid
      anchor.favoriteIndex=p.overviewList.offset+source.favoriteSlot
      anchor.favoriteOffset=source.favoriteTop-scroll
    elseif source and source.key==member.key then
      anchor.offset=source.top-scroll;anchor.section=source.section
    end
    self.directoryAnchor=anchor
  end
  self.infoMode="member";self.infoMember=member.key;self.infoGuid=member.guid;self.infoGuild=self.currentGuild
  p.scroll:SetVerticalScroll(0)
  self:RoomContentChanged()
  if not self:CanSend() then Core:GetModule("UIManager"):ReleaseMessageInput(self.frame) end
end
function G:ReturnToMembers()
  local anchor=self.directoryAnchor
  if not anchor or self.infoGuild~=self.currentGuild then self:CloseGuildInfo();return end
  if self.ResetMemberActivity then self:ResetMemberActivity()end
  self.directoryAnchor=nil
  if anchor.favoriteSlot then self.infoDrawer.overviewList.returning=anchor end
  self.infoMode="guild";self.infoTab=anchor.tab;self.infoMember=nil;self.infoGuid=nil
  self:RoomContentChanged()
  local p=self.infoDrawer
  -- The guild can change rank or presence while a card is open. Keep the
  -- clicked person at the same screen position if still in these results.
  local scroll=anchor.scroll
  if anchor.offset then
    for _,spec in ipairs(self.infoDashboardSpecs or {})do
      if spec.key==anchor.key and spec.section==anchor.section then scroll=spec.top-anchor.offset;break end
    end
  end
  p.scroll:SetVerticalScroll(math.max(0,math.min(scroll,p.child:GetHeight()-p.scroll:GetHeight())))
  wm():UpdateListScrollIndicator(p.scroll,p.child,true)
end
function G:DismissGuildInfo(changedGuild,confirmedGuild)
  if self.EndGuildVisit then self:EndGuildVisit(changedGuild,confirmedGuild)end
  if self.ResetMemberActivity then self:ResetMemberActivity()end
  self.infoGuid=nil;self.infoExpandedMOTD=nil
  self.infoMode=nil;self.infoMember=nil;self.infoGuild=nil;self.directoryAnchor=nil
  if self.infoDrawer then self.infoDrawer:Hide()end
  if changedGuild then
    self.infoGrouping,self.infoOverviewPane=nil,nil
    self.infoDirectoryEntry,self.infoDirectoryCap=nil,nil
    self.infoVisitRows,self.infoAllVisits=nil,nil
    if self.infoDrawer then
      local p=self.infoDrawer
      self:HideGuildDashboard()
      self:HideGuildIdentity(p)
      if p.summary then p.summary.guild,p.summary.roster=nil,nil end
      self:ResetOverviewFavorites(self.infoDrawer)
      self.infoDrawer.chartLayout=nil
    end
    self.infoGroup,self.infoZone,self.infoScope,self.infoFavorites=nil,nil,nil,nil
    self.infoMyZone,self.infoPriorScope,self.infoPriorZone=nil,nil,nil
    self.infoQuery="";self.infoRosterSource=nil;self.infoRosterModel=nil
    self.infoDashboardStamp=nil;self.infoDashboardSpecs=nil
    self.infoSorted=nil;self.infoSnapshot=nil;self.infoOrder=nil;self.infoDashboardGuild=nil
    if self.infoDrawer and self.infoDrawer.search then self.infoDrawer.search:SetText("") end
  end
end
function G:CloseGuildInfo()
  if not self.infoMode then return end
  self:DismissGuildInfo()
  if not self.room then return end
  self:RoomContentChanged()
  if self:IsRoomConversationVisible() then
    if (self.unread or 0)>0 then self:AcknowledgeMessages() end
    self:SelectInput()
  end
end
-- The activity provider emits at most two headings and three excerpts each.
-- Separate regions keep timestamps aligned even when a message wraps.
local function layoutActivity(self,p,person,top,size)
  if not person and not p.activityCount then return top end
  local labels=p.activityLabels or {}
  p.activityLabels=labels
  local used,width=0,p.body:GetWidth()
  local function place(value,kind,left)
    used=used+1
    local label=labels[used]
    if not label then
      label=p.child:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      labels[used]=label
    end
    local w=math.max(1,width-left)
    if kind=="heading" then
      wm():ApplyWindowTitle(label)
      label:SetTextColor(.95,.78,.46)
    elseif kind=="time" then
      local font=math.min(wm():MemberDetailSize(),size-1)
      wm():ApplyMemberFont(label,font)
      label:SetTextColor(.63,.68,.74)
      label:SetText(value)
      w=math.min(w*.32,math.max(4*font,wm():TextWidth(label,value,font)+2))
    else
      self:StyleGuildText(label)
      label:SetTextColor(.88,.9,.94)
    end
    label:ClearAllPoints();label:SetPoint("TOPLEFT",left,-top)
    label:SetJustifyH("LEFT");label:SetJustifyV("TOP");label:SetWordWrap(true)
    if label.SetNonSpaceWrap then label:SetNonSpaceWrap(true)end
    label:SetWidth(w);label:SetHeight(0);label:SetText(value);label:Show()
    label:SetHeight(math.max(1,label:GetStringHeight()))
    return label
  end
  if person and self.AddMemberActivity then
    self:AddMemberActivity(person,function(heading,excerpts)
      top=top+math.max(12,size)
      top=top+place(safe(heading),"heading",0):GetHeight()
      for line in safe(excerpts,4096):gmatch("[^\n]+") do
        top=top+5
        -- GuildActivity normalizes body whitespace before adding two spaces
        -- between the localized age and message. Older lines may omit age.
        local age,body=line:match("^(.-)  (.+)$")
        local time=age and place(age,"time",0)
        local post=place(body or line,"message",time and time:GetWidth()+8 or 0)
        top=top+math.max(post:GetHeight(),time and time:GetHeight() or 0)
      end
    end)
  end
  for i=used+1,p.activityCount or 0 do labels[i]:Hide();labels[i]:SetText("") end
  p.activityCount=used>0 and used or nil
  return top
end
function G:RefreshGuildInfo()
  if not self.infoMode or not self.infoDrawer then return end
  local p=self.infoDrawer;local person=self:CardMember();local lines={}
  local function section(label,value)
    value=safe(value,4096)
    if value~="" then lines[#lines+1]="|cffbba47c"..safe(label).."|r  ·  "..value end
  end
  if self.infoMode=="member"then
    if not self:IsCurrentMember(person) then person=nil end
    self:HideGuildDashboard();p.body:Show()
    p.title:SetText(person and wm():FormatPersonName(safe(person.name),person) or L("Member unavailable"))
    wm():StylePersonDetail(theme(),p.detail,person,nil,wm():MemberDetailSize())
    if person then
      local status=person.online and "|cff87c999"..L("Online") or "|cffafb6c2"..L("Offline")
      lines[1]=status.."|r"..(person.online and person.zone~="" and person.zone and "  ·  "..safe(person.zone) or "")
      section(L("Guild rank"),person.rank)
      if Core.db.profile.guildChat.publicNotes then section(L("Public note"),person.note)end
    else section(L("Roster changed"),L("This member is no longer in the current guild roster."))end
  else
    if p.activityLabels then layoutActivity(self,p,nil,0)end
    p.memberRule:Hide();p.remind:Hide();self:RefreshGuildDashboard();return
  end
  p.back:SetShown(self.directoryAnchor~=nil)
  local online=person and person.online or false
  p.whisper:SetShown(online);p.invite:SetShown(online);p.favorite:SetShown(person~=nil)
  p.remind:SetShown(person~=nil and not online)
  if person and not online then
    local active=self:HasGuildReminder(person)
    wm():SetTextActionLabel(p.remind,active and L("Cancel alert") or L("Notify when online"))
    wm():LayoutTextActionLabel(p.remind)
  end
  p.favorite:ClearAllPoints()
  p.favorite:SetPoint("LEFT",online and p.invite or p.remind,"RIGHT",6,0)
  p.whisper:SetEnabled(person and person.online and not InCombatLockdown() or false)
  p.invite:SetEnabled(canInvite(person))
  p.favorite:SetEnabled(person~=nil);wm():SetActionSelected(p.favorite,self:IsMemberFavorite(person),"favorite")
  p.body:SetText(table.concat(lines,"\n"))
  local size=self:StyleGuildText(p.body)
  p.body:SetTextColor(.84,.87,.91)
  if p.body.SetSpacing then p.body:SetSpacing(5) end
  p.body:SetJustifyH("LEFT");p.body:SetJustifyV("TOP");p.body:SetWordWrap(true);p.body:SetHeight(0)
  local textHeight=math.max(1,p.body:GetStringHeight())
  p.body:SetHeight(textHeight)
  p.child:SetHeight(layoutActivity(self,p,person,textHeight,size)+8)
  p.scroll:SetVerticalScroll(math.max(0,math.min(p.scroll:GetVerticalScroll(),p.child:GetHeight()-p.scroll:GetHeight())))
  wm():UpdateListScrollIndicator(p.scroll,p.child,true)
end
local function layoutMember(self,p,width,pad,size)
  local back=self.directoryAnchor~=nil
  p.back:ClearAllPoints();p.back:SetPoint("TOPLEFT",pad,-pad);p.back:SetSize(22,22)
  p.close:ClearAllPoints();p.close:SetPoint("TOPRIGHT",-pad,-pad);p.close:SetSize(22,22)
  p.close:SetShown(not back)
  local left=pad+(back and 26 or 0)
  local right=pad+(back and 0 or 26)
  local member=wm():MemberListSize()
  local heading=math.max(member,math.min(18,member+2))
  local nameHeight=math.max(22,heading+4)
  local detailHeight=wm():MemberDetailSize()+4
  wm():ApplyMemberFont(p.title,heading)
  p.title:SetTextColor(.96,.91,.80)
  p.title:SetJustifyH("LEFT");p.title:SetWordWrap(false);p.title:Show()
  p.title:ClearAllPoints();p.title:SetPoint("TOPLEFT",left,-pad);p.title:SetPoint("TOPRIGHT",-right,-pad)
  p.title:SetHeight(nameHeight)
  p.detail:ClearAllPoints();p.detail:SetPoint("TOPLEFT",left,-pad-nameHeight)
  p.detail:SetPoint("TOPRIGHT",-pad,-pad-nameHeight);p.detail:SetHeight(detailHeight)
  wm():ApplyMemberFont(p.detail,wm():MemberDetailSize())
  local buttonHeight=math.max(24,size+6)
  local footer=pad+buttonHeight+4
  local top=pad+nameHeight+detailHeight+12
  p.memberRule:ClearAllPoints();p.memberRule:SetPoint("TOPLEFT",pad,-top+6)
  p.memberRule:SetPoint("TOPRIGHT",-pad,-top+6);p.memberRule:Show()
  self:LayoutGuildViewport(p,pad,top,footer)
  p.child:SetWidth(math.max(1,width-pad*2))
  p.body:ClearAllPoints();p.body:SetPoint("TOPLEFT");p.body:SetWidth(math.max(1,width-pad*2-wm():ScrollRightInset(0)))
  local available=math.max(1,width-pad-math.max(24,pad)-30)
  local function measure(button)
    local label=button:GetFontString()
    self:StyleGuildText(label,button)
    wm():LayoutTextActionLabel(button)
    return wm():TextWidth(label,button:GetText(),size)+28
  end
  local cell=math.max(1,math.min((available-4)/2,math.max(measure(p.whisper),measure(p.invite))))
  p.remind:ClearAllPoints();p.remind:SetPoint("BOTTOMLEFT",pad,pad)
  p.remind:SetSize(math.min(available,math.max(measure(p.remind),size*11)),buttonHeight)
  p.whisper:ClearAllPoints();p.whisper:SetPoint("BOTTOMLEFT",pad,pad);p.whisper:SetSize(cell,buttonHeight)
  p.invite:ClearAllPoints();p.invite:SetPoint("LEFT",p.whisper,"RIGHT",4,0);p.invite:SetSize(cell,buttonHeight)
  p.favorite:SetSize(24,buttonHeight)
end

function G:LayoutGuildInfo(sidebar,top,height)
  if not self.infoMode then
    if self.infoDrawer then self.infoDrawer:Hide()end
    return 0,false
  end
  self:EnsureGuildInfo()
  local p=self.infoDrawer
  local room=self.room.hub:GetWidth()-sidebar
  local replace=self:GuildInfoFullWidth() or room<520
  local width=math.max(1,replace and room or 280)
  wm():StyleInsetPanel(p,self.room);p.insetRule:SetShown(not replace)
  p:ClearAllPoints();p:SetPoint("TOPRIGHT",self.room.hubContent,"TOPRIGHT",0,-top)
  p:SetSize(width,math.max(1,height-top));p:Show()
  local pad=math.min(theme():BodyPadding(),math.max(0,math.floor((width-150)/2)))
  local size=tonumber(Core.db.profile.messageFontSize) or 13
  if self.infoMode=="guild" then
    local inset=math.min(pad,math.max(0,p:GetHeight()-160))
    p.pad=pad
    p.close:Hide();p.detail:Hide()
    p.title:SetShown(self.infoTab=="overview")
    local nextTop=inset
    if self.infoTab=="overview" then
      local name=GetGuildInfo("player")
      p.title:SetJustifyH("LEFT")
      p.guildName=safe(name)
      if p.guildName=="" then p.guildName=L("Guild info")end
      p.title:SetText(p.guildName)
      nextTop=self:LayoutGuildIdentity(p,width,pad,inset)
    else self:HideGuildIdentity(p) end
    self:LayoutGuildDashboard(width,pad,size,nextTop)
  else
    if self.HideGuildIdentity then self:HideGuildIdentity(p)end
    layoutMember(self,p,width,math.min(pad,math.max(0,math.floor((p:GetHeight()-130)/2))),size)
  end
  self:RefreshGuildInfo()
  if p.scroll.UpdateScrollChildRect then p.scroll:UpdateScrollChildRect()end
  return replace and 0 or width,replace
end
