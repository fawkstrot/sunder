local Core = unpack(select(2, ...))
local W = Core:GetModule("Whispers")
local L = Core.Translate or string.format
local function accessible(value) return not _G.canaccessvalue or _G.canaccessvalue(value) end
local function clamp(value,low,high) return math.max(low,math.min(high,value)) end

local refreshNavigation=W.RefreshConversationNavigation
function W:RefreshConversationNavigation(preview)
  refreshNavigation(self,preview)
  local scroll=preview and self.previewTabScroll or self.tabScroll
  if scroll and not self:IsConversationList() and scroll.scrollRail then scroll.scrollRail:Hide() end
end

-- Queue entries contain session-only references; no message text enters SavedVariables.
function W:LatestWhisperSnippet(frame)
  if not frame or not frame.GetNumMessages or not frame.GetMessageInfo then return L("New whisper received.") end
  local ok,count=pcall(frame.GetNumMessages,frame)
  if not ok or not accessible(count) or type(count)~="number" or count<1 then return L("New whisper received.") end
  local success,text=pcall(frame.GetMessageInfo,frame,count)
  if not success or not accessible(text) or type(text)~="string" then return L("New whisper received.") end
  return text:gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("[\r\n]"," ")
end
-- Preview only: native history and exact-message jump tokens stay unchanged.
function W:WhisperToastText(text)
  local function plain(value)
    return value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      :gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  end
  text=plain(text):gsub("[\r\n]", " ")
  local format=plain(_G.CHAT_WHISPER_GET or "%s whispers: ")
  local pattern=format:gsub("%%1%$s", "SUNDERNAME"):gsub("%%s", "SUNDERNAME")
    :gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"):gsub("SUNDERNAME", ".-")
  return (text:gsub("^"..pattern, "", 1))
end
function W:QueueMinimizedWhisper(person,sample,text,seed,nativeArgs)
  if self:Settings().minimizedPreviews==false then return end
  if not sample and W:IsConversationDisplayed(person) then return end
  if sample and not self.minimized and self.hub and self.hub:IsShown() and self.previewConversations and self.previewConversations[self.previewSelected or 1]==person then return end
  local record=sample and person or W.records[person]
  if not record then return end
  local name=sample and person.name or nativeArgs and nativeArgs.battleNetCharacter
  if not name then
    local tab=_G[person:GetName().."Tab"]
    local label=W:ConversationLabel(person)
    name=accessible(label) and type(label)=="string" and label or L("Whisper")
  end
  text=accessible(text) and type(text)=="string" and text or self:LatestWhisperSnippet(person)
  self.minimizedWhispers=self.minimizedWhispers or {}
  if seed then for _,entry in ipairs(self.minimizedWhispers) do if entry.person==person then return end end end
  local entry={person=person,record=record,sample=sample,name=name,text=sample and text or self:WhisperToastText(text),received=GetTime(),nativeToken=nativeArgs}
  if sample then
    for i=#(person.lines or {}),1,-1 do local line=person.lines[i];if not line.outgoing and line.text==text then entry.line=line;break end end
  elseif person.GetNumMessages then
    local success,count=pcall(person.GetNumMessages,person)
    if success and accessible(count) and type(count)=="number" then entry.nativeIndex=count end
    local ok,raw=pcall(person.GetMessageInfo,person,entry.nativeIndex or 1)
    if ok and accessible(raw) and type(raw)=="string" then entry.raw=raw end
  end
  if (self.whisperToastOffset or 0)>0 then self.whisperToastOffset=self.whisperToastOffset+1 end
  table.insert(self.minimizedWhispers,1,entry)
  while #self.minimizedWhispers>50 do table.remove(self.minimizedWhispers) end
  if not seed and self.minimizedWhisperTray then self.minimizedWhisperTray.arrival=entry end
  self:UpdateMinimizedWhispers()
end
function W:DismissMinimizedWhisper(person,onlyEntry)
  GameTooltip:Hide()
  for i=#(self.minimizedWhispers or {}),1,-1 do if self.minimizedWhispers[i].person==person and (not onlyEntry or self.minimizedWhispers[i]==onlyEntry) then table.remove(self.minimizedWhispers,i) end end
  self:UpdateMinimizedWhispers()
