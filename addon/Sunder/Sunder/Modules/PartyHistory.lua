local Core,_,Utils=unpack(select(2,...))
local L=Core.Translate or string.format
local P=Core:GetModule("PartyChat")
local function theme()return Core:GetModule("Whispers")end
local function wm()return Core.Components.WindowManager end
local function archive()Core.db.char.partyRoomArchive=Core.db.char.partyRoomArchive or {};return Core.db.char.partyRoomArchive end
local function now()return GetServerTime and GetServerTime() or time()end
local function clean(v)return type(v)=="string" and (not _G.canaccessvalue or canaccessvalue(v)) and not v:find("|K",1,true) and v or ""end
local function stamp(v)return date("%b %d, %I:%M %p",v or now())end
-- Presentation only: retain the complete saved roster for identity/history.
local function otherMembers(record)
  local guid=clean(UnitGUID and UnitGUID("player"))
  local realm=clean(GetRealmName and GetRealmName()):gsub("%s", ""):lower()
  local function identity(name)
    name=clean(name)
    if name=="" then return end
    local base,server=name:match("^(.-)%-(.+)$")
    return (base or name):lower().."-"..(server and server:gsub("%s", ""):lower() or realm)
  end
  local names={}
  local function add(name)local key=identity(name);if key then names[key]=true end end
  if GetUnitName then add(GetUnitName("player",true));add(GetUnitName("player",false)) end
  local unitName=_G.UnitNameUnmodified or _G.UnitName
  if unitName then
    local name,server=unitName("player")
    name,server=clean(name),clean(server)
    add(server~="" and name.."-"..server or name)
  end
  local members={}
  for _,person in ipairs(record.members or {}) do
    local personGUID=clean(person.guid)
    local own
    if guid~="" and personGUID~="" then own=guid==personGUID
    else own=names[identity(person.name)] end
    if not own then members[#members+1]=person end
  end
  return members
end
local function changeBytes(change)
  local bytes=96
  local function person(value)
    return #(value.name or "")+#(value.guid or "")+#(value.classFile or "")+64
  end
  for _,list in ipairs({change.joined or {},change.left or {}}) do
    for _,value in ipairs(list) do bytes=bytes+person(value) end
  end
  for _,value in ipairs(change.renamed or {}) do bytes=bytes+person(value.before)+person(value.after) end
  return bytes
end
local function appendChange(record,change)
  record.changes=record.changes or {}
  if not record.changeBytes then
    record.changeBytes=0
    for _,old in ipairs(record.changes) do record.changeBytes=record.changeBytes+changeBytes(old) end
  end
  record.changes[#record.changes+1]=change
  record.changeBytes=record.changeBytes+changeBytes(change)
end
local function warnArchive(records)
  local total=0
  for _,entry in ipairs(records) do
    if not entry.lineBytes then
      entry.lineBytes=0
      for _,line in ipairs(entry.lines or {}) do entry.lineBytes=entry.lineBytes+#line[1]+64 end
    end
    total=total+entry.lineBytes+(entry.changeBytes or 0)
  end
  Utils.warnHistorySize(total,"Group","Use Party Chat settings to clear group history.")
end
-- Native replay is bounded. Keep the full accumulated group transcript for review.
function P:ArchiveHistory()
  if not Core.db.profile.partyChat.remember then return end
  local saved=Core.db.char.partyRoomHistory
  if not saved or not saved.lines or #saved.lines==0 then return end
  local records=archive();local record
  for _,entry in ipairs(records)do if entry.key==saved.key then record=entry;break end end
  if not record then record={key=saved.key,startedAt=saved.lines[1].receivedAt or now(),members={}};table.insert(records,1,record)end
  local changed=self.archiveSnapshot~=saved or not record.lines
  record.raid=self.raid or record.raid
  if changed then
    self.archiveSnapshot=saved
    record.updatedAt=now()
    record.lines=record.lines or {}
    local added=Utils.appendHistoryTail(record.lines,saved.lines)
    if record.lineBytes then record.lineBytes=record.lineBytes+added end
    warnArchive(records)
  end
  local known={}
  for _,person in ipairs(record.members) do known[person.name]=person end
  for _,person in ipairs(self.members or {}) do
    local name=clean(person.name)
    if name~="" then
      local saved=known[name]
      if not saved then saved={name=name};record.members[#record.members+1]=saved;known[name]=saved end
      for _,field in ipairs({"class","classFile","guid"}) do
        local value=clean(person[field])
        if value~="" then saved[field]=value end
      end
      if type(person.level)=="number" and person.level>0 then saved.level=person.level end
    end
  end
  if self.historyPanel and self.historyPanel:IsShown()then self:RenderHistoryList()end
end
local save=P.SaveHistory
function P:SaveHistory(partial)save(self,partial);self:ArchiveHistory()end
local function memberSnapshot(members)
  local snapshot={}
  for _,person in ipairs(members or {}) do
    local name=clean(person.name)
    if name~="" then
      local guid=clean(person.guid)
      snapshot[guid~="" and guid or name:lower()]={name=name,guid=guid,class=clean(person.class),
        classFile=clean(person.classFile),level=person.level}
    end
  end
  return snapshot
end
local function snapshotList(snapshot)
  local list={}
  for _,person in pairs(snapshot or {}) do list[#list+1]=person end
  table.sort(list,function(a,b)return a.name<b.name end)
  return list
end
function P:RecordRosterChanges(previousKey)
  if self.waitingForRoster or self.rosterComplete==false or not Core.db.profile.partyChat.remember then return end
  local records=archive()
  local old,current
  for _,record in ipairs(records) do
    if record.key==previousKey then old=record end
    if record.key==self.sessionKey then current=record end
  end
  if old and (not self.grouped or previousKey~=self.sessionKey) and not old.endedAt then
    old.endedAt=now()
    appendChange(old,{kind="ended",receivedAt=old.endedAt})
    warnArchive(records)
  end
  if not self.grouped then return end
  if not current then
    current={key=self.sessionKey,startedAt=now(),members={},lines={},changes={},raid=self.raid}
    table.insert(records,1,current)
  end
  local snapshot=memberSnapshot(self.members)
  local before=not self.rosterRecordingReset and current.rosterSnapshot
  self.rosterRecordingReset=nil
  local change={receivedAt=now(),joined={},left={},renamed={}}
  if not before then
    change.kind="baseline"
    change.joined=snapshotList(snapshot)
  else
    for identity,person in pairs(snapshot) do
      local prior=before[identity]
      if not prior then change.joined[#change.joined+1]=person
      elseif prior.name~=person.name then change.renamed[#change.renamed+1]={before=prior,after=person} end
    end
    for identity,person in pairs(before) do
      if not snapshot[identity] then change.left[#change.left+1]=person end
    end
  end
  current.rosterSnapshot=snapshot
  current.changes=current.changes or {}
  if change.kind or #change.joined+#change.left+#change.renamed>0 then
    table.sort(change.joined,function(a,b)return a.name<b.name end)
    table.sort(change.left,function(a,b)return a.name<b.name end)
    appendChange(current,change)
    warnArchive(records)
  end
  -- Historical name versions are retained. Later class observations fill missing metadata.
  local known={}
  for _,person in ipairs(current.members) do known[person.name]=person end
  for _,person in pairs(snapshot) do
    local entry=known[person.name]
    if not entry then current.members[#current.members+1]=person
    elseif not entry.classFile or entry.classFile=="" then entry.classFile=person.classFile;entry.class=person.class end
  end
end
local refresh=P.RefreshRoster
function P:RefreshRoster()
  self:ArchiveHistory() -- migrate legacy recent recall before a new-session reset
  local previousKey=self.sessionKey
  refresh(self)
  self:RecordRosterChanges(previousKey)
  if self.historyMode then self:LayoutHistory()end
end
function P:HistoryRecords()return archive()end
local ARCHIVE_TOOLBAR_HEIGHT=36
local function toolbarInset()return (ARCHIVE_TOOLBAR_HEIGHT-wm():HeaderRowHeight())/2 end
local function archiveWidth(self,width)
  if not self:HistoryRecords()[1] then return 0 end
  local manager,pad,size=wm(),wm():BodyPadding(),theme():InterfaceTextSize()
  -- A read-only column needs enough space for the short time and its rail.
  local minimum=pad+manager:ScrollRightInset(pad)+4*size
  return manager:SidebarWidth(width,manager:PeopleSidebarWidth(width,self.room),minimum,width,2*pad+7*size)
end
local function layoutArchiveHeading(panel)
  if not panel.headingText or not panel.layoutWidth then return end
  local label=panel.heading
  label:SetText(panel.headingText)
  if wm():TextWidth(label,panel.headingText,theme():InterfaceTextSize()+1)>label:GetWidth() then
    wm():FitPlainLabel(label,panel.shortHeading,label:GetWidth())
  end
end
local function layoutArchiveTitle(panel)
  if not panel.layoutWidth then return end
  local title,manager=panel.title,wm()
  local size=manager:HeaderFontSize(theme():InterfaceTextSize())
  local edge=panel.pageText and panel.older or panel.back
  local available=panel.layoutWidth-toolbarInset()*2-4
  if panel.pageText then available=available-panel.older:GetWidth()-panel.newer:GetWidth()-6 end
  -- Page actions use the same fixed targets as Search. Bound the translated
  -- return label separately so it can never push the pager out of the room.
  local full=L("Back to live chat")
  local label=panel.back:GetFontString()
  theme():WorkspaceFont(label,size,panel.back)
  label:SetText(full)
  local reserve=panel.pageText and math.max(44,3*size) or 64
  local back=math.max(1,math.min(available-reserve,math.max(116,manager:TextWidth(label,full,size)+6)))
  panel.back:SetSize(back,manager:HeaderRowHeight())
  manager:FitPlainLabel(label,full,math.max(1,back-6))
  local shown=label:GetText()
  manager:SetTextActionLabel(panel.back,shown,nil,shown~=full and full or nil)
  available=available-back
  title:ClearAllPoints()
  title:SetPoint("TOPLEFT",toolbarInset(),-toolbarInset())
  title:SetPoint("TOPRIGHT",edge,"TOPLEFT",-4,(manager:HeaderRowHeight()-edge:GetHeight())/2)
  local caption=L("Previous groups")
  if panel.pageText then
    caption=caption.." · "..panel.pageText
    title:SetText(caption)
    if wm():TextWidth(title,caption,wm():HeaderFontSize(theme():InterfaceTextSize()+1))>available then
      caption=panel.pageText
    end
  end
  wm():FitPlainLabel(title,caption,math.max(1,available))
end
function P:RoomSurfaceLayout()
  if self.historyMode then return archiveWidth(self,self.room.hub:GetWidth()),ARCHIVE_TOOLBAR_HEIGHT end
  return self.panel and self.panel:IsShown() and self.panel:GetWidth() or 0,0
end
local function changeLabel(change)
  if change.kind=="ended" then return L("Left the group") end
  if change.kind=="baseline" then return L("Roster recorded · %d members",#change.joined) end
  local parts={}
  local function add(people,single,multiple)
    if #people==0 then return end
    parts[#parts+1]=#people==1 and L(single,wm():FormatPersonName(people[1].name,people[1])) or L(multiple,#people)
  end
  add(change.joined,"%s joined","%d members joined")
  add(change.left,"%s left","%d members left")
  if #change.renamed>1 then parts[#parts+1]=L("%d names changed",#change.renamed) end
  for _,rename in ipairs(#change.renamed==1 and change.renamed or {}) do
    parts[#parts+1]=L("%s is now %s",wm():FormatPersonName(rename.before.name,rename.before),wm():FormatPersonName(rename.after.name,rename.after))
  end
  return table.concat(parts," · ")
end
function P:HistoryTimeline(record)
  local changes=record.changes or {}
  if #changes==0 then return record.lines end
  local cached=self.historyTimeline
  if cached and cached.record==record and cached.messages==#record.lines and cached.changes==#changes then return cached.lines end
  local result={}
  local message,event=1,1
  while message<=#record.lines or event<=#changes do
    local line=record.lines[message]
    local change=changes[event]
    if change and (not line or change.receivedAt<(line.receivedAt or 0)) then
      result[#result+1]={changeLabel(change),.55,.60,.66,receivedAt=change.receivedAt,groupChange=change}
      event=event+1
    else
      result[#result+1]=line
      message=message+1
    end
  end
  self.historyTimeline={record=record,messages=#record.lines,changes=#changes,lines=result}
  return result
end
function P:SelectHistory(key)
  self.historySelected=key;self:RenderHistoryList()
  local record;for _,entry in ipairs(self:HistoryRecords())do if entry.key==key then record=entry;break end end
  local panel=self.historyPanel;if not panel then return end
  panel.older:Hide();panel.newer:Hide()
  panel.previousPage,panel.nextPage=nil,nil
  -- Reserve both positions across page changes so the next click stays put.
  local timeline=record and self:HistoryTimeline(record)
  local pageSize=100
  if not record then
    panel.pageText,panel.headingText,panel.shortHeading=nil,nil,nil;layoutArchiveTitle(panel)
    panel.heading:SetText(L("No group selected."));panel.details:SetText(L("Select a previous group to read its conversation."))
    panel.transcript:SetLines({});return
  end
  local names={};for _,person in ipairs(otherMembers(record))do names[#names+1]=wm():FormatPersonName(person.name,person) end
  local prefix=(record.raid and L("Raid") or L("Party")).." · "
  panel.headingText=prefix..stamp(record.startedAt)
  panel.shortHeading=prefix..date("%b %d",record.startedAt or now())
  layoutArchiveHeading(panel)
  panel.details:SetText(L("%d other names seen · %d messages · Read-only",#names,#record.lines).."\n"..(#names>0 and table.concat(names,", ") or (#record.members>0 and L("No other members recorded.") or L("Members unavailable"))))
  -- Keep native font strings and link handlers bounded while reviewing a long group.
  local function page(last)
    local first=math.max(1,last-pageSize+1)
    local lines=timeline
    if #lines>pageSize then
      lines={}
      for i=first,last do lines[#lines+1]=timeline[i] end
    end
    panel.transcript:SetLines(lines,self.frame)
    panel.pageText=#timeline>pageSize and (math.ceil(last/pageSize).." / "..math.ceil(#timeline/pageSize)) or nil
    layoutArchiveTitle(panel)
    panel.older:SetShown(first>1)
    panel.newer:SetShown(last<#timeline)
    panel.previousPage=first>1 and function()page(first-1)end or nil
    panel.nextPage=last<#timeline and function()page(math.min(#timeline,last+pageSize))end or nil
  end
  page(#timeline)
end
function P:RenderHistoryList()
  local panel=self.historyPanel;if not panel then return end
  local records=self:HistoryRecords();local width=panel.list:GetWidth()
  -- A save or clear can change the number of visible columns while browsing.
  if self.historyMode and panel:IsShown() and panel.empty~=(#records==0) then self:LayoutHistory();return end
  local pad=wm():BodyPadding();local size=theme():InterfaceTextSize()
  local memberSize=wm():MemberListSize()
  local height=math.max(48,pad*2+size+4+math.ceil(memberSize*1.4))
  local textWidth=math.max(1,width-pad-wm():ScrollRightInset(pad))
  panel.child:SetWidth(math.max(1,width));panel.child:SetHeight(math.max(1,#records*height))
  local offset=math.min(panel.list:GetVerticalScroll(),math.max(0,#records*height-panel.list:GetHeight()))
  local first=math.max(1,math.floor(offset/height)+1)
  local visible=math.ceil(panel.list:GetHeight()/height)+1
  for slot=1,math.max(math.min(#records,visible),#panel.rows)do
    local i=first+slot-1
    local row=panel.rows[slot];local record=slot<=visible and records[i]
    if record then
      if not row then
        row=CreateFrame("Button",nil,panel.child);panel.rows[slot]=row
        row.name=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont");row.detail=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.fill=row:CreateTexture(nil,"BACKGROUND");row.fill:SetAllPoints()
        row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetPoint("BOTTOMLEFT",4,0);row.rule:SetPoint("BOTTOMRIGHT",-4,0);row.rule:SetHeight(1);row.rule:SetColorTexture(.7,.75,.8,.065)
        row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8");row:GetHighlightTexture():SetVertexColor(1,1,1,.035)
        row:SetScript("OnMouseDown",function(_,mouse)
          row.pressedRecord=mouse=="LeftButton" and row.record or nil
        end)
        row:SetScript("OnHide",function()row.pressedRecord=nil end)
        row:SetScript("OnClick",function()
          local pressed=row.pressedRecord
          row.pressedRecord=nil
          if pressed and pressed==row.record then self:SelectHistory(row.key) end
        end)
        function row:ShowHistoryTooltip()
          if not row.record then return end
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT")
          GameTooltip:AddLine(L("Previous group"),1,1,1)
          if row.timestamp~=row.name:GetText() then GameTooltip:AddLine(row.timestamp,.83,.85,.88) end
          for _,person in ipairs(otherMembers(row.record))do
            GameTooltip:AddLine(wm():FormatPersonName(person.name,person),.7,.75,.8)
          end
          Core:GetModule("Fonts"):StyleTooltip(GameTooltip)
          GameTooltip:Show()
        end
        wm():BindTextFeedback(row,row.name,row.ShowHistoryTooltip)
      end
      if row.record~=record or row.key~=record.key then
        row.pressedRecord=nil
        wm():ClearTextFeedback(row)
      end
      row.key=record.key;row.record=record;row:SetSize(width,height);row:ClearAllPoints();row:SetPoint("TOPLEFT",0,-(i-1)*height)
      for _,label in ipairs({row.name,row.detail})do label:ClearAllPoints();label:SetWidth(textWidth);label:SetJustifyH("LEFT");label:SetWordWrap(false)end
      row.detail:SetHeight(height-pad*2-size-4)
      theme():WorkspaceFont(row.name,size);wm():ApplyMemberFont(row.detail,memberSize)
      row.name:SetPoint("TOPLEFT",pad,-pad);row.detail:SetPoint("TOPLEFT",pad,-pad-size-4)
      local timestamp=stamp(record.startedAt)
      local when=record.startedAt or now()
      -- Use a consistent date format down the column. The tooltip retains the full timestamp.
      row.name:SetText(textWidth>=size*10 and timestamp or date("%b %d %H:%M",when))
      if wm():TextWidth(row.name,row.name:GetText(),size)>textWidth then
        row.name:SetText(date("%H:%M",when))
      end
      row.name:SetTextColor(.83,.85,.88)
      wm():RefreshTextFeedback(row)
      local members=otherMembers(record)
      local names={};for _,person in ipairs(members)do names[#names+1]=wm():FormatPersonName(person.name,person) end
      local summary=#names>0 and table.concat(names,", ") or L("%d messages",#record.lines)
      row.detail:SetText(summary)
      if wm():TextWidth(row.detail,summary,memberSize)>textWidth then
        -- Fit the plain name first so class color escapes stay intact.
        local first=members[1]
        wm():FitPlainLabel(row.detail,first and first.name..(#members>1 and "…" or "") or summary,textWidth)
        if first then row.detail:SetText(wm():FormatPersonName(row.detail:GetText(),first)) end
      end
      if row.summary~=summary or row.timestamp~=timestamp or row.displayTime~=row.name:GetText() then
        row.summary,row.timestamp,row.displayTime=summary,timestamp,row.name:GetText()
        wm():RefreshOwnedTooltip(row,row.ShowHistoryTooltip)
      end
      row.detail:SetTextColor(.55,.6,.67)
      local r,g,b=theme():InterfaceAccent();row.fill:SetColorTexture(r,g,b,self.historySelected==record.key and .09 or 0);row:Show()
    elseif row then
      row.key,row.record,row.pressedRecord,row.summary,row.timestamp,row.displayTime=nil,nil,nil,nil,nil,nil
      row:Hide()
    end
  end
  wm():UpdateListScrollIndicator(panel.list,panel.child,#records>0)
end
function P:EnsureHistory()
  if self.historyPanel then return end
  local panel=CreateFrame("Frame",nil,self.room.hubContent);self.historyPanel=panel;panel:SetFrameLevel(self.room.hubContent:GetFrameLevel()+15);panel:EnableMouse(true)
  panel.title=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.title:SetText(L("Previous groups"))
  panel.back=wm():CreateTextAction(panel,L("Back to live chat"),function()self:ToggleHistory(false)end)
  panel.list=CreateFrame("ScrollFrame",nil,panel);panel.child=CreateFrame("Frame",nil,panel.list);panel.list:SetScrollChild(panel.child);panel.list:SetClipsChildren(true);panel.rows={}
  panel.zero=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.zero:SetText(L("No saved groups yet."));panel.zero:SetTextColor(.6,.65,.7)
  panel.zero:SetJustifyH("CENTER");panel.zero:SetJustifyV("MIDDLE");panel.zero:SetWordWrap(true)
  panel.list:SetScript("OnVerticalScroll",function() self:RenderHistoryList() end)
  panel.list:EnableMouseWheel(true);panel.list:SetScript("OnMouseWheel",function(_,delta)panel.list:SetVerticalScroll(math.max(0,math.min(math.max(0,panel.child:GetHeight()-panel.list:GetHeight()),panel.list:GetVerticalScroll()-delta*48)));wm():UpdateListScrollIndicator(panel.list,panel.child,true)end)
  panel.heading=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont");panel.details=panel:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
  local target=wm():HeaderButtonSize()
  panel.older=wm():CreateAction(panel,"left","Older",function()if panel.previousPage then panel.previousPage()end end)
  panel.newer=wm():CreateAction(panel,"right","Newer",function()if panel.nextPage then panel.nextPage()end end)
  panel.older:SetSize(target,target);panel.newer:SetSize(target,target)
  panel.back:SetPoint("TOPRIGHT",-toolbarInset(),-toolbarInset())
  panel.newer:SetPoint("RIGHT",panel.back,"LEFT",-4,0)
  panel.older:SetPoint("RIGHT",panel.newer,"LEFT",-2,0)
  panel.title:SetJustifyH("LEFT");panel.title:SetWordWrap(false)
  panel.older:Hide();panel.newer:Hide()
  panel.transcript=Core.Components.CreateReadOnlyTranscript(panel,self.frame)
  panel:Hide()
end
function P:LayoutHistory()
  local panel=self.historyPanel;if not panel or not self.room then return end
  if not self.historyMode then panel:Hide();wm():UpdateListScrollIndicator(panel.list,panel.child,false);return end
  -- Only the shared collapse driver may size the root during a transition.
  if self.room.minimized or self.room.collapseAnimation or not self.room.hub:IsShown() then return end
  panel:Show()
  local h=self.room;local pad=theme():BodyPadding();local size=theme():InterfaceTextSize()
  local width,height=self:RoomLayoutSize()
  local split=archiveWidth(self,width)
  panel.empty=split==0
  panel:ClearAllPoints();panel:SetPoint("TOPLEFT",h.hubContent,"TOPLEFT",0,-h:HeaderHeight());panel:SetPoint("BOTTOMRIGHT",h.hubContent,"BOTTOMRIGHT")
  local manager=wm()
  panel.title:SetHeight(manager:HeaderRowHeight())
  theme():WorkspaceFont(panel.title,manager:HeaderFontSize(size+1))
  panel.layoutWidth=width
  layoutArchiveTitle(panel)
  h:ApplyRoomStructure(split,ARCHIVE_TOOLBAR_HEIGHT)
  panel.list:ClearAllPoints();panel.list:SetPoint("TOPLEFT",0,-ARCHIVE_TOOLBAR_HEIGHT);panel.list:SetPoint("BOTTOMLEFT",0,pad);panel.list:SetWidth(math.max(1,split))
  panel.list:SetShown(not panel.empty);panel.transcript:SetShown(not panel.empty)
  panel.zero:ClearAllPoints();panel.zero:SetPoint("TOPLEFT",pad,-ARCHIVE_TOOLBAR_HEIGHT-pad);panel.zero:SetPoint("BOTTOMRIGHT",-pad,pad)
  theme():WorkspaceFont(panel.zero,size);panel.zero:SetShown(panel.empty)
  -- Keep at least one line of readback at the shortest height. The list
  -- tooltip still exposes every name when the summary cannot fit.
  local body=height-h:HeaderHeight()
  local dates=Core.Components.TranscriptDates
  local font=tonumber(Core.db.profile.messageFontSize) or 13
  local reserve=pad*2+math.ceil(font*1.24)+2*font*(tonumber(Core.db.profile.messageLinePadding) or .25)
    +(dates and dates:PinHeight(body) or 0)
  local limit=math.max(ARCHIVE_TOOLBAR_HEIGHT,body-reserve)
  local textWidth=math.max(1,width-split-pad*2)
  local top=ARCHIVE_TOOLBAR_HEIGHT+4
  local headingHeight=math.ceil((size+1)*1.3)
  panel.heading:ClearAllPoints();panel.heading:SetPoint("TOPLEFT",split+pad,-top)
  panel.heading:SetSize(textWidth,headingHeight);panel.heading:SetJustifyH("LEFT");panel.heading:SetWordWrap(false);theme():WorkspaceFont(panel.heading,size+1)
  panel.heading:SetShown(not panel.empty and top+headingHeight<=limit)
  if panel.heading:IsShown() then layoutArchiveHeading(panel);top=top+headingHeight+2 end
  -- Allow for the leading between wrapped lines. A fractional last row
  -- otherwise leaves just the tops of its letters above the transcript.
  local step=math.ceil(manager:PersonDetailSize(theme())*1.3)+2
  local lines=math.floor(math.min(48,limit-top)/step)
  local detailHeight=lines*step
  panel.details:ClearAllPoints();panel.details:SetPoint("TOPLEFT",split+pad,-top)
  panel.details:SetSize(textWidth,math.max(1,detailHeight));panel.details:SetJustifyH("LEFT");panel.details:SetJustifyV("TOP");panel.details:SetWordWrap(true)
  wm():ApplyPersonDetailFont(theme(),panel.details);panel.details:SetTextColor(.6,.65,.72)
  panel.details:SetMaxLines(math.max(1,lines))
  panel.details:SetShown(not panel.empty and lines>=1)
  if panel.details:IsShown() then top=top+detailHeight end
  panel.transcript:ClearAllPoints();panel.transcript:SetPoint("TOPLEFT",split,-math.min(limit,top+4));panel.transcript:SetPoint("BOTTOMRIGHT",0,0)
  self:RenderHistoryList();self.column:Hide()
  self.panel:Hide();self.conversationLabel:Hide();self.motdLabel:Hide();self.captionHelp:Hide()
end
function P:ToggleHistory(value)
  if not self.room then
    if value~=false then self:Open(false,true,true) end
    return
  end
  local h,wasHistory=self.room,self.historyMode
  if value==nil then value=h.minimized or not wasHistory end
  -- Choose the destination before expansion so the shared restore policy sees it.
  self:SaveHistory(true);self.historyMode=value;self:EnsureHistory()
  local expanding=h.minimized and h.hub:IsShown()
  if expanding then h:SetMinimized(false,true)end
  if value then Core:GetModule("UIManager"):ReleaseMessageInput(self.frame);self:SelectHistory(self.historySelected or archive()[1] and archive()[1].key)end
  h:LayoutHub();self:LayoutHistory();wm():RefreshRoomActions(h)
  if wasHistory and not value and not expanding and h.hub:IsShown() then self:AcknowledgeMessages()end
end
local layout=P.LayoutWindow
function P:LayoutWindow(window)
  -- Do not briefly show the live roster beneath the archive on every refresh:
  -- its OnShow schedules another roster refresh, which would keep repeating.
  if self:IsRoom(window.chatFrame) and self.historyMode and self.historyPanel then self:LayoutHistory();return true end
  local handled=layout(self,window);if handled and self.historyPanel then self:LayoutHistory()end;return handled
end

local toggleRoster=P.ToggleRoster
function P:ToggleRoster()
  if self.historyMode then self:ToggleHistory(false);self:SetRosterShown(true);return end
  return toggleRoster(self)
end
