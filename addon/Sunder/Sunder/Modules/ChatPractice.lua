local Core, Constants = unpack(select(2, ...))
local C = Core.Components
local Practice = {}
C.ChatPractice = Practice
local privateSurface={opacity=1,headerOpacity=1,fade=false}

-- Each delay is relative to the preceding event. The fixture plays this exact script.
local chapters = {
  {name="Whispers", events={
    {0,"room","Whispers",2}, {1,"select","Elowen"},
    {2,"message","Elowen","The lift is here. I'll wait at the top."},
    {4,"reply","Elowen","On my way."},
    {12,"message","Mira","I found another entrance. Can you see my message?"},
    {4,"collapse"}, {3,"message","Elowen","Still here when you're ready."},
    {4,"expand"}, {4,"detach","Mira"}, {3,"message","Mira","This reply follows the detached conversation."},
    {5,"attach","Mira"},
  }},
  {name="Groups", events={
    {0,"room","Guild",8}, {1,"message","Elowen","Welcome back. The next guild run starts at dusk."},
    {5,"room","Party",3}, {1,"message","Elowen","Leader here. Meet us by the bridge."},
    {3,"message","Mira","Ready when you are."}, {5,"leave"},
    {4,"room","Party",2}, {1,"message","Mira","We're the new group."},
    {3,"archive"}, {8,"message","Elowen","This arrived while the previous group was on screen."},
    {4,"live"}, {4,"channel","Raid",40}, {2,"message","Elowen","Raid warning: move away from the door."},
    {4,"offline","Mira"}, {4,"channel","Instance",5}, {3,"message","Mira","Everyone is inside."}, {4,"leave"},
  }},
  {name="Windows", events={
    {0,"room","General",0}, {1,"message","Elowen","[General] Has anyone seen the caravan today?"},
    {3,"burst"}, {8,"room","Combat Log",0}, {1,"message","Training dummy","Practice strike hits for 42."},
    {3,"collapse"}, {4,"expand"}, {4,"room","Detached chat",0},
    {2,"message","Mira","Resize the window while reading this line: "..string.rep("Moonstone",18)},
  }},
}
Practice.chapters = chapters

local function action(parent,label,callback,width,filter)
  local button=C.WindowManager:CreateTextAction(parent,label,callback,filter)
  button:SetSize(width or 80,24)
  button:GetFontString():SetJustifyH("CENTER")
  return button
end

local function refreshTrayPosition()
  local h=Practice.active and Practice.owner and Practice.owner.room
  if h and h.minimizedWhisperTray and h.minimizedWhisperTray:IsShown() then
    h:UpdateMinimizedWhispers()
  end
end

local function bindDrag(region,frame,onMoved)
  local manager=C.WindowManager
  local function stop()
    manager:StopNativeMove(frame,frame)
    if onMoved then onMoved() end
  end
  manager:BindDrag(region,function()manager:StartNativeMove(frame,frame,nil,stop)end,stop)
end

local layoutControls
local function readable(value)
  return (not issecretvalue or not issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value)) and type(value)=="number"