end
function W:OpenMinimizedWhisper(entry)
  GameTooltip:Hide()
  if not entry then return end
  local host=self
  if entry.sample then
    host=entry.person.host
    if not host or not host.previewActive then return self:DismissMinimizedWhisper(entry.person) end
  else
    local record=W.records[entry.person]
    if record~=entry.record or not record or not entry.person.inUse then return self:DismissMinimizedWhisper(entry.person) end
    if InCombatLockdown() and entry.person:IsProtected() then return end
    host=W:HubFor(entry.person)
    if host and host.tabGroup and InCombatLockdown() then return end
  end
  self:UpdateMinimizedWhispers()
  host.windowManuallyClosed=nil;host.hubOpenedAt=GetTime()
  if entry.sample then host:SetMinimized(false) end
  if not host.tabMinimized then
    host.hub:Show();Core.Components.WindowManager:SetChatWindowBaseAlpha(host.hub, 1);host:SaveMessageWindowState()
  end
  if entry.sample then
    for i,c in ipairs(host.previewConversations) do if c==entry.person then host:SelectPreviewConversation(i);break end end
  else
    W:SelectConversation(entry.person,false)
    if host.tabGroup and (Core.Components.WindowManager:IsParked(host) or host.selected~=entry.person) then return end
  end
  host:ScheduleWhisperJump(entry)
  -- Opening a person acknowledges their waiting notifications in every group.
  -- Retain the clicked entry separately so the exact-message jump still works.
  local hosts={[self]=true,[host]=true}
  for _,workspace in pairs(W.workspaces or {}) do hosts[workspace]=true end
  for _,workspace in ipairs(W.previewDetachedHosts or {}) do hosts[workspace]=true end
  for workspace in pairs(hosts) do
    if workspace.minimizedWhispers then workspace:DismissMinimizedWhisper(entry.person) end
  end
end
local activeFlash
local function stopFlash(flash)
  if activeFlash~=flash then return end
  activeFlash=nil
  flash:SetScript("OnUpdate",nil)
  if Core.chatTransitions then Core.chatTransitions[flash]=nil end
  local row=flash:GetParent()
  if flash.owner~=row then row.whisperJumpFlash=nil end
  if flash:IsShown() then flash:Hide() end
end

local function nativeTarget(entry,state)
  local messages=state.messages
  if entry.nativeToken then
    for i=#messages,1,-1 do
      local row=messages[i]
      if row.sourceFrame==entry.person and row.whisperSourceToken==entry.nativeToken then return i end
    end
  elseif entry.nativeIndex and accessible(entry.raw) and type(entry.raw)=="string" then
    local ok,count=pcall(entry.person.GetNumMessages,entry.person)
    if not ok or not accessible(count) or type(count)~="number" then return end
    local i=#messages-(count-entry.nativeIndex)
    local row=messages[i]
    if row and row.sourceFrame==entry.person and accessible(row.sourceText) and row.sourceText==entry.raw then return i end
  end
end

-- The most recent click owns the jump, including while another room is
-- expanding. A pooled renderer embeds AceHook, so listen on its plain viewport.
local pendingHost
local function cancelPending(view)
  if not pendingHost then return end
  local entry=pendingHost.pendingWhisperToast
  if view and entry and (not entry.renderer or entry.renderer.viewport~=view) then return end
  pendingHost.pendingWhisperToast,pendingHost=nil,nil
end

function W:ScheduleWhisperJump(entry)
  cancelPending()
  if not entry.sample then
    local window=Core:GetModule("UIManager"):GetChatWindow(entry.person)
    local smf=window and window.slidingMessageFrame
    if not smf or not entry.record then return end
    local view=smf.viewport
    if view and not view.watchesWhisperJumps then
      view:HookScript("OnHide",cancelPending)
      view.watchesWhisperJumps=true
    end
    entry.renderer,entry.workspace,entry.placement=smf,entry.record.workspace,entry.record.placement
  end
  entry.waitUntil=GetTime()+1
  pendingHost,self.pendingWhisperToast=self,entry
end

