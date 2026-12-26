local Core = unpack(select(2,...))
local W = Core:GetModule("Whispers")
local L = Core.Translate or string.format
Core.defaults.profile.whispers.singleToasterStack=true

function W:UsesUnifiedPeople()
  return self.hostId=="messages" and self:IsConversationList()
end
local FILTER_HEIGHT = 32
function W:PeopleFilterHeight()
  return self:UsesUnifiedPeople() and FILTER_HEIGHT or 0
end
local function data(host,preview)
  if preview then return host.previewConversations or {},host.previewTabs or {},host.previewTabScroll,host.previewTabChild end
  return host.hubOrder or {},host.hubTabs or {},host.tabScroll,host.tabChild
end
local function favorite(item,preview) return preview and item.favorite or not preview and W:IsFavorite(item) end
local function unread(item,preview) return preview and (item.unread or 0) or (W.records[item] or {}).unread or 0 end

function W:OpenFavoritesView()
  if not W:IsConversationList() or not W:OpenMessages() then return false end
  W:SetPeopleFilter("favorites")
  return true
end
function W:SetPeopleFilter(value)
  self.hubOpenedAt=GetTime();self.lastUserInteraction=GetTime()
  self.peopleFilter=value or "all"
  local preview=not not self.previewActive
  local _,_,scroll=data(self,preview)
  if scroll then scroll:SetVerticalScroll(0) end
  self:LayoutConversationStrip(preview)
  self:LayoutPeopleRows(preview);self:RefreshConversationNavigation(preview)
end
local ICONS="Interface\\AddOns\\Sunder\\Media\\Icons\\"
function W:StylePeopleFilter(button)
  local active=(self.peopleFilter or "all")==button.key
  local hover=button.hovered
  local r,g,b=self:InterfaceAccent()
  Core.Components.WindowManager:StyleFilterButton(button,active,hover,r,g,b)
end
local function showFilterTooltip(button)
  local key=button.key
  Core.Components.WindowManager:SetVerticalTooltipOwner(button)
  GameTooltip:AddLine(button.accessibleLabel,1,1,1)
  if key=="unread" then GameTooltip:AddLine(Core.Components.WindowManager:UnreadMessageText(button.unreadTotal),1,.8,.35) end
  GameTooltip:AddLine(key=="all" and L("Open conversations and saved messages. Favorites and pins appear first.") or key=="unread" and L("People with messages you have not read.") or L("Starred people and saved contacts."),.7,.75,.8)
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
end
function W:EnsurePeopleFilters()
  if self.peopleFilters then return end
  local bar=CreateFrame("Frame",nil,self.hub);self.peopleFilters=bar
  bar:SetHeight(FILTER_HEIGHT)
  bar.rule=bar:CreateTexture(nil,"BORDER");bar.rule:SetPoint("BOTTOMLEFT",1,0);bar.rule:SetPoint("BOTTOMRIGHT",-1,0);bar.rule:SetHeight(1);bar.rule:SetColorTexture(.64,.69,.76,.14)
  local track=bar:CreateTexture(nil,"BACKGROUND");track:SetAllPoints();track:SetColorTexture(0,0,0,0)
  bar.buttons={}
  for index,item in ipairs({{"all",L("All whispers"),"inbox"},{"unread",L("Unread whispers"),"unread"},{"favorites",L("Favorites"),"favorite"}}) do
    local key,label,icon=item[1],item[2],item[3]
    local b=CreateFrame("Button",nil,bar);bar.buttons[index]=b
    b.key=key;b.accessibleLabel=label
    b:SetNormalFontObject("SunderChatDockFont");b:SetText(" ");b:GetFontString():SetWordWrap(false)
    b.plate=b:CreateTexture(nil,"BACKGROUND");b.plate:SetAllPoints()
    b.indicator=b:CreateTexture(nil,"OVERLAY");b.indicator:SetPoint("BOTTOMLEFT",8,0);b.indicator:SetPoint("BOTTOMRIGHT",-8,0);b.indicator:SetHeight(1)
    b.icon=b:CreateTexture(nil,"ARTWORK");b.icon:SetTexture(ICONS..icon..".tga");b.icon:SetSize(12,12)
    if key=="unread" then
      b.counter=b:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
      b.counter:SetText("0");b.counter:SetJustifyH("CENTER");b.counter:SetWordWrap(false);bar.unread=b.counter
    end
    b:SetScript("OnClick",function() self:SetPeopleFilter(key) end)
    Core.Components.WindowManager:BindFilterButton(b,function() self:StylePeopleFilter(b) end,showFilterTooltip)
  end
end
-- Recenter only the contents when a count changes. Keep the three equal
-- hit areas and the active underline fixed, even in the narrowest window.
local function positionFilter(button)
  local size=button.filterSize
  if not size then return end
  local manager=Core.Components.WindowManager
  local label,counter=button:GetFontString(),button.counter
  local available=math.max(1,button:GetWidth()-6)
  local width=manager:TextWidth(label,button:GetText(),size)+1
  local tail,gap=0,5
  if counter then
    local digits=manager:TextWidth(counter,counter:GetText(),size)
    counter:SetSize(digits,size+2)
    -- Recover two units from the gap and one per edge only if the full label fits.
    local shortfall=width+digits+gap-available
    if shortfall>0 and shortfall<=4 then
      gap=3
      available=available+2
    end
    tail=digits+gap
  end
  local lead=width+17+tail<=available and 17 or 0
  width=math.max(1,math.min(width,available-lead-tail))
  local x=-(lead+width+tail)/2
  button.icon:SetShown(lead>0)
  button.icon:SetPoint("LEFT",button,"CENTER",x,0)
  label:ClearAllPoints();label:SetPoint("LEFT",button,"CENTER",x+lead,0)
  label:SetSize(width,size+2);label:SetJustifyH("LEFT");label:SetJustifyV("MIDDLE")
  if counter then counter:SetPoint("LEFT",label,"RIGHT",gap,0) end
