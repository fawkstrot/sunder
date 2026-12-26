local Core, Constants, Utils = unpack(select(2, ...))
local W = Core:GetModule("Whispers")

-- One set of person controls serves both layouts; real chat renderers/editors stay native.
function W:IsConversationList() return self:Settings().conversationLayout ~= "tabs" end
function W:ConversationListWidth()
  local width = self.hub and self.hub:GetWidth() or self:HubSettings().hubWidth or 540
  return Core.Components.WindowManager:PeopleSidebarWidth(width,self)
end
function W:ConversationBodyLeft() return self:ConversationListWidth() end
-- Keep a name and both 18-unit actions usable when the 220-unit transcript
-- reserve leaves less space than the preferred horizontal padding.
function W:PeopleRowInset()
  local width=self:ConversationListWidth()
  local space=width-40
  return math.max(0,math.min(self:BodyPadding(),math.floor(space/2),space-Core.Components.WindowManager:ScrollRightInset(0))),width
end
-- Only a change of row height or inset needs new positions. Reuse the
-- current ordering during a drag without importing or sorting the archive.
function W:ResizePeoplePane()
  if not self:LayoutHubContent() then return end
  if self.previewActive then
    self:PositionConversationBody()
    self:LayoutConversationStrip(true)
    self:LayoutPeopleRows(true)
  elseif self.tabChild.rowStep~=self:ConversationRowStep() or self.tabChild.rowInset~=self:PeopleRowInset() then
    self:LayoutPeopleRows(false,true)
  else
    self.tabChild:SetWidth(self:ConversationListWidth())
    for _, frame in ipairs(self.hubOrder) do
      local tab = self.hubTabs[frame]
      if tab and tab:IsShown() then self:StyleConversationTab(tab) end
    end
    if self.peopleEmpty then self:LayoutEmptyPeople() end
    self.savedFirst = nil
  end
  self:RefreshConversationNavigation(not not self.previewActive)
  self:ApplyRoomStructure(self:ConversationListWidth())
  self:RefreshWorkspaceClipRects()
end

function W:ConversationRowHeight() return Core.Components.WindowManager:PersonRowHeight(self) end
function W:ConversationRowStep() return self:ConversationRowHeight() end
local function scrollFor(host, preview)
  if preview then return host.previewTabScroll,host.previewTabChild end
  return host.tabScroll,host.tabChild
end
local function listFor(host, preview) return preview and host.previewConversations or host.hubOrder end
local function verticalMaximum(scroll, child) return math.max(0, child:GetHeight() - scroll:GetHeight()) end

local singleRow, contentTop, previewTop, previewBodyTop, tabWidth = W.SingleRowHeader, W.ContentTop, W.PreviewTop, W.PreviewBodyTop, W.TabWidth
function W:SingleRowHeader() return not self:IsConversationList() and singleRow(self) end
function W:ContentTop() return self:IsConversationList() and 0 or contentTop(self) end
function W:PreviewTop() return self:IsConversationList() and 0 or previewTop(self) end
function W:PreviewBodyTop() return self:IsConversationList() and self:HeaderHeight() or previewBodyTop(self) end
function W:TabWidth()
  if not self:IsConversationList() then return tabWidth(self) end
  local inset,width=self:PeopleRowInset()
  return math.max(1,width-inset-Core.Components.WindowManager:ScrollRightInset(inset))
end

local function sizePeopleViewport(self,scroll,top)
  local bottom=Core.Components.WindowManager:PeopleListBottomInset()
  scroll:SetHeight(self.minimized and not self.collapseAnimation and 1 or math.max(1,self.hub:GetHeight()-top-bottom))
end

-- Reuse the current list and its controls while the shell changes height.
-- An incoming message still updates the counts through its normal event.
function W:UpdateMovingPeopleList()
  if self.SizePeopleFilters then self:SizePeopleFilters() end
  local scroll,child=scrollFor(self,self.previewActive)
  if scroll then
    sizePeopleViewport(self,scroll,self:HeaderHeight()+(self.PeopleFilterHeight and self:PeopleFilterHeight() or 0))
    self:UpdatePeopleScrollIndicator(scroll,child)
  end
