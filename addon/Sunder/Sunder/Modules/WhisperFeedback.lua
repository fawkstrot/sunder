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
  end
  self:UpdateMinimizedWhispers()
  host.windowManuallyClosed=nil;host.hubOpenedAt=GetTime()
  if entry.sample then host:SetMinimized(false) end
  host.hub:Show();Core.Components.WindowManager:SetChatWindowBaseAlpha(host.hub, 1);host:SaveMessageWindowState()
  if entry.sample then
    for i,c in ipairs(host.previewConversations) do if c==entry.person then host:SelectPreviewConversation(i);break end end
  else W:SelectConversation(entry.person,false) end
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
function W:EnsureMinimizedWhisperTray()
  if self.minimizedWhisperTray then return end
  local tray=CreateFrame("Frame",nil,UIParent)
  self.minimizedWhisperTray=tray;tray.rows={};tray:SetFrameStrata("MEDIUM");tray:SetFrameLevel(self.hub:GetFrameLevel()+30)
  tray:SetPoint("BOTTOMLEFT",self.hub,"TOPLEFT",0,6);tray:SetPoint("BOTTOMRIGHT",self.hub,"TOPRIGHT",0,6)
  tray:SetHeight(1);tray:SetClipsChildren(true);tray:SetClampedToScreen(true)
  tray:SetScript("OnHide",function()
    if Core.chatTransitions then Core.chatTransitions[tray]=nil end
    if tray:GetScript("OnUpdate") then tray:SetScript("OnUpdate",nil);tray.stamp=nil end
  end)
end
local PAGER_HEIGHT,ROW_GAP=22,4
local function toastLimit(space,height,count,limit)
  local stride=height+ROW_GAP
  if count<=limit and count*stride-ROW_GAP<=space then return limit end
  return math.min(limit,math.floor((space+ROW_GAP-PAGER_HEIGHT)/stride))
end

-- Measure outside both General and its strip, whichever edge holds the tabs.
local function fitToasts(host,anchor,inset,height,count,limit)
  if host.tabMinimized and anchor.below then
    local bottom=anchor:GetBottom()
    if not accessible(bottom) or not bottom then return 1,anchor end
    local below=bottom*anchor:GetEffectiveScale()/UIParent:GetEffectiveScale()-UIParent:GetBottom()-inset
    return math.max(1,toastLimit(below,height,count,limit)),anchor
  end
  local top=anchor:GetTop()
  if not accessible(top) or not top then return limit end
  local scale=UIParent:GetEffectiveScale()
  local above=UIParent:GetTop()-top*anchor:GetEffectiveScale()/scale-inset
  local rows=toastLimit(above,height,count,limit)
  if rows>=1 then return rows end
  local lower=host.tabMinimized and Core:GetModule("UIManager").container or anchor
  local bottom=lower:GetBottom()
  if not accessible(bottom) or not bottom then return 1 end
  local below=bottom*lower:GetEffectiveScale()/scale-UIParent:GetBottom()-inset
  return math.max(1,toastLimit(below,height,count,limit)),lower