end
function W:RefreshPeopleFilterCounts()
  if not self.peopleFilters then return end
  local preview=not not self.previewActive
  local list=data(self,preview)
  local total=0
  for _,person in ipairs(list) do total=total+unread(person,preview) end
  for _,button in ipairs(self.peopleFilters.buttons) do
    if button.counter and (button.unreadTotal~=total or button.unreadPreview~=preview) then
      button.unreadTotal,button.unreadPreview=total,preview
      Core.Components.WindowManager:StyleUnreadText(button.counter,total,nil,preview)
      positionFilter(button)
      self:StylePeopleFilter(button)
      if button.hovered then Core.Components.WindowManager:RefreshOwnedTooltip(button,showFilterTooltip) end
    end
  end
end
local contentTop=W.ContentTop
function W:ContentTop() return contentTop(self)+self:PeopleFilterHeight() end
function W:SizePeopleFilters()
  local bar=self.peopleFilters
  if not bar or not self:UsesUnifiedPeople() then return end
  -- Clip the fixed-height controls as their strip is revealed. The header
  -- remains outside this clip and the list keeps its full top inset.
  local moving=not not self.collapseAnimation
  local visible=moving and math.min(FILTER_HEIGHT,self.hub:GetHeight()-self:HeaderHeight()) or FILTER_HEIGHT
  bar:SetClipsChildren(moving)
  bar:SetHeight(math.max(1,visible))
  bar:SetShown((moving or not self.minimized) and visible>0)
end
local strip=W.LayoutConversationStrip
function W:LayoutConversationStrip(preview)
  strip(self,preview)
  if not self.hub then return end
  if not self:UsesUnifiedPeople() then if self.peopleFilters then self.peopleFilters:Hide() end;return end
  self:EnsurePeopleFilters()
  local bar=self.peopleFilters
  local top=self:HeaderHeight()
  bar:ClearAllPoints();bar:SetPoint("TOPLEFT",self.hub,"TOPLEFT",0,-top);bar:SetWidth(math.max(1,self.hub:GetWidth()))
  bar:SetFrameLevel(self.hubChrome:GetFrameLevel()+1)
  self:SizePeopleFilters()
  self:RefreshPeopleFilterCounts()
  local width=bar:GetWidth()/3
  -- Keep one readable size. positionFilter gives the label and count priority
  -- over the decorative icon as the available width decreases.
  local size=self:ConversationFontSize()
  for i,b in ipairs(bar.buttons) do
    local left=math.floor((i-1)*width);local right=i==3 and bar:GetWidth() or math.floor(i*width)
    b:ClearAllPoints();b:SetPoint("TOPLEFT",left,0);b:SetSize(right-left,FILTER_HEIGHT)
    b.filterSize=size
    self:ApplyConversationFont(b:GetFontString(),b)
    b:SetText(b.key=="all" and L("All") or b.key=="unread" and L("Unread") or L("Favorites"))
    if b.counter then
      self:ApplyConversationFont(b.counter)
      Core.Components.WindowManager:StyleUnreadText(b.counter,b.unreadTotal,nil,b.unreadPreview)
    end
    positionFilter(b)
    self:StylePeopleFilter(b)
  end
end
function W:SavedPersonPinned(contact)
  local history=Core:GetModule("WhisperTabs",true)
  local entry=contact.archiveKey and history and history:ImportArchive()[contact.archiveKey]
  return entry and entry.layout and entry.layout.pinned or Core.db.char.whisperPeoplePins and Core.db.char.whisperPeoplePins[contact.key or contact.archiveKey] or false
end
function W:ToggleSavedPin(contact)
  local key=contact.key or contact.archiveKey;if not key then return end
  Core.db.char.whisperPeoplePins=Core.db.char.whisperPeoplePins or {}
  local pins=Core.db.char.whisperPeoplePins;local pinned=not self:SavedPersonPinned(contact)
  local count=0;for _ in pairs(pins)do count=count+1 end
  if pinned and count>=200 then return end
  pins[key]=pinned or nil
  if contact.key and Core.db.char.whisperLayouts and Core.db.char.whisperLayouts[contact.key]then Core.db.char.whisperLayouts[contact.key].pinned=pinned end
  local history=Core:GetModule("WhisperTabs",true)
  local entry=contact.archiveKey and history and history:ImportArchive()[contact.archiveKey]
  if entry then entry.layout=entry.layout or {};entry.layout.pinned=pinned end
  self:LayoutPeopleRows(false)
