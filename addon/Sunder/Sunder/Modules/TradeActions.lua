local Core=unpack(select(2,...))
local T=Core:GetModule("TradeChat")
local L=Core.Translate or string.format

local function readable(value)
  return (not canaccessvalue or canaccessvalue(value)) and (not issecretvalue or not issecretvalue(value))
end

-- The board replaces a seller on GUID conflict. Even a retained seller can
-- lose an individual post through expiry or eviction while a menu is open.
function T:ValidTradeSeller(seller,post)
  if not seller or not post or not readable(seller.guid) or not readable(seller.name)
    or self:GetBoard():Seller(seller.key,GetTime())~=seller then return false end
  for _,current in ipairs(seller.posts) do
    if post==current then return true end
  end
  return false
end

local function active(seller,post)
  return T.room and not T.room.minimized and T:IsTradeOpen() and T.tradeView and T.tradeView:IsVisible()
    and T:ValidTradeSeller(seller,post) and Core.Whitelist:Identity(seller.name)==seller.key
end

local function canContact(seller)
  local cfg=Core.db.profile.whispers
  if InCombatLockdown() or not cfg or not cfg.enabled or seller.hidden then return false end
  local guid=UnitGUID("player")
  return readable(guid) and type(guid)=="string" and guid~="" and guid~=seller.guid
    and Core.Whitelist:UnitIdentity("player")~=seller.key
end

function T:CanWhisperTradeSeller(seller,post)
  return self:ValidTradeSeller(seller,post) and Core.Whitelist:Identity(seller.name)==seller.key and canContact(seller)
end

-- Match either spelling of a regional character, but never a display name
-- from a Battle.net account. A stale or ambiguous binding fails closed.
local function recipient(seller)
  local whispers=Core:GetModule("Whispers")
  local found
  for frame,record in pairs(whispers.records or {}) do
    if frame.inUse then
      local key=whispers:Key(frame)
      if Core.Whitelist:Identity(record.key)==seller.key or Core.Whitelist:Identity(key)==seller.key then
        if found or not key or key~=record.key or frame.chatType~="WHISPER" then return false end
        found=record
      end
    end
  end
  return found
end

function T:TradeWhisperGuard(seller)
  local record=recipient(seller)
  return function() return record~=false and recipient(seller)==record end
end

-- Keep the post itself, never a copy of its text or a pointer to the newest
-- offer. The record guard distinguishes successive uses of one native slot.
local offers={}
local function changed(frame)
  local whispers=Core:GetModule("Whispers")
  if whispers.RefreshTradeOffer then whispers:RefreshTradeOffer(frame) end
end

function T:ForgetTradeOffer(frame)
  if not offers[frame] then return end
  offers[frame]=nil
  changed(frame)
end

local function validOffer(offer)
  return not offer.stale and offer.current() and offer.bound()
end

-- A people row can notice expiry before the board wake. Do not relayout
-- the transcript from inside that row's layout, or lose the notification.
local recheckQueued
local function recheck()
  recheckQueued=nil
  T:RecheckTradeOffers()
end

function T:TradeOfferFor(frame)
  local offer=offers[frame]
  if not offer then return end
  if not validOffer(offer) then
    offer.stale=true
    if not recheckQueued then recheckQueued=true;C_Timer.After(0,recheck) end
    return
  end
  return offer.seller,offer.post,offer.collapsed
end

function T:RecheckTradeOffers(repeated)
  for frame,offer in pairs(offers) do
    if not validOffer(offer) then self:ForgetTradeOffer(frame)
    elseif repeated==offer.post then
      local whispers=Core:GetModule("Whispers")
      if whispers.RefreshTradeAge then whispers:RefreshTradeAge(frame,repeated) end
    end
  end
end

local function selectedOffer(frame,post)
  local _,current=T:TradeOfferFor(frame)
  return post and current==post
    and Core:GetModule("Whispers"):IsConversationDisplayed(frame,true)
end

function T:ToggleTradeOffer(frame,post)
  if not selectedOffer(frame,post) or InCombatLockdown() and frame:IsProtected() then return false end
  offers[frame].collapsed=not offers[frame].collapsed
  changed(frame)
  return true
end

function T:ReturnToTrade(frame,post)
  if InCombatLockdown() or not selectedOffer(frame,post) then return false end
  return self:Open()
end

