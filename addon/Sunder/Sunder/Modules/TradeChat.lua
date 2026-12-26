local Core,Constants=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local wm=Core.Components.WindowManager
local L=Core.Translate or string.format
local function profile()return Core.db.profile.tradeChat end
local function state()
  Core.db.char.tradeChat=Core.db.char.tradeChat or {}
  return Core.db.char.tradeChat
end
Core.defaults.profile.tradeChat={enabled=true,moveToTrade=true}

Core.Components.InstallRoomShell(T,{
  id="trade",unread=true,frameName="SunderTradeRoom",editKey="Sunder_TradeChat",settings="trade",
  nativeTitle="Trade",title=function()return L("Trade")end,state=state,profile=profile,
  layout=function(self)self:LayoutTradeBoard()end,
  search=function(self)self:FocusTradeSearch()end,
})

function T:HasRecentOffers()
  return self.tradeBoard and self.tradeBoard:HasOffers(GetTime())
end

function T:IsRoomEnabled()
  return not self.disabled and profile().enabled
end

function T:IsTradeOpen()
  local h=self.room
  return not not (self:IsRoomEnabled() and h and (h.tabMinimized or h.hub:IsShown()))
end

T.CanEditRoom=T.IsTradeOpen

function T:CanRecallUnread()
  return self:IsTradeOpen() and self.tradeBoard and (self.tradeBoard.unread or 0)>0
end

function T:UpdateUnread(skipTitleLayout)
  wm:RefreshMinimizedTabs()
  local badge=self.room and self.room.unreadBadge
  if badge and wm:StyleUnreadIndicator(badge,self.unread or 0) and not skipTitleLayout then
    self:LayoutRoomChrome()
  end
end

function T:AcknowledgeMessages()
  if self.tradeBoard then self.tradeBoard:ClearUnread() end
  if (self.unread or 0)==0 then return end
  self.unread=0
  self:UpdateUnread()
end

function T:ObserveTradeUnread(seller,post,kind)
  local board=self.tradeBoard
  if not board or not self:IsTradeOpen() or self:IsRoomConversationVisible() then
    self:AcknowledgeMessages()
    return
  end
  local fresh=(kind=="new" or kind=="distinct") and post.offer and not seller.hidden
  if fresh then
    local own=UnitGUID and UnitGUID("player")
    fresh=(not canaccessvalue or canaccessvalue(own)) and (not issecretvalue or not issecretvalue(own))
      and type(own)=="string" and own~="" and seller.guid~=own
  end
  if fresh then board:MarkUnread(post) end
  local count=board.unread or 0
  if count~=(self.unread or 0) then
    self.unread=count
    self:UpdateUnread()
  end
  if fresh then wm:PulseRoomUnread(self.room,self.room.unreadBadge) end
end

function T:CollapseToward(edge)
  wm:CollapseToward(self:EnsureRoom(),edge)
end

local function cancelRestore(self)
  if not self.restoreEvents then return end
  self.restoreEvents:UnregisterEvent("PLAYER_REGEN_ENABLED")
  self.restoreEvents:SetScript("OnEvent",nil)
  self.restoreEvents=nil
end

local close=T.CloseRoom
function T:CloseRoom()
  self:ParkTradeInput(true)
  cancelRestore(self)
  if wm.pendingRoomAction and wm.pendingRoomAction.owner==self then wm.pendingRoomAction=nil end
  self:AcknowledgeMessages()
  close(self)
  state().open=false
end

function T:Open(passive)
  local inMain=self.openInMain
  self.openInMain=nil
  if not self:IsRoomEnabled() then return false end
  if not passive then wm:CancelRoomSelection()end
  if InCombatLockdown() then
    wm:DeferRoomAction(self.room,function()
      self.openInMain=inMain
      self:Open(passive)
    end,self)
    return true
  end
  local h=self:EnsureRoom()
  h.windowManuallyClosed=false
  if h.tabGroup and not passive then return wm:SelectGroupTab(h) end
  if inMain or h.tabMinimized and not passive then return wm:SelectRoomTab(h,passive) end
  if h.tabMinimized then wm:RemoveMinimizedTab(h)end
  h:SetMinimized(false,true)
  h.hub:Show()
  h:LayoutHub()
  if not passive then self:SelectInput() end
  self:SaveRoomState()
  return true
end

function T:ResetTradeRoom()
  self:CloseRoom()
  self.tradeDraft,self.tradeCommandDraft=nil,nil
  self.shortTradeAge=nil
  self:ResetTradeChannel()
  self:ResetTradeView()
  wm:WindowAvailabilityChanged()