end
local function createRoom()
  local state,profile={}, {rosterShown=true}
  local r={kind="General",members={},filtered={},records={},log={},archives={},profile=profile}
  local function unreadSample()
    for _,person in ipairs(r.members) do
      if person.unread>0 then return person end
    end
  end
  C.InstallRosterRoom(r,{
    id="chatPractice", isolated=true, frameName="SunderChatPracticeRoom",
    session=function()return Practice.active and Practice.events end,
    title=function()return "Practice · "..r.kind end,
    caption=function()return r.caption or r.kind end, subtitle=function()return "" end,
    hasRoster=function()return #r.members>0 end, showSearch=function()return r.kind=="Raid" end,
    memberBadges=function()return r.kind=="Whispers" end,
    memberAction="Select sample",memberHint="Click to select this sample. Stars and pins stay in practice.",
    unreadHint=function()
      local person=unreadSample()
      if person then return "Click to read the sample from "..person.name.."." end
      return r.room.minimized and "Click to restore practice." or "Only practice messages count here."
    end,
    unreadAction=function()
      local person=unreadSample()
      if person then r:OpenWhisper(person)
      elseif r.room.minimized then r.room:SetMinimized(false) end
    end,
    info=true, infoActionID="Archive", infoTooltip="Practice group history", infoAction=function()r:ToggleHistory(not r.historyMode)end,
    infoSelected=function()return r.historyMode end, state=function()return state end, profile=function()return profile end,
  })
  local party=Core:GetModule("PartyChat")
  for _,key in ipairs({"EnsureHistory","RenderHistoryList","LayoutHistory","SelectHistory","HistoryTimeline","RoomSurfaceLayout"}) do r[key]=party[key] end
  function r:HistoryRecords()return self.archives end
  function r:UpdateUnread(skipTitleLayout)
    local unread=0
    for _,person in ipairs(self.members) do unread=unread+person.unread end
    self.unread=unread
    if self.room and self.room.unreadBadge then
      local widthChanged=C.WindowManager:StyleUnreadIndicator(self.room.unreadBadge,unread)
      if widthChanged and not skipTitleLayout then self:LayoutRoomChrome() end
    end
  end
  function r:AcknowledgeMessages()
    local person=self.records[self.selectedMember]
    if person and person.unread>0 then self:ShowMemberCard(person) end
  end
  function r:IsRoom(frame)return self.frame and frame==self.frame end
  function r:ScheduleRoster()end
  function r:CanSend()return false end
  function r:CloseRoom()Practice:Stop()end
  function r:SelectInput()end
  function r:IsMemberFavorite(p)return p.favorite end
  function r:IsMemberPinned(p)return p.pinned end
  function r:ToggleMemberFavorite(p)p.favorite=not p.favorite;self:FilterRoster()end
  function r:ToggleMemberPin(p)p.pinned=not p.pinned;self:FilterRoster()end
  function r:FilterRoster()
    self.filtered={}
    for _,p in ipairs(self.members) do
      if p~=Practice.detachedPerson and p.name:lower():find((self.query or ""):lower(),1,true) then
        self.filtered[#self.filtered+1]=p
      end
    end
    table.sort(self.filtered,function(a,b)
      local x=C.WindowManager:PersonPriority(a.favorite,a.pinned)
      local y=C.WindowManager:PersonPriority(b.favorite,b.pinned)
      if x~=y then return x<y end
      return a.index<b.index
    end)
    self:RenderRoster()
  end
  function r:ShowMemberCard(p)
    if not Practice.active or not p or self.records[p.name]~=p or p==Practice.detachedPerson then return end
    self.selectedMember,self.selectedGuild=p.key,p.guildKey
    if self.kind=="Whispers" then
      p.unread=0;self.caption=p.name
      self.room:DismissMinimizedWhisper(p)
      self.window.readOnlyTranscript:SetLines(p.lines,self.frame)
    end
    self:UpdateUnread()
    self.room:LayoutHub()
    Practice:RefreshDraft()
    return true
  end
  function r:OpenWhisper(p)
    -- Restore acknowledges the displayed selection. Select the intended
    -- sample first so another person's unread and notifications survive.
    if self:ShowMemberCard(p) then self.room:SetMinimized(false,true) end
  end
  function r:ToggleHistory(open)
    self.historyMode=open and #self.archives>0
    if self.historyMode then
      self:EnsureHistory()
      self:SelectHistory(self.archives[1].key)
    end
    self.room:LayoutHub()
    Practice:RefreshDraft()
  end
  local h=r:EnsureRoom()
  local saveState=h.SaveMessageWindowState
  function h:SaveMessageWindowState()
    saveState(self)
    Practice:RefreshDraft()
  end
  r.frame=CreateFrame("Frame",nil,h.parking)
  r.window={chatFrame=r.frame,tab=CreateFrame("Frame",nil,h.parking),
    readOnlyTranscript=C.CreateReadOnlyTranscript(h.hubContent,r.frame)}
  function h:LayoutHub()
    if self.minimized or self.collapseAnimation then return end
    if not r.historyMode then r:LayoutWindow(r.window) end
    if r.historyPanel then r:LayoutHistory() end
  end
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if not Practice.active then return end
    local fontChanged=key=="font" or key=="messageFontSize"
    if h.minimizedWhisperTray and h.minimizedWhisperTray:IsShown() and
      (fontChanged or key=="bodyPadding" or key=="messageLeading" or key=="windowFrameStyle"
       or key=="tabHighlightTextColor" or key=="chatBackgroundColor" or key=="backgroundFade") then
      h.minimizedWhisperTray.stamp=nil
      h:UpdateMinimizedWhispers()
    end
    if fontChanged or key=="editBoxFontSize" then
      local bar=Practice.controls
      if bar then layoutControls(bar,h,bar:GetWidth()) end
    end
    if fontChanged then
      r:LayoutRoomChrome()
      h:LayoutHub()
      if Practice.detached then
        C.WindowManager:ApplyWindowTitle(Practice.detached.title)
        Practice.detached.attach:SetWidth(math.max(60,C.WindowManager:WindowTitleSize()*4))
      end
    end
  end)
  h.hubActionButtons.Roster.windowAvailable=h.hubActionButtons.Roster.windowEnabled
  h.hubActionButtons.Archive.windowEnabled=function()return #r.archives>0 and not h.minimized end
  -- Only sample entries reach this private tray. Clicks resolve inside the practice roster.
  h.UpdateMinimizedWhispers=C.UpdateWhisperToastTray
  h.QueueMinimizedWhisper=C.WhisperToastQueue
  local sync=h.SyncWorkspacePresentation
  function h:SyncWorkspacePresentation()
    sync(self)
    refreshTrayPosition()
  end
  -- The controls and room can move independently. End the available stack
  -- space at the controls so the shared pager can choose the unobstructed side.
  function h:ToastStackSpace(anchor,inset,above,below)
    local bar=Practice.controls
    if not bar:IsShown() then return above,below end
    local x,y,w,height=anchor:GetRect()
    local left,bottom,width,tall=bar:GetRect()
    if not (readable(x) and readable(y) and readable(w) and readable(height)
      and readable(left) and readable(bottom) and readable(width) and readable(tall)) then return 0,below end
    if x+w<=left or left+width<=x then return above,below end
    if bottom+tall>y+height then
      above=math.min(above,math.max(0,bottom-y-height-2*inset))
    end
    if bottom<y then
      below=math.min(below,math.max(0,y-bottom-tall-2*inset))
    end
    return above,below
  end
  function h:OpenMinimizedWhisper(entry)
    if entry and entry.sample then r:OpenWhisper(entry.person) end
  end
  return r