end

local strip = W.LayoutConversationStrip
function W:LayoutConversationStrip(preview)
  if not self:IsConversationList() then return strip(self, preview) end
  local scroll = scrollFor(self, preview)
  if not scroll then return end
  scroll:ClearAllPoints()
  local top = self:HeaderHeight() + (self.PeopleFilterHeight and self:PeopleFilterHeight() or 0)
  scroll:SetPoint("TOPLEFT", self.hub, "TOPLEFT", 0, -top)
  -- A collapsed root is shorter than these insets. Never anchor a ScrollFrame
  -- across that inverted rectangle, including the first frames of restoration.
  sizePeopleViewport(self,scroll,top)
  scroll:SetWidth(self:ConversationListWidth())
  scroll:SetShown((not self.minimized or self.collapseAnimation) and (preview and self.previewActive or not preview and not self.previewActive))
  scroll:SetScript("OnMouseWheel", function (_, delta)
    if not self:IsConversationList() then
      local _, child = scrollFor(self, preview)
      scroll:SetHorizontalScroll(math.max(0, math.min(math.max(0, child:GetWidth()-scroll:GetWidth()), scroll:GetHorizontalScroll()-delta*self:TabStep())))
    else
      local _, child = scrollFor(self, preview)
      scroll:SetVerticalScroll(math.max(0, math.min(verticalMaximum(scroll, child), scroll:GetVerticalScroll()-delta*self:ConversationRowStep()*2)))
    end
    self:RefreshConversationNavigation(preview)
  end)
end

local styleTab, tabAppearance = W.StyleConversationTab, W.SetTabAppearance
function W:StyleConversationTab(tab)
  if not self:IsConversationList()then
    if tab.tradeMark then tab.tradeMark:Hide() end
    if tab.personDetails then tab.personDetails:Hide()end;if tab.separator then tab.separator:Hide()end
    if tab.unread then tab.unread:ClearAllPoints();tab.unread:SetPoint("RIGHT",tab,"RIGHT",-5,0)end
    return styleTab(self,tab)
  end
  tab.stripNameFit=nil
  tab:SetWidth(self:TabWidth())
  self:LayoutPersonDetails(tab)
end
function W:SetTabAppearance(tab,selected,unread)
  if not self:IsConversationList() then
    if tab.listIndicator then
      -- A list row hides its left accent when read. Horizontal tabs keep
      -- the underline shown and use its color alpha to indicate selection.
      tab.listIndicator,tab.appearanceStamp=nil,nil
      tab.underline:ClearAllPoints()
      tab.underline:SetPoint("BOTTOMLEFT",4,0)
      tab.underline:SetPoint("BOTTOMRIGHT",-4,0)
      tab.underline:Show()
    end
    return tabAppearance(self,tab,selected,unread)
  end
  -- List selection is part of the shared row layout. Only horizontal tabs
  -- still need a separate style pass after changing their appearance.
  tab.rowSelected=not not selected;tab.rowUnread=not not unread
  self:StyleConversationTab(tab)
  tab.listIndicator=true
end

function W:LayoutPeopleRows(preview)
  if not self:IsConversationList() then return end
  local scroll, child = scrollFor(self, preview)
  if not child then return end
  local list = listFor(self, preview) or {}
  local pad, step = self:BodyPadding(), self:ConversationRowStep()
  child.rowStep,child.rowInset=step,self:PeopleRowInset()
  for i, value in ipairs(list) do
    local tab = preview and self.previewTabs[i] or self.hubTabs[value]
    if tab then
      tab:ClearAllPoints(); tab:SetPoint("TOPLEFT", child, "TOPLEFT", child.rowInset, -pad-(i-1)*step)
      self:StyleConversationTab(tab)
    end
  end
  local rows = #list
  -- Bottom padding is outside the scrollable child, in the viewport inset.
  child:SetSize(self:ConversationListWidth(), math.max(1, rows*step+pad))
  scroll:SetHorizontalScroll(0)
  scroll:SetVerticalScroll(math.max(0, math.min(verticalMaximum(scroll,child), scroll:GetVerticalScroll())))