end
function W:ToggleSavedFavorite(contact)
  local history=Core:GetModule("WhisperTabs",true)
  local entry=contact.archiveKey and history and history:ImportArchive()[contact.archiveKey]
  local favorite=not (entry and entry.favorite or contact.key and Core.db.char.whisperFavorites[contact.key])
  if contact.key then return W:SetPersonFavorite(contact.key,entry and entry.target or contact.target,favorite)end
  if entry then entry.favorite=favorite end
  W:RefreshPersonFavorites()
end
-- An explicit contact action can target a native tab that is already
-- selected under a room, or a shown renderer inside a clipped window.
-- Incoming whispers and passive placement must not unfold either window.
local function uncoverContact(ui,window,record,frame)
  if record.placement=="hub" then return true end
  local wm=Core.Components.WindowManager
  local root
  if frame.isDocked then
    root=ui.container
    wm:CancelRoomSelection(frame)
    if wm.activeRoomTab then wm:LeaveRoomTab() end
    if wm.activeRoomTab then return false end
    if root.mainBodyClipped or ui.mainControls and ui.mainControls.minimized then
      ui:SetMainMinimized(false,true)
    end
  elseif record.placement=="detached" and window.detachedLayout then
    local layout=window.detachedLayout
    root=layout.container
    if root.mainBodyClipped then layout.dock:ResetDetachedCollapse() end
  end
  return root and not root.mainBodyHidden and not root.mainBodyClipped
end

-- A native box can be on loan to a /w reply, even in the seller's own
-- window. Check the real boxes before hiding a tab can release focus.
function W:CanClaimContactInput(window,sourceInput)
  if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return false end
  if sourceInput and sourceInput:HasFocus() then return false end
  local box=window and window.editBox
  if not box or window.replyEditBox or W.replyEditors and W.replyEditors[box] then return false end
  for _,other in pairs(Core:GetModule("UIManager").state.windows) do
    if other.active and other.editBox and other.editBox:HasFocus() then return false end
  end
  -- A parked draft can outlast both focus and the reply layout.
  local text=box:GetText()
  if canaccessvalue and not canaccessvalue(text) then return false end
  if text and text~="" then
    local kind=box.GetChatType and box:GetChatType()
    if canaccessvalue and not canaccessvalue(kind) or kind and kind~="WHISPER" then return false end
    local target=box.GetTellTarget and box:GetTellTarget()
    if canaccessvalue and not canaccessvalue(target) then return false end
    if target and target~="" then
      local person=Core.Whitelist:Identity(target)
      return person~=nil and person==Core.Whitelist:Identity(window.chatFrame.chatTarget)
    end
  end
  return true
end

-- A caller attaching live context needs confirmation after native placement.
-- Never transfer that context (or Enter) to a different use of the slot.
local selectionRevision=0
local function confirmContact(frame,pending,selected,defer,sourceInput,command)
  if not frame.inUse or not command and (frame.chatType~="WHISPER" or not W:Key(frame)) then return false end
  local record=W:Record(frame)
  local current=W:ConversationGuard(frame)
  local ui=Core:GetModule("UIManager")
  local revision,input=selectionRevision,ui.inputFrame
  local function choose()
    if revision~=selectionRevision or ui.inputFrame and ui.inputFrame~=input and ui.inputFrame~=frame then return false end
    if not current() or not pending(frame,true) or not W:Settings().enabled then return false end
    local window=ui:GetChatWindow(frame)
    if not window or window.chatFrame~=frame then return false end
    local function bound()
      return current() and window.chatFrame==frame and ui:GetChatWindow(frame)==window
    end
    local claim=not command and W:CanClaimContactInput(window,sourceInput)
    -- The board can disappear under the new tab. Only its own search
    -- can yield focus, and only once it has actually left the screen.
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    local searched=sourceInput and sourceInput:HasFocus() and (not focus or focus==sourceInput)
    if not record.placement then
      record.workspace="messages"
      W:Place(frame,"hub",false)
    end
    if not bound() or not pending(frame,true) then return false end
    -- Uncovering a native conversation can itself suspend the board.
    -- After that point validate the live request, not board visibility.
    if not uncoverContact(ui,window,record,frame) or not bound() or not pending(frame) then return false end
    local restore=frame.isDocked and ui:PreserveNativeDraft(frame)
    W:SelectConversation(frame,false,true)
    if restore then restore() end
    if not bound() or not pending(frame) or not W:IsConversationDisplayed(frame,true) then return false end
    local activate=(claim or searched and not sourceInput:IsVisible())
      and W:CanClaimContactInput(window,sourceInput) and ui:ClaimMessageInput(frame)
    selected(frame,bound)
    if activate and bound() and pending(frame) and ui.inputFrame==frame
      and W:IsConversationDisplayed(frame,true) and W:CanClaimContactInput(window,sourceInput) then
      ui:OpenMessageInput(frame)
    end
    return true
  end
  if not defer then return choose() end
  C_Timer.After(0,choose)
  return true
end

-- Use the same guarded reveal as an explicit Trade contact. The command
-- handler already owns the focused editor and its parsed text.
function W:OpenCommandContact(frame,kind,target,pending,selected)
  local defer
  if not frame then
    if kind~="WHISPER" or not FCF_OpenTemporaryWindow or InCombatLockdown() then return false end
    local ok,opened=pcall(FCF_OpenTemporaryWindow,kind,target,nil,false)
    if not ok or not opened or not pending(opened) then return false end
    frame,defer=opened,true
  end
  local record=self.records[frame]
  return confirmContact(frame,pending,selected,defer or record and record.openScheduled,nil,true)