end

local function resetRoom(r,kind,count,keepGroup)
  local h=r.room
  h.minimizedWhispers={};h:UpdateMinimizedWhispers()
  r.kind,r.caption,r.historyMode=kind,kind,false
  r.members,r.records={},{}
  if not keepGroup then r.log,r.draft={},nil end
  r.selectedMember,r.selectedGuild=nil,nil
  r.frame.chatType=kind=="Whispers" and "WHISPER" or nil
  for i=1,count do
    local name=({"Elowen","Mira","Torin","Sera","Bram"})[i] or ("Scout "..i)
    local p={name=name,key=name,index=i,guildKey="practice",online=true,class="Mage",classFile="MAGE",
      level=35,rank=i==1 and "Leader" or "Member",note="",zone="",lines={},unread=0,host=h}
    r.members[i]=p;r.records[name]=p
  end
  r.onlineCount,r.totalCount=count,count
  r.query=""
  if r.search then r.search:SetText("") end
  h:SetMinimized(false,true)
  h.hub:Show();h:LayoutHub()
  r.window.readOnlyTranscript:SetLines(r.log,r.frame)
  r:FilterRoster();r:LayoutRoomChrome()
end

local function message(r,name,body,outgoing,receipt)
  local p=r.records[name]
  local whisper=r.kind=="Whispers" and p
  local text=whisper and (outgoing and "To "..name..": " or name.." whispers: ")..body or name..": "..body
  local category=({Guild="GUILD",Party="PARTY",Raid="RAID",Instance="INSTANCE_CHAT",Whispers=outgoing and "WHISPER_INFORM" or "WHISPER"})[r.kind]
  local info=category and ChatTypeInfo and ChatTypeInfo[category]
  local line={text,.88,.85,.82,receivedAt=receipt,own=outgoing,typeID=info and info.id,text=body}
  local lines=whisper and p.lines or r.log
  lines[#lines+1]=line
  if whisper and p==Practice.detachedPerson then
    Practice.detachedTranscript:ShowAppendedLines(lines,r.frame)
  elseif whisper and not outgoing then
    local displayed=p.key==r.selectedMember and not r.room.minimized and r.room.hub:IsShown()
    C.DeliverSampleWhisper(r.room,p,body,displayed)
    r:UpdateUnread()
    if not displayed and not r.room.minimized then r:RenderRoster() end
  end
  if not r.historyMode and (not whisper or p.key==r.selectedMember) then r.window.readOnlyTranscript:ShowAppendedLines(lines,r.frame) end
end

function Practice:RefreshDraft()
  if not self.active then return end
  local r,box=self.owner,self.controls.draft
  local owner=r
  if r.kind=="Whispers" then owner=r.records[r.selectedMember] end
  local available=owner~=nil and not r.historyMode and not r.room.minimized and r.kind~="Previous group" and r.kind~="Combat Log"
  self.draftOwner=available and owner or nil
  box:SetShown(available)
  local hint=self.controls.draftHint
  hint:SetShown(not available)
  if not available then
    hint:SetText(r.room.minimized and "Expand the room to reply."
      or r.kind=="Whispers" and "Select a name to try a reply."
      or "This view is read-only.")
  end
  local value=available and owner.draft or ""
  if value~=box:GetText() then box:SetText(value) end
end

local function detachedSize(frame)
  return C.WindowManager:ClampWindowSize(frame and frame:GetWidth() or 370,frame and frame:GetHeight() or 190)
end

function Practice:SetDetached(person)
  local previous=self.detachedPerson
  self.detachedPerson=person
  if not person then
    if self.detached then self.detached:Hide();self.detachedTranscript:SetLines({}) end
    if previous and self.active then self.owner:FilterRoster() end
    return
  end
  if not self.detached then
    local f=CreateFrame("Frame",nil,UIParent);self.detached=f
    local manager=C.WindowManager
    f:SetSize(detachedSize());f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    manager:ApplySurface(f,privateSurface)
    manager:CreateWindowResizer(f,{

      allowed=function()return Practice.active and f:IsShown()end,
      begin=function()return f,f:GetWidth(),f:GetHeight()end,
      apply=function(width,height)self.detachedMoved=true;f:SetSize(width,height)end,
    })
    f:SetScript("OnSizeChanged",function()manager:ApplySurface(f,privateSurface)end)
    Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
      if key=="windowFrameStyle" then manager:ApplySurface(f,privateSurface)end
    end)
    local header=CreateFrame("Frame",nil,f)
    header:SetPoint("TOPLEFT");header:SetPoint("TOPRIGHT");header:SetHeight(manager:HeaderHeight())
    header:SetFrameLevel(f:GetFrameLevel()+3);f.header=header
    bindDrag(header,f,function()self.detachedMoved=true end)
    local attach=action(header,"Return",function()self:SetDetached(nil)end,60)
    f.attach=attach
    attach:SetHeight(manager:HeaderRowHeight())
    manager:BindTitleButtonFont(attach)
    attach:SetWidth(math.max(60,manager:WindowTitleSize()*4))
    attach:SetPoint("TOPRIGHT",-3,-manager:HeaderRowInset())
    manager:CenterHeaderLabel(attach:GetFontString())
    f.title=header:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
    f.title:SetPoint("LEFT",header,"LEFT",manager:HeaderTitleInset(),0)
    f.title:SetPoint("RIGHT",attach,"LEFT",-3,0)
    f.title:SetWordWrap(false)
    manager:CenterHeaderLabel(f.title)
    self.detachedTranscript=C.CreateReadOnlyTranscript(f,self.owner.frame)
    self.detachedTranscript:SetPoint("TOPLEFT",0,-C.WindowManager:HeaderHeight());self.detachedTranscript:SetPoint("BOTTOMRIGHT")
  end
  self.detached:SetSize(detachedSize(self.detached))
  if self.detachedAnchor then
    self.detached:ClearAllPoints()
    self.detached:SetPoint(unpack(self.detachedAnchor))
    self.detachedAnchor=nil -- Replay keeps a dragged or resized pane.
  end
  self.detached:Show()
  person.unread=0
  self.owner.room:DismissMinimizedWhisper(person)
  self.owner:UpdateUnread()
  self.owner:FilterRoster()
  if self.owner.selectedMember==person.key then
    for _,other in ipairs(self.owner.members) do
      if other~=person then self.owner:ShowMemberCard(other);break end
    end
  end
  self.detached.title:SetText("Practice · "..C.WindowManager:FormatPersonName(person.name,person))
  self.detachedTranscript:SetLines(person.lines,self.owner.frame)