function W:JumpToWhisperToast(entry)
  cancelPending()
  if activeFlash then stopFlash(activeFlash) end
  if W.previewJumpHost then W.previewJumpHost:ClearPreviewJump() end
  if entry.sample then
    if not self.previewActive or self.previewConversations[self.previewSelected]~=entry.person then return end
    for i,line in ipairs(entry.person.lines or {}) do
      if line==entry.line then
        if not Core.GetChatMotion or Core:GetChatMotion()=="normal" then
          W.previewJumpHost=self
          self.previewJumpLine,self.previewJumpPerson,self.previewJumpUntil=line,entry.person,GetTime()+.8
          if Core.chatTransitions then Core.chatTransitions[self.previewBody]=function() self:ClearPreviewJump() end end
        end
        self:RenderPreview()
        if self.previewBody.SetScrollOffset then
          self.previewBody:SetScrollOffset((self.previewRenderedRows or #entry.person.lines)-(line.renderedRow or i))
          self.previewBody:RefreshScrollRail()
        end
        return
      end
    end
    return
  end
  local window=Core:GetModule("UIManager"):GetChatWindow(entry.person)
  local smf=window and window.slidingMessageFrame
  if not smf or not smf.state or not entry.record or W.records[entry.person]~=entry.record then return end
  local i=nativeTarget(entry,smf.state)
  if i then
    local rows=smf.state.messages
    local row=rows[i]
    smf:SetScrollPosition(#rows-i+1,0)
    self:FlashWhisperMessage(row,smf)
  elseif entry.nativeToken and W:IsConversationDisplayed(entry.person,true) then
    -- The pre-hook can deliver the toast before the renderer drains its batch.
    for _,args in ipairs(smf.state.incomingMessages or {}) do
      if args==entry.nativeToken then
        if not entry.waitUntil then return self:ScheduleWhisperJump(entry) end
        pendingHost,self.pendingWhisperToast=self,entry
        return
      end
    end
  end
end
local function fadeFlash(flash,dt)
  flash.elapsed=flash.elapsed+dt
  if flash.elapsed>=.8 then stopFlash(flash);return end
  flash:SetAlpha(1-flash.elapsed/.8)
end

function W:FlashWhisperMessage(row,renderer)
  if activeFlash then stopFlash(activeFlash) end
  if Core.GetChatMotion and Core:GetChatMotion()~="normal" then return end
  renderer=renderer or row.sunderRenderer or row
  local flash=renderer.whisperJumpFlash
  if not flash then
    flash=CreateFrame("Frame",nil,row)
    renderer.whisperJumpFlash=flash
    flash.owner=renderer
    flash.StopJump=stopFlash
    flash:EnableMouse(false)
    flash:SetScript("OnHide",stopFlash)
    local wash=flash:CreateTexture(nil,"BACKGROUND")
    flash.wash=wash
    wash:SetAllPoints()
    if wash.SetGradient and CreateColor then
      wash:SetColorTexture(1,1,1,1)
      wash:SetGradient("HORIZONTAL",CreateColor(1,.76,.28,.12),CreateColor(1,.76,.28,0))
    else
      wash:SetColorTexture(1,.76,.28,.06)
    end
    local edge=flash:CreateTexture(nil,"ARTWORK")
    flash.edge=edge
    edge:SetPoint("TOPLEFT",flash,"TOPLEFT")
    edge:SetPoint("BOTTOMLEFT",flash,"BOTTOMLEFT")
    edge:SetWidth(2)
    edge:SetColorTexture(1,.8,.38,.8)
  end
  flash:ClearAllPoints()
  flash:SetParent(row)
  flash:SetPoint("TOPLEFT",row,"TOPLEFT",0,-(row.sunderDateHeight or 0))
  flash:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT")
  row.whisperJumpFlash=flash
  activeFlash=flash
  flash.elapsed=0
  flash:SetAlpha(1)
  flash:Show()
  if Core.chatTransitions then Core.chatTransitions[flash]=stopFlash end
  flash:SetScript("OnUpdate",fadeFlash)
end
function W:PageWhisperToasts(delta)
  self.whisperToastOffset=(self.whisperToastOffset or 0)+delta
  if self.minimizedWhisperTray then self.minimizedWhisperTray.stamp=nil end
  self:UpdateMinimizedWhispers()
end
-- The light belongs to the stack. Animating its own passive frame keeps
-- message colors, controls, the counter and the pager at full opacity.
local COUNT_SPACE=24
local function stopLight(pulse)
  if not pulse then return end
  if Core.chatTransitions then Core.chatTransitions[pulse]=nil end
  if pulse:IsPlaying() then pulse:Stop() end
end

local function refreshLight(tray,arrival)
  local light,cap=tray.unreadFrame,tray.unreadCount
  if not light then return end
  local active=cap.total>0 and tray:IsVisible()
  cap:SetShown(active and cap.fits)
  light:SetShown(active)
  if not active or Core.GetChatMotion and Core:GetChatMotion()~="normal" or not light.CreateAnimationGroup then
    stopLight(light.pulse)
    light:SetAlpha(.74)
    return
  end
  local pulse=light.pulse
  if not pulse then
    pulse=light:CreateAnimationGroup()
    light.pulse=pulse
    pulse:SetLooping("REPEAT")
    for order=1,2 do
      local alpha=pulse:CreateAnimation("Alpha")
      alpha:SetOrder(order);alpha:SetDuration(2);alpha:SetSmoothing("IN_OUT")
      alpha:SetFromAlpha(order==1 and 1 or .48)
      alpha:SetToAlpha(order==1 and .48 or 1)
    end
  end
  if arrival then stopLight(pulse) end
  if not pulse:IsPlaying() then
    light:SetAlpha(1)
    if Core.chatTransitions then Core.chatTransitions[pulse]=stopLight end
    pulse:Play()
  end
end

local function createLight(tray)
  local light=CreateFrame("Frame",nil,tray)
  tray.unreadFrame=light
  light:SetAllPoints(tray);light:SetFrameLevel(tray:GetFrameLevel())
  for _,side in ipairs({"LEFT","RIGHT","TOP","BOTTOM"}) do
    local vertical=side=="LEFT" or side=="RIGHT"
    local function edge(depth,inset)
      local t=light:CreateTexture(nil,"ARTWORK")
      if vertical then
        local x=side=="LEFT" and inset or -inset
        t:SetPoint("TOP"..side,x,-2);t:SetPoint("BOTTOM"..side,x,2);t:SetWidth(depth)
      else
        local y=side=="TOP" and -inset or inset
        t:SetPoint(side.."LEFT",2,y);t:SetPoint(side.."RIGHT",-2,y);t:SetHeight(depth)
      end
      return t
    end
    edge(1,1):SetColorTexture(1,.73,.16,1)
    local wash=edge(vertical and 25 or 16,2)
    if wash.SetGradient and CreateColor then
      local lit,clear=CreateColor(1,.51,.025,.14),CreateColor(1,.51,.025,0)
      local reverse=side=="TOP" or side=="RIGHT"
      wash:SetColorTexture(1,1,1,1)
      wash:SetGradient(vertical and "HORIZONTAL" or "VERTICAL",reverse and clear or lit,reverse and lit or clear)
    end
  end
  -- Rows clip during entry and exit, so keep the count outside their clip.
  local cap=CreateFrame("Frame",nil,UIParent)
  tray.unreadCount=cap;cap.total=0
  cap:SetFrameStrata(tray:GetFrameStrata());cap:SetFrameLevel(tray:GetFrameLevel())
  cap:SetHeight(COUNT_SPACE-3)
  cap.label=cap:CreateFontString(nil,"OVERLAY","SunderMessageFont")
  cap.label:SetPoint("CENTER");cap.label:SetTextColor(.12,.06,.01);cap.label:SetWordWrap(false)
  cap:SetPoint("BOTTOMLEFT",tray,"TOPLEFT",0,3)
  for i=0,2 do
    local fill=cap:CreateTexture(nil,"BACKGROUND")
    fill:SetPoint("TOPLEFT",2-i,-i);fill:SetPoint("BOTTOMRIGHT",i-2,i)
    fill:SetColorTexture(1,.74,.16,1)
  end
  tray:SetScript("OnShow",function()refreshLight(tray)end)
end

function W:EnsureMinimizedWhisperTray()
  if self.minimizedWhisperTray then return end
  local tray=CreateFrame("Frame",nil,UIParent)
  self.minimizedWhisperTray=tray;tray.rows={};tray:SetFrameStrata("MEDIUM");tray:SetFrameLevel(self.hub:GetFrameLevel()+30)
  tray:SetPoint("BOTTOMLEFT",self.hub,"TOPLEFT",0,6);tray:SetPoint("BOTTOMRIGHT",self.hub,"TOPRIGHT",0,6)
  tray:SetHeight(1);tray:SetClipsChildren(true);tray:SetClampedToScreen(true)
  tray:SetScript("OnHide",function()
    refreshLight(tray)
    if Core.chatTransitions then Core.chatTransitions[tray]=nil end
    if tray:GetScript("OnUpdate") then tray:SetScript("OnUpdate",nil);tray.stamp=nil end
  end)
end
local WM=Core.Components.WindowManager
local ACTION=24
local STAR=12
local function styleControl(button)
  button:SetSize(ACTION,ACTION)
  WM:StyleHeaderAction(button)
end

local function createNavigation(self,tray)
  local nav=CreateFrame("Frame",nil,tray);tray.navigation=nav;nav:SetPoint("BOTTOMLEFT");nav:SetPoint("BOTTOMRIGHT")
  nav.previous=self:IconButton(nav,"left","Newer whispers",function() self:PageWhisperToasts(-tray.newer) end);nav.previous:SetPoint("LEFT",4,0)
  nav.next=self:IconButton(nav,"right","Older whispers",function() self:PageWhisperToasts(tray.pageSize) end);nav.next:SetPoint("RIGHT",-4,0)
  nav.label=nav:CreateFontString(nil,"OVERLAY","SunderMessageFont");nav.label:SetPoint("CENTER");nav.label:SetJustifyH("CENTER");nav.label:SetWordWrap(false)
  tray.setRailOffset=function(owner,value)
    self.whisperToastOffset=math.floor(owner.scrollRail.maximum-value+.5)
    self:UpdateMinimizedWhispers()
  end
  tray:EnableMouseWheel(true);tray:SetScript("OnMouseWheel",function(_,delta) self:PageWhisperToasts(-delta) end)
  styleControl(nav.next);styleControl(nav.previous)
  tray.measure=tray:CreateFontString(nil,"OVERLAY","SunderMessageFont")
  tray.measure:SetWordWrap(false);tray.measure:Hide()
end

local function createRow(self,tray,i)
  local row=CreateFrame("Button",nil,tray);tray.rows[i]=row
  row:EnableMouse(true);row:RegisterForClicks("LeftButtonUp")
  row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",function(_,delta) self:PageWhisperToasts(-delta) end)
  row.rule=row:CreateTexture(nil,"BORDER");row.rule:SetHeight(1)
  row.star=row:CreateTexture(nil,"ARTWORK")
  row.star:SetTexture("Interface\\AddOns\\Sunder\\Media\\Icons\\favorite-filled.tga")
  row.star:SetSize(STAR,STAR);row.star:SetVertexColor(1,.78,.32)
  row.snippet=row:CreateFontString(nil,"OVERLAY","SunderMessageFont")
  row.snippet:SetJustifyH("LEFT");row.snippet:SetJustifyV("TOP")
  row.snippet:SetWordWrap(true);row.snippet:SetMaxLines(2)
  if row.snippet.SetNonSpaceWrap then row.snippet:SetNonSpaceWrap(true) end
  row.close=self:IconButton(row,"close","Dismiss this whisper preview",function() if row.entry then self:DismissMinimizedWhisper(row.entry.person,row.entry) end end)
  -- One arrival can rebind every visible row before mouse-up.
  row.close.windowSource=function() return row.revision end
  styleControl(row.close)
  row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
  row:SetScript("OnMouseDown",function(_,button)
    if button=="LeftButton" then row.pressedRevision=row.revision end
  end)
  row:SetScript("OnClick",function()
    local pressed=row.pressedRevision
    row.pressedRevision=nil
    if row.entry and (not pressed or pressed==row.revision) then self:OpenMinimizedWhisper(row.entry) end
  end)
  row:SetScript("OnEnter",function()
    GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(WM:FormatPersonName(row.entry and row.entry.name or L("Whisper")),1,1,1)
    GameTooltip:AddLine(L("Click to open this message. Mouse-wheel for older whispers."),.7,.75,.8);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
  end)
  row:SetScript("OnLeave",function() GameTooltip:Hide() end)
  return row
end

local function favorite(entry)
  if entry.sample then return entry.person.favorite end
  return W:IsNotificationFavorite(entry.person,entry.nativeToken)
end

local function stackSpace(anchor,inset)
  local top,bottom=anchor:GetTop(),anchor:GetBottom()
  local scale=anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()
  local above=accessible(top) and top and UIParent:GetTop()-top*scale-inset or math.huge
  local below=accessible(bottom) and bottom and bottom*scale-UIParent:GetBottom()-inset or 0
  return above,below,anchor:GetWidth()*scale
end

-- Measure only the page and its neighbors, never the entire queue on a tick.
-- A short whisper should not pay for an unused second line.
local function fitPage(tray,queue,offset,limit,above,below,width,pad,size,leading,accent)
  local measure=tray.measure
  Core:GetModule("Fonts"):ApplyLabel(measure,size,"messageFont")
  measure:SetText("Mg")
  local measured=measure.GetStringHeight and measure:GetStringHeight()
  local lineHeight=math.max(size+2,accessible(measured) and measured or 0)
  local lines={}
  local edge=3
  local function rowHeight(height) return math.max(ACTION+4,height+2*pad) end
  local wrapped=lineHeight*2+leading
  local function line(index)
    local item=lines[index]
    if not item then
      local entry=queue[index]
      local star=favorite(entry)
      local name=WM:FormatPersonName(entry.name,entry.sample and entry.person or nil,accent)
      local text=name..": "..entry.text
      measure:SetText(text)
      local plain=entry.name..": "..entry.text
      item={text=text,width=WM:TextWidth(measure,plain,size),indent=star and STAR+4 or 0,lineHeight=lineHeight}
      lines[index]=item
    end
    local available=width-pad-edge-ACTION-2-item.indent
    item.textHeight=item.width>available and wrapped or lineHeight
    item.height=rowHeight(item.textHeight)
    return item
  end
  local function fit(first,step,space)
    local count=0
    for i=first,first+step*(limit-1),step do
      if not queue[i] then break end
      space=space-line(i).height
      if space<0 then break end
      count=count+1
    end
    return count
  end
  local pager=ACTION+2
  -- A paged stack needs room for any entry on the same side. Basing the
  -- side on the current row made the last page jump back on the next tick.
  local lower=above<rowHeight(wrapped)+pager and below>above
  if #queue<=limit then
    if fit(1,1,above)==#queue then return lines,0,#queue,0,edge,false,0 end
    if lower and fit(1,1,below)==#queue then return lines,0,#queue,0,edge,true,0 end
  end
  edge=WM:ScrollRightInset(0)
  local available=(lower and below or above)-pager
  local count=math.max(1,fit(offset+1,1,available))
  -- Fill a partial last page backwards. The previous page can fit a different
  -- number of entries, so never step over a tall row when navigating back.
  if offset+count==#queue then
    count=math.max(1,fit(#queue,-1,available))
    offset=#queue-count
  end
  local newer=math.max(1,fit(offset,-1,available))
  return lines,offset,count,pager,edge,lower,newer
end
function W:UpdateMinimizedWhispers()
  local now=GetTime();local cfg=self:Settings()
  local queue=self.minimizedWhispers or {}
  local unread,seen=0,nil
  for i=#queue,1,-1 do
    local entry=queue[i]
    local record=entry.sample and entry.person or W.records[entry.person]
    local expired=cfg.minimizedPreviewUntilRead==false and now-entry.received>=clamp(tonumber(cfg.minimizedPreviewTime) or 20,5,60)
    local displayed=not entry.sample and W:IsConversationDisplayed(entry.person)
    if displayed or expired or not record or entry.record and entry.record~=record or entry.sample and not entry.person.host then
      table.remove(queue,i)
    elseif (record.unread or 0)>0 and not (seen and seen[record]) then
      -- One seeded row may stand for many messages. Repeated receipts and
      -- off-page rows share the same conversation's live unread count.
      seen=seen or {};seen[record]=true
      unread=unread+record.unread
    end
  end
  local limit=clamp(tonumber(cfg.minimizedPreviewRows) or 5,1,10)
  -- An active hub can remain locally shown while its parent General hides.
  -- The tray is parented to UIParent, so follow the actual anchor instead.
  local anchor=WM:MinimizedToastAnchor(self)
  local visible=anchor:IsVisible() or not self.tabGroup and not self.tabMinimized and self==W and cfg.singleToasterStack
  local count=cfg.enabled and visible and cfg.minimizedPreviews~=false and math.min(#queue,limit) or 0
  if count==0 and not self.minimizedWhisperTray then return end
  self:EnsureMinimizedWhisperTray()
  local tray=self.minimizedWhisperTray
  local inset=self.simulationStatus and self.simulationStatus:IsShown() and W.previewSimulation and self.simulationStatus:GetHeight()+12 or 6
  if count==0 and tray.stamp=="hidden" and tray.anchorWindow==anchor and tray.anchorInset==inset then return end
  local profile=Core.db.profile
  local size=clamp(tonumber(profile.messageFontSize) or 13,6,100)
  local leading=clamp(tonumber(profile.messageLeading) or 0,0,10)
  local padding=self:BodyPadding()
  local offset=clamp(self.whisperToastOffset or 0,0,math.max(0,#queue-1))
  local above,below,width=stackSpace(anchor,inset)
  if self.ToastStackSpace then above,below=self:ToastStackSpace(anchor,inset,above,below) end
  local stamp=count==0 and "hidden" or table.concat({limit,offset,#queue,padding,size,leading,unread,
    Core.GetChatMotion and Core:GetChatMotion() or "normal",
    Core.messageFontRevision or 0,tostring(profile.messageFont),width,above,below,tostring(anchor),inset},":")
  -- Newer measures the preceding page too. An offscreen favorite can
  -- change its wrapping without changing the visible rows or queue length.
  for i=math.max(1,offset-count+1),math.min(#queue,offset+count) do
    local entry=queue[i]
    stamp=stamp..tostring(entry)..tostring(favorite(entry))
  end
  if count>0 and tray.stamp==stamp then
    -- A profile refresh can settle live animations without changing mode.
    local pulse=tray.unreadFrame.pulse
    if pulse and tray.unreadCount.total>0 and not pulse:IsPlaying()
      and (not Core.GetChatMotion or Core:GetChatMotion()=="normal") then refreshLight(tray) end
    return
  end
  tray.stamp=stamp
  if not tray.navigation then createNavigation(self,tray) end
  if not tray.unreadFrame then createLight(tray) end
  local r,g,b=self:InterfaceAccent()
  local lines,navHeight,edge,lower,newer={},0,3,tray.below,0
  if count>0 then
    lines,offset,count,navHeight,edge,lower,newer=fitPage(tray,queue,offset,limit,above,below,width,padding,size,leading,{r=r,g=g,b=b})
    lower=lower and anchor or nil
    tray.measure:SetText("")
    local options=W.HubSurfaceOptions(self)
    options.headerless=true
    WM:ApplySurface(tray,options)
  end
  self.whisperToastOffset=offset
  tray.pageSize,tray.newer=count,newer
  local nav=tray.navigation
  local fonts=Core:GetModule("Fonts")
  nav:SetShown(navHeight>0)
  if navHeight>0 then
    nav:SetHeight(navHeight)
    nav.previous:SetEnabled(offset>0);nav.next:SetEnabled(offset+count<#queue)
    nav.label:SetWidth(math.max(1,width-2*(ACTION+4)))
    fonts:ApplyLabel(nav.label,math.min(size,16),"messageFont")
    nav.label:SetText(string.format("%d–%d / %d",offset+1,offset+count,#queue))
  end
  local target=navHeight
  local rebound=count==0
  -- A prepend rebinds every physical row. Keep the stack readable while its
  -- height and arrival glow animate, including when the next receipt interrupts.
  local arrival=tray.arrival==queue[1] and tray.arrival
  local prepend=arrival and offset==0 and tray.rows[1] and tray.rows[1].entry
  for i=1,10 do
    local row=tray.rows[i]
    if i<=count then
      row=row or createRow(self,tray,i)
      local entry,item=queue[i+offset],lines[i+offset]
      local changed=row.entry~=entry
      if changed then
        rebound=true
        row.revision=(row.revision or 0)+1
        if GameTooltip.IsOwned and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
      end
      row.entry=entry;row:SetHeight(item.height);row:SetWidth(width)
      row.fromY=prepend and target or row.currentY or target;row.targetY=target
      target=target+item.height
      row.fromAlpha=changed and (prepend and 1 or 0) or row:GetAlpha()
      row:SetAlpha(row.fromAlpha);row.retiring=nil;row:Enable()
      row:GetHighlightTexture():SetVertexColor(r,g,b,.06)
      row.rule:ClearAllPoints();row.rule:SetPoint("BOTTOMLEFT",math.max(5,padding),0);row.rule:SetPoint("BOTTOMRIGHT",-math.max(5,edge),0)
      row.rule:SetColorTexture(r,g,b,.16);row.rule:SetShown(i>1 or navHeight>0)
      local label=row.snippet
      local y=-math.floor((item.height-item.textHeight)/2)
      row.star:SetShown(item.indent>0)
      row.star:SetPoint("TOPLEFT",padding,y-math.floor((item.lineHeight-STAR)/2))
      fonts:ApplyLabel(label,size,"messageFont")
      if label.SetSpacing then label:SetSpacing(leading) end
      label:ClearAllPoints();label:SetPoint("TOPLEFT",padding+item.indent,y);label:SetPoint("TOPRIGHT",-edge-ACTION-2,y)
      label:SetHeight(item.textHeight);label:SetText(item.text);label:SetTextColor(.96,.94,.9)
      row.close:ClearAllPoints();row.close:SetPoint("RIGHT",-edge,0)
      row:Show()
    elseif row then
      if prepend then row:Hide() end
      row.retiring=row:IsShown();row.fromAlpha=row:GetAlpha();row.entry=nil;row:Disable()
    end
  end
  target=math.max(1,target)
  local cap=tray.unreadCount
  cap.total=count>0 and unread or 0
  -- Prefer the normal page size. In a tight gap keep every reachable row
  -- and the pager, omitting only the count rather than covering the room.
  local available=lower and below or above
  cap.fits=cap.total>0 and target+COUNT_SPACE<=available
  if cap.total>0 then
    local text=Core.Locale and not Core.Locale:match("^en") and WM:UnreadMessageText(unread)
      or unread.." "..L("Unread"):lower()
    local fontSize=clamp(size,11,14)
    fonts:ApplyLabel(cap.label,fontSize,"messageFont")
    cap.label:SetText(text)
    local span=WM:TextWidth(cap.label,text,fontSize)+22
    if span>width then
      cap.label:SetText(tostring(unread))
      span=WM:TextWidth(cap.label,tostring(unread),fontSize)+22
    end
    cap:SetWidth(span)
  end
  local gap=inset+(lower and cap.fits and COUNT_SPACE or 0)
  if tray.anchorGap~=gap or tray.anchorWindow~=anchor or tray.below~=lower then
    tray.anchorInset,tray.anchorGap,tray.anchorWindow,tray.below=inset,gap,anchor,lower
    tray:ClearAllPoints()
    if lower then
      tray:SetPoint("TOPLEFT",lower,"BOTTOMLEFT",0,-gap);tray:SetPoint("TOPRIGHT",lower,"BOTTOMRIGHT",0,-gap)
    else
      tray:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,gap);tray:SetPoint("BOTTOMRIGHT",anchor,"TOPRIGHT",0,gap)
    end
  end
  local from=tray:GetHeight()
  if navHeight>0 or from+(cap.fits and COUNT_SPACE or 0)>available then from=target end
  local fromAlpha=tray:GetAlpha();local elapsed=0
  WM:UpdateScrollRail(tray,navHeight>0,math.min(from,target)-navHeight,#queue,count,#queue-count-offset,tray.setRailOffset)
  tray:Show()
  refreshLight(tray,arrival)
  tray.arrival=nil
  local function advance(_,delta)
    elapsed=elapsed+delta;local t=math.min(1,elapsed/.18);local eased=t*t*(3-2*t)
    tray:SetHeight(from+(target-from)*eased)
    if navHeight>0 then WM:UpdateScrollRail(tray,true,tray:GetHeight()-navHeight,#queue,count,#queue-count-offset,tray.setRailOffset) end
    tray:SetAlpha(count>0 and 1 or fromAlpha*(1-eased))
    for i=1,count do
      local row=tray.rows[i];local y=row.fromY+(row.targetY-row.fromY)*eased
      row.currentY=y;row:ClearAllPoints();row:SetPoint("BOTTOMLEFT",tray,"BOTTOMLEFT",0,y);row:SetPoint("BOTTOMRIGHT",tray,"BOTTOMRIGHT",0,y)
      row:SetAlpha(row.fromAlpha+(1-row.fromAlpha)*eased)
    end
    for i=count+1,10 do local row=tray.rows[i];if row and row.retiring then row:SetAlpha(row.fromAlpha*(1-eased)) end end
    if t==1 then
      if Core.chatTransitions then Core.chatTransitions[tray]=nil end
      tray:SetScript("OnUpdate",nil)
      for i=count+1,10 do local row=tray.rows[i];if row then row:Hide();row.retiring=nil;row.snippet:SetText("") end end
      if count==0 then tray:Hide() end
    end
  end
  if not visible or not rebound or prepend and from==target
    or Core.ChatDuration and Core:ChatDuration(.18)==0 then return advance(tray,.18) end
  -- A two-line arrival or the first pager can change all the hit rectangles.
  if prepend then advance(tray,0) end
  tray:SetScript("OnUpdate",advance)
  if Core.chatTransitions then Core.chatTransitions[tray]=function(owner) advance(owner,.18) end end
end
local tick=W.Tick
function W:Tick()
  tick(self)
  local preview=W.previewJumpHost
  if preview and GetTime()>=preview.previewJumpUntil then preview:ClearPreviewJump() end
  local host=pendingHost
  local entry=host and host.pendingWhisperToast
  if host and (not entry or GetTime()>=entry.waitUntil) then
    cancelPending()
  elseif entry and not host.collapseAnimation then
    cancelPending()
    if entry.sample then
      if host.previewActive and host.previewBody:IsVisible() then host:JumpToWhisperToast(entry) end
    else
      local record=W.records[entry.person]
      local window=Core:GetModule("UIManager"):GetChatWindow(entry.person)
      if record==entry.record and record.workspace==entry.workspace and record.placement==entry.placement
        and window and window.slidingMessageFrame==entry.renderer and W:IsConversationDisplayed(entry.person,true) then
        host:JumpToWhisperToast(entry)
      end
    end
  end
  for _,workspace in pairs(W.workspaces or {}) do
    if workspace.minimizedWhispers or workspace.minimizedWhisperTray then workspace:UpdateMinimizedWhispers() end
  end
end
local minimize=W.SetMinimized
function W:SeedWaitingWhispers()
  local list=self.previewActive and self.previewConversations or self.hubOrder
  local maximum=clamp(tonumber(self:Settings().minimizedPreviewRows) or 5,1,10)
  local waiting={}
  for _,person in ipairs(list or {}) do
    local record=self.previewActive and person or W.records[person]
    if record and (record.unread or 0)>0 then waiting[#waiting+1]=person end
  end
  -- Seed only the visible stack; new messages from any person can replace these rows.
  for i=math.min(#waiting,maximum),1,-1 do
    local person=waiting[i];local text
    if self.previewActive then
      for j=#person.lines,1,-1 do if not person.lines[j].outgoing then text=person.lines[j].text;break end end
    end
    self:QueueMinimizedWhisper(person,not not self.previewActive,text,true)
  end
end
function W:SetMinimized(value,instant)
  local was=self.minimized
  if self.hub then
    if not value and not self.collapseAnimation and self.hub:GetHeight()<=self:HeaderHeight()+1 then self.minimized=nil end
  end
  minimize(self,value,instant)
  if value and not was and self:Settings().minimizedPreviews~=false then self:SeedWaitingWhispers() end
  self:UpdateMinimizedWhispers()
end
local stopSamples=W.StopPreview
function W:StopPreview()
  stopSamples(self)
  local hosts={}
  for _,host in pairs(W.workspaces or {}) do hosts[host]=true end
  for _,host in ipairs(W.previewDetachedHosts or {}) do hosts[host]=true end
  for host in pairs(hosts) do
    if host.pendingWhisperToast and host.pendingWhisperToast.sample then host.pendingWhisperToast=nil end
    host:ClearPreviewJump()
    for i=#(host.minimizedWhispers or {}),1,-1 do if host.minimizedWhispers[i].sample then table.remove(host.minimizedWhispers,i) end end
    if host.minimizedWhisperTray then host:UpdateMinimizedWhispers() end
  end
end


-- A session-local sample owner can use the same tray without routing to the live stack.
Core.Components.WhisperToastQueue = W.QueueMinimizedWhisper
Core.Components.UpdateWhisperToastTray = W.UpdateMinimizedWhispers