end

function W:OpenSavedFavorite(contact,pending,selected)
  if contact.archiveKey then
    local history=Core:GetModule("WhisperTabs",true)
    if history then history:OpenArchive(contact.archiveKey) end
    return
  end
  if pending and (not W.ready or not W:Settings().enabled or not pending()) then return false end
  for frame,r in pairs(W.records or {}) do
    if frame.inUse and r.key==contact.key then
      if pending then return confirmContact(frame,pending,selected,r.openScheduled,contact.sourceInput) end
      W:SelectConversation(frame,false)
      return
    end
  end
  if InCombatLockdown() or not FCF_OpenTemporaryWindow then return false end
  local ok,frame=pcall(FCF_OpenTemporaryWindow,"WHISPER",contact.target,nil,false)
  if pending then
    if not ok or not frame or Core.Whitelist:Identity(W:Key(frame))~=Core.Whitelist:Identity(contact.target) then return false end
    return confirmContact(frame,pending,selected,true,contact.sourceInput)
  end
  if ok and frame then C_Timer.After(0,function()
    if frame.inUse and W:Key(frame)==contact.key then
      W:MoveToWorkspace(frame,"messages")
    end
  end) end
end
local function showSavedTooltip(button)
  local current=button.contact
  if not current then return end
  local manager=Core.Components.WindowManager
  local details=not current.battleTag and W:PersonDetails(current.key or current.target)
  button.tipName=button.savedDisplayName
  button.tipTag=current.battleTag
  button.tipDetail=details and manager:FormatPersonDetail(details) or ""
  manager:BeginPersonTooltip(button,"ANCHOR_RIGHT",button.savedDisplayName,details)
  if current.battleTag and button.savedDisplayName~="BN · "..current.battleTag then GameTooltip:AddLine(current.battleTag) end
  GameTooltip:AddLine(L("Click to open this conversation without sending a message."),.7,.75,.8)
  if current.archiveKey then GameTooltip:AddLine(L("Right-click for saved history, search or confirmed deletion."),.7,.75,.8) end
  Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
end
local function hideSavedTooltip(button)
  button.tipName,button.tipTag,button.tipDetail=nil,nil,nil
  Core.Components.WindowManager:HideOwnedTooltip(button)
end

function W:RenderSavedPersonRow(contact,child,y,savedRowIndex,isFavorite)
  local pad=self:PeopleRowInset()
  local b=self.savedFavoriteRows[savedRowIndex]
  if not b then
    b=CreateFrame("Button",nil,child);self.savedFavoriteRows[savedRowIndex]=b
    b:SetNormalFontObject("SunderChatDockFont")
    b.savedFavoriteAction=function() if b.contact then self:ToggleSavedFavorite(b.contact) end end
    b.savedPinAction=function() if b.contact then self:ToggleSavedPin(b.contact) end end
    b.favoriteButton=self:IconButton(b,"favorite","Favorite / unfavorite saved conversation",b.savedFavoriteAction)
    b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8");b:GetHighlightTexture():SetVertexColor(1,1,1,.06)
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnMouseDown",function(button) button.pressedContact=button.contact end)
    b:SetScript("OnClick",function(button,mouse)
      local contact,pressed=button.contact,button.pressedContact
      button.pressedContact=nil
      if not contact or pressed and pressed~=contact then return end
      if mouse=="RightButton" then
        local history=Core:GetModule("WhisperTabs",true)
        if MenuUtil and MenuUtil.CreateContextMenu then
          local key=contact.archiveKey
          local entry=history and key and history:ImportArchive()[key]
          local function current()
            local saved=entry and history:ImportArchive()[key]
            return not key or saved and saved.lines==entry.lines
          end
          Core:GetModule("Fonts"):CreateContextMenu(button,function(_,menu)
            menu:CreateButton(L("Open conversation"),function() if current() then W:OpenSavedFavorite(contact) end end)
            Core.Components.WindowManager:AddInspectAction(menu,contact.target or contact.key)
            if entry then
              menu:CreateButton(L("Browse / search saved history"),function()
                if not current() then return end
                if self.selected then Core:GetModule("UIManager"):ReleaseMessageInput(self.selected) end
                history:ShowArchive(key)
              end)
              menu:CreateButton(L("Delete saved history…"),function() if current() then history:RequestDelete(key) end end)
            end
          end)
        end
      else W:OpenSavedFavorite(contact) end
    end)
    b:SetScript("OnEnter",function(row)Core.Components.WindowManager:SetPersonHover(row,true);showSavedTooltip(row)end)
    local function clear(row)Core.Components.WindowManager:SetPersonHover(row,false);hideSavedTooltip(row)end
    b:SetScript("OnLeave",clear)
    b:SetScript("OnHide",clear)
  end
  if b.tipName and b.contact and (b.contact.archiveKey or b.contact.key)~=(contact.archiveKey or contact.key) then
    hideSavedTooltip(b)
  end
  b.contact=contact;b:ClearAllPoints();b:SetPoint("TOPLEFT",child,"TOPLEFT",pad,-y)
  b:SetSize(self:TabWidth(),self:ConversationRowHeight());local person=not contact.battleTag and W:PersonDetails(contact.key or contact.target)
  local character=contact.battleTag and W.battleNetCharacterNames and W.battleNetCharacterNames[contact.battleTag:lower()]
  b.savedDisplayName=character or contact.battleTag and "BN · "..contact.battleTag or W.whisperNames and W.whisperNames[contact.key] or person and person.name or contact.target
  b:SetText(b.savedDisplayName)
  b.savedFavorite=isFavorite
  Core.Components.WindowManager:SetActionSelected(b.favoriteButton,isFavorite,"favorite")
  b:GetFontString():SetTextColor(.62,.65,.70)
  b.savedPinned=contact.pinned
  self:LayoutPersonDetails(b,contact.key or contact.target,person);b:Show()
  local manager=Core.Components.WindowManager
  if b.tipName and (b.tipName~=b.savedDisplayName or b.tipTag~=contact.battleTag
    or b.tipDetail~=(person and manager:FormatPersonDetail(person) or "")) then
    manager:RefreshOwnedTooltip(b,showSavedTooltip)
  end
  return b