end

function Practice:Apply(event)
  local r,h=self.owner,self.owner.room
  local op,a,b=event[2],event[3],event[4]
  if op=="room" or op=="channel" then self:SetDetached(nil);resetRoom(r,a,b,op=="channel")
  elseif op=="select" then r:ShowMemberCard(r.records[a])
  elseif op=="message" or op=="reply" then message(r,a,b,op=="reply",self.epoch+self.position)
  elseif op=="collapse" then h:SetMinimized(true)
  elseif op=="expand" then h:SetMinimized(false)
  elseif op=="archive" then r:ToggleHistory(true)
  elseif op=="live" then r:ToggleHistory(false)
  elseif op=="detach" then self:SetDetached(r.records[a])
  elseif op=="attach" then self:SetDetached(nil)
  elseif op=="offline" then r.records[a].online=false;r.onlineCount=r.onlineCount-1;r:FilterRoster();r:LayoutRoomChrome()
  elseif op=="leave" then
    table.insert(r.archives,1,{key="practice"..self.index,startedAt=self.epoch+self.position,
      lines=r.log,members=r.members,raid=r.kind=="Raid",changes={
        {kind="baseline",receivedAt=self.epoch+self.position-8,joined=r.members,left={},renamed={}},
        {receivedAt=self.epoch+self.position-2,joined={},left={r.members[#r.members]},renamed={}},
        {kind="ended",receivedAt=self.epoch+self.position},
      }})
    resetRoom(r,"Previous group",0);r:ToggleHistory(true)
  elseif op=="burst" then
    for i=1,32 do message(r,"Caravan","Dispatch "..i.." from the northern road.",false,self.epoch+self.position) end
  else error("Unknown chat practice event: "..tostring(op)) end
  self.lastEvent=op
  self:RefreshDraft()
end

function Practice:EnsureControls()
  if self.controls then return end
  local bar=CreateFrame("Frame","SunderChatPracticeControls",UIParent);self.controls=bar
  if UISpecialFrames then table.insert(UISpecialFrames,bar:GetName()) end
  bar:SetScript("OnHide",function()
    if self.active and not bar:IsShown() then self:Stop() end
  end)
  bar:SetClampedToScreen(true);bar:SetFrameStrata("DIALOG")
  bindDrag(bar,bar,refreshTrayPosition)
  local body=CreateFrame("Frame",nil,bar)
  body:SetAllPoints(bar);body:SetFrameLevel(bar:GetFrameLevel()+2)
  local function label(align)
    local text=body:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont")
    text:SetJustifyH(align or "LEFT");text:SetWordWrap(false)
    return text
  end
  local manager=C.WindowManager
  bar.title=label()
  bar.title:SetText("Chat practice")
  bar.title:SetPoint("TOPLEFT",manager:HeaderTitleInset(),0);bar.title:SetHeight(manager:HeaderHeight())
  bar.status=label("RIGHT")
  bar.status:SetPoint("TOPLEFT",bar.title,"TOPRIGHT",4,0);bar.status:SetHeight(manager:HeaderHeight())
  bar.chapters={}
  local function chapter(name)
    local button=action(body,name,function()self:Start(name)end,nil,true)
    table.insert(bar.chapters,button)
  end
  chapter("All")
  for _,group in ipairs(chapters) do chapter(group.name) end
  bar.upcoming=label()
  bar.upcoming:SetWordWrap(true)
  bar.inspection=label()
  bar.inspection:SetWordWrap(true);bar.inspection:Hide()
  bar.live=action(body,"Check live UI",function()
    if bar.inspection:IsShown() then bar.inspection:Hide();bar.upcoming:Show();return end
    local ui=Core:GetModule("UIManager")
    local w=Core:GetModule("Whispers")
    local function visibility(root)
      if not root then return "closed" end
      return root:IsVisible() and "visible" or "hidden"
    end
    local dock=ui.mainControls and ui.slidingMessageFramePool and "ready" or "loading"
    local summary={"General "..dock,"grip "..visibility(ui.mainResize),"Whispers "..visibility(w.hub)}
    for _,module in ipairs({"GuildChat","PartyChat"}) do
      local room=Core:GetModule(module).room
      summary[#summary+1]=module:gsub("Chat","").." "..visibility(room and room.hub)
    end
    bar.inspection:SetText(table.concat(summary," · "));bar.inspection:Show();bar.upcoming:Hide()
  end)
  bar.live:SetPoint("TOPRIGHT",-4,-manager:HeaderRowInset());bar.live:SetHeight(manager:HeaderRowHeight())
  bar.status:SetPoint("TOPRIGHT",bar.live,"TOPLEFT",-8,manager:HeaderRowInset())
  bar.pause=action(body,"Pause",function()self:Pause(not self.paused)end)
  bar.step=action(body,"Next event",function()self:Step()end)
  bar.replay=action(body,"Replay",function()self:Start(self.chapter)end)
  bar.exit=action(body,"Exit practice",function()self:Stop()end)
  bar.draftHint=label()
  bar.draftHint:SetTextColor(.66,.69,.75)
  local box=CreateFrame("EditBox",nil,body);bar.draft=box
  box:SetAutoFocus(false);box:SetMaxLetters(255);box:SetFontObject("SunderChatDockFont");box:SetTextInsets(5,5,0,0)
  C.WindowManager:StyleInputFill(box)
  local hint=box:CreateFontString(nil,"OVERLAY","SunderWindowTitleFont");bar.placeholder=hint
  hint:SetPoint("LEFT",5,0);hint:SetPoint("RIGHT",-5,0);hint:SetJustifyH("LEFT");hint:SetWordWrap(false)
  hint:SetText("Practice reply (local only)");hint:SetTextColor(.65,.68,.72)
  box:SetScript("OnTextChanged",function()
    local value=box:GetText()
    if self.draftOwner then self.draftOwner.draft=value end
    hint:SetShown(value=="")
  end)
  box:SetScript("OnEscapePressed",function()box:ClearFocus()end)
  box:SetScript("OnHide",function()box:ClearFocus()end)
  box:SetScript("OnEnterPressed",function()
    local value=box:GetText()
    if not self.active or not self.draftOwner or value=="" or self.owner.historyMode or self.owner.room.minimized then return end
    -- Bound manual input independently of the finite scripted events.
    if self.replies>=100 then Core:GetModule("Config"):Print("Replay the scenario to start a fresh practice log.");return end
    self.replies=self.replies+1
    message(self.owner,self.owner.kind=="Whispers" and self.owner.selectedMember or "You",value:gsub("|","||"),true,GetServerTime())
    box:SetText("")
  end)
end

layoutControls=function(bar,host,width)
  local manager=C.WindowManager
  local padding=manager:BodyPadding()
  local header=manager:HeaderHeight()
  local content=width-2*padding
  local compact=content<456
  local summaryHeight=content<352 and 52 or 34
  local size=math.min(manager:WindowTitleSize(),compact and 13 or 15)
  local fonts=Core:GetModule("Fonts")
  local function style(text,button)
    local font=fonts:ApplyLabel(text,size,"windowTitleFont")
    if button and font then manager:BindButtonFont(button,font) end
  end
  local r,g,b=host:InterfaceAccent()
  bar:SetSize(width,header+80+summaryHeight+padding)
  manager:ApplySurface(bar,privateSurface)
  bar.title:SetTextColor(r,g,b)
  bar.status:SetTextColor(.78,.8,.84)
  bar.live:SetWidth(compact and 76 or 110)
  local function label(button,short,full)
    manager:SetTextActionLabel(button,compact and short or full,nil,compact and full or nil)
  end
  label(bar.live,"Live UI","Check live UI")
  bar.title:SetWidth(compact and 92 or 136)
  label(bar.exit,"Exit","Exit practice")
  label(bar.step,"Next","Next event")
  for _,text in ipairs({bar.title,bar.status,bar.upcoming,bar.draftHint}) do style(text) end
  local typing=math.min(18,tonumber(Core.db.profile.editBoxFontSize) or 13)
  fonts:ApplyLabel(bar.placeholder,typing,"editBoxFont")
  fonts:ApplyLabel(bar.draft,typing,"editBoxFont")
  style(bar.live:GetFontString(),bar.live)
  fonts:ApplyLabel(bar.inspection,math.min(size,12),"windowTitleFont")
  local function row(buttons,y,gap,inset)
    local stride=(width-2*inset+gap)/#buttons
    for i,button in ipairs(buttons) do
      button:SetPoint("TOPLEFT",inset+math.floor(stride*(i-1)),-y)
      button:SetSize(math.floor(stride*i)-math.floor(stride*(i-1))-gap,26)
      style(button:GetFontString(),button)
    end
  end
  row(bar.chapters,header,0,1)
  for _,text in ipairs({bar.upcoming,bar.inspection}) do
    text:SetPoint("TOPLEFT",padding,-header-26)
    text:SetSize(content,summaryHeight)
  end
  row({bar.pause,bar.step,bar.replay,bar.exit},header+26+summaryHeight,4,padding)
  for _,region in ipairs({bar.draft,bar.draftHint}) do
    region:SetPoint("BOTTOMLEFT",padding,padding)
    region:SetSize(content,24)
  end
end

local nextSteps={
  room="Open %s",channel="Switch to %s",select="Select %s",message="Message from %s",reply="Reply to %s",
  collapse="Collapse the room",expand="Expand the room",archive="View a previous group",live="Return to live chat",
  detach="Detach %s",attach="Bring %s back",offline="%s goes offline",leave="Leave the group",burst="A burst of messages",
}
function Practice:Status()
  local bar=self.controls
  local nextEvent=self.events[self.index+1]
  local state=not nextEvent and "Done" or self.paused and "Paused" or "Playing"
  bar.status:SetText(string.format("%s · %d/%d",state,self.index,#self.events))
  local caption="Replay or choose another chapter."
  if nextEvent then
    local upcoming=string.format(nextSteps[nextEvent[2]],nextEvent[3])
    caption="Next · "..upcoming.." · "..math.ceil(self.remaining).."s delay"
  end
  bar.upcoming:SetText(caption)
  bar.upcoming:SetShown(not bar.inspection:IsShown())
  C.WindowManager:SetTextActionLabel(bar.pause,self.paused and "Resume" or "Pause")
  bar.pause:SetEnabled(nextEvent~=nil);bar.step:SetEnabled(nextEvent~=nil)
  for _,button in ipairs(bar.chapters) do
    C.WindowManager:StyleFilterButton(button,button:GetText()==self.chapter,false,self.owner.room:InterfaceAccent())
  end
end

function Practice:CancelTimer()
  if self.timer then self.timer:Cancel();self.timer=nil end
end
function Practice:Schedule()
  self:CancelTimer()
  if not self.active then return end
  if not self.paused and self.events[self.index+1] then
    self.deadline=GetTime()+self.remaining
    local timer
    timer=C_Timer.NewTimer(self.remaining,function()
      if self.timer~=timer then return end
      self.timer=nil;self:Advance()
    end)
    self.timer=timer
  end
  self:Status()
end
function Practice:Advance()
  if not self.active or not self.events[self.index+1] then return end
  self.index=self.index+1
  local e=self.events[self.index]
  self.position=self.position+e[1]
  self:Apply(e)
  self.remaining=self.events[self.index+1] and self.events[self.index+1][1] or 0
  self:Schedule()
end
function Practice:Pause(value)
  if not self.active or self.paused==value or not self.events[self.index+1] then return end
  if value then self.remaining=math.max(0,self.deadline-GetTime()) end
  self.paused=value;self:Schedule()
end
function Practice:Step()
  if not self.active then return end
  self:CancelTimer();self.paused=true;self:Advance()
end

local function mainDockBounds()
  local dock=Core:GetModule("UIManager").dock
  if not dock or not dock:IsVisible() then return end
  local scale,parent=dock:GetEffectiveScale(),UIParent:GetEffectiveScale()
  if not (readable(scale) and readable(parent) and scale==parent and scale>0) then return end
  local left,span,top=dock:GetLeft(),dock:GetWidth(),dock:GetTop()
  if readable(left) and readable(span) and span>0 and readable(top) then
    return left,left+span,top
  end
end

-- Keep the two conversations side by side where the player has room.
-- These anchors belong to the isolated practice shell, never to live chat.
local function placeRoom(host,bar)
  local width,height=UIParent:GetWidth(),UIParent:GetHeight()
  local margin=16
  local minimum,minHeight=C.WindowManager:MinimumWindowSize(host)
  local available=math.max(minimum,width-margin*2)
  local preferredWidth=host.hub:GetWidth()
  if preferredWidth==bar.fittedWidth then preferredWidth=bar.preferredWidth end
  local x,size=0,math.min(math.max(minimum,preferredWidth),available)
  local paneWidth,paneHeight=detachedSize(Practice.detached)
  local anchor={"RIGHT",UIParent,"RIGHT",-margin,-130}
  local dockLeft,dockRight,dockTop=mainDockBounds()
  local live=Core:GetModule("Whispers").hub
  if live and live:IsVisible() then
    local left,span=live:GetLeft(),live:GetWidth()
    if readable(left) and readable(span) then
      local right=width-left-span
      local gap=math.max(left,right)-margin*2
      if gap>=minimum then
        -- Keep the opposite edge free for Mira. If live Whispers occupies
        -- it, fit both lessons together or use the corner above live chat.
        local roomLeft=left>=right
        local opposite=math.min(left,right)>=paneWidth+margin*2
        local together=not opposite and gap>=minimum+paneWidth+margin
        if together then gap=gap-paneWidth-margin end
        size=math.max(minimum,math.min(size,gap,width-paneWidth-margin*3))
        x=(roomLeft and -1 or 1)*((width-size)/2-margin)
        if together then
          if roomLeft then anchor={"LEFT",UIParent,"LEFT",size+margin*2,-130}
          else x=x-paneWidth-margin end
        elseif not opposite then
          local top,tall=live:GetTop(),live:GetHeight()
          local above=not roomLeft and readable(top) and top+margin+paneHeight<=height
          local center=readable(top) and readable(tall) and top-(tall+height)/2 or 0
          if roomLeft then
            -- Leave the minimap corner free. Center on the live body.
            anchor={"RIGHT",UIParent,"RIGHT",-margin,center}
          elseif above then
            local inset=math.min(left+(span-paneWidth)/2,width-size-paneWidth-margin*2)
            anchor={"TOPLEFT",UIParent,"TOPLEFT",math.max(margin,inset),-margin}
          else
            -- Prefer the dock's right edge over the lower-left player frame.
            local edge=math.min(dockRight or 0,width-minimum-margin*2)
            local inset=math.max(margin,edge-paneWidth)
            size=math.max(minimum,math.min(size,width-inset-paneWidth-margin*2))
            x=(width-size)/2-margin
            anchor={"LEFT",UIParent,"LEFT",inset,center}
          end
        elseif not roomLeft then
          anchor={"LEFT",UIParent,"LEFT",margin,-130}
        end
      end
    end
  end
  -- If the room must share the center with live Whispers, keep its left
  -- edge where possible and leave a lane for the detachable lesson. Do
  -- this before playback so the main room never jumps on detach.
  if x==0 then
    local edge=width-paneWidth-margin*2
    if edge>=minimum+margin then
      local left=math.min((width-size)/2,edge-minimum)
      size=math.min(size,edge-left)
      x=left-(width-size)/2
    end
  end
  if bar.screenWidth~=width or bar.screenHeight~=height then Practice.detachedMoved=nil end
  if not Practice.detachedMoved then Practice.detachedAnchor=anchor end
  bar.screenWidth,bar.screenHeight=width,height
  bar:ClearAllPoints();bar:SetPoint("TOP",UIParent,"TOP",x,-margin)
  layoutControls(bar,host,math.min(size,600,width))
  -- Budget a wrapped sample at first placement. Leave manual sizing alone.
  local p=Core.db.profile
  local line=math.max(6,tonumber(p.messageFontSize) or 13)+2
  local sample=2*(line+C.WindowManager:BodyPadding())+(tonumber(p.messageLeading) or 0)
  local availableHeight=height-bar:GetHeight()-margin*3
  local roomHeight=availableHeight-sample
  -- A temporary fit above General must not become the next session's default.
  local preferred=host.hub:GetHeight()
  if preferred==bar.fittedHeight then preferred=bar.preferredHeight end
  local left=(width-size)/2+x
  local space=dockTop and availableHeight-dockTop
  if space and space>=minHeight and left<dockRight and left+size>dockLeft then
    roomHeight=math.min(roomHeight,space)
  end
  host.hub:SetSize(size,math.max(minHeight,math.min(preferred,roomHeight)))
  bar.preferredWidth,bar.fittedWidth=preferredWidth,host.hub:GetWidth()
  bar.preferredHeight,bar.fittedHeight=preferred,host.hub:GetHeight()
  host.hub:ClearAllPoints()
  host.hub:SetPoint("TOP",UIParent,"TOP",x,-bar:GetHeight()-margin*2)
  host:SaveHubGeometry()
end

function Practice:Start(chapter)
  local fresh=not self.active
  self:Stop()
  self.chapter=chapter or "All"
  self.events={}
  for _,group in ipairs(chapters) do
    if self.chapter=="All" or self.chapter==group.name then
      for _,event in ipairs(group.events) do self.events[#self.events+1]=event end
    end
  end
  if #self.events==0 then return end
  self:EnsureControls()
  self.owner=self.owner or createRoom()
  if fresh or self.controls.screenWidth~=UIParent:GetWidth() or self.controls.screenHeight~=UIParent:GetHeight() then
    placeRoom(self.owner.room,self.controls)
  else
    layoutControls(self.controls,self.owner.room,self.controls:GetWidth())
  end
  self.active,self.index,self.position,self.paused,self.epoch,self.replies=true,0,0,false,GetServerTime(),0
  self.controls:Show();self:Advance()
end
function Practice:Stop()
  self:CancelTimer()
  self.active=false
  self.draftOwner=nil
  if self.controls then
    self.controls.draft:ClearFocus()
    self.controls.draft:SetText("")
    self.controls:Hide()
    self.controls.inspection:Hide()
  end
  self:SetDetached(nil)
  local r=self.owner
  if r then
    local h=r.room
    h.hub:Hide();h.minimizedWhispers={}
    if h.minimizedWhisperTray then
      h:UpdateMinimizedWhispers();h.minimizedWhisperTray:Hide();h.minimizedWhisperTray.stamp=nil
    end
    r.window.readOnlyTranscript:SetLines({})
    if r.historyPanel then r.historyPanel.transcript:SetLines({});r.historyPanel:Hide() end
    r.members,r.records,r.log,r.filtered,r.archives={},{},{},{},{}
    r.draft,r.selectedMember,r.selectedGuild=nil,nil,nil
    if r.historyPanel then r:RenderHistoryList() end
    r.historyMode=false
  end
end
function Practice:Open()
  if not self.active then self:Start("All") end
  return self.active
end
function Practice:Toggle()
  if self.active then self:Stop() else self:Open() end
end