end

-- The same content choices belong to a floating Trade room and its main tab.
function T:AddContentMenu(menu,current)
  local function available()
    return current() and self:IsTradeOpen()
  end
  local short=self:TradeAgeLimit()==300
  menu:CreateButton(short and L("Last 15 minutes") or L("Last 5 minutes"),function()
    if available() and short==(self:TradeAgeLimit()==300) then self:ToggleTradeAge() end
  end)
  local watched=self:WatchedTradeItems()
  if #watched>0 then
    local items=menu:CreateButton(L("Stop watching"))
    if items and items.CreateButton then
      for _,item in ipairs(watched) do
        local id=item.id
        items:CreateButton(item.label,function()
          if available() and self:IsWatchedItem(id) then self:ToggleWatchedItem(id) end
        end)
      end
    end
  end
  if menu.CreateDivider then menu:CreateDivider()end
end

function T:OnDisable()
  self.disabled=true
  self:ResetTradeRoom()
end

function T:OnEnable()
  self.disabled=nil
  self:InitTradeChannel()
  if self.subscribed then return end
  self.subscribed=true
  for _,event in ipairs({"OnProfileChanged","OnProfileCopied","OnProfileReset"}) do
    Core.db.RegisterCallback(self,event,function()self:ResetTradeRoom()end)
  end
  Core:Subscribe(Constants.EVENTS.UPDATE_CONFIG,function(key)
    if key=="messageBlacklist" then self:RecheckTradeBlacklist() return end
    if key=="frameWidth" or key=="frameHeight" or not self:IsTradeOpen() then return end
    self:LayoutRoomChrome()
    self.room:LayoutHub()
  end)
  Core:Subscribe(Constants.EVENTS.UNLOCK_MOVER,function()
    local h=self.room
    if not h or h.tabMinimized or not h.hub:IsShown() then return end
    if h.minimized then h:SetMinimized(false,true)end
    h.hubOverlay:Show()
  end)
  Core:Subscribe(Constants.EVENTS.LOCK_MOVER,function()
    local h=self.room
    if h then h:StopHubMove();h.hubResize:FinishResize();h.hubOverlay:Hide()end
  end)
  local saved=state()
  if not saved.open or not profile().enabled then return end
  local tabbed,minimized=saved.tabMinimized,saved.minimized
  local function restore()
    if not saved.open or not profile().enabled or self.room then return end
    local h=self:EnsureRoom()
    if tabbed then wm:SetTabMinimized(h,true)
    else
      h:SetMinimized(not not minimized,true)
      h.hub:Show()
      h:LayoutHub()
    end
  end
  if not InCombatLockdown() then return restore() end
  -- Passive startup must survive a later click in another room. Only
  -- explicit selections compete for the shared pending room action.
  local current=Core.db.profile
  local events=CreateFrame("Frame")
  self.restoreEvents=events
  events:SetScript("OnEvent",function()
    cancelRestore(self)
    if not self.disabled and Core.db.profile==current and Core.db.char.tradeChat==saved then restore() end
  end)
  events:RegisterEvent("PLAYER_REGEN_ENABLED")
end

Core:RegisterFeature("tradeChat",{name="Trade",order=14,buildOptions=function()
  local function disabled()return not profile().enabled end
  return {type="group",args={
    enabled={type="toggle",name="Enable Trade",order=1,get=function()return profile().enabled end,
      set=function(_,value)
        profile().enabled=value
        if value then wm:WindowAvailabilityChanged()else T:ResetTradeRoom()end
      end},
    open=T:RoomOpenOption(2),
    intro={type="description",order=2.2,hidden=disabled,
      name="Use /sunder trade to browse the last 15 minutes. Offers come first. Find conversations under Other. Click an offer to whisper, use the arrow to see all posts, or right-click for actions. Star items to watch them on this character."},
    posting={type="description",order=2.3,hidden=disabled,
      name=L("Press Enter in Trade to post to the regular Trade channel.")},
    moveToTrade={type="toggle",name="Move Trade messages to the board",order=3,disabled=disabled,
      desc="Turn this off to keep a copy in General.",
      get=function()return profile().moveToTrade end,set=function(_,value)profile().moveToTrade=value end},
    routingHelp={type="description",order=3.2,hidden=disabled,
      name="When this is on, accepted posts skip General while Trade is open or minimized. Close Trade to see new posts in General again."},
    collapse=T:CollapseOption(4),
  }}
end})
