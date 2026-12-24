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
  id="trade",frameName="SunderTradeRoom",editKey="Sunder_TradeChat",settings="trade",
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

function T:CollapseToward(edge)
  wm:CollapseToward(self:EnsureRoom(),edge)
end

-- A title click has no native recipient on this read-only board.
function T:SelectInput()end

local close=T.CloseRoom
function T:CloseRoom()
  if wm.pendingRoomAction and wm.pendingRoomAction.owner==self then wm.pendingRoomAction=nil end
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
  if inMain or h.tabMinimized and not passive then return wm:SelectRoomTab(h,true) end
  if h.tabMinimized then wm:RemoveMinimizedTab(h)end
  h:SetMinimized(false,true)
  h.hub:Show()
  h:LayoutHub()
  self:SaveRoomState()
  return true
end

function T:ResetTradeRoom()
  self:CloseRoom()
  self:ResetTradeChannel()
  self:ResetTradeView()
  wm:WindowAvailabilityChanged()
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
  if InCombatLockdown() then wm:DeferRoomAction(nil,restore,self)else restore()end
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
      name="Use /sunder trade to browse recent posts by player. Repeats update the count. Select a player to see their other offers."},
    moveToTrade={type="toggle",name="Move Trade messages to the board",order=3,disabled=disabled,
      desc="Turn this off to keep a copy in General.",
      get=function()return profile().moveToTrade end,set=function(_,value)profile().moveToTrade=value end},
    routingHelp={type="description",order=3.2,hidden=disabled,
      name="When this is on, accepted posts skip General while Trade is open or minimized. Close Trade to see new posts in General again."},
    collapse=T:CollapseOption(4),
  }}
end})
