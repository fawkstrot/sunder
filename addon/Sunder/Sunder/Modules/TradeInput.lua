-- Trade has no receiving ChatFrame of its own. Its native editor is created
-- on first use and stays with the board, independent of General's draft.
local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local L=Core.Translate or string.format
local function ui()return Core:GetModule("UIManager")end
local function readable(value)
  return (not issecretvalue or not issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value))
end

function T:SelectInput()
  if not self:IsRoomConversationVisible() or not ui():CanSelectMessageInput() then return end
  local root=self.room.hub
  root.sunderInputController=self
  ui().inputFrame=root
end

local function refresh()
  if T.tradeView and T.tradeView:IsVisible() and T:IsRoomConversationVisible() then T:LayoutTradeBoard() end
end

local function clearNotice()
  if T.tradeNoticeTimer then T.tradeNoticeTimer:Cancel();T.tradeNoticeTimer=nil end
  if T.tradeInputNotice then T.tradeInputNotice:Hide() end
end

local function notice(message)
  clearNotice()
  local hint=T.tradeInputNotice
  if not hint then
    hint=T.room.hubContent:CreateFontString(nil,"OVERLAY","SunderChatDockFont")
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    hint:SetTextColor(1,.78,.42)
    T.tradeInputNotice=hint
  end
  hint.message=message
  hint:Show()
  T.tradeNoticeTimer=C_Timer.NewTimer(6,function()
    T.tradeNoticeTimer=nil
    hint:Hide()
    refresh()
  end)
  refresh()
end

function T:LayoutTradeInput(width,pad)
  local bar,hint=self.tradeInputBar,self.tradeInputNotice
  if bar and bar.trade then
    local box=bar.editor
    bar:SetSize(width,box:GetHeight())
    box:SetWidth(width)
    return bar:GetHeight()
  end
  if hint and hint:IsShown() then
    local size=Core.db.profile.messageFontSize or 13
    Core:GetModule("Fonts"):ApplyLabel(hint,size,"messageFont")
    hint:ClearAllPoints()
    -- The short board can reclaim all but five units of the lower margin.
    hint:SetPoint("BOTTOMLEFT",self.room.hubContent,"BOTTOMLEFT",pad,math.min(5,pad))
    hint:SetSize(math.max(1,width-2*pad-12),size+5)
    hint:SetText(L(hint.message))
    if hint:IsTruncated() then
      size=math.min(size,Core.Components.WindowManager:MemberDetailSize())
      Core:GetModule("Fonts"):ApplyLabel(hint,size,"messageFont")
      hint:SetHeight(size+5)
      if hint:IsTruncated() then hint:SetText(L("Trade input unavailable.")) end
    end
    return size+9
  end
  return 0
end

-- The same /p or /g can name a different audience after a switch. Use
-- the rooms' session identities, including the interval before roster refresh.
local function audience(kind,box)
  if kind=="WHISPER" or kind=="BN_WHISPER" then
    local peer=box:GetTellTarget()
    if readable(peer) and type(peer)=="string" and peer~="" then return peer end
    return
  end
  if kind=="GUILD" or kind=="OFFICER" then
    local guild=Core:GetModule("GuildChat",true)
    local joined=IsInGuild and IsInGuild()
    if guild and readable(joined) and joined then return guild:GuildKey() end
    return
  end
  if kind=="PARTY" or kind=="RAID" or kind=="RAID_WARNING" or kind=="INSTANCE_CHAT" then
    local party=Core:GetModule("PartyChat",true)
    if not party or not party.grouped or not party.groupInitialized or party.leftSinceRefresh
      or party.waitingForRoster or party.awaitingGroup or not party.rosterComplete then return end
    local group=kind=="INSTANCE_CHAT" and LE_PARTY_CATEGORY_INSTANCE or LE_PARTY_CATEGORY_HOME
    local joined=IsInGroup(group)
    if not readable(joined) or not joined then return end
    if kind==party.channel or party.channel=="RAID" and (kind=="PARTY" or kind=="RAID_WARNING") then
      return party.sessionKey
    end
    return
  end
  return true
end

-- An unresolved roster is not an identity, even if it later resolves.
-- Use the same positive match to park, recover and submit command text.
local function sameAudience(owner,kind,box)
  return owner and owner==audience(kind,box)
end

-- Native IM clears text on deactivation. Snapshot before the parent hides
-- or focus moves. ClearChat already empties the field on send and Escape.
local function remember(bar,box)
  if not bar.trade or box~=bar.editor or box.sunderClearingFocus then return end
  local restore=ui():PreserveEditorDraft(box)
  if not restore then return end
  local kind=box:GetChatType()
  if not readable(kind) or not kind or kind~=bar.kind then return end
  if kind=="CHANNEL" and bar.channel==bar.trade then
    T.tradeDraft=restore
  elseif sameAudience(bar.audience,kind,box) and (kind~="CHANNEL" or bar.channel) then
    T.tradeCommandDraft={kind=kind,channel=bar.channel,owner=bar.audience,restore=restore}
  else
    return
  end
  return true
end