local latestRequest=0
function T:WhisperTradeSeller(seller,post)
  if not active(seller,post) or not canContact(seller) then return false end
  local whispers=Core:GetModule("Whispers")
  local record=recipient(seller)
  if record==false then return false end
  local profile,board,guid=Core.db.profile,self:GetBoard(),seller.guid
  local room,view,generation=self.room,self.tradeView,self.tradeView.suspendGeneration
  local function current()
    return Core.db.profile==profile and not self.disabled and profile.tradeChat and profile.tradeChat.enabled
      and profile.whispers and profile.whispers.enabled and self.tradeBoard==board and not seller.hidden
      and self:ValidTradeSeller(seller,post) and seller.guid==guid and Core.Whitelist:Identity(seller.name)==seller.key
  end
  latestRequest=latestRequest+1
  local request=latestRequest
  local function pending(frame,beforeSelection)
    if beforeSelection and (self.room~=room or self.tradeView~=view or view.suspendGeneration~=generation
      or not active(seller,post)) then return false end
    if frame and recipient(seller)~=whispers.records[frame] then return false end
    return latestRequest==request and current() and canContact(seller)
  end
  local function selected(frame,bound)
    offers[frame]={seller=seller,post=post,current=current,bound=bound,collapsed=false}
    changed(frame)
  end
  local contact={key=record and record.key or seller.name:lower(),target=seller.name,sourceInput=view.search}
  return whispers:OpenSavedFavorite(contact,pending,selected)
end

function T:HideTradeSeller(seller,post)
  if not active(seller,post) or not self:GetBoard():SetHidden(seller.key,not seller.hidden) then return false end
  if seller.hidden then
    self:RecheckTradeOffers()
    for _,offer in ipairs(seller.posts) do self:AcknowledgeTradeMatches(offer,true) end
    self:RefreshTradeSignal()
  end
  local guild=Core:GetModule("GuildChat",true)
  if guild and guild.MemberActivityChanged then guild:MemberActivityChanged() end
  self:AfterTradeHide(seller,post)
  return true
end

local function invitePermission(seller)
  local party=C_PartyInfo
  if InCombatLockdown() or not party or not party.InviteUnit or not party.CanInvite then return false end
  local allowed=party.CanInvite()
  local full=party.IsPartyFull and party.IsPartyFull()
  if not readable(allowed) or not allowed or not readable(full) or full then return false end
  local guid=UnitGUID("player")
  if not readable(guid) or guid and guid==seller.guid or Core.Whitelist:UnitIdentity("player")==seller.key then return false end
  local member=UnitInParty and UnitInParty(seller.name)
  local raid=UnitInRaid and UnitInRaid(seller.name)
  if not readable(member) or member or not readable(raid) or raid then return false end
  if not GetDisplayedInviteType then return true end
  local display=GetDisplayedInviteType(seller.guid)
  return readable(display) and display=="INVITE"
end

-- Group state can be unavailable during a transition. Only Invite depends
-- on these optional APIs. Check it again on click without deferring an invite.
local function canInvite(seller)
  local ok,allowed=pcall(invitePermission,seller)
  return ok and allowed==true
end

function T:TradePlayerMenu(owner,seller,post)
  if not owner or not active(seller,post) then return false end
  local board,room,v,profile=self:GetBoard(),self.room,self.tradeView,Core.db.profile
  local name,guid,hidden=seller.name,seller.guid,seller.hidden
  local detail,scope,query,item=v.detail,v.scope,v.query,v.itemID
  local age,match=self.shortTradeAge,v.match
  local canWhisper=self:TradeWhisperGuard(seller)
  local function current()
    return self.room==room and self.tradeView==v and Core.db.profile==profile
      and owner:IsVisible() and owner.seller==seller and owner.post==post
      and v.detail==detail and v.scope==scope and v.query==query and v.itemID==item
      and self.shortTradeAge==age and v.match==match
      and active(seller,post) and self:GetBoard()==board
      and seller.name==name and seller.guid==guid and seller.hidden==hidden
  end
  if not current() then return false end
  Core:GetModule("Fonts"):CreateContextMenu(owner,function(_,menu)
    if not current() then return end
    menu:CreateTitle(name)
    if self:CanWhisperTradeSeller(seller,post) and canWhisper() then
      menu:CreateButton(L("Whisper"),function()
        if current() and canWhisper() then self:WhisperTradeSeller(seller,post) end
      end)
    end
    if canInvite(seller) then
      menu:CreateButton(L("Invite"),function()
        if current() and canInvite(seller) then C_PartyInfo.InviteUnit(name) end
      end)
    end
    menu:CreateButton(L("Copy player name"),function()
      if current() then Core:GetModule("ChatCopy"):ShowText(L("Sunder: Copy name"),name) end
    end)
    menu:CreateButton(L(hidden and "Restore" or "Hide from Trade"),function()
      if current() then self:HideTradeSeller(seller,post) end
    end)
  end)
  return true
end