end
local layoutTabs, previewBadges = W.LayoutHubTabs, W.UpdatePreviewBadges
function W:LayoutHubTabs()
  layoutTabs(self)
  if self:IsConversationList() then self:LayoutPeopleRows(false); self:RefreshConversationNavigation(false) end
end
function W:UpdatePreviewBadges()
  previewBadges(self)
  if self:IsConversationList() and self.previewActive then self:PositionConversationBody(); self:LayoutConversationStrip(true); self:LayoutPeopleRows(true); self:RefreshConversationNavigation(true) end
end

local navigation, revealNative, revealSample = W.RefreshConversationNavigation, W.EnsureHubTabVisible, W.EnsurePreviewTabVisible
function W:RefreshConversationNavigation(preview)
  if not self:IsConversationList() then return navigation(self, preview) end
  local nav = self:ConversationNavigation(preview)
  if not nav then return end
  local scroll, child = scrollFor(self, preview)
  local pos = math.max(0, math.min(verticalMaximum(scroll,child), scroll:GetVerticalScroll()))
  scroll:SetVerticalScroll(pos)
  if not preview and self.RefreshSavedPeopleRows then self:RefreshSavedPeopleRows() end
  self:UpdatePeopleScrollIndicator(scroll,child)
  local count, unread, hidden = 0,0,0
  for i, item in ipairs(listFor(self,preview) or {}) do
    local record = preview and item or W.records[item]
    local n = record and record.unread or 0
    count=count+1; unread=unread+n
    local top
    if self.UsesUnifiedPeople and self:UsesUnifiedPeople() and self.peopleOffsets then
      top=self.peopleOffsets[i]
    else
      top=(i-1)*self:ConversationRowStep()
    end
    if n>0 and (self.minimized or not top or top<pos or top+self:ConversationRowHeight()>pos+scroll:GetHeight()) then hidden=hidden+1 end
  end
  self:UpdateConversationCounter(nav,count,unread,hidden)
end
function W:RevealPerson(preview,index)
  local scroll=scrollFor(self,preview);if not scroll or not index then return end
  local top=(index-1)*self:ConversationRowStep();local position=scroll:GetVerticalScroll()
  if top<position then scroll:SetVerticalScroll(top)
  elseif top+self:ConversationRowHeight()>position+scroll:GetHeight() then scroll:SetVerticalScroll(math.max(0,top+self:ConversationRowHeight()-scroll:GetHeight())) end
  self:RefreshConversationNavigation(preview)
end
function W:EnsureHubTabVisible(frame)
  if not self:IsConversationList() then return revealNative(self,frame) end
  for i,item in ipairs(self.hubOrder or {}) do if item==frame then self:RevealPerson(false,i);break end end
end
function W:EnsurePreviewTabVisible(index)
  if not self:IsConversationList() then return revealSample(self,index) end
  self:RevealPerson(true,index)
end

local insertionIndex,insertionMark,dropTarget=W.TabInsertionIndex,W.ShowTabInsertion,W.TabDropTarget
function W:IsConversationDropArea(x,y)
  if not self.hub or not self.hub:IsShown() then return false end
  local scale=self.hub:GetEffectiveScale();local left,top=self.hub:GetLeft()*scale,self.hub:GetTop()*scale
  return x>=left and x<=left+self.hub:GetWidth()*scale and y<=top and
    (y>=top-self:HeaderHeight()*scale or not self.minimized and x<=left+self:ConversationListWidth()*scale and y>=top-self.hub:GetHeight()*scale)