end
function W:UpdateMinimizedWhispers()
  local now=GetTime();local cfg=self:Settings()
  local queue=self.minimizedWhispers or {}
  for i=#queue,1,-1 do
    local entry=queue[i]
    local record=entry.sample and entry.person or W.records[entry.person]
    local expired=cfg.minimizedPreviewUntilRead==false and now-entry.received>=clamp(tonumber(cfg.minimizedPreviewTime) or 20,5,60)
    local displayed=not entry.sample and W:IsConversationDisplayed(entry.person)
    if displayed or expired or not record or entry.record and entry.record~=record or entry.sample and not entry.person.host then table.remove(queue,i) end
  end
  local limit=clamp(tonumber(cfg.minimizedPreviewRows) or 5,1,10)
  local count=cfg.enabled and (self.hub:IsShown() or self.tabMinimized and Core.Components.WindowManager:MinimizedToastAnchor(self):IsShown() or not self.tabMinimized and self==W and cfg.singleToasterStack) and cfg.minimizedPreviews~=false and math.min(#queue,limit) or 0
  if count==0 and not self.minimizedWhisperTray then return end
  self:EnsureMinimizedWhisperTray()
  local tray=self.minimizedWhisperTray
  local inset=self.simulationStatus and self.simulationStatus:IsShown() and W.previewSimulation and self.simulationStatus:GetHeight()+12 or 6
  local anchor=Core.Components.WindowManager:MinimizedToastAnchor(self)
  local padding=self:BodyPadding()
  local rowHeight=math.max(40,self:InterfaceTextSize()*2+padding*2+8)
  local lower=tray.below
  if count>0 then
    limit,lower=fitToasts(self,anchor,inset,rowHeight,#queue,limit)
    count=math.min(count,limit)
  end
  tray.pageSize=limit
  self.whisperToastOffset=clamp(self.whisperToastOffset or 0,0,math.max(0,#queue-limit))
  local offset=self.whisperToastOffset
  if tray.anchorInset~=inset or tray.anchorWindow~=anchor or tray.below~=lower then
    tray.anchorInset,tray.anchorWindow,tray.below=inset,anchor,lower
    tray:ClearAllPoints()
    if lower then
      tray:SetPoint("TOPLEFT",lower,"BOTTOMLEFT",0,-inset);tray:SetPoint("TOPRIGHT",lower,"BOTTOMRIGHT",0,-inset)
    else
      tray:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,inset);tray:SetPoint("BOTTOMRIGHT",anchor,"TOPRIGHT",0,inset)
    end
  end
  if not tray.navigation then
    local nav=CreateFrame("Frame",nil,tray);tray.navigation=nav;nav:SetHeight(PAGER_HEIGHT);nav:SetPoint("BOTTOMLEFT");nav:SetPoint("BOTTOMRIGHT")
    nav.previous=self:IconButton(nav,"left","Newer whispers",function() self:PageWhisperToasts(-tray.pageSize) end);nav.previous:SetPoint("LEFT",4,0)
    nav.next=self:IconButton(nav,"right","Older whispers",function() self:PageWhisperToasts(tray.pageSize) end);nav.next:SetPoint("RIGHT",-4,0)
    nav.label=nav:CreateFontString(nil,"OVERLAY","SunderChatDockFont");nav.label:SetPoint("CENTER");self:WorkspaceFont(nav.label,self:InterfaceTextSize())
    tray.setRailOffset=function(owner,value)
      self.whisperToastOffset=math.floor(owner.scrollRail.maximum-value+.5)
      self:UpdateMinimizedWhispers()
    end
    tray:EnableMouseWheel(true);tray:SetScript("OnMouseWheel",function(_,delta) self:PageWhisperToasts(-delta) end)
  end
  local navHeight=#queue>limit and count>0 and PAGER_HEIGHT or 0
  tray.navigation:SetShown(navHeight>0)
  tray.navigation.previous:SetEnabled(offset>0);tray.navigation.next:SetEnabled(offset+limit<#queue)
  tray.navigation.label:SetText(string.format("%d–%d / %d",offset+1,offset+count,#queue))
  local bg=Core.db.profile.chatBackgroundColor or {}
  local stamp=tostring(padding)..":"..tostring(bg.r)..tostring(bg.g)..tostring(bg.b)..tostring(bg.a)..tostring(count)..":"..offset..":"..#queue..":"..self:InterfaceTextSize()..":"..anchor:GetWidth()
  for i=1,count do
    local entry=queue[i+offset]
    local starred=entry.sample and entry.person.favorite or not entry.sample and W:IsFavorite(entry.person)
    stamp=stamp..tostring(entry)..entry.received..tostring(starred)
  end
  if tray.stamp==stamp then return end
  tray.stamp=stamp
  local spacing=ROW_GAP
  local r,g,b=self:InterfaceAccent()
  for i=1,10 do
    local row=tray.rows[i]
    if i<=count then
      if not row then
        row=CreateFrame("Button",nil,tray);tray.rows[i]=row
        row:EnableMouse(true);row:RegisterForClicks("LeftButtonUp")
        row:EnableMouseWheel(true);row:SetScript("OnMouseWheel",function(_,delta) self:PageWhisperToasts(-delta) end)
        row.fill=row:CreateTexture(nil,"BACKGROUND");row.fill:SetAllPoints()
        row.name=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.name:SetPoint("TOPLEFT",10,-6);row.name:SetPoint("TOPRIGHT",-30,-6);row.name:SetJustifyH("LEFT");row.name:SetWordWrap(false)
        row.snippet=row:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
        row.snippet:SetPoint("TOPLEFT",10,-22);row.snippet:SetPoint("TOPRIGHT",-12,-22);row.snippet:SetJustifyH("LEFT");row.snippet:SetWordWrap(false)
        row.close=self:IconButton(row,"close","Dismiss this whisper preview",function() if row.entry then self:DismissMinimizedWhisper(row.entry.person,row.entry) end end)
        -- One arrival can rebind every visible row before mouse-up.
        row.close.windowSource=function() return row.revision end
        row.close:SetSize(18,18);row.close.icon:SetSize(10,10);row.close:SetPoint("TOPRIGHT",-3,-3)
        row:SetHighlightTexture("Interface\\Buttons\\WHITE8X8");row:GetHighlightTexture():SetVertexColor(r,g,b,.06)
        row:SetScript("OnMouseDown",function(_,button)
          if button=="LeftButton" then row.pressedRevision=row.revision end
        end)
        row:SetScript("OnClick",function()
          local pressed=row.pressedRevision
          row.pressedRevision=nil
          if row.entry and (not pressed or pressed==row.revision) then self:OpenMinimizedWhisper(row.entry) end
        end)
        row:SetScript("OnEnter",function()
          GameTooltip:SetOwner(row,"ANCHOR_RIGHT");GameTooltip:AddLine(Core.Components.WindowManager:FormatPersonName(row.entry and row.entry.name or L("Whisper")),1,1,1)
          GameTooltip:AddLine(L("Click to open this message. Mouse-wheel for older whispers."),.7,.75,.8);Core:GetModule("Fonts"):StyleTooltip(GameTooltip);GameTooltip:Show()
        end)
        row:SetScript("OnLeave",function() GameTooltip:Hide() end)
      end
      local entry=queue[i+offset];local changed=row.entry~=entry
      if changed then
        row.revision=(row.revision or 0)+1
        if GameTooltip.IsOwned and GameTooltip:IsOwned(row) then GameTooltip:Hide() end
      end
      row.entry=entry;row:SetHeight(rowHeight);row:SetWidth(anchor:GetWidth())
      row.fromY=row.currentY or (i-1)*(rowHeight+spacing);row.targetY=navHeight+(i-1)*(rowHeight+spacing)
      row.fromAlpha=changed and 0 or row:GetAlpha()
      row:SetAlpha(row.fromAlpha);row.retiring=nil;row:Enable()
      local textSize=self:InterfaceTextSize()
      row.name:ClearAllPoints();row.name:SetPoint("TOPLEFT",padding,-padding);row.name:SetPoint("TOPRIGHT",-padding-24,-padding)
      row.name:SetHeight(textSize+2)
      row.snippet:ClearAllPoints();row.snippet:SetPoint("TOPLEFT",padding,-padding-textSize-6);row.snippet:SetPoint("TOPRIGHT",-padding,-padding-textSize-6);row.snippet:SetHeight(textSize+2)
      self:WorkspaceFont(row.name,textSize);row.name:SetTextColor(self:ConversationLabelColor(false,entry.person))
      self:WorkspaceFont(row.snippet,self:InterfaceTextSize());row.snippet:SetTextColor(.78,.81,.84)
      local starred=entry.sample and entry.person.favorite or not entry.sample and W:IsFavorite(entry.person)
      local badge=starred and "|TInterface\\AddOns\\Sunder\\Media\\Icons\\favorite-filled.tga:12:12:0:0|t " or ""
      row.name:SetText(badge..entry.name);row.snippet:SetText(entry.text)
      local color=Core.db.profile.chatBackgroundColor or {r=.035,g=.04,b=.05,a=.25}
      if Core.Components.PaintGradientTexture then Core.Components.PaintGradientTexture(row.fill,color,color.a or .25,true)
      else row.fill:SetColorTexture(color.r,color.g,color.b,color.a or .25) end
      row.close:SetPoint("TOPRIGHT",navHeight>0 and -14 or -3,-3)
      row:Show()
    elseif row then row.retiring=row:IsShown();row.fromAlpha=row:GetAlpha();row.entry=nil;row:Disable() end
  end
  local target=count>0 and count*(rowHeight+spacing)-spacing+navHeight or 1
  local from=tray:GetHeight()
  if count>0 and from>target and #queue>limit then from=target end
  local fromAlpha=tray:GetAlpha();local elapsed=0
  Core.Components.WindowManager:UpdateScrollRail(tray,navHeight>0,math.min(from,target)-navHeight,#queue,count,#queue-count-offset,tray.setRailOffset)
  tray:Show()
  local function advance(_,delta)
    elapsed=elapsed+delta;local t=math.min(1,elapsed/.18);local eased=t*t*(3-2*t)
    tray:SetHeight(from+(target-from)*eased)
    if navHeight>0 then Core.Components.WindowManager:UpdateScrollRail(tray,true,tray:GetHeight()-navHeight,#queue,count,#queue-count-offset,tray.setRailOffset) end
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
      for i=count+1,10 do local row=tray.rows[i];if row then row:Hide();row.retiring=nil;row.name:SetText("");row.snippet:SetText("") end end
      if count==0 then tray:Hide() end
    end
  end
  if Core.ChatDuration and Core:ChatDuration(.18)==0 then return advance(tray,.18) end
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