-- Only a parsed command can change the destination of the current draft.
-- Forever also writes chatType and channelTarget during UpdateHeader, e.g.
-- when Party changes to Instance. Such writes cannot authorize a new group.
local function selectCommand(box,message,command,send)
  local bar=T.tradeInputBar
  if not bar or not bar.trade or box~=bar.editor then return end
  local kind=box:GetChatType()
  bar.kind,bar.audience,bar.channel=nil,nil,nil
  if not readable(kind) or not readable(message) or not readable(command) then return end
  bar.kind,bar.audience=kind,audience(kind,box)
  if kind=="CHANNEL" then
    local id=box:GetAttribute("channelTarget")
    if not readable(id) or not id then return end
    bar.channel=id==bar.trade.slot and bar.trade or T:TradePostTarget(id)
  end
  -- Plain Enter always reopens Trade. A manual draft needs another
  -- explicit selection of its original audience in an empty field.
  local saved=T.tradeCommandDraft
  if send==1 or not saved or saved.kind~=kind or not box:HasFocus() then return end
  if not bar.audience or saved.owner~=bar.audience then return end
  if kind=="CHANNEL" and (not bar.channel or not T:MatchesPostTarget(saved.channel,bar.channel.slot)) then return end
  local text=box:GetText()
  if not readable(text) or text~="" then return end
  T.tradeCommandDraft=nil
  saved.restore()
end

function T:ParkTradeInput(release)
  if release then
    if self.room and ui().inputFrame==self.room.hub then ui().inputFrame=nil end
    clearNotice()
  end
  local bar=self.tradeInputBar
  if not bar or not bar.trade then return end
  local box=bar.editor
  local kept=remember(bar,box)
  bar.trade,bar.channel,bar.kind,bar.audience=nil,nil,nil,nil
  if ChatFrameUtil.GetActiveWindow()==box then ChatFrameUtil.DeactivateChat(box) end
  if ChatFrameUtil.GetLastActiveWindow()==box then ChatFrameUtil.SetLastActiveWindow(nil) end
  box:Hide()
  box:SetText("")
  bar:Hide()
  if not release then refresh() end
  return kept
end

function T:RecheckTradeInput()
  local bar=self.tradeInputBar
  if not bar or not bar.trade then return end
  local box=bar.editor
  local kind=box:GetChatType()
  if self:IsRoomConversationVisible() and readable(kind) and kind then
    if kind~="CHANNEL" then
      if kind==bar.kind and sameAudience(bar.audience,kind,box) then return end
      local original=bar.kind
      self:ParkTradeInput()
      if not original or original=="WHISPER" or original=="BN_WHISPER" or original=="CHANNEL" then
        return notice("Trade input unavailable.")
      end
      return notice("Couldn’t verify the group. Nothing sent.")
    end
    if kind==bar.kind and self:MatchesPostTarget(bar.channel,box:GetAttribute("channelTarget")) then return end
  end
  local regular=bar.channel==bar.trade
  local kept=self:ParkTradeInput()
  if kept then return notice("Channel changed. Draft kept.") end
  notice(regular and "Regular Trade unavailable. Check Channels." or "Trade input unavailable.")
end

local function createBar(parent)
  local bar=CreateFrame("Frame",nil,parent)
  bar.containsChatEditor,bar.editorAtBottom=true,true
  bar:SetPoint("BOTTOMLEFT",parent,"BOTTOMLEFT")
  bar:SetWidth(parent:GetWidth())
  bar:Hide()
  local box=CreateFrame("EditBox","SunderTradeEditBox",ChatFrame1,"SunderTradeEditBoxTemplate")
  box:Hide()
  bar.editor=Core.Components.CreateEditBox(bar,box,true)
  hooksecurefunc(box,"HandleChatType",selectCommand)
  EventRegistry:RegisterCallback("ChatFrame.OnEditBoxHide",remember,bar)
  EventRegistry:RegisterCallback("ChatFrame.OnEditBoxFocusLost",remember,bar)
  -- Forever parses commands before this notification and reads the text
  -- after it. Emptying the field on slot reuse prevents a misdirected send.
  EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText",function(_,input)
    if input==box then T:RecheckTradeInput() end
  end,bar)
  local function done()
    if not box.sunderClearingFocus then T:ParkTradeInput() end
  end
  box:HookScript("OnHide",done)
  box:HookScript("OnEditFocusLost",done)
  return bar
end

function T:OpenRoomInput()
  if not self:IsRoomConversationVisible() or not ui():CanSelectMessageInput()
    or self.tradeView.search:HasFocus() or ChatFrameUtil.GetActiveWindow() then return end
  if InCombatLockdown() then return notice("Trade input unavailable in combat.") end
  if (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
    or not EventRegistry or not EventRegistry.RegisterCallback then return notice("Trade input unavailable.") end
  local trade=self:TradePostTarget()
  if not trade then return notice("Regular Trade unavailable. Check Channels.") end
  local bar=self.tradeInputBar or createBar(self.room.hubContent)
  self.tradeInputBar=bar
  local box=bar.editor
  if box.setText==1 or box.disableActivate then return notice("Trade input unavailable.") end
  clearNotice()
  bar.trade,bar.channel,bar.kind,bar.audience=trade,trade,"CHANNEL",true
  bar:Show()
  box:SetChannelTarget(trade.slot)
  box:SetChatType("CHANNEL")
  box:SetStickyType("CHANNEL")
  if self.tradeDraft then self.tradeDraft();self.tradeDraft=nil end
  refresh()
  ChatFrameUtil.ActivateChat(box)
  box:UpdateHeader()
  box:RefreshInputPrompt()
end