end
function W:TabDropTarget(x,y)
  local best,level
  for _,host in pairs(W.workspaces or {}) do
    if not host.transientSettings and host.hub and host.hub:IsShown() then
      if host:IsConversationList() and host:IsConversationDropArea(x,y) then
        local z=host.hub:GetFrameLevel();if not level or z>=level then best,level=host,z end
      end
    end
  end
  if self:IsConversationList() then return best end
  return best or dropTarget(self,x,y)
end
function W:TabInsertionIndex(preview,x,y)
  if not self:IsConversationList() then return insertionIndex(self,preview,x) end
  local scroll=scrollFor(self,preview);if not scroll then return 1 end
  if not y then local _,cursorY=GetCursorPosition();y=cursorY end
  local offset=scroll:GetTop()-y/scroll:GetEffectiveScale()+scroll:GetVerticalScroll()
  return math.max(1,math.min(#(listFor(self,preview) or {})+1,math.floor(offset/self:ConversationRowStep()+.5)+1))
end
function W:ShowTabInsertion(preview,index)
  if not self:IsConversationList() then return insertionMark(self,preview,index) end
  local scroll=scrollFor(self,preview);if not scroll or self.minimized then return end
  if not self.tabInsertion then self.tabInsertion=self.hub:CreateTexture(nil,"OVERLAY") end
  local y=math.max(0,math.min(scroll:GetHeight()-2,(index-1)*self:ConversationRowStep()-scroll:GetVerticalScroll()))
  self.tabInsertion:ClearAllPoints();self.tabInsertion:SetPoint("TOPLEFT",scroll,"TOPLEFT",self:HeaderPadding(),-y)
  self.tabInsertion:SetSize(self:TabWidth(),1)
  local r,g,b=self:InterfaceAccent();self.tabInsertion:SetColorTexture(r,g,b,.9);self.tabInsertion:Show()
end
function W:ScrollListEdge(preview,x,y,elapsed)
  local scroll,child=scrollFor(self,preview);if not scroll then return end
  local offset=scroll:GetTop()-y/scroll:GetEffectiveScale()
  local delta=offset<22 and -1 or offset>scroll:GetHeight()-22 and 1 or 0
  if delta~=0 then
    scroll:SetVerticalScroll(math.max(0,math.min(verticalMaximum(scroll,child),scroll:GetVerticalScroll()+delta*260*math.min(.05,elapsed or .016))))
    self:RefreshConversationNavigation(preview)
  end
end

local applyAppearance,metrics,layout,collapsed,body=W.ApplyHubAppearance,W.ApplyWorkspaceMetrics,W.LayoutHub,W.PresentCollapsedHeader,W.PresentWindowBody
function W:ApplyHubAppearance()
  applyAppearance(self)
  if not self:IsConversationList() or not self.hub then
    if self.peopleBackground then self.peopleBackground:Hide() end
    return
  end

end
function W:PositionConversationBody()
  if not self.previewBody or not self:IsConversationList() then return end
  if self.minimized and not self.collapseAnimation then
    self.previewBody:Hide()
    return
  end
  self.previewFrame:ClearAllPoints();self.previewFrame:SetPoint("TOPLEFT",self.hub,"TOPLEFT");self.previewFrame:SetPoint("BOTTOMRIGHT",self.hub,"BOTTOMRIGHT")
  local top=self:HeaderHeight()+(self.PeopleFilterHeight and self:PeopleFilterHeight() or 0)
  self.previewBody:ClearAllPoints();self.previewBody:SetPoint("TOPLEFT",self.hub,"TOPLEFT",self:ConversationBodyLeft()+self:BodyPadding(),-top-self:BodyPadding())
  self.previewBody:SetPoint("TOPRIGHT",self.hub,"TOPRIGHT",-Core.Components.WindowManager:ScrollRightInset(self:BodyPadding()),-top-self:BodyPadding())
  self.previewBody:SetHeight(math.max(1,self.hub:GetHeight()-top-self:BodyPadding()*2))
end
function W:ApplyWorkspaceMetrics()
  metrics(self)
  if self:IsConversationList() then
    self:PositionConversationBody();self:LayoutConversationStrip(false);self:LayoutConversationStrip(true)
  else
    self.tabScroll:SetVerticalScroll(0);if self.previewTabScroll then self.previewTabScroll:SetVerticalScroll(0) end
  end
  -- Switching to tabs also retires any controls owned by the unified list.
  self:LayoutPeopleRows(not not self.previewActive)
end
function W:LayoutHub()
  layout(self)
  if self:IsConversationList() and self.hub and not self.collapseAnimation then
    self:PositionConversationBody();self:LayoutConversationStrip(not not self.previewActive);self:LayoutPeopleRows(not not self.previewActive)
    -- Restore the hit target after collapse even if the outer size is unchanged.
    self:ApplyRoomStructure(self:ConversationListWidth())
  end
end
function W:PresentCollapsedHeader()
  collapsed(self)
  if self:IsConversationList() then
    self:LayoutConversationStrip(not not self.previewActive)
    self.hubChrome:SetShown(not self.inMain);self.hubChrome:SetAlpha(1)
    if self.previewFrame then self.previewFrame:SetShown(self.previewActive and (not self.minimized or self.collapseAnimation)) end
    if self.minimized and not self.collapseAnimation then self.hubContent:Hide();if self.previewBody then self.previewBody:Hide() end end
  end
end
function W:PresentWindowBody(shown,alpha)
  body(self,shown,alpha)
  if self:IsConversationList() then
    local scroll=scrollFor(self,not not self.previewActive)
    if scroll then scroll:SetShown(shown);scroll:SetAlpha(alpha or 1) end
  end
end

local function plain(value)return type(value)=="string" and (not _G.canaccessvalue or _G.canaccessvalue(value)) and value or nil end
local function readable(value)
  return not _G.canaccessvalue or _G.canaccessvalue(value)
end
-- Retain only bounded last-known identity, never roster presence or public notes.
function W:RememberPersonDetails(name,person)
  name=plain(name);if not name or not person or not Core.db then return end
  local key=name:lower();local token=plain(person.classFile);local class=plain(person.class)
  local level=person.level
  if _G.canaccessvalue and not _G.canaccessvalue(level)then level=nil end
  if type(level)~="number" or level<=0 or level>1000 then level=nil end
  if not level and not token and not class then return end
  local cache=Core.db.char.whisperPersonDetails or {};Core.db.char.whisperPersonDetails=cache
  local old=cache[key]or {}
  if old.level==(level or old.level) and old.classFile==(token and token~="" and token or old.classFile) and old.class==(class and class~="" and class or old.class) and old.name==name then return end
  cache[key]={name=name,level=level or old.level,classFile=token and token~="" and token or old.classFile,class=class and class~="" and class or old.class,
    updated=(_G.time and time())or 0}
  local count=0;local oldest,stamp
  for id,entry in pairs(cache)do count=count+1;if id~=key and (not stamp or (entry.updated or 0)<stamp)then oldest,stamp=id,entry.updated or 0 end end
  if count>200 and oldest then cache[oldest]=nil end
end
function W:PersonDetails(name)
  name=plain(name);if not name then return end
  local key=name:lower()
  local alias=W:LocalNameAlias(key)
  local party=Core:GetModule("PartyChat",true)
  if party and party.grouped then
    for _,member in ipairs(party.members or {})do
      if member.key==key or alias and member.key==alias then return member end
    end
  end
  local guild=Core:GetModule("GuildChat",true)
  local member=guild and guild.memberByName and (guild.memberByName[key] or guild.memberByName[alias])
  if member then
    self:RememberPersonDetails(member.name or name,member)
    local saved=Core.db.char.whisperPersonDetails and Core.db.char.whisperPersonDetails[key]
    local friend=W.personMetadata and (W.personMetadata[key] or W.personMetadata[alias])
    local online
    if friend and friend.online~=nil then online=friend.online elseif not guild.rosterDirty then online=member.online end
    return {name=member.name,level=member.level and member.level>0 and member.level or saved and saved.level,classFile=plain(member.classFile) and member.classFile~="" and member.classFile or saved and saved.classFile,class=member.class,online=online}
  end
  local known=W.personMetadata and (W.personMetadata[key] or W.personMetadata[alias])
  if known then return known end
  local saved=Core.db.char.whisperPersonDetails and Core.db.char.whisperPersonDetails[key]
  if saved then return saved end
  local archive=Core.db.char.whisperArchive or {}
  local realm=GetRealmName and GetRealmName()
  local entry=archive["WHISPER:"..key] or realm and archive["WHISPER:"..key.."-"..realm:gsub("%s",""):lower()]
  if entry and entry.classFile then return {classFile=entry.classFile} end
  local token=W.whisperClasses and W.whisperClasses[key]
  if token then return {classFile=token,class=(_G.LOCALIZED_CLASS_NAMES_MALE or {})[token] or token}end
end
function W:PersonPresence(frame,contact,person)
  if frame and frame.chatType=="BN_WHISPER" then
    local id=Utils.battleNetAccountID(frame.chatTarget)
    if id and W.battleNetPresence then return W.battleNetPresence[id] end
    return
  end
  if contact and contact.battleTag then
    if W.battleNetPresence then return W.battleNetPresence[contact.battleTag:lower()] end
    return
  end
  if person then return person.online end
end
function W:LayoutPersonDetails(row,name,person)
  local record=row.pinRecord
  local preview=row.previewBound
  name=name or record and (record.target or record.key)
  local frame=record and record.frame
  local favorite
  if preview then favorite=preview.favorite elseif frame then favorite=W:IsFavorite(frame)else favorite=row.savedFavorite end
  person=person or preview or not (row.contact and row.contact.battleTag) and self:PersonDetails(name)
  local label=row:GetFontString()
  local color=Core.Components.WindowManager:PersonColor(name,person)
  if label then
    local r,g,b=self:ConversationLabelColor(row.rowSelected,frame or preview)
    local online=preview or W:PersonPresence(frame,row.contact,person)==true
    Core.Components.WindowManager:StylePersonName(label,color and color.r or r,color and color.g or g,color and color.b or b,not not online)
  end
  Core.Components.WindowManager:LayoutPersonRow(self,row,{identity=preview or record or row.contact and (row.contact.archiveKey or row.contact.key),person=person,selected=row.rowSelected,unread=row.rowUnread,
    nameAction=W.TradeMarker and W:TradeMarker(row,not preview and frame),
    displayName=row.savedDisplayName or preview and preview.name or row.lastLabel or frame and W:ConversationLabel(frame),
    unreadCount=self:Settings().unreadBadges and ((preview or record or {}).unread or 0) or 0,
    favorite=favorite,pinned=(preview or record or {}).pinned or row.savedPinned,
    onFavorite=row.favoriteAction or row.savedFavoriteAction,onPin=row.pinAction or row.savedPinAction})
end
function W:RefreshPersonMetadata()
  W.personMetadata={}
  W.battleNetPresence={}
  W.battleNetCharacterNames={}
  local bn=_G.C_BattleNet
  if _G.BNGetNumFriends and bn and bn.GetFriendAccountInfo then
    local ok,n=pcall(_G.BNGetNumFriends)
    if ok and readable(n) and type(n)=="number" then
      for i=1,n do
        local success,info=pcall(bn.GetFriendAccountInfo,i)
        if success and readable(info) and type(info)=="table" then
          local game=info.gameAccountInfo
          if readable(game) and type(game)=="table" then
            local online,id,tag=game.isOnline,info.bnetAccountID,plain(info.battleTag)
            if readable(id) and type(id)=="number" and id>0 and tag and tag~="" then
              local name,current=W:BattleNetCharacterName(id)
              if name and current and readable(current.battleTag) and current.battleTag==tag then
                W.battleNetCharacterNames[tag:lower()]=name
                online=true
              end
            end
            if readable(online) and type(online)=="boolean" then
              if readable(id) and type(id)=="number" and id>0 then W.battleNetPresence[id]=online end
              if tag and tag~="" then W.battleNetPresence[tag:lower()]=online end
            end
          end
        end
      end
    end
  end
  local api=_G.C_FriendList
  local count=api and api.GetNumFriends or _G.GetNumFriends
  local get=api and api.GetFriendInfoByIndex
  if count then
    local ok,n=pcall(count)
    if ok and readable(n) and type(n)=="number" then for i=1,math.min(200,n)do
      local name,level,class,online
      if get then
        local success,info=pcall(get,i)
        if success and readable(info) and type(info)=="table"then name,level,class,online=info.name,info.level,info.className,info.connected end
      elseif _G.GetFriendInfo then
        local success,a,b,c,_,e=pcall(GetFriendInfo,i)
        if success then name,level,class,online=a,b,c,e end
      end
      name,class=plain(name),plain(class)
      if name then
        local token
        for _,names in ipairs({_G.LOCALIZED_CLASS_NAMES_MALE or {},_G.LOCALIZED_CLASS_NAMES_FEMALE or {}})do
          for id,localized in pairs(names)do if localized==class then token=id;break end end
        end
        local accessible=not _G.canaccessvalue or _G.canaccessvalue(level)
        local connected
        if (not _G.canaccessvalue or _G.canaccessvalue(online)) and type(online)=="boolean"then connected=online end
        self:RememberPersonDetails(name,{level=accessible and type(level)=="number" and level or nil,class=class,classFile=token})
        local saved=Core.db.char.whisperPersonDetails and Core.db.char.whisperPersonDetails[name:lower()] or {}
        W.personMetadata[name:lower()]={level=saved.level,class=saved.class,classFile=saved.classFile,online=connected}
      end
    end end
  end
  self:QueuePersonRefresh()
end
function W:QueuePersonRefresh()
  if W.personRefreshPending then return end
  W.personRefreshPending=true
  C_Timer.After(0,function()
    W.personRefreshPending=nil
    W:UpdateBadges()
    for _,host in pairs(W.workspaces or {W}) do
      if host.hub and host.hub:IsShown() and host:IsConversationList() then
        local preview=not not host.previewActive
        host:LayoutPeopleRows(preview)
        host:RefreshConversationNavigation(preview)
      end
    end
  end)
end
function W:EnablePersonMetadata()
  if self.personMetadataEvents then return end
  local events=CreateFrame("Frame");self.personMetadataEvents=events
  events:RegisterEvent("FRIENDLIST_UPDATE")
  for _,event in ipairs({"BN_CONNECTED","BN_DISCONNECTED","BN_FRIEND_INFO_CHANGED","BN_FRIEND_LIST_SIZE_CHANGED","BN_FRIEND_ACCOUNT_ONLINE","BN_FRIEND_ACCOUNT_OFFLINE"}) do
    pcall(events.RegisterEvent,events,event)
  end
  events:SetScript("OnEvent",function(_,event)
    if event:find("BN_",1,true)==1 then
      for _,record in pairs(W.records or {}) do record.receiptCharacter=nil;record.receiptAccountID=nil end
    end
    if event=="BN_DISCONNECTED" or event=="BN_CONNECTED" then
      for _,record in pairs(W.records or {}) do record.verifiedAccountID=nil end
      local tp=Core:GetModule("TextProcessing",true)
      if tp then tp.battleNetSenders=nil;tp.battleNetSenderOrder=nil end
    end
    if W.personMetadataPending then return end
    W.personMetadataPending=true
    C_Timer.After(0,function()
      W.personMetadataPending=nil
      W:RefreshPersonMetadata()
    end)
  end)
  self:RefreshPersonMetadata()
end