end
-- The saved list can grow for the lifetime of a character. Keep only the
-- lightweight ordering here. Changes to history lines alone do not affect it.
local function savedContacts(host,filter,active)
  local history=Core:GetModule("WhisperTabs",true)
  local archive=history and history.ImportArchive and history:ImportArchive() or {}
  local favorites=Core.db.char.whisperFavorites or {}
  local pins=Core.db.char.whisperPeoplePins or {}
  local open={}
  if history and history.ArchiveKey then
    for frame in pairs(W.records or {}) do
      local id=frame.inUse and history:ArchiveKey(frame)
      if id then open[id]=true end
    end
  end
  local previous=host.savedContacts or {}
  local byID,count,changed={},0,false
  local function add(key,target,battleTag,archiveKey,favorite,pinned)
    local id=archiveKey or key
    local priority=Core.Components.WindowManager:PersonPriority(favorite,pinned)
    local contact=previous[id]
    if not contact or contact.priority~=priority or contact.target~=target or contact.key~=key or contact.battleTag~=battleTag then
      contact={key=key,target=target,battleTag=battleTag,archiveKey=archiveKey,priority=priority,
        favorite=not not favorite,pinned=not not pinned,sortName=target:lower()}
      changed=true
    end
    byID[id]=contact
    count=count+1
    if key then active[key]=true end
  end
  for id,entry in pairs(archive) do
    if not open[id] then
      local key=entry.kind~="BN_WHISPER" and type(entry.target)=="string" and entry.target:lower() or nil
      local favorite=entry.favorite or key and favorites[key]
      if filter=="all" and #(entry.lines or {})>0 or filter=="favorites" and favorite then
        add(key,entry.battleTag or entry.displayName or (key and entry.target) or "Whisper",entry.battleTag,id,
          favorite,entry.layout and entry.layout.pinned or pins[key or id])
      end
    end
  end
  if filter=="favorites" then
    for key,target in pairs(favorites) do
      if type(target)=="string" and not active[key] then add(key,target,nil,nil,true,pins[key]) end
    end
  end
  if not changed and host.savedOrder and #host.savedOrder==count then return host.savedOrder end
  local ordered={}
  for _,contact in pairs(byID) do ordered[#ordered+1]=contact end
  table.sort(ordered,function(a,b)
    if a.priority~=b.priority then return a.priority<b.priority end
    if a.sortName~=b.sortName then return a.sortName<b.sortName end
    return (a.archiveKey or a.key)<(b.archiveKey or b.key)
  end)
  host.savedContacts,host.savedOrder=byID,ordered
  return ordered
end

local function retireSavedRows(host,used)
  for i=used+1,#(host.savedFavoriteRows or {}) do
    local row=host.savedFavoriteRows[i]
    row:Hide()
    row.contact,row.personRowOptions,row.savedDisplayName=nil,nil,nil
  end
end

function W:RefreshSavedPeopleRows()
  local rows=self.peopleRows
  if not rows or self.previewActive or not self:UsesUnifiedPeople() then return end
  local scroll,child=self.tabScroll,self.tabChild
  local pad,step=self:BodyPadding(),self:ConversationRowStep()
  local position=scroll:GetVerticalScroll()-pad
  -- Include one neighboring row at each edge, even at fractional offsets.
  local first=math.max(1,math.floor(position/step))
  local last=math.min(#rows,math.ceil((position+scroll:GetHeight())/step)+1)
  if first==self.savedFirst and last==self.savedLast then return end
  self.savedFirst,self.savedLast=first,last
  local used=0
  for i=first,last do
    local contact=rows[i]
    if not contact.index then
      used=used+1
      local row=self:RenderSavedPersonRow(contact,child,pad+(i-1)*step,used,contact.favorite)
      if row.separator then row.separator:SetShown(i<#rows) end
    end
  end
  retireSavedRows(self,used)
end

local function orderedPeople(self,preview,list,tabs)
  local filter=self.peopleFilter or "all"
  local active,groups={},{}
  for i,item in ipairs(list) do
    local tab=preview and tabs[i] or tabs[item]
    local record=preview and item or W.records[item] or {}
    if record.key then active[record.key]=true end
    local fav=favorite(item,preview)
    if filter=="all" and (preview or not fav or W:HasConversationHistory(item)) or filter=="unread" and unread(item,preview)>0 or filter=="favorites" and fav then
      local priority=Core.Components.WindowManager:PersonPriority(fav,record.pinned)
      local group=groups[priority] or {}
      groups[priority]=group
      group[#group+1]={index=i,tab=tab,record=record}
    elseif tab then tab:Hide() end
  end
  local contacts=not preview and filter~="unread" and savedContacts(self,filter,active) or {}
  local rows,nextSaved={},1
  for priority=0,3 do
    for _,entry in ipairs(groups[priority] or {}) do rows[#rows+1]=entry end
    while contacts[nextSaved] and contacts[nextSaved].priority==priority do
      rows[#rows+1]=contacts[nextSaved]
      nextSaved=nextSaved+1
    end
  end
  return rows
end

local layout=W.LayoutPeopleRows
-- Match the message to the available column instead of breaking a long
-- word in half when the player narrows the sidebar or enlarges titles.
function W:LayoutEmptyPeople()
  local empty=self.peopleEmpty
  if not empty or not empty:IsShown() then return end
  local width,filter=self:TabWidth(),self.peopleFilter
  empty:SetWidth(width)
  local _,size=empty:GetFont()
  local narrow=width<8*(size or self:ConversationFontSize())
  if filter=="unread" then
    empty:SetText(narrow and L("All read.") or L("No unread whispers."))
  elseif filter=="favorites" then
    empty:SetText(narrow and L("No stars yet.") or L("No favorites yet.\nStar a conversation to save it here."))
  else
    empty:SetText(narrow and L("No chats yet.") or L("Your conversations appear here."))
  end
end

function W:LayoutPeopleRows(preview,reflow)
  if not self:UsesUnifiedPeople() then
    self.peopleRows=nil
    if self.peopleEmpty then self.peopleEmpty:Hide() end
    retireSavedRows(self,0)
    return layout(self,preview)
  end
  if not not preview~=not not self.previewActive then return end
  local list,tabs,scroll,child=data(self,preview)
  self:RefreshPeopleFilterCounts()
  if not child then return end
  local rows=reflow and not preview and self.peopleRows or orderedPeople(self,preview,list,tabs)
  local filter=self.peopleFilter or "all"
  self.peopleOffsets,self.peopleVisualOrder={},{}
  self.savedFavoriteRows=self.savedFavoriteRows or {}
  self.peopleRows=not preview and rows or nil
  self.savedFirst,self.savedLast=nil,nil
  local pad,step=self:BodyPadding(),self:ConversationRowStep()
  local height=math.max(#rows==0 and 60 or 1,#rows*step+pad)
  local position=scroll:GetVerticalScroll()
  if child.rowStep and child.rowStep~=step and position>pad then
    position=pad+(position-pad)*step/child.rowStep
  end
  child.rowStep,child.rowInset=step,self:PeopleRowInset()
  child:SetSize(self:ConversationListWidth(),height)
  scroll:SetHorizontalScroll(0)
  scroll:SetVerticalScroll(math.max(0,math.min(position,height-scroll:GetHeight())))
  for i,entry in ipairs(rows) do
    if entry.index then
      local y=pad+(i-1)*step
      self.peopleOffsets[entry.index]=y
      self.peopleVisualOrder[#self.peopleVisualOrder+1]={index=entry.index,y=y}
      local row,record=entry.tab,entry.record
      if row then
        row:ClearAllPoints();row:SetPoint("TOPLEFT",child,"TOPLEFT",child.rowInset,-y);row:SetWidth(self:TabWidth());row:Show()
        self:LayoutPersonDetails(row,preview and record.name or record.target or record.key,preview and record or nil)
        if row.separator then row.separator:SetShown(i<#rows) end
      end
    end
  end
  if preview then retireSavedRows(self,0) else self:RefreshSavedPeopleRows() end
  if not self.peopleEmpty then self.peopleEmpty=child:CreateFontString(nil,"OVERLAY","SunderChatDockFont") end
  local empty=self.peopleEmpty;empty:SetParent(child);empty:ClearAllPoints();empty:SetPoint("TOPLEFT",child.rowInset,-pad)
  empty:SetJustifyH("LEFT");empty:SetTextColor(.48,.53,.61)
  self:ApplyConversationFont(empty)
  empty:SetWordWrap(true)
  empty:SetShown(#rows==0)
  self:LayoutEmptyPeople()
  self:UpdatePeopleScrollIndicator(scroll,child)
  if not preview and self.selected and W.SyncTradeMarker then W:SyncTradeMarker(self.selected) end
end
local reveal=W.RevealPerson
function W:RevealPerson(preview,index)
  if not self:UsesUnifiedPeople() then return reveal(self,preview,index) end
  local list,_,scroll=data(self,preview);local person=list[index]
  if not person or not scroll then return end
  if not self.peopleOffsets or self.peopleOffsets[index]==nil then
    if not self.explicitPeopleNavigation then return end
    self.peopleFilter="all"
    self:LayoutConversationStrip(preview)
    self:LayoutPeopleRows(preview)
  end
  local y=self.peopleOffsets[index]
  if not y then return end
  local position=scroll:GetVerticalScroll()
  if y<position then scroll:SetVerticalScroll(y)
  elseif y+self:ConversationRowHeight()>position+scroll:GetHeight() then scroll:SetVerticalScroll(math.max(0,y+self:ConversationRowHeight()-scroll:GetHeight())) end
  self:RefreshConversationNavigation(preview)
end
local insertion=W.TabInsertionIndex
function W:TabInsertionIndex(preview,x,y)
  if not self:UsesUnifiedPeople() then return insertion(self,preview,x,y) end
  local list,_,scroll=data(self,preview)
  if not y then local cursorX;cursorX,y=GetCursorPosition() end
  local offset=scroll:GetTop()-y/scroll:GetEffectiveScale()+scroll:GetVerticalScroll()
  for _,entry in ipairs(self.peopleVisualOrder or {}) do
    if offset<entry.y+self:ConversationRowHeight()/2 then return entry.index end
  end
  return #list+1
end
local marker=W.ShowTabInsertion
function W:ShowTabInsertion(preview,index)
  marker(self,preview,index)
  if self:UsesUnifiedPeople() and self.tabInsertion and self.peopleOffsets and self.peopleOffsets[index] then
    local _,_,scroll=data(self,preview)
    self.tabInsertion:ClearAllPoints();self.tabInsertion:SetPoint("TOPLEFT",scroll,"TOPLEFT",self:HeaderPadding(),-math.max(0,math.min(scroll:GetHeight()-2,self.peopleOffsets[index]-scroll:GetVerticalScroll())))
  end
end

-- One notification owner; entries still point to their actual conversation/window.
local queue=W.QueueMinimizedWhisper
function W:QueueMinimizedWhisper(person,sample,text,seed,nativeArgs)
  if sample then
    local host=person.host
    if host and not host.minimized and host.hub and host.hub:IsShown() and host.previewConversations and host.previewConversations[host.previewSelected or 1]==person then return end
  elseif W:IsConversationDisplayed(person) then return end
  W:EnsureHub()
  if not sample and not seed and not W.tabMinimized and not W.hub:IsShown() and not W.windowManuallyClosed then
    local states=W.pendingWindowStates or Core.db.char.messageWindowStates
    local state=states and states.messages
    if state and state.open and not state.tabMinimized and (W:Settings().keepMessagesOpen or W:Settings().showOnIncoming) then
      W:ShowRememberedWindow(state.minimized)
    end
  end
  return queue(W,person,sample,text,seed,nativeArgs)
end
local updateToasts=W.UpdateMinimizedWhispers
function W:UpdateMinimizedWhispers()
  if self~=W then
    if self.minimizedWhisperTray then self.minimizedWhisperTray:Hide() end
    if self.minimizedWhispers and #self.minimizedWhispers>0 then
      W.minimizedWhispers=W.minimizedWhispers or {}
      for _,entry in ipairs(self.minimizedWhispers) do W.minimizedWhispers[#W.minimizedWhispers+1]=entry end
      self.minimizedWhispers={}
      table.sort(W.minimizedWhispers,function(a,b)return a.received>b.received end)
      while #W.minimizedWhispers>50 do table.remove(W.minimizedWhispers) end
    end
    return
  end
  if self.hub then updateToasts(self) end
end
-- Retire the old standalone Favorites workspace without discarding people or history.
-- Runs before windows restore; legacy callers are canonicalized by GetWorkspace.
function W:MigrateFavoritesWorkspace()
  local char=Core.db.char
  self:Settings().favoritesSeparate=nil
  self:Settings().unifiedFavoritesMigrated=nil
  for _,saved in pairs(char.whisperLayouts or {}) do
    if saved.workspace=="favorites" then saved.workspace="messages" end
  end
  local orders=char.messageTabOrders
  if orders and orders.favorites then
    local merged,seen={},{}
    for _,list in ipairs({orders.messages or {},orders.favorites}) do
      for _,key in ipairs(list) do if not seen[key] then merged[#merged+1]=key;seen[key]=true end end
    end
    orders.messages=merged;orders.favorites=nil
  end
  for _,states in pairs({char.messageWindowStates or {},W.pendingWindowStates or {}}) do
    local old=states.favorites
    if old and old.open and not states.messages then states.messages={open=true,minimized=false} end
    states.favorites=nil
  end
  local previous=W.workspaces and W.workspaces.favorites
  local reopen=previous and previous.hub and previous.hub:IsShown()
  local move={}
  for frame,r in pairs(W.records or {}) do
    if r.workspace=="favorites" then move[#move+1]=frame end
  end
  -- Layout changes are deferred in combat; saved state is already canonical.
  if #move>0 and InCombatLockdown() then
    if not W.favoritesMigrationEvent then
      W.favoritesMigrationEvent=CreateFrame("Frame")
      W.favoritesMigrationEvent:SetScript("OnEvent",function(frame)
        frame:UnregisterAllEvents();W:MigrateFavoritesWorkspace()
      end)
    end
    W.favoritesMigrationEvent:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  for _,frame in ipairs(move) do
    local r=W.records[frame]
    if previous and previous.hubTabs and previous.hubTabs[frame] then
      previous.hubTabs[frame]:Hide();previous.hubTabs[frame]=nil
      for i=#(previous.hubOrder or {}),1,-1 do if previous.hubOrder[i]==frame then table.remove(previous.hubOrder,i) end end
      if previous.selected==frame then previous.selected=nil end
    end
    r.workspace="messages";if r.saved then r.saved.workspace="messages" end
    if r.placement=="hub" then W:Place(frame,"hub",false) end
  end
  if previous and previous.hub then previous.windowManuallyClosed=true;previous.hub:Hide() end
  -- OnHide checkpoints visibility; discard the legacy checkpoint after hiding it.
  if char.messageWindowStates then char.messageWindowStates.favorites=nil end
  if W.pendingWindowStates then W.pendingWindowStates.favorites=nil end
  if char.messageWorkspaces then char.messageWorkspaces.favorites=nil end
  if W.workspaces then W.workspaces.favorites=nil end
  if W.retiredWorkspaces then W.retiredWorkspaces.favorites=nil end
  if reopen then W:OpenMessages() end
end
local apply=W.ApplySettings
function W:ApplySettings(relocate,key)
  if not key then W:MigrateFavoritesWorkspace() end
  apply(self,relocate,key)
end
local enable=W.OnEnable
function W:OnEnable()
  W:MigrateFavoritesWorkspace()
  enable(self)
end
local badges=W.UpdateBadges
function W:UpdateBadges()
  badges(self)
  for _,host in pairs(W.workspaces or {W})do if host.hub then host:RefreshConversationEmptyState()end end
  if not W.hub or not W:UsesUnifiedPeople() or W.previewActive then return end
  local parts={W.peopleFilter or "all"}
  for _,frame in ipairs(W.hubOrder or {}) do
    local r=W.records[frame] or {}
    parts[#parts+1]=tostring(frame)..":"..tostring(r.unread or 0)..":"..tostring(not not W:IsFavorite(frame))..":"..tostring(r.hasMessages or false)
  end
  for key,name in pairs(Core.db.char.whisperFavorites or {}) do parts[#parts+1]=key..":"..tostring(name) end
  local stamp=table.concat(parts,";")
  if W.unifiedPeopleStamp==stamp then return end
  -- The coalesced refresh draws the latest counts, including reads on this tick.
  W.unifiedPeopleStamp=stamp
  if W.unifiedPeopleRefreshPending then return end
  local arrivals={}
  W.unifiedPeopleRefreshPending=arrivals
  C_Timer.After(0,function()
    W.unifiedPeopleRefreshPending=nil
    if not W:UsesUnifiedPeople() or W.previewActive then return end
    W:LayoutPeopleRows(false);W:RefreshConversationNavigation(false)
    local pulseFilter
    for record,filter in pairs(arrivals) do
      if filter==(W.peopleFilter or "all") and W:PulseConversationRow(record) then pulseFilter=true end
    end
    if pulseFilter and W.peopleFilters then Core.Components.WindowManager:PulseUnreadText(W.peopleFilters.unread) end
  end)
end

local openToast=W.OpenMinimizedWhisper
function W:OpenMinimizedWhisper(entry)
  local r=entry and not entry.sample and W.records[entry.person]
  if r and r==entry.record and r.placement~="hub" and entry.person.inUse then
    if InCombatLockdown() and entry.person:IsProtected() then return end
    W:SelectConversation(entry.person,false)
    W:ScheduleWhisperJump(entry)
    for _,host in pairs(W.workspaces or {}) do if host.minimizedWhispers then host:DismissMinimizedWhisper(entry.person) end end
    return
  end
  return openToast(self,entry)
end

local presentBody=W.PresentWindowBody
function W:PresentWindowBody(shown,alpha)
  presentBody(self,shown,alpha)
  if self.peopleFilters and self:UsesUnifiedPeople() then
    self.peopleFilters:SetAlpha(alpha or 1)
    self.peopleFilters:SetShown(shown and (not self.collapseAnimation or self.hub:GetHeight()>self:HeaderHeight()))
  end
end

local tick=W.Tick
function W:Tick()
  tick(self)
  if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then
    for _,host in pairs(W.workspaces or {}) do
      if host.previewRenderPending and host.previewActive then host:RenderPreview() end
    end
    for _,host in ipairs(W.previewDetachedHosts or {}) do
      if host.previewRenderPending and host.previewActive then host:RenderPreview() end
    end
  end
end

local choosePreview=W.SelectPreviewConversation
function W:SelectPreviewConversation(index)
  self.explicitPeopleNavigation=true
  if self:UsesUnifiedPeople() and self.peopleFilter=="unread" then self:SetPeopleFilter("all") end
  local result=choosePreview(self,index)
  self.explicitPeopleNavigation=nil
  return result
end
local chooseConversation=W.SelectConversation
function W:SelectConversation(frame,reply,skipInput)
  -- Automatic placement and incoming text do not supersede a user's choice.
  if not skipInput then selectionRevision=selectionRevision+1 end
  local host=W:HubFor(frame)
  host.explicitPeopleNavigation=true
  host.hubOpenedAt=GetTime();host.lastUserInteraction=GetTime()
  if host:UsesUnifiedPeople() and host.peopleFilter=="unread" then host:SetPeopleFilter("all") end
  local result=chooseConversation(self,frame,reply,skipInput)
  host.explicitPeopleNavigation=nil
  return result
end
